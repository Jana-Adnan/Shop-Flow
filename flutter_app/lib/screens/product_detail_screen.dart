// lib/screens/product_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/product.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key});
  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  Product? _p;
  bool _loading = true;

  // The initState function initializes the widget and triggers the loading of product details.
  // It uses addPostFrameCallback to safely access ModalRoute arguments.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  // The _load function fetches the specific product's details using the ID passed via navigation arguments.
  // It communicates with the ApiService and updates the local state with the fetched Product object.
  // PURPOSE: To provide the user with comprehensive information about a single product.
  Future<void> _load() async {
    final id = ModalRoute.of(context)!.settings.arguments as String;
    try {
      final p = await context.read<ApiService>().getProductById(id);
      if (mounted) setState(() { _p = p; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  // The _handleAction function handles the primary interaction on this screen.
  // If the product requires approval, it sends a purchase request to the seller.
  // Otherwise, it adds the product to the user's cart.
  // It communicates with ApiService and shows feedback via a SnackBar.
  // EDGE CASE: If the product is out of stock, ApiService might throw an exception which is caught here.
  Future<void> _handleAction() async {
    if (_p == null) return;
    final api = context.read<ApiService>();
    try {
      if (_p!.requiresApproval) {
        await api.requestProduct(_p!.productId);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Approval Request Sent to Seller!')));
      } else {
        await api.addToCart(_p!, 1);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to your cart')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  // The _showRatingPicker function opens a dialog allowing the user to rate the product.
  // It communicates with ApiService.addRating and refreshes the product details on success.
  // This part needs to be fixed because it is allowing any user to attempt a rating, 
  // though the server-side check (via getOrderHistory) will block users who haven't purchased.
  // A better approach would be to hide the 'Rate' button for non-purchasers.
  void _showRatingPicker() {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Rate this Product'),
      content: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: List.generate(5, (i) => IconButton(icon: const Icon(Icons.star_border), onPressed: () async {
        try {
          await context.read<ApiService>().addRating(_p!.productId, i + 1);
          if (mounted) { Navigator.pop(ctx); _load(); }
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }))),
    ));
  }

  // The build method renders the product detail page, showing the image, price, expiry, and description.
  // It includes conditional rendering for ratings and the action buttons.
  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_p == null) return const Scaffold(body: Center(child: Text('Not found')));

    return Scaffold(
      appBar: AppBar(title: Text(_p!.name)),
      body: SingleChildScrollView(child: Column(children: [
        Image.network(_p!.imageUrl, width: double.infinity, height: 300, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image, size: 100)),
        Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_p!.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          Text('\$${_p!.price}', style: const TextStyle(fontSize: 20, color: Colors.green)),
          const SizedBox(height: 12),
          Text('Expiry: ${_p!.expiryDate}', style: const TextStyle(color: Colors.orange)),
          const Divider(),
          Text(_p!.description, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 24),
          if (_p!.ratings.isNotEmpty) Row(children: [const Icon(Icons.star, color: Colors.orange), Text(' ${_p!.ratingAverage.toStringAsFixed(1)} (${_p!.ratings.length} ratings)')]),
          const SizedBox(height: 24),
          ElevatedButton(onPressed: _handleAction, child: Text(_p!.requiresApproval ? 'Request Approval' : 'Add to Cart')),
          TextButton(onPressed: _showRatingPicker, child: const Text('Rate Product'))
        ]))
      ])),
    );
  }
}
