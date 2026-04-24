// lib/utils/constants.dart
import 'package:flutter/material.dart';

class AppConstants {
  AppConstants._();

  // SYSTEM A: Core Registry & Seller Service (Port 3001)
  // Logic: User data, Stock levels, Carts (IDs), and Orders (FIFO).
  static const String kSystemAUrl = 'http://10.0.2.2:3001';

  // SYSTEM B: Buyer Interface & Catalog (Port 3002)
  // Logic: Product Media (Images/Desc) and Buyer entry point.
  static const String kSystemBUrl = 'http://10.0.2.2:3002';

  static const Color kPrimary  = Color(0xFF1A1A2E);
  static const Color kAccent   = Color(0xFFE94560);
  static const Color kSurface  = Color(0xFFF5F5F5);
  static const Color kCard     = Color(0xFFFFFFFF);

  static const String kCurrency = '\$';
}
