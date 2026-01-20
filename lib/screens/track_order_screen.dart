import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:aquagas/app_order.dart' as models;
import 'package:aquagas/widgets/drawer.dart';
import 'package:aquagas/main.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:aquagas/app.dart';

class TrackOrderScreen extends StatefulWidget {
  final String orderId;

  const TrackOrderScreen({super.key, required this.orderId});

  @override
  State<TrackOrderScreen> createState() => _TrackOrderScreenState();
}

class _TrackOrderScreenState extends State<TrackOrderScreen> {
  models.AppOrder? _order;
  String? _errorMessage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchOrderDetails();
  }

  Future<void> _fetchOrderDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final User? user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Please sign in to view order details';
        });
        if (mounted) {
          Navigator.pushNamed(context, Routes.signIn);
        }
        return;
      }

      final Map<String, dynamic>? response = await Supabase.instance.client
          .from('orders')
          .select()
          .eq('id', widget.orderId)
          .eq('user_id', user.id)
          .maybeSingle() as Map<String, dynamic>?;

      if (response == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Order not found';
        });
        return;
      }

      setState(() {
        _order = models.AppOrder(
          id: response['id'] as String,
          userId: response['user_id'] as String,
          vendorName: response['vendor_name'] as String,
          status: response['status'] as String,
          timestamp: DateTime.parse(response['timestamp'] as String),
          items: (response['items'] as List<dynamic>)
              .map((dynamic item) => models.OrderItem(
                    id: item['id'] as String,
                    name: item['name'] as String,
                    price: (item['price'] as num).toDouble(),
                    quantity: item['quantity'] as int,
                  ))
              .toList(),
          totalPrice: (response['total_price'] as num).toDouble(),
          quantity: response['quantity'] as int,
          deliveryLocation: response['delivery_location'] != null
              ? LatLng(
                  (response['delivery_location']['lat'] as num).toDouble(),
                  (response['delivery_location']['lng'] as num).toDouble(),
                )
              : null,
        );
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error fetching order details: $e';
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error fetching order details: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final NumberFormat currencyFormatter = NumberFormat.currency(
        locale: 'en_KE', symbol: 'KSh ', decimalDigits: 2);
    final DateFormat dateFormatter = DateFormat('MMM dd, yyyy HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Track Order', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.green,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      drawer: const AppDrawer(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.green))
          : _errorMessage != null
              ? Center(
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20.0),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Order Details',
                            style: TextStyle(
                                fontSize: 24, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 16),
                          Card(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            elevation: 6,
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _detailRow(Icons.receipt_long, 'Order ID',
                                      _order!.id),
                                  _detailRow(Icons.storefront, 'Vendor',
                                      _order!.vendorName),
                                  _detailRow(Icons.check_circle, 'Status',
                                      _order!.status),
                                  _detailRow(Icons.shopping_cart, 'Quantity',
                                      '${_order!.quantity}'),
                                  _detailRow(Icons.date_range, 'Date',
                                      dateFormatter.format(_order!.timestamp)),
                                  _detailRow(
                                      Icons.attach_money,
                                      'Total',
                                      currencyFormatter
                                          .format(_order!.totalPrice),
                                      isBold: true),
                                  if (_order!.items.isNotEmpty) ...[
                                    const Divider(height: 30),
                                    const Text('Items Ordered:',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 6),
                                    for (var item in _order!.items)
                                      Text(
                                          '• ${item.name} (Qty: ${item.quantity}, Price: ${currencyFormatter.format(item.price)})',
                                          style: const TextStyle(fontSize: 15)),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.orange.shade500,
                                  Colors.orange.shade800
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
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                              ),
                              onPressed: () {
                                if (mounted) {
                                  Navigator.pushReplacementNamed(
                                      context, Routes.home);
                                }
                              },
                              child: const Text(
                                'Back to Home',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 16),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value,
      {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.grey[600], size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$label: $value',
              style: TextStyle(
                fontSize: 15,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
