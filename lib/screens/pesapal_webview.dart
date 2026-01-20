// lib/screens/pesapal_webview.dart
// lib/screens/pesapal_webview.dart
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart'; // Add this dependency if needed

class PesapalWebView extends StatefulWidget {
  final String url;
  final String orderId;
  final String orderTrackingId; // Optional: passed from initiation response

  const PesapalWebView({
    Key? key,
    required this.url,
    required this.orderId,
    this.orderTrackingId = '',
  }) : super(key: key);

  @override
  State<PesapalWebView> createState() => _PesapalWebViewState();
}

class _PesapalWebViewState extends State<PesapalWebView> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _hasNavigatedAway = false; // Prevent multiple navigations

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            debugPrint('Loading: $url');
            setState(() => _isLoading = true);
          },
          onPageFinished: (String url) {
            debugPrint('Finished: $url');
            setState(() => _isLoading = false);

            // Detect your website's payment result page
            if (url.startsWith('https://www.aquagas.co.ke/payment/status') ||
                url.startsWith('https://aquagas.co.ke/payment/status')) {
              _handleWebsiteCallback(url);
            }
          },
          onNavigationRequest: (NavigationRequest request) {
            // Optional: Allow external links (e.g., terms, support) to open in browser
            if (request.url.startsWith('http') &&
                !request.url.contains('aquagas.co.ke') &&
                !request.url.contains('pesapal.com')) {
              launchUrl(Uri.parse(request.url), mode: LaunchMode.externalApplication);
              return NavigationResponse(action: NavigationDecision.prevent);
            }
            return NavigationResponse(action: NavigationDecision.navigate);
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint('WebView error: ${error.description}');
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  void _handleWebsiteCallback(String url) async {
    if (_hasNavigatedAway) return; // Prevent double navigation
    _hasNavigatedAway = true;

    final uri = Uri.parse(url);

    // Pesapal appends these parameters to your callback_url
    final String? orderTrackingId = uri.queryParameters['OrderTrackingId'] ??
        widget.orderTrackingId; // fallback if passed earlier
    final String? merchantReference = uri.queryParameters['OrderMerchantReference'];

    debugPrint('Payment callback detected on aquagas.co.ke');
    debugPrint('OrderTrackingId: $orderTrackingId');
    debugPrint('MerchantReference: $merchantReference');

    // Close WebView and go to in-app confirmation screen
    if (!mounted) return;

    Navigator.of(context).pushReplacementNamed(
      '/payment_confirmation',
      arguments: {
        'orderId': widget.orderId,
        'orderTrackingId': orderTrackingId,
        'merchantReference': merchantReference,
        'statusUrl': url, // Optional: pass full URL for display/debug
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Prevent back button from closing during payment
      onPopInvoked: (didPop) {
        if (!didPop) {
          // Optional: show warning if user tries to leave
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please complete or cancel the payment'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Secure Payment'),
          backgroundColor: Colors.green.shade700,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              // Cancel payment
              Navigator.of(context).pop(false); // Return false = cancelled
            },
          ),
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_isLoading)
              Container(
                color: Colors.white,
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.green),
                      SizedBox(height: 16),
                      Text('Loading payment page...', style: TextStyle(fontSize: 16)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}