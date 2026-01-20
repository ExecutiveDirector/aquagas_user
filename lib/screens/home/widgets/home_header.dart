import 'package:flutter/material.dart';

/// Modern, clean HomeHeader widget with AppBar functionality
/// - Drawer menu icon
/// - Greeting and user name
/// - Search bar with notification and profile icons on same line
/// - Clean, professional design

class HomeHeader extends StatefulWidget {
  final String? userName;
  final String? locationLabel;
  final String? avatarUrl;
  final int notificationCount;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onProfileTap;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onLocationTap;
  final VoidCallback? onMenuTap;

  const HomeHeader({
    super.key,
    this.userName,
    this.locationLabel,
    this.avatarUrl,
    this.notificationCount = 0,
    this.onSearch,
    this.onProfileTap,
    this.onNotificationsTap,
    this.onLocationTap,
    this.onMenuTap,
  });

  @override
  State<HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends State<HomeHeader> {
  final TextEditingController _searchController = TextEditingController();
  bool _focused = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 18) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _displayName() =>
      (widget.userName?.trim().isNotEmpty == true) ? widget.userName! : 'Guest';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.green.shade600,
            Colors.green.shade700,
          ],
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.green.shade300.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Single Row: Menu, Greeting, Search, Notification, Profile (All on same line)
            Row(
              children: [
                // Menu Icon (Drawer)
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: IconButton(
                    onPressed: widget.onMenuTap,
                    tooltip: 'Menu',
                    icon: const Icon(
                      Icons.menu,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Greeting and Name
                Text(
                  widget.userName != null && widget.userName!.isNotEmpty
                      ? '${_greeting()}, ${widget.userName![0].toUpperCase()}${widget.userName!.substring(1)}'
                      : '${_greeting()}, Guest',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),

                const SizedBox(width: 12),

                // Search Bar
                Expanded(
                  child: Focus(
                    onFocusChange: (f) => setState(() => _focused = f),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: _focused
                            ? [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                      ),
                      child: TextField(
                        controller: _searchController,
                        onSubmitted: (q) => widget.onSearch?.call(q.trim()),
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search products...',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            color: Colors.grey.shade600,
                            size: 22,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    widget.onSearch?.call('');
                                    setState(() {});
                                  },
                                  icon: Icon(
                                    Icons.close,
                                    size: 20,
                                    color: Colors.grey.shade600,
                                  ),
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Notification Icon
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  // child: IconButton(
                  //   onPressed: widget.onNotificationsTap,
                  //   tooltip: 'Notifications',
                  //   icon: Stack(
                  //     clipBehavior: Clip.none,
                  //     children: [
                  //       const Icon(
                  //         Icons.notifications_outlined,
                  //         color: Colors.white,
                  //         size: 26,
                  //       ),
                  //       if (widget.notificationCount > 0)
                  //         Positioned(
                  //           right: -2,
                  //           top: -2,
                  //           child: Container(
                  //             padding: const EdgeInsets.all(4),
                  //             decoration: BoxDecoration(
                  //               color: Colors.red.shade600,
                  //               shape: BoxShape.circle,
                  //               border: Border.all(
                  //                 color: Colors.white,
                  //                 width: 2,
                  //               ),
                  //             ),
                  //             constraints: const BoxConstraints(
                  //               minWidth: 18,
                  //               minHeight: 18,
                  //             ),
                  //             child: Center(
                  //               child: Text(
                  //                 widget.notificationCount > 9
                  //                     ? '9+'
                  //                     : '${widget.notificationCount}',
                  //                 style: const TextStyle(
                  //                   color: Colors.white,
                  //                   fontSize: 9,
                  //                   fontWeight: FontWeight.w700,
                  //                 ),
                  //               ),
                  //             ),
                  //           ),
                  //         ),
                  //     ],
                  //   ),
                  // ),
                ),

                const SizedBox(width: 8),

                // Profile Icon
                InkWell(
                  onTap: widget.onProfileTap,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: widget.avatarUrl != null
                          ? Image.network(
                              widget.avatarUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  _buildDefaultAvatar(),
                            )
                          : _buildDefaultAvatar(),
                    ),
                  ),
                ),
              ],
            ),

            // Location Chip (if provided)
            if (widget.locationLabel != null) ...[
              const SizedBox(height: 16),
              GestureDetector(
                onTap: widget.onLocationTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          widget.locationLabel!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.keyboard_arrow_down,
                        size: 16,
                        color: Colors.white.withOpacity(0.8),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultAvatar() {
    return Container(
      color: Colors.white,
      child: Center(
        child: Text(
          _displayName().isEmpty ? 'U' : _displayName()[0].toUpperCase(),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: Colors.green.shade700,
            fontSize: 18,
          ),
        ),
      ),
    );
  }
}

/*
USAGE IN YOUR SCAFFOLD:

Replace your AppBar with this HomeHeader:

return Scaffold(
  drawer: const AppDrawer(),
  body: Column(
    children: [
      HomeHeader(
        userName: _userName,
        onMenuTap: () {
          Scaffold.of(context).openDrawer();
        },
        onSearch: (query) {
          // Handle search
        },
        onNotificationsTap: () {
          // Handle notifications
        },
        onProfileTap: () {
          // Handle profile tap
        },
        locationLabel: 'Nairobi, Kenya', // Optional
      ),
      Expanded(
        child: _buildBody(currencyFormatter),
      ),
    ],
  ),
  bottomNavigationBar: BottomNavigationBar(
    items: <BottomNavigationBarItem>[
      const BottomNavigationBarItem(
        icon: Icon(Icons.home),
        label: 'Home',
      ),
      BottomNavigationBarItem(
        icon: cart.itemCount > 0
            ? Badge(
                label: Text('${cart.itemCount}'),
                child: const Icon(Icons.shopping_cart),
              )
            : const Icon(Icons.shopping_cart),
        label: 'Cart',
      ),
      const BottomNavigationBarItem(
        icon: Icon(Icons.receipt_long),
        label: 'Orders',
      ),
    ],
    currentIndex: 0,
    selectedItemColor: Colors.green,
    unselectedItemColor: Colors.grey,
    onTap: (int index) {
      if (index == 1 && mounted) {
        Navigator.pushNamed(context, Routes.cart);
      } else if (index == 2 && mounted) {
        Navigator.pushNamed(context, Routes.orders);
      }
    },
  ),
);
*/
