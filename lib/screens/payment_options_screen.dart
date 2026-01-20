// lib/screens/payment_options_screen.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:aquagas/app_order.dart' as models;
import 'package:aquagas/services/auth_service.dart';
import 'package:aquagas/screens/pesapal_webview.dart';

class PaymentOptionsScreen extends StatefulWidget {
  final models.AppOrder order;
  const PaymentOptionsScreen({Key? key, required this.order}) : super(key: key);

  @override
  State<PaymentOptionsScreen> createState() => _PaymentOptionsScreenState();
}

class _PaymentOptionsScreenState extends State<PaymentOptionsScreen> {
  static const String _baseUrl = 'https://aquagas-backend.onrender.com/api/v1';
  static const String _geoapifyKey = '46d6b25bcfb743a290349dbe55f79528';
  static const LatLng _fallbackVendor = LatLng(-1.286389, 36.817223);
  static const String _fallbackAddress = 'Nairobi Central, Kenya';

  final AuthService _auth = AuthService();
  final NumberFormat _currency =
      NumberFormat.currency(locale: 'en_KE', symbol: 'KSh ');
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();

  String _deliveryType = 'home';
  double _deliveryFee = 150.0;
  LatLng? _location;
  String? _address;
  bool _isLoading = false;
  bool _isGuest = true;
  String _paymentMethod = 'M-Pesa';

  @override
  void initState() {
    super.initState();
    _checkAuth();
    _initLocation();
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkAuth() async {
    _isGuest = !await _auth.isAuthenticated();
  }

  Future<void> _initLocation() async {
    setState(() => _isLoading = true);
    if (_deliveryType == 'pickup') {
      _deliveryFee = 0.0;
      await _fetchVendor();
    } else {
      await _fetchCustomer();
    }
    await _resolveAddress();
    setState(() => _isLoading = false);
  }

  Future<void> _fetchVendor() async {
    try {
      final http.Response res = await http.get(
        Uri.parse(
            '$_baseUrl/vendors?name=${Uri.encodeComponent(widget.order.vendorName)}'),
        headers: await _headers(),
      );
      if (res.statusCode == 200) {
        final List<dynamic> raw =
            json.decode(res.body)['vendors'] as List<dynamic>;
        final List<Map<String, dynamic>> list =
            raw.cast<Map<String, dynamic>>();
        if (list.isNotEmpty) {
          final Map<String, dynamic> loc =
              Map<String, dynamic>.from(list.first['location'] as Map);
          _location = LatLng(
            (loc['latitude'] as num).toDouble(),
            (loc['longitude'] as num).toDouble(),
          );
          _address = list.first['address'] as String?;
          _addressCtrl.text = _address ?? '';
          return;
        }
      }
    } catch (_) {
      // ignore
    }
    _location = _fallbackVendor;
    _address = _fallbackAddress;
    _addressCtrl.text = _address ?? '';
  }

  Future<void> _fetchCustomer() async {
    try {
      final bool service = await Geolocator.isLocationServiceEnabled();
      if (!service) {
        if (mounted) {
          _showSnack('Please enable location services', Colors.red.shade700);
        }
        return;
      }

      LocationPermission p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }

      if (p == LocationPermission.deniedForever) {
        if (mounted) {
          _showSnack(
              'Location permission permanently denied', Colors.red.shade700);
        }
        return;
      }

      if (p != LocationPermission.denied &&
          p != LocationPermission.deniedForever) {
        final Position pos = await Geolocator.getCurrentPosition(
          locationSettings:
              const LocationSettings(accuracy: LocationAccuracy.high),
        );
        setState(() => _location = LatLng(pos.latitude, pos.longitude));
      }
    } catch (e) {
      if (mounted) {
        _showSnack('Failed to get location: $e', Colors.red.shade700);
      }
    }
  }

  Future<void> _resolveAddress() async {
    if (_location == null) return;
    try {
      final String url =
          'https://api.geoapify.com/v1/geocode/reverse?lat=${_location!.latitude}&lon=${_location!.longitude}&apiKey=$_geoapifyKey';
      final http.Response res = await http.get(Uri.parse(url));
      if (res.statusCode == 200) {
        final Map<String, dynamic> data =
            json.decode(res.body) as Map<String, dynamic>;
        final List<dynamic>? features = data['features'] as List<dynamic>?;
        if (features != null && features.isNotEmpty) {
          final Map<String, dynamic> props =
              Map<String, dynamic>.from(features.first['properties'] as Map);
          final List<String> parts = <String>[];
          if (props['street'] != null) parts.add(props['street'] as String);
          if (props['city'] != null) parts.add(props['city'] as String);
          if (props['locality'] != null && (props['city'] == null)) {
            parts.add(props['locality'] as String);
          }
          if (props['country'] != null) parts.add(props['country'] as String);

          _address = parts.isNotEmpty
              ? parts.join(', ')
              : (props['formatted'] as String?) ??
                  '${_location!.latitude}, ${_location!.longitude}';
        }
      }
    } catch (_) {
      // ignore
    }
    _addressCtrl.text =
        _address ?? '${_location!.latitude}, ${_location!.longitude}';
  }

  Future<void> _openDirections() async {
    if (_location == null) return;
    final Uri url = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=${_location!.latitude},${_location!.longitude}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      if (mounted) _showSnack('Could not open directions', Colors.red.shade700);
    }
  }

  Future<void> _startPayment() async {
    if (_phoneCtrl.text.trim().isEmpty) {
      _showSnack('Enter phone number', Colors.red.shade700);
      return;
    }
    if (_location == null) {
      _showSnack('Please set delivery location', Colors.red.shade700);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final String orderId = await _createDraftOrder();
      final Map<String, dynamic> payData = await _initiatePesapal(orderId);

      if (!mounted) return;
      final bool? paid = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => PesapalWebView(
            url: payData['redirect_url'] as String,
            orderId: orderId,
          ),
        ),
      );

      if (paid == true) {
        await _confirmOrder(orderId);
      } else {
        await _cancelDraft(orderId);
        _showSnack('Payment cancelled', Colors.orange.shade700);
      }
    } catch (e) {
      if (mounted) _showSnack('Payment failed: $e', Colors.red.shade700);
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<String> _createDraftOrder() async {
    final dynamic user = _isGuest ? null : await _auth.getCurrentUser();
    final Map<String, dynamic> body = <String, dynamic>{
      'user_id': _isGuest
          ? 'guest_${DateTime.now().millisecondsSinceEpoch}'
          : user!['user_id'].toString(),
      'outlet_id': widget.order.vendorName,
      'items': widget.order.items
          .map((i) => <String, dynamic>{
                'product_id': i.id,
                'quantity': i.quantity,
                'unit_price': i.price,
              })
          .toList(),
      'total_price': widget.order.totalPrice + _deliveryFee,
      'delivery_address': _addressCtrl.text,
      'delivery_latitude': _location?.latitude,
      'delivery_longitude': _location?.longitude,
      'customer_email':
          _isGuest ? '${_phoneCtrl.text}@guest.com' : user!['email'],
      'customer_phone': _phoneCtrl.text,
      'is_guest': _isGuest,
    };

    final http.Response res = await http.post(
        Uri.parse('$_baseUrl/orders/draft'),
        headers: await _headers(),
        body: json.encode(body));
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw 'Draft creation failed';
    }
    return (json.decode(res.body)['order']['id']).toString();
  }

  
/// Initiates a Pesapal payment for a given order
/// Returns the payment details including redirect_url
    
Future<Map<String, dynamic>> _initiatePesapal(String orderId) async {
  try {
    // Get current user if not guest
    final dynamic user = _isGuest ? null : await _auth.getCurrentUser();

    // Sanitize and validate phone
    final String phone = _phoneCtrl.text.trim();
    if (phone.isEmpty) {
      throw 'Please enter a valid phone number';
    }

    // Build safe customer email
    final String customerEmail = _isGuest
        ? '$phone@guest.com'
        : (user?['email'] as String? ?? '$phone@guest.com');

    if (customerEmail.isEmpty) {
      throw 'Valid customer email is required';
    }

    // Build customer name safely
    final String customerName = _isGuest
        ? 'Guest User'
        : [
            user?['first_name'] as String?,
            user?['last_name'] as String?,
          ].where((part) => part != null && part.isNotEmpty).join(' ').trim();

    // You can get orderNumber from your order object or backend response
    // Example: final String orderNumber = widget.order.orderNumber ?? orderId;
    final String orderNumber = orderId; // fallback if you don't have a formatted one yet

    // Prepare request body
    final Map<String, dynamic> body = {
      'order_id': orderId,
      'customer_email': customerEmail,
      'customer_phone': phone,

      // Custom branded callback URL on your main website
      'callback_url': 'https://www.aquagas.co.ke/payment/status',

      // Optional metadata – highly recommended for better UX and tracking
      'metadata': {
        'order_id': orderId,
        'order_number': orderNumber,
        'customer_name': customerName.isEmpty ? 'Customer' : customerName,
        'source': 'flutter_app',
        'is_guest': _isGuest,
        'platform': 'mobile',
      },
    };

    // Make the HTTP request
    final http.Response response = await http
        .post(
          Uri.parse('$_baseUrl/payments/pesapal/initiate'),
          headers: await _headers(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));

    // Handle non-200 responses
    if (response.statusCode != 200) {
      String errorMessage = 'Server error';
      try {
        final errorBody = jsonDecode(response.body);
        errorMessage = errorBody['error'] ?? errorBody['message'] ?? response.body;
      } catch (_) {
        errorMessage = response.body;
      }
      throw 'Payment initiation failed (${response.statusCode}): $errorMessage';
    }

    // Parse JSON response safely
    final dynamic decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw 'Invalid response format from server';
    }

    final dynamic paymentSection = decoded['payment'];
    if (paymentSection is! Map<String, dynamic>) {
      throw 'Missing or invalid "payment" field in response';
    }

    final Map<String, dynamic> paymentData = paymentSection;

    // Validate redirect URL
    final String? redirectUrl = paymentData['redirect_url'] as String?;
    if (redirectUrl == null || redirectUrl.isEmpty) {
      throw 'No redirect URL received from Pesapal gateway';
    }

    return paymentData;
  } on TimeoutException catch (_) {
    throw 'Request timed out. Please check your internet connection and try again.';
  } on http.ClientException catch (_) {
    throw 'Network error: Unable to connect to server.';
  } catch (e) {
    // Preserve user-friendly messages, wrap others
    if (e is String && (e.contains('Please enter') || e.contains('failed') || e.contains('timeout'))) {
      rethrow;
    }
    throw 'Failed to initiate payment: $e';
  }
}
  Future<void> _confirmOrder(String orderId) async {
    final http.Response res = await http.post(
      Uri.parse('$_baseUrl/orders/$orderId/confirm'),
      headers: await _headers(),
      body: json.encode(<String, dynamic>{}),
    );
    if (res.statusCode != 200) throw 'Confirmation failed';
    if (!mounted) return;
    _showSnack('Payment confirmed successfully', Colors.green.shade700);
    Navigator.pushReplacementNamed(context, '/orderConfirmation',
        arguments: widget.order.copyWith(id: orderId));
  }

  Future<void> _cancelDraft(String orderId) async {
    try {
      await http.post(Uri.parse('$_baseUrl/orders/$orderId/cancel-draft'),
          headers: await _headers(), body: json.encode(<String, dynamic>{}));
    } catch (_) {
      // ignore
    }
  }

  Future<Map<String, String>> _headers() async {
    final String? t = await _auth.getToken();
    return <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (t != null) 'Authorization': 'Bearer $t',
    };
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ========================== UI ==========================
  @override
  Widget build(BuildContext context) {
    final double total = widget.order.totalPrice + _deliveryFee;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isGuest ? 'Guest Checkout' : 'Payment Options',
            style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.green,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                if (_isGuest) _guestBanner(),
                _section('Delivery Method'),
                _deliveryToggle(),
                const SizedBox(height: 12),
                _locationInfo(),
                const SizedBox(height: 12),
                SizedBox(height: 200, child: _map()),
                TextField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    border: OutlineInputBorder(),
                    hintText: 'Enter or confirm address',
                  ),
                  onChanged: (String v) => _address = v,
                ),
                const SizedBox(height: 20),
                _section('Payment Method'),
                _paymentToggle(),
                const SizedBox(height: 20),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'Phone Number *',
                    border: const OutlineInputBorder(),
                    hintText: 'Enter phone number (e.g., +2547XXXXXXXX)',
                    suffixIcon: _isGuest
                        ? const Icon(Icons.info_outline, color: Colors.orange)
                        : null,
                    helperText: _isGuest
                        ? 'Required for payment and delivery updates'
                        : null,
                  ),
                ),
                const SizedBox(height: 20),
                _summary(total),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[
                        Colors.orange.withValues(alpha: 0.8),
                        Colors.orange.withValues(alpha: 1.0),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                    ),
                    onPressed: _startPayment,
                    child: Text('Pay ${_currency.format(total)}',
                        style: const TextStyle(
                            fontSize: 18,
                            color: Colors.white,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _guestBanner() => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.info_outline, color: Colors.blue.shade700),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  'Checking out as guest. Sign in after order for tracking.',
                  style: TextStyle(color: Colors.blue.shade800, fontSize: 13)),
            ),
          ],
        ),
      );

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
      );

  Widget _deliveryToggle() => Row(
        children: <Widget>[
          Expanded(child: _deliveryCard('Pickup', Icons.store, 'pickup')),
          const SizedBox(width: 8),
          Expanded(
              child: _deliveryCard(
                  'Home Delivery', Icons.delivery_dining, 'home')),
        ],
      );

  Widget _deliveryCard(String label, IconData icon, String type) => InkWell(
        onTap: () async {
          setState(() => _deliveryType = type);
          _deliveryFee = type == 'pickup' ? 0 : 150;
          await _initLocation();
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _deliveryType == type
                ? Colors.green.shade100
                : Colors.grey.shade200,
            border: Border.all(
              color:
                  _deliveryType == type ? Colors.green : Colors.grey.shade400,
              width: 2,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: <Widget>[
              Icon(icon,
                  size: 30,
                  color: _deliveryType == type ? Colors.green : Colors.grey),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      );

  Widget _locationInfo() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[
              Colors.green.withValues(alpha: 0.1),
              Colors.green.withValues(alpha: 0.3),
            ],
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.green.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(_address ?? 'Locating...',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.green)),
            ),
            IconButton(
                icon: const Icon(Icons.refresh, size: 18, color: Colors.green),
                onPressed: _initLocation),
            if (_deliveryType == 'pickup')
              TextButton.icon(
                icon: const Icon(Icons.directions, size: 18),
                label: const Text('Directions'),
                onPressed: _openDirections,
              ),
          ],
        ),
      );

  Widget _map() => GoogleMap(
        initialCameraPosition:
            CameraPosition(target: _location ?? _fallbackVendor, zoom: 14),
        onTap: (LatLng p) async {
          setState(() => _location = p);
          await _resolveAddress();
          if (mounted) {
            _showSnack(
                'Location updated: ${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}',
                Colors.green.shade700);
          }
        },
        markers: _location == null
            ? <Marker>{}
            : <Marker>{
                Marker(
                  markerId: const MarkerId('loc'),
                  position: _location!,
                  infoWindow: InfoWindow(
                    title: _deliveryType == 'pickup'
                        ? 'Vendor Location'
                        : 'Delivery Location',
                  ),
                ),
              },
      );

  Widget _paymentToggle() => Row(
        children: <Widget>[
          Expanded(child: _payCard('M-Pesa', Icons.payment)),
          const SizedBox(width: 8),
          Expanded(child: _payCard('Airtel Money', Icons.payment)),
        ],
      );

  Widget _payCard(String label, IconData icon) => InkWell(
        onTap: () => setState(() => _paymentMethod = label),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _paymentMethod == label
                ? Colors.green.shade100
                : Colors.grey.shade200,
            border: Border.all(
              color:
                  _paymentMethod == label ? Colors.green : Colors.grey.shade400,
              width: 2,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: <Widget>[
              Icon(icon,
                  size: 30,
                  color: _paymentMethod == label ? Colors.green : Colors.grey),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      );

  Widget _summary(double total) => Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: <Widget>[
              _row('Sub-total', _currency.format(widget.order.totalPrice)),
              _row('Delivery', _currency.format(_deliveryFee)),
              Divider(thickness: 1.2, color: Colors.grey.shade400),
              _row('Total', _currency.format(total), bold: true),
              if (_deliveryType == 'pickup')
                _row('Vendor Location', _address ?? _fallbackAddress),
              if (_deliveryType == 'home')
                _row('Delivery Address', _address ?? 'Not set'),
            ],
          ),
        ),
      );

  Widget _row(String left, String right, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(left,
                  style: TextStyle(
                      fontWeight: bold ? FontWeight.bold : FontWeight.normal),
                  overflow: TextOverflow.ellipsis),
            ),
            Flexible(
              child: Text(right,
                  style: TextStyle(
                      fontWeight: bold ? FontWeight.bold : FontWeight.normal),
                  overflow: TextOverflow.ellipsis,o
                  textAlign: TextAlign.right),
            ),
          ],
        ),
      );
}
