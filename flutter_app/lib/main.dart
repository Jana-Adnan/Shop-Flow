// lib/main.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';

import 'services/api_service.dart';
import 'utils/constants.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/verify_email_screen.dart';
import 'screens/home_screen.dart';
import 'screens/product_list_screen.dart';
import 'screens/product_detail_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/seller_dashboard_screen.dart';

// The main entry point of the Flutter application. 
// It ensures that Flutter bindings are initialized and attempts to initialize Firebase.
// PURPOSE: To bootstrap the app and start the root widget.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
  }
  runApp(const ShopFlowApp());
}

// The root widget of the application.
// It sets up the Provider for ApiService, defining it as a global state accessible throughout the app.
// It configures the MaterialApp with the application's theme and defined routes.
class ShopFlowApp extends StatelessWidget {
  const ShopFlowApp({super.key});

  // The build method constructs the application shell.
  // It provides an instance of ApiService and initializes it.
  // PURPOSE: To define the app's visual identity (ThemeData) and navigation structure (routes).
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ApiService()..init(),
      child: MaterialApp(
        title: 'ShopFlow',
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(),
        initialRoute: '/splash',
        routes: {
          '/splash':            (_) => const SplashScreen(),
          '/login':             (_) => const LoginScreen(),
          '/register':          (_) => const RegisterScreen(),
          '/verify-email':      (_) => const VerifyEmailScreen(),
          '/home':              (_) => const HomeScreen(),
          '/products':          (_) => const ProductListScreen(),
          '/product-detail':    (_) => const ProductDetailScreen(),
          '/cart':              (_) => const CartScreen(),
          '/seller-dashboard':  (_) => const SellerDashboardScreen(),
        },
      ),
    );
  }

  // Internal helper function to define the global visual theme of the app.
  // It sets up colors, backgrounds, and specific component themes (AppBar, ElevatedButton).
  // FUTURE IMPROVEMENT: This part needs to be fixed because it hardcodes some UI constraints 
  // (like minimumSize) which might not adapt well to all screen sizes.
  ThemeData _buildTheme() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppConstants.kPrimary,
          primary: AppConstants.kPrimary,
          secondary: AppConstants.kAccent,
        ),
        scaffoldBackgroundColor: AppConstants.kSurface,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppConstants.kPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppConstants.kPrimary,
            foregroundColor: Colors.white,
            // Changed from Size.fromHeight(50) to allow flexibility in Rows/Tiles
            minimumSize: const Size(88, 50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );
}
