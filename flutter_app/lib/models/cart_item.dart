// lib/models/cart_item.dart
// Cart is local state only — never written to Firestore directly.
import 'product.dart';

class CartItem {
  final Product product;
  int quantity;

  CartItem({required this.product, required this.quantity});

  // Calculates the total price for this specific cart item based on its quantity.
  // PURPOSE: To provide a quick subtotal for display in the cart UI.
  double get subtotal => product.price * quantity;
}
