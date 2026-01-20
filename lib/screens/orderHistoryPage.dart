import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// Order Model
class Order {
  final int orderId;
  final String orderNumber;
  final String vendorName;
  final String orderStatus;
  final String paymentStatus;
  final double totalAmount;
  final String deliveryType;
  final String? deliveryAddress;
  final DateTime createdAt;
  final DateTime? estimatedDeliveryTime;
  final int itemCount;

  Order({
    required this.orderId,
    required this.orderNumber,
    required this.vendorName,
    required this.orderStatus,
    required this.paymentStatus,
    required this.totalAmount,
    required this.deliveryType,
    this.deliveryAddress,
    required this.createdAt,
    this.estimatedDeliveryTime,
    this.itemCount = 0,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      orderId: json['order_id'],
      orderNumber: json['order_number'],
      vendorName: json['vendor_name'] ?? 'Unknown Vendor',
      orderStatus: json['order_status'],
      paymentStatus: json['payment_status'],
      totalAmount: double.parse(json['total_amount'].toString()),
      deliveryType: json['delivery_type'],
      deliveryAddress: json['delivery_address'],
      createdAt: DateTime.parse(json['created_at']),
      estimatedDeliveryTime: json['estimated_delivery_time'] != null
          ? DateTime.parse(json['estimated_delivery_time'])
          : null,
      itemCount: json['item_count'] ?? 0,
    );
  }
}

// Order History Page
class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({Key? key}) : super(key: key);

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;
  List<Order> _allOrders = [];
  String _selectedFilter = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _fetchOrders();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchOrders() async {
    setState(() => _isLoading = true);

    // TODO: Replace with actual API call
    // Example: final response = await http.get(Uri.parse('$baseUrl/orders'));
    await Future.delayed(const Duration(seconds: 1));

    // Mock data
    _allOrders = _getMockOrders();

    setState(() => _isLoading = false);
  }

  List<Order> _getMockOrders() {
    return [
      Order(
        orderId: 1,
        orderNumber: 'ORD-001234',
        vendorName: 'Pizza Palace',
        orderStatus: 'pending',
        paymentStatus: 'paid',
        totalAmount: 2450.00,
        deliveryType: 'home_delivery',
        deliveryAddress: '123 Main St, Nairobi',
        createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
        estimatedDeliveryTime: DateTime.now().add(const Duration(minutes: 30)),
        itemCount: 3,
      ),
      Order(
        orderId: 2,
        orderNumber: 'ORD-001233',
        vendorName: 'Burger Hub',
        orderStatus: 'delivered',
        paymentStatus: 'paid',
        totalAmount: 1850.00,
        deliveryType: 'home_delivery',
        deliveryAddress: '123 Main St, Nairobi',
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        itemCount: 2,
      ),
      Order(
        orderId: 3,
        orderNumber: 'ORD-001232',
        vendorName: 'Sushi Express',
        orderStatus: 'preparing',
        paymentStatus: 'paid',
        totalAmount: 3200.00,
        deliveryType: 'pickup',
        createdAt: DateTime.now().subtract(const Duration(minutes: 25)),
        estimatedDeliveryTime: DateTime.now().add(const Duration(minutes: 20)),
        itemCount: 4,
      ),
    ];
  }

  List<Order> _getFilteredOrders() {
    switch (_selectedFilter) {
      case 'active':
        return _allOrders
            .where((order) => [
                  'pending',
                  'confirmed',
                  'preparing',
                  'ready',
                  'dispatched'
                ].contains(order.orderStatus))
            .toList();
      case 'completed':
        return _allOrders
            .where((order) => order.orderStatus == 'delivered')
            .toList();
      case 'canceled':
        return _allOrders
            .where(
                (order) => ['canceled', 'refunded'].contains(order.orderStatus))
            .toList();
      default:
        return _allOrders;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: const Text(
          'My Orders',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).primaryColor,
          unselectedLabelColor: Colors.grey,
          indicatorWeight: 3,
          onTap: (index) {
            setState(() {
              _selectedFilter =
                  ['all', 'active', 'completed', 'canceled'][index];
            });
          },
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'Active'),
            Tab(text: 'Completed'),
            Tab(text: 'Canceled'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchOrders,
              child: _buildOrderList(),
            ),
    );
  }

  Widget _buildOrderList() {
    final orders = _getFilteredOrders();

    if (orders.isEmpty) {
      return _buildEmptyState();
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      itemBuilder: (context, index) {
        return _buildOrderCard(orders[index]);
      },
    );
  }

  Widget _buildOrderCard(Order order) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _navigateToOrderDetails(order),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.vendorName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.orderNumber,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildStatusBadge(order.orderStatus),
                ],
              ),
              const Divider(height: 24),

              // Order Details
              Row(
                children: [
                  Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 8),
                  Text(
                    _formatDateTime(order.createdAt),
                    style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                  ),
                  const Spacer(),
                  Text(
                    '${order.itemCount} item${order.itemCount != 1 ? 's' : ''}',
                    style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (order.deliveryAddress != null) ...[
                Row(
                  children: [
                    Icon(Icons.location_on, size: 16, color: Colors.grey[600]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        order.deliveryAddress!,
                        style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],

              // Estimated Delivery Time for Active Orders
              if (order.estimatedDeliveryTime != null &&
                  ['pending', 'confirmed', 'preparing', 'ready', 'dispatched']
                      .contains(order.orderStatus)) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.access_time,
                          size: 16, color: Colors.blue[700]),
                      const SizedBox(width: 8),
                      Text(
                        'Est. delivery: ${_formatTime(order.estimatedDeliveryTime!)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.blue[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],

              // Footer Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'KSh ${order.totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  if ([
                    'pending',
                    'confirmed',
                    'preparing',
                    'ready',
                    'dispatched'
                  ].contains(order.orderStatus))
                    TextButton.icon(
                      onPressed: () => _trackOrder(order),
                      icon: const Icon(Icons.my_location, size: 18),
                      label: const Text('Track'),
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).primaryColor,
                      ),
                    )
                  else if (order.orderStatus == 'delivered')
                    TextButton(
                      onPressed: () => _reorder(order),
                      child: const Text('Reorder'),
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).primaryColor,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color backgroundColor;
    Color textColor;
    String displayText;

    switch (status) {
      case 'pending':
        backgroundColor = Colors.orange[100]!;
        textColor = Colors.orange[900]!;
        displayText = 'Pending';
        break;
      case 'confirmed':
        backgroundColor = Colors.blue[100]!;
        textColor = Colors.blue[900]!;
        displayText = 'Confirmed';
        break;
      case 'preparing':
        backgroundColor = Colors.purple[100]!;
        textColor = Colors.purple[900]!;
        displayText = 'Preparing';
        break;
      case 'ready':
        backgroundColor = Colors.cyan[100]!;
        textColor = Colors.cyan[900]!;
        displayText = 'Ready';
        break;
      case 'dispatched':
        backgroundColor = Colors.indigo[100]!;
        textColor = Colors.indigo[900]!;
        displayText = 'On the way';
        break;
      case 'delivered':
        backgroundColor = Colors.green[100]!;
        textColor = Colors.green[900]!;
        displayText = 'Delivered';
        break;
      case 'canceled':
        backgroundColor = Colors.red[100]!;
        textColor = Colors.red[900]!;
        displayText = 'Canceled';
        break;
      case 'refunded':
        backgroundColor = Colors.grey[300]!;
        textColor = Colors.grey[800]!;
        displayText = 'Refunded';
        break;
      default:
        backgroundColor = Colors.grey[200]!;
        textColor = Colors.grey[800]!;
        displayText = status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        displayText,
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shopping_bag_outlined,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No orders found',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your order history will appear here',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} hour${difference.inHours != 1 ? 's' : ''} ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} day${difference.inDays != 1 ? 's' : ''} ago';
    } else {
      return DateFormat('MMM d, y').format(dateTime);
    }
  }

  String _formatTime(DateTime dateTime) {
    return DateFormat('h:mm a').format(dateTime);
  }

  void _navigateToOrderDetails(Order order) {
    // TODO: Navigate to order details page
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('View details for ${order.orderNumber}')),
    );
  }

  void _trackOrder(Order order) {
    // TODO: Navigate to order tracking page
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Tracking order ${order.orderNumber}')),
    );
  }

  void _reorder(Order order) {
    // TODO: Implement reorder functionality
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Reordering from ${order.vendorName}')),
    );
  }
}

// import 'package:flutter/material.dart';
// import 'package:intl/intl.dart';
// import 'package:aquagas/models/order.dart';
// import 'package:aquagas/services/order_service.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';

// class OrderHistoryPage extends StatefulWidget {
//   const OrderHistoryPage({Key? key}) : super(key: key);

//   @override
//   State<OrderHistoryPage> createState() => _OrderHistoryPageState();
// }

// class _OrderHistoryPageState extends State<OrderHistoryPage> with SingleTickerProviderStateMixin {
//   late TabController _tabController;
//   bool _isLoading = false;
//   List<Order> _allOrders = [];
//   String _selectedFilter = 'all';
//   final OrderService _orderService = OrderService();

//   @override
//   void initState() {
//     super.initState();
//     _tabController = TabController(length: 4, vsync: this);
//     _fetchOrders();
//   }

//   @override
//   void dispose() {
//     _tabController.dispose();
//     super.dispose();
//   }

//   Future<void> _fetchOrders() async {
//     setState(() => _isLoading = true);
//     try {
//       _allOrders = await _orderService.fetchOrders();
//     } catch (e) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Failed to load orders: $e')),
//       );
//       _allOrders = [];
//     } finally {
//       setState(() => _isLoading = false);
//     }
//   }

//   List<Order> _getFilteredOrders() {
//     switch (_selectedFilter) {
//       case 'active':
//         return _allOrders.where((o) => ['pending', 'confirmed', 'preparing', 'ready', 'dispatched'].contains(o.orderStatus)).toList();
//       case 'completed':
//         return _allOrders.where((o) => o.orderStatus == 'delivered').toList();
//       case 'canceled':
//         return _allOrders.where((o) => ['canceled', 'refunded'].contains(o.orderStatus)).toList();
//       default:
//         return _allOrders;
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.grey[50],
//       appBar: AppBar(
//         elevation: 0,
//         backgroundColor: Colors.white,
//         title: const Text('My Orders', style: TextStyle(color: Colors.black87, fontSize: 20, fontWeight: FontWeight.bold)),
//         bottom: TabBar(
//           controller: _tabController,
//           labelColor: Theme.of(context).primaryColor,
//           unselectedLabelColor: Colors.grey,
//           indicatorWeight: 3,
//           onTap: (index) {
//             setState(() {
//               _selectedFilter = ['all', 'active', 'completed', 'canceled'][index];
//             });
//           },
//           tabs: const [
//             Tab(text: 'All'),
//             Tab(text: 'Active'),
//             Tab(text: 'Completed'),
//             Tab(text: 'Canceled'),
//           ],
//         ),
//       ),
//       body: _isLoading
//           ? const Center(child: CircularProgressIndicator())
//           : RefreshIndicator(
//               onRefresh: _fetchOrders,
//               child: _buildOrderList(),
//             ),
//     );
//   }

//   Widget _buildOrderList() {
//     final orders = _getFilteredOrders();
//     if (orders.isEmpty) return _buildEmptyState();

//     return ListView.builder(
//       padding: const EdgeInsets.all(16),
//       itemCount: orders.length,
//       itemBuilder: (context, index) => _buildOrderCard(orders[index]),
//     );
//   }

//   Widget _buildOrderCard(Order order) {
//     return Card(
//       margin: const EdgeInsets.only(bottom: 16),
//       elevation: 2,
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//       child: InkWell(
//         onTap: () => _navigateToOrderDetails(order),
//         borderRadius: BorderRadius.circular(12),
//         child: Padding(
//           padding: const EdgeInsets.all(16),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               // Header
//               Row(
//                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                 children: [
//                   Expanded(child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       Text(order.vendorName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
//                       const SizedBox(height: 4),
//                       Text(order.orderNumber, style: TextStyle(fontSize: 13, color: Colors.grey[600])),
//                     ],
//                   )),
//                   _buildStatusBadge(order.orderStatus),
//                 ],
//               ),
//               const Divider(height: 24),
//               // Details
//               Row(
//                 children: [
//                   Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
//                   const SizedBox(width: 8),
//                   Text(_formatDateTime(order.createdAt), style: TextStyle(fontSize: 13, color: Colors.grey[700])),
//                   const Spacer(),
//                   Text('${order.itemCount} item${order.itemCount != 1 ? 's' : ''}', style: TextStyle(fontSize: 13, color: Colors.grey[700])),
//                 ],
//               ),
//               const SizedBox(height: 8),
//               if (order.deliveryAddress != null)
//                 Row(
//                   children: [
//                     Icon(Icons.location_on, size: 16, color: Colors.grey[600]),
//                     const SizedBox(width: 8),
//                     Expanded(child: Text(order.deliveryAddress!, style: TextStyle(fontSize: 13, color: Colors.grey[700]), maxLines: 1, overflow: TextOverflow.ellipsis)),
//                   ],
//                 ),
//               const SizedBox(height: 8),
//               if (order.estimatedDeliveryTime != null && ['pending', 'confirmed', 'preparing', 'ready', 'dispatched'].contains(order.orderStatus))
//                 Container(
//                   padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
//                   decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(8)),
//                   child: Row(
//                     children: [
//                       Icon(Icons.access_time, size: 16, color: Colors.blue[700]),
//                       const SizedBox(width: 8),
//                       Text('Est. delivery: ${_formatTime(order.estimatedDeliveryTime!)}', style: TextStyle(fontSize: 13, color: Colors.blue[700], fontWeight: FontWeight.w500)),
//                     ],
//                   ),
//                 ),
//               const SizedBox(height: 8),
//               // Footer
//               Row(
//                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                 children: [
//                   Text('KSh ${order.totalAmount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
//                   if (['pending','confirmed','preparing','ready','dispatched'].contains(order.orderStatus))
//                     TextButton.icon(
//                       onPressed: () => _trackOrder(order),
//                       icon: const Icon(Icons.my_location, size: 18),
//                       label: const Text('Track'),
//                       style: TextButton.styleFrom(foregroundColor: Theme.of(context).primaryColor),
//                     )
//                   else if (order.orderStatus == 'delivered')
//                     TextButton(
//                       onPressed: () => _reorder(order),
//                       child: const Text('Reorder'),
//                       style: TextButton.styleFrom(foregroundColor: Theme.of(context).primaryColor),
//                     ),
//                 ],
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildStatusBadge(String status) {
//     Color bg, text;
//     String label;
//     switch (status) {
//       case 'pending': bg = Colors.orange[100]!; text = Colors.orange[900]!; label='Pending'; break;
//       case 'confirmed': bg = Colors.blue[100]!; text = Colors.blue[900]!; label='Confirmed'; break;
//       case 'preparing': bg = Colors.purple[100]!; text = Colors.purple[900]!; label='Preparing'; break;
//       case 'ready': bg = Colors.cyan[100]!; text = Colors.cyan[900]!; label='Ready'; break;
//       case 'dispatched': bg = Colors.indigo[100]!; text = Colors.indigo[900]!; label='On the way'; break;
//       case 'delivered': bg = Colors.green[100]!; text = Colors.green[900]!; label='Delivered'; break;
//       case 'canceled': bg = Colors.red[100]!; text = Colors.red[900]!; label='Canceled'; break;
//       case 'refunded': bg = Colors.grey[300]!; text = Colors.grey[800]!; label='Refunded'; break;
//       default: bg = Colors.grey[200]!; text = Colors.grey[800]!; label=status;
//     }
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//       decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
//       child: Text(label, style: TextStyle(color: text, fontSize: 12, fontWeight: FontWeight.w600)),
//     );
//   }

//   Widget _buildEmptyState() => Center(
//     child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
//       Icon(Icons.shopping_bag_outlined, size: 80, color: Colors.grey[400]),
//       const SizedBox(height: 16),
//       Text('No orders found', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Colors.grey[600])),
//       const SizedBox(height: 8),
//       Text('Your order history will appear here', style: TextStyle(fontSize: 14, color: Colors.grey[500])),
//     ]),
//   );

//   String _formatDateTime(DateTime dt) {
//     final now = DateTime.now();
//     final diff = now.difference(dt);
//     if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
//     if (diff.inHours < 24) return '${diff.inHours} hour${diff.inHours!=1?'s':''} ago';
//     if (diff.inDays < 7) return '${diff.inDays} day${diff.inDays!=1?'s':''} ago';
//     return DateFormat('MMM d, y').format(dt);
//   }

//   String _formatTime(DateTime dt) => DateFormat('h:mm a').format(dt);

//   void _navigateToOrderDetails(Order order) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(content: Text('View details for ${order.orderNumber}')),
//     );
//   }

//   void _trackOrder(Order order) {
//     if (order.orderStatus == 'delivered') return;

//     Navigator.push(context, MaterialPageRoute(builder: (_) => OrderTrackingPage(order: order)));
//   }

//   void _reorder(Order order) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(content: Text('Reordering from ${order.vendorName}')),
//     );
//   }
// }
