import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Service class for handling phone number authentication with OTP
class PhoneAuthService {
  static const String _baseUrl =
      'https://aquagas-backend.onrender.com/api/v1/auth';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  // ==================== DEVELOPMENT MODE CONFIG ====================
  /// Set to true for development, false for production
  static const bool _isDevelopmentMode = true;

  /// Default OTP code for development/testing
  static const String _developmentOTP = '123456';

  /// Set to true to skip backend API calls in development
  static const bool _skipBackendInDev = true;
  // =================================================================

  // Keys for secure storage
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';
  static const String _phoneKey =
      'temp_phone'; // Temporary storage during signup

  /// Get stored authentication token
  Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  /// Check if user is authenticated
  bool get isAuthenticated => currentUser != null;

  /// Get current user data from storage (synchronous getter)
  Map<String, dynamic>? currentUser;

  /// Load current user from storage
  Future<Map<String, dynamic>?> getCurrentUser() async {
    final String? userJson = await _storage.read(key: _userKey);
    if (userJson == null) return null;
    currentUser = jsonDecode(userJson) as Map<String, dynamic>;
    return currentUser;
  }

  /// Get user's phone number if authenticated
  String? get userPhoneNumber => currentUser?['phone'] as String?;

  /// Check if user's phone is verified
  bool get isPhoneVerified => currentUser?['phone_verified'] == true;

  /// Send OTP to the provided phone number
  ///
  /// [phone] must be in E.164 format (e.g., +254712345678)
  /// Throws [AuthException] if the request fails
  Future<void> sendOTP(String phone) async {
    if (!_isValidPhoneFormat(phone)) {
      throw AuthException(
          'Invalid phone number format. Use E.164 format (e.g., +254712345678)');
    }

    // ==================== DEVELOPMENT MODE ====================
    if (_isDevelopmentMode) {
      print('🟡 DEVELOPMENT MODE: Using default OTP');
      print('🟡 Default OTP Code: $_developmentOTP');

      if (_skipBackendInDev) {
        print('🟡 Skipping backend API call in development mode');
        // Store phone temporarily for verification
        await _storage.write(key: _phoneKey, value: phone);

        // Simulate network delay
        await Future<void>.delayed(const Duration(seconds: 1));

        print('✅ DEV: OTP "sent" successfully (no actual SMS)');
        return;
      }
    }
    // ==========================================================

    try {
      print('🔵 Sending OTP to: $phone');

      final http.Response response = await http
          .post(
        Uri.parse('$_baseUrl/send-otp'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'phone': phone,
        }),
      )
          .timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw AuthException('Connection timeout. Please try again.');
        },
      );

      print('📡 Response status: ${response.statusCode}');
      print('📡 Response body: ${response.body}');

      if (response.statusCode == 200) {
        // Store phone temporarily for verification
        await _storage.write(key: _phoneKey, value: phone);
        print('✅ OTP sent successfully');
      } else {
        final Map<String, dynamic> error =
            jsonDecode(response.body) as Map<String, dynamic>;
        throw AuthException(error['error'] as String? ?? 'Failed to send OTP');
      }
    } on SocketException catch (e) {
      print('❌ Socket Exception: $e');
      throw AuthException('No internet connection. Please check your network.');
    } on HttpException catch (e) {
      print('❌ HTTP Exception: $e');
      throw AuthException('Could not connect to server. Please try again.');
    } on FormatException catch (e) {
      print('❌ Format Exception: $e');
      throw AuthException('Invalid response from server.');
    } catch (e) {
      print('❌ General Exception: $e');
      if (e is AuthException) rethrow;
      throw AuthException('Network error: ${e.toString()}');
    }
  }

  /// Verify OTP code for phone number authentication
  ///
  /// Returns true if verification is successful, false otherwise
  /// Throws [AuthException] if the request fails
  Future<bool> verifyOTP(String phone, String token) async {
    if (!_isValidPhoneFormat(phone)) {
      throw AuthException('Invalid phone number format');
    }

    if (!_isValidOTPFormat(token)) {
      throw AuthException('Invalid OTP format. Must be 6 digits');
    }

    // ==================== DEVELOPMENT MODE ====================
    if (_isDevelopmentMode) {
      print('🟡 DEVELOPMENT MODE: Verifying OTP');
      print('🟡 Expected OTP: $_developmentOTP');
      print('🟡 Received OTP: $token');

      if (_skipBackendInDev) {
        // Simulate network delay
        await Future<void>.delayed(const Duration(seconds: 1));

        // Check if OTP matches development code
        if (token == _developmentOTP) {
          print('✅ DEV: OTP verified successfully');

          // Create mock user data for development
          final Map<String, dynamic> mockUser = <String, dynamic>{
            'user_id': DateTime.now().millisecondsSinceEpoch,
            'phone': phone,
            'phone_verified': true,
            'created_at': DateTime.now().toIso8601String(),
          };

          // Generate mock token
          final String mockToken =
              'dev_token_${DateTime.now().millisecondsSinceEpoch}';

          // Store mock data
          await _storage.write(key: _tokenKey, value: mockToken);
          await _storage.write(key: _userKey, value: jsonEncode(mockUser));

          // ⚠️ FIXED: Keep temp_phone for CompleteProfileScreen
          // It will be deleted after registration is complete
          // DO NOT delete _phoneKey here

          currentUser = mockUser;

          return true;
        } else {
          print('❌ DEV: Invalid OTP');
          return false;
        }
      }
    }
    // ==========================================================

    try {
      print('🔵 Verifying OTP for: $phone');

      final http.Response response = await http
          .post(
        Uri.parse('$_baseUrl/verify-otp'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'phone': phone,
          'otp': token,
        }),
      )
          .timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw AuthException('Connection timeout. Please try again.');
        },
      );

      print('📡 Response status: ${response.statusCode}');
      print('📡 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> data =
            jsonDecode(response.body) as Map<String, dynamic>;

        final bool verified = data['verified'] as bool? ?? false;

        if (verified) {
          // If backend provides token and user data, store them
          final String? token = data['token'] as String?;
          final Map<String, dynamic>? user =
              data['user'] as Map<String, dynamic>?;

          if (token != null && user != null) {
            await _storage.write(key: _tokenKey, value: token);
            await _storage.write(key: _userKey, value: jsonEncode(user));
            currentUser = user;
          }

          // ⚠️ FIXED: Keep temp_phone for CompleteProfileScreen
          // DO NOT delete _phoneKey here

          print('✅ OTP verified successfully');
          return true;
        }

        return false;
      } else {
        final Map<String, dynamic> error =
            jsonDecode(response.body) as Map<String, dynamic>;
        throw AuthException(
            error['error'] as String? ?? 'OTP verification failed');
      }
    } on SocketException catch (e) {
      print('❌ Socket Exception: $e');
      throw AuthException('No internet connection. Please check your network.');
    } on HttpException catch (e) {
      print('❌ HTTP Exception: $e');
      throw AuthException('Could not connect to server. Please try again.');
    } on FormatException catch (e) {
      print('❌ Format Exception: $e');
      throw AuthException('Invalid response from server.');
    } catch (e) {
      print('❌ General Exception: $e');
      if (e is AuthException) rethrow;
      throw AuthException('Network error: ${e.toString()}');
    }
  }

  /// Resend OTP to the same phone number
  ///
  /// This is the same as calling [sendOTP] again
  Future<void> resendOTP(String phone) async {
    await sendOTP(phone);
  }

  /// Sign out the current user
  Future<void> signOut() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    await _storage.delete(key: _phoneKey);
    currentUser = null;
  }

  /// Check if phone number is in valid E.164 format
  ///
  /// E.164 format: +[country code][number]
  /// Example: +254712345678
  bool _isValidPhoneFormat(String phone) {
    return RegExp(r'^\+\d{10,15}$').hasMatch(phone);
  }

  /// Check if OTP is in valid format (6 digits)
  bool _isValidOTPFormat(String otp) {
    return RegExp(r'^\d{6}$').hasMatch(otp);
  }

  /// Get user-friendly error messages from exceptions
  String getAuthErrorMessage(dynamic e) {
    if (e is AuthException) {
      final String message = e.message.toLowerCase();

      if (message.contains('invalid') && message.contains('phone')) {
        return 'Invalid phone number format. Please check and try again.';
      } else if (message.contains('rate limit') ||
          message.contains('too many')) {
        return 'Too many requests. Please try again later.';
      } else if (message.contains('incorrect') ||
          message.contains('invalid') && message.contains('otp')) {
        return 'Incorrect OTP. Please check and try again.';
      } else if (message.contains('already exists') ||
          message.contains('already registered')) {
        return 'This phone number is already registered. Please sign in instead.';
      } else if (message.contains('expired')) {
        return 'OTP has expired. Please request a new code.';
      } else if (message.contains('disabled')) {
        return 'OTP authentication is currently disabled. Please contact support.';
      } else if (message.contains('not verified') ||
          message.contains('not confirmed')) {
        return 'Phone number not verified. Please complete verification.';
      } else if (message.contains('network') || message.contains('internet')) {
        return 'Network error. Please check your connection and try again.';
      } else if (message.contains('timeout')) {
        return 'Connection timeout. Please try again.';
      }

      return e.message;
    }

    return 'Authentication failed. Please try again.';
  }

  /// Validate phone number format before sending
  ///
  /// Returns error message if invalid, null if valid
  String? validatePhoneNumber(String phone) {
    if (phone.trim().isEmpty) {
      return 'Phone number is required';
    }

    if (!phone.startsWith('+')) {
      return 'Phone number must start with + (country code)';
    }

    if (!_isValidPhoneFormat(phone)) {
      return 'Invalid phone number format (e.g., +254712345678)';
    }

    return null;
  }

  /// Validate OTP format
  ///
  /// Returns error message if invalid, null if valid
  String? validateOTP(String otp) {
    if (otp.trim().isEmpty) {
      return 'OTP is required';
    }

    if (otp.length != 6) {
      return 'OTP must be 6 digits';
    }

    if (!_isValidOTPFormat(otp)) {
      return 'OTP must contain only numbers';
    }

    return null;
  }
}

/// Custom exception for authentication errors
class AuthException implements Exception {
  final String message;

  AuthException(this.message);

  @override
  String toString() => message;
}
