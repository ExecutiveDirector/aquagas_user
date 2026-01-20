import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:aquagas/screens/complete_profile_screen.dart';
import 'package:aquagas/widgets/sign_up_widgets.dart';
import 'package:aquagas/services/phone_auth_service.dart';

/// Sign Up Screen - Phone number authentication with OTP verification
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen>
    with TickerProviderStateMixin {
  // Services
  final PhoneAuthService _authService = PhoneAuthService();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  // Controllers & Focus Nodes
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _phoneFocusNode = FocusNode();
  final FocusNode _otpFocusNode = FocusNode();

  // Animation Controllers
  late final AnimationController _fadeController;
  late final AnimationController _scaleController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  // State Variables
  String? _completePhoneNumber;
  bool _showOTPSection = false;
  bool _isLoading = false;
  bool _isOTPValid = true;
  bool _isPhoneValid = true;
  int _resendSecondsLeft = 0;
  Timer? _resendTimer;
  String _initialCountryCode = 'KE';
  bool _isDisposed = false; // Track disposal state

  // Constants
  static const int _otpLength = 6;
  static const int _resendTimeout = 60;

  @override
  void initState() {
    super.initState();
    _loadSavedCountryCode();
    _initAnimations();
    _otpController.addListener(_validateOTP);
  }

  @override
  void dispose() {
    _isDisposed = true; // Mark as disposed
    _resendTimer?.cancel();
    _fadeController.dispose();
    _scaleController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    _phoneFocusNode.dispose();
    _otpFocusNode.dispose();
    super.dispose();
  }

  /// Load saved country code from secure storage
  Future<void> _loadSavedCountryCode() async {
    try {
      final String? savedCode = await _storage.read(key: 'country_code');
      if (savedCode != null && savedCode.isNotEmpty) {
        if (!_isDisposed && mounted) {
          setState(() => _initialCountryCode = savedCode);
        }
      }
    } catch (e) {
      debugPrint('Failed to load country code: $e');
    }
  }

  /// Initialize fade and scale animations for OTP section
  void _initAnimations() {
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );

    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnimation = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOutBack),
    );
  }

  /// Validate OTP input: only digits and max length
  void _validateOTP() {
    if (_isDisposed) return; // Prevent updates after disposal

    final String otp = _otpController.text;
    final bool isValid =
        otp.length <= _otpLength && RegExp(r'^\d*$').hasMatch(otp);
    if (isValid != _isOTPValid && mounted) {
      setState(() => _isOTPValid = isValid);
    }
  }

  /// Start the resend timer countdown
  void _startResendTimer() {
    _resendTimer?.cancel();
    if (!mounted) return;

    setState(() => _resendSecondsLeft = _resendTimeout);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (_isDisposed || !mounted) {
        timer.cancel();
        return;
      }
      if (_resendSecondsLeft <= 0) {
        timer.cancel();
        if (mounted) {
          setState(() => _resendSecondsLeft = 0);
        }
      } else {
        if (mounted) {
          setState(() => _resendSecondsLeft--);
        }
      }
    });
  }

  /// Request SMS permission on Android for auto OTP detection
  Future<bool> _requestSMSPermission() async {
    if (Platform.isAndroid) {
      try {
        final PermissionStatus status = await Permission.sms.status;
        if (!status.isGranted) {
          final PermissionStatus result = await Permission.sms.request();
          if (!result.isGranted) {
            if (mounted) {
              _showSnackBar(
                'SMS permission is required for auto OTP detection',
                showSettings: true,
              );
            }
            return false;
          }
        }
      } catch (e) {
        debugPrint('SMS permission error: $e');
        return true; // Continue without permission
      }
    }
    return true;
  }

  /// Send OTP to the provided phone number
  Future<void> _sendOTP() async {
    if (!mounted) return;

    FocusScope.of(context).unfocus();
    final String? phone = _completePhoneNumber?.trim();

    if (phone == null || phone.isEmpty) {
      if (mounted) {
        setState(() => _isPhoneValid = false);
        _showSnackBar('Please enter a valid phone number');
      }
      return;
    }

    if (!RegExp(r'^\+\d{10,15}$').hasMatch(phone)) {
      if (mounted) {
        setState(() => _isPhoneValid = false);
        _showSnackBar('Invalid phone number format (e.g., +2547XXXXXXXX)');
      }
      return;
    }

    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      await _authService.sendOTP(phone);

      if (!_isDisposed && mounted) {
        setState(() {
          _isLoading = false;
          _showOTPSection = true;
          _otpController.clear();
          _isOTPValid = true;
        });
        await _fadeController.forward();
        await _scaleController.forward();
        _startResendTimer();

        // Use Future.delayed to ensure focus happens after build
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) {
            FocusScope.of(context).requestFocus(_otpFocusNode);
          }
        });
      }
    } on AuthException catch (e) {
      if (!_isDisposed && mounted) {
        setState(() => _isLoading = false);
        _showSnackBar(_authService.getAuthErrorMessage(e));
      }
    } catch (e) {
      if (!_isDisposed && mounted) {
        setState(() => _isLoading = false);
        _showSnackBar('Unexpected error: $e');
      }
    }
  }

  /// Verify the OTP code
  Future<void> _verifyOTP() async {
    if (!mounted) return;

    FocusScope.of(context).unfocus();
    final String otp = _otpController.text.trim();

    if (otp.length != _otpLength || !RegExp(r'^\d{6}$').hasMatch(otp)) {
      if (mounted) {
        setState(() => _isOTPValid = false);
        _showSnackBar('Enter a valid 6-digit OTP');
      }
      return;
    }

    if (_completePhoneNumber == null || _completePhoneNumber!.isEmpty) {
      if (mounted) {
        _showSnackBar(
            'Phone number missing. Please restart the sign-up process.');
      }
      return;
    }

    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final bool success =
          await _authService.verifyOTP(_completePhoneNumber!, otp);

      if (!_isDisposed && mounted) {
        if (success) {
          _navigateToCompleteProfile();
        } else {
          setState(() {
            _isLoading = false;
            _isOTPValid = false;
          });
          _showSnackBar('Invalid OTP. Please try again.');
        }
      }
    } on AuthException catch (e) {
      if (!_isDisposed && mounted) {
        setState(() {
          _isLoading = false;
          _isOTPValid = false;
        });
        _showSnackBar(_authService.getAuthErrorMessage(e));
      }
    } catch (e) {
      if (!_isDisposed && mounted) {
        setState(() {
          _isLoading = false;
          _isOTPValid = false;
        });
        _showSnackBar('Unexpected error: $e');
      }
    }
  }

  /// Navigate to profile completion screen
  void _navigateToCompleteProfile() {
    if (!mounted) return;

    _resendTimer?.cancel();

    Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const CompleteProfileScreen(),
      ),
    );
  }

  /// Reset UI to phone number input
  void _resetToPhoneInput() {
    if (!mounted) return;

    _resendTimer?.cancel();
    _fadeController.reset();
    _scaleController.reset();
    _otpController.clear();

    setState(() {
      _showOTPSection = false;
      _isOTPValid = true;
      _isLoading = false;
      _resendSecondsLeft = 0;
    });

    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        FocusScope.of(context).requestFocus(_phoneFocusNode);
      }
    });
  }

  /// Paste OTP from clipboard
  Future<void> _pasteFromClipboard() async {
    if (!mounted) return;

    try {
      final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
      final String text = data?.text?.trim() ?? '';

      if (text.length == _otpLength && RegExp(r'^\d{6}$').hasMatch(text)) {
        if (mounted) {
          setState(() => _otpController.text = text);
          await _verifyOTP();
        }
      } else {
        if (mounted) {
          _showSnackBar('Clipboard does not contain a valid 6-digit OTP');
        }
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to read clipboard');
      }
      debugPrint('Clipboard error: $e');
    }
  }

  /// Save selected country code to secure storage
  Future<void> _saveCountryCode(String countryCode) async {
    try {
      await _storage.write(key: 'country_code', value: countryCode);
    } catch (e) {
      debugPrint('Failed to save country code: $e');
    }
  }

  /// Update complete phone number when changed
  void _onPhoneChanged(String completeNumber) {
    _completePhoneNumber = completeNumber;
    final bool isValid = RegExp(r'^\+\d{10,15}$').hasMatch(completeNumber);
    if (isValid != _isPhoneValid && mounted) {
      setState(() => _isPhoneValid = isValid);
    }
  }

  /// Show snack bar with optional settings action
  void _showSnackBar(String message, {bool showSettings = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 4),
        action: showSettings
            ? SnackBarAction(
                label: 'Settings',
                textColor: Colors.yellow,
                onPressed: openAppSettings,
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double buttonHeight = MediaQuery.of(context).size.height * 0.07;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sign Up'),
        centerTitle: true,
      ),
      body: Stack(
        children: <Widget>[
          GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (!_showOTPSection)
                    PhoneInputSection(
                      theme: theme,
                      buttonHeight: buttonHeight,
                      phoneController: _phoneController,
                      phoneFocusNode: _phoneFocusNode,
                      initialCountryCode: _initialCountryCode,
                      isPhoneValid: _isPhoneValid,
                      isLoading: _isLoading,
                      onCountryChanged: _saveCountryCode,
                      onPhoneChanged: _onPhoneChanged,
                      onPhoneSubmitted: _sendOTP,
                      onSendOTP: () async {
                        final bool permitted = await _requestSMSPermission();
                        if (permitted && mounted) await _sendOTP();
                      },
                    ),
                  if (_showOTPSection)
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: ScaleTransition(
                        scale: _scaleAnimation,
                        child: OTPInputSection(
                          theme: theme,
                          buttonHeight: buttonHeight,
                          otpController: _otpController,
                          otpFocusNode: _otpFocusNode,
                          otpLength: _otpLength,
                          isOTPValid: _isOTPValid,
                          isLoading: _isLoading,
                          resendSecondsLeft: _resendSecondsLeft,
                          onOTPChanged: (value) {
                            if (!_isOTPValid && mounted) {
                              setState(() => _isOTPValid = true);
                            }
                          },
                          onOTPCompleted: (otp) {
                            if (mounted) _verifyOTP();
                          },
                          onPasteOTP: _pasteFromClipboard,
                          onResendOTP: _sendOTP,
                          onChangeNumber: _resetToPhoneInput,
                          onVerifyOTP: _verifyOTP,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}
