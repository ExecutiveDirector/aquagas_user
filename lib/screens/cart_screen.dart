// lib/screens/cart_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:aquagas/cart.dart';
import 'package:aquagas/app_order.dart' as models;
import 'package:aquagas/widgets/order_provider.dart' as provider;
import 'package:aquagas/services/auth_service.dart';
import 'package:aquagas/controllers/cart_controller.dart';
import 'package:aquagas/widgets/cart_widgets.dart';
import 'package:intl/intl.dart';
import 'package:aquagas/utils/cart_debugger.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:math' show cos, sqrt, asin, pi, sin;

/// Main cart screen with confirmation dialog and delivery scheduling
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final AuthService _authService = AuthService();
  final CartController _cartController = CartController();
  bool _isProcessing = false;
  bool _isGuest = true;
  Position? _userLocation;
  bool _isLoadingLocation = true;

  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
    _getUserLocation();
  }

  Future<void> _checkAuthStatus() async {
    final isAuth = await _authService.isAuthenticated();
    if (mounted) {
      setState(() {
        _isGuest = !isAuth;
      });
    }
  }

  Future<void> _getUserLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('Location permissions denied');
          if (mounted) setState(() => _isLoadingLocation = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('Location permissions permanently denied');
        if (mounted) setState(() => _isLoadingLocation = false);
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 5),
        ),
      );

      if (mounted) {
        setState(() {
          _userLocation = position;
          _isLoadingLocation = false;
        });
      }
    } catch (e) {
      debugPrint('Error getting user location: $e');
      if (mounted) setState(() => _isLoadingLocation = false);
    }
  }

  Map<String, dynamic>? _getOutletInfo() {
    if (cart.isEmpty) return null;
    final firstItem = cart.items.first;
    return <String, dynamic>{
      'outlet_id': firstItem['outlet_id'],
      'outlet_name': firstItem['outlet_name'] ?? firstItem['outletName'],
      'vendor_id': firstItem['vendor_id'],
      'vendor_name': firstItem['vendor_name'] ?? firstItem['vendorName'],
      'outlet_latitude': firstItem['outlet_latitude'],
      'outlet_longitude': firstItem['outlet_longitude'],
      'distance': firstItem['distance'],
    };
  }

  bool _hasMultipleOutlets() {
    if (cart.items.length <= 1) return false;
    final outletIds = cart.items
        .map<dynamic>((item) => item['outlet_id'])
        .where((dynamic id) => id != null)
        .toSet();
    return outletIds.length > 1;
  }

  String _getDisplayDistance() {
    final outletInfo = _getOutletInfo();
    if (outletInfo?['distance'] != null) {
      final double distance = (outletInfo!['distance'] as num).toDouble();
      return _formatDistance(distance);
    }
    if (_userLocation != null &&
        outletInfo?['outlet_latitude'] != null &&
        outletInfo?['outlet_longitude'] != null) {
      final double lat = (outletInfo!['outlet_latitude'] as num).toDouble();
      final double lng = (outletInfo['outlet_longitude'] as num).toDouble();
      final double distance = _calculateDistance(LatLng(lat, lng));
      return _formatDistance(distance);
    }
    return 'N/A';
  }

  double _calculateDistance(LatLng outletLocation) {
    if (_userLocation == null) return 0.0;
    const double earthRadius = 6371;
    final double dLat =
        _toRadians(outletLocation.latitude - _userLocation!.latitude);
    final double dLon =
        _toRadians(outletLocation.longitude - _userLocation!.longitude);
    final double a = (sin(dLat / 2) * sin(dLat / 2)) +
        (cos(_toRadians(_userLocation!.latitude)) *
            cos(_toRadians(outletLocation.latitude)) *
            sin(dLon / 2) *
            sin(dLon / 2));
    final double c = 2 * asin(sqrt(a));
    return earthRadius * c;
  }

  double _toRadians(double degrees) => degrees * (pi / 180);

  String _formatDistance(double distanceKm) {
    if (distanceKm < 1) {
      return '${(distanceKm * 1000).toInt()}m';
    } else {
      return '${distanceKm.toStringAsFixed(1)}km';
    }
  }

  @override
  Widget build(BuildContext context) {
    final int itemCount = cart.totalQuantity;
    final outletInfo = _getOutletInfo();

    return Scaffold(
      appBar: _buildAppBar(itemCount, outletInfo),
      body: cart.isEmpty
          ? const EmptyCartView()
          : Column(
              children: [
                if (_hasMultipleOutlets()) _buildMultiOutletWarning(),
                if (_isGuest && !_hasMultipleOutlets()) _buildGuestBanner(),
                if (!_hasMultipleOutlets() && outletInfo != null)
                  _buildOutletInfoCard(outletInfo),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16.0),
                    itemCount: cart.itemCount,
                    itemBuilder: (context, index) {
                      final item = cart.items[index];
                      return CartItemCard(
                        item: item,
                        onQuantityUpdate: _updateItemQuantity,
                      );
                    },
                  ),
                ),
                _buildEnhancedCartSummary(),
              ],
            ),
    );
  }

  AppBar _buildAppBar(int itemCount, Map<String, dynamic>? outletInfo) {
    final String? outletName = outletInfo?['outlet_name']?.toString();
    return AppBar(
      backgroundColor: Colors.green,
      elevation: 2,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Cart${cart.isNotEmpty ? ' ($itemCount ${itemCount == 1 ? 'item' : 'items'})' : ''}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (outletName != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                children: [
                  const Icon(Icons.store_outlined,
                      color: Colors.white70, size: 13),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      outletName,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.location_on_outlined,
                      color: Colors.white70, size: 13),
                  const SizedBox(width: 2),
                  Text(
                    _getDisplayDistance(),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      actions: [
        if (cart.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.delete_sweep, color: Colors.white),
            tooltip: 'Clear Cart',
            onPressed: () => _cartController.clearCart(context),
          ),
      ],
    );
  }

  Widget _buildMultiOutletWarning() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border(bottom: BorderSide(color: Colors.orange.shade200)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded,
              color: Colors.orange.shade700, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Items from multiple outlets. Please checkout separately.',
              style: TextStyle(
                color: Colors.orange.shade900,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        border: Border(bottom: BorderSide(color: Colors.blue.shade200)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Shopping as guest. Sign in for order tracking.',
              style: TextStyle(color: Colors.blue.shade900, fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/signIn'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Sign In', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _buildOutletInfoCard(Map<String, dynamic> outletInfo) {
    final String outletName =
        outletInfo['outlet_name']?.toString() ?? 'Unknown Outlet';
    final String vendorName =
        outletInfo['vendor_name']?.toString() ?? 'Unknown Vendor';
    final String distance = _getDisplayDistance();

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child:
                    Icon(Icons.store, color: Colors.green.shade700, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      outletName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.business,
                            size: 14, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            vendorName,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.navigation,
                        color: Colors.blue.shade700, size: 18),
                    const SizedBox(width: 4),
                    Text(
                      _isLoadingLocation ? 'Loading...' : distance,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade900,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      'away',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEnhancedCartSummary() {
    final currencyFormatter = NumberFormat.currency(
      locale: 'en_KE',
      symbol: 'KSh ',
      decimalDigits: 2,
    );

    final subtotal = cart.totalAmount;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20.0),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ✅ Simple total display
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total (${cart.totalQuantity} ${cart.totalQuantity == 1 ? 'item' : 'items'})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  currencyFormatter.format(subtotal),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Tax and delivery fees calculated at checkout',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.right,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: (_isProcessing || _hasMultipleOutlets())
                    ? null
                    : _showOrderConfirmationDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  disabledBackgroundColor: Colors.orange.shade200,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
                icon: _isProcessing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Icon(Icons.arrow_forward, color: Colors.white),
                label: Text(
                  _isProcessing
                      ? 'Creating Order...'
                      : _hasMultipleOutlets()
                          ? 'Multiple Outlets Detected'
                          : 'Review & Checkout',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _hasMultipleOutlets()
                  ? 'Please remove items from other outlets'
                  : 'Review order details before checkout',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isNote = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 15,
            color: isNote ? Colors.grey.shade600 : Colors.black87,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: isNote ? FontWeight.normal : FontWeight.w600,
            color: isNote ? Colors.grey.shade600 : Colors.black87,
          ),
        ),
      ],
    );
  }

  void _updateItemQuantity(Map<String, dynamic> item, bool increase) {
    if (increase) {
      cart.addItem(item);
    } else {
      cart.removeItem(item);
    }
    setState(() {});
  }

  /// Show order confirmation dialog with delivery scheduling
  ///
  Future<void> _showOrderConfirmationDialog() async {
    final currencyFormatter = NumberFormat.currency(
      locale: 'en_KE',
      symbol: 'KSh ',
      decimalDigits: 2,
    );

    final subtotal = cart.totalAmount;
    final tax = cart.calculateTax();
    final total = subtotal + tax;
    final outletInfo = _getOutletInfo();

    // Delivery scheduling options
    DateTime? selectedDate;
    TimeOfDay? selectedTime;
    String deliveryOption = 'immediate'; // 'immediate' or 'scheduled'

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              contentPadding: EdgeInsets.zero,
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                      ),
                      child: Row(
                        children: const [
                          Icon(Icons.receipt_long,
                              color: Colors.white, size: 28),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Confirm Your Order',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Order details
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Outlet info
                          if (outletInfo != null) ...[
                            Row(
                              children: [
                                Icon(Icons.store,
                                    color: Colors.green.shade700, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        outletInfo['outlet_name']?.toString() ??
                                            'Unknown',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      Text(
                                        outletInfo['vendor_name']?.toString() ??
                                            '',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Divider(),
                            const SizedBox(height: 16),
                          ],

                          // Order items summary
                          const Text(
                            'Order Items',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...cart.items.map((item) {
                            final int quantity = item['quantity'] as int? ?? 1;
                            final String productName =
                                item['product_name'] as String? ??
                                    'Unknown Product';
                            final num priceNum = item['price'] as num? ?? 0;
                            final double price = priceNum.toDouble();
                            final double itemTotal = price * quantity;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${quantity}x',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      productName,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ),
                                  Text(
                                    currencyFormatter.format(itemTotal),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),

                          const SizedBox(height: 16),
                          const Divider(),
                          const SizedBox(height: 16),

                          // Price breakdown
                          _buildDialogSummaryRow(
                            'Subtotal',
                            currencyFormatter.format(subtotal),
                          ),
                          const SizedBox(height: 8),
                          _buildDialogSummaryRow(
                            'VAT (16%)',
                            currencyFormatter.format(tax),
                          ),
                          const SizedBox(height: 8),
                          _buildDialogSummaryRow(
                            'Delivery Fee',
                            'TBD',
                            isNote: true,
                          ),
                          const SizedBox(height: 12),
                          const Divider(thickness: 1.5),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                currencyFormatter.format(total),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 24),
                          const Divider(),
                          const SizedBox(height: 16),

                          // Delivery scheduling section
                          const Text(
                            'Delivery Schedule',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Delivery options
                          RadioListTile<String>(
                            value: 'immediate',
                            groupValue: deliveryOption,
                            onChanged: (String? value) {
                              setDialogState(() {
                                deliveryOption = value!;
                                selectedDate = null;
                                selectedTime = null;
                              });
                            },
                            title: const Text('Deliver ASAP'),
                            subtitle: Text(
                              'Estimated: 30-60 minutes',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                          ),

                          RadioListTile<String>(
                            value: 'scheduled',
                            groupValue: deliveryOption,
                            onChanged: (String? value) {
                              setDialogState(() {
                                deliveryOption = value!;
                              });
                            },
                            title: const Text('Schedule Delivery'),
                            subtitle: Text(
                              'Choose date and time',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                          ),

                          // Date and time pickers (shown only for scheduled)
                          if (deliveryOption == 'scheduled') ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Column(
                                children: [
                                  // Date picker
                                  InkWell(
                                    onTap: () async {
                                      final DateTime? picked =
                                          await showDatePicker(
                                        context: context,
                                        initialDate: selectedDate ??
                                            DateTime.now()
                                                .add(const Duration(days: 1)),
                                        firstDate: DateTime.now(),
                                        lastDate: DateTime.now()
                                            .add(const Duration(days: 30)),
                                        builder: (context, child) {
                                          return Theme(
                                            data: Theme.of(context).copyWith(
                                              colorScheme:
                                                  const ColorScheme.light(
                                                primary: Colors.green,
                                                onPrimary: Colors.white,
                                                surface: Colors.white,
                                                onSurface: Colors.black,
                                              ),
                                            ),
                                            child: child!,
                                          );
                                        },
                                      );
                                      if (picked != null) {
                                        setDialogState(() {
                                          selectedDate = picked;
                                        });
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.calendar_today,
                                              color: Colors.green.shade700,
                                              size: 20),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              selectedDate == null
                                                  ? 'Select Date'
                                                  : DateFormat(
                                                          'EEEE, MMM d, yyyy')
                                                      .format(selectedDate!),
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: selectedDate == null
                                                    ? FontWeight.normal
                                                    : FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Icon(Icons.arrow_forward_ios,
                                              color: Colors.grey.shade400,
                                              size: 16),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),

                                  // Time picker
                                  InkWell(
                                    onTap: () async {
                                      final TimeOfDay? picked =
                                          await showTimePicker(
                                        context: context,
                                        initialTime:
                                            selectedTime ?? TimeOfDay.now(),
                                        builder: (context, child) {
                                          return Theme(
                                            data: Theme.of(context).copyWith(
                                              colorScheme:
                                                  const ColorScheme.light(
                                                primary: Colors.green,
                                                onPrimary: Colors.white,
                                                surface: Colors.white,
                                                onSurface: Colors.black,
                                              ),
                                            ),
                                            child: child!,
                                          );
                                        },
                                      );
                                      if (picked != null) {
                                        setDialogState(() {
                                          selectedTime = picked;
                                        });
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.access_time,
                                              color: Colors.green.shade700,
                                              size: 20),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              selectedTime == null
                                                  ? 'Select Time'
                                                  : selectedTime!
                                                      .format(context),
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: selectedTime == null
                                                    ? FontWeight.normal
                                                    : FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Icon(Icons.arrow_forward_ios,
                                              color: Colors.grey.shade400,
                                              size: 16),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                // Cancel button
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

                // Confirm button
                ElevatedButton(
                  onPressed: () {
                    // Validate scheduled delivery
                    if (deliveryOption == 'scheduled') {
                      if (selectedDate == null || selectedTime == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Please select both date and time for scheduled delivery'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                    }

                    // Close dialog and proceed to checkout
                    Navigator.of(dialogContext).pop();

                    // Process order with delivery info
                    _confirmOrder(
                      deliveryOption: deliveryOption,
                      scheduledDate: selectedDate,
                      scheduledTime: selectedTime,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Proceed to Checkout',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDialogSummaryRow(String label, String value,
      {bool isNote = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: isNote ? Colors.grey.shade600 : Colors.black87,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isNote ? FontWeight.normal : FontWeight.w600,
            color: isNote ? Colors.grey.shade600 : Colors.black87,
          ),
        ),
      ],
    );
  }

  Future<void> _confirmOrder({
    String deliveryOption = 'immediate',
    DateTime? scheduledDate,
    TimeOfDay? scheduledTime,
  }) async {
    CartDebugger.diagnoseCart();
    if (_isProcessing || _hasMultipleOutlets()) return;

    setState(() => _isProcessing = true);

    try {
      // Prepare delivery scheduling data
      Map<String, dynamic>? deliverySchedule;

      if (deliveryOption == 'scheduled' &&
          scheduledDate != null &&
          scheduledTime != null) {
        // Combine date and time
        final scheduledDateTime = DateTime(
          scheduledDate.year,
          scheduledDate.month,
          scheduledDate.day,
          scheduledTime.hour,
          scheduledTime.minute,
        );

        deliverySchedule = <String, dynamic>{
          'type': 'scheduled',
          'scheduled_datetime': scheduledDateTime.toIso8601String(),
          'scheduled_date': DateFormat('yyyy-MM-dd').format(scheduledDate),
          'scheduled_time': scheduledTime.format(context),
        };

        debugPrint(
            '📅 Scheduled delivery: ${deliverySchedule['scheduled_datetime']}');
      } else {
        deliverySchedule = <String, dynamic>{
          'type': 'immediate',
          'requested_datetime': DateTime.now().toIso8601String(),
        };

        debugPrint('🚀 Immediate delivery requested');
      }

      // Pass delivery schedule to cart controller
      await _cartController.confirmOrder(
        context: context,
        authService: _authService,
        deliverySchedule: deliverySchedule,
        onSuccess: (order) {
          try {
            context.read<provider.OrderProvider>().addOrder(order);

            // Show success message with delivery info
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    deliveryOption == 'immediate'
                        ? '✓ Order confirmed! Estimated delivery: 30-60 mins'
                        : '✓ Order scheduled for ${DateFormat('MMM d, yyyy').format(scheduledDate!)} at ${scheduledTime!.format(context)}',
                  ),
                  backgroundColor: Colors.green,
                  duration: const Duration(seconds: 4),
                ),
              );
            }
          } catch (e) {
            debugPrint('Failed to add order to provider: $e');
          }
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }
}
