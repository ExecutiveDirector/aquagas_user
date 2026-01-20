import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:aquagas/widgets/order_provider.dart' as provider;
import 'package:aquagas/src/core/theme_provider.dart'; 
import 'package:aquagas/app.dart'; // Contains MyApp

// ✅ Global navigator key for deep link navigation
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Optional: Set system UI overlay style for better appearance
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  //  Run app with BOTH providers
  runApp(
    MultiProvider(
      providers: [
        //  existing provider order provider
        ChangeNotifierProvider<provider.OrderProvider>(
          create: (context) => provider.OrderProvider(),
        ),
        // Theme provider for settings
        ChangeNotifierProvider<ThemeProvider>(
          create: (context) => ThemeProvider(),
        ),
      ],
      child: const MyApp(),
    ),
  );
}
