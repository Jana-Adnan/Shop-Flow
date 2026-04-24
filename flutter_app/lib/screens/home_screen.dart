// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/product.dart';
import '../utils/constants.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _recs;
  Map<String, dynamic>? _financials;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // The _load function orchestrates the data fetching for the Home Screen.
  // It checks if the user is a seller or a buyer and calls the appropriate API method.
  // For sellers, it fetches financial summaries. For buyers, it fetches personalized recommendations.
  // It handles the loading state to update the UI accordingly.
  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final api = context.read<ApiService>();
    try {
      if (api.isSeller) {
        _financials = await api.getSellerFinancials();
      } else {
        _recs = await api.getRecommendations();
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  // The build method constructs the primary layout of the home screen.
  // It displays either a 'Seller Hub' or 'ShopFlow' view based on the user's current role.
  // It includes a role toggle (if applicable), a cart badge for buyers, and a logout option.
  // The body uses a RefreshIndicator to allow users to manually trigger data reloading.
  @override
  Widget build(BuildContext context) {
    final api = context.watch<ApiService>();
    if (api.systemErrorMessage != null) return _ErrorScreen(message: api.systemErrorMessage!);

    return Scaffold(
      appBar: AppBar(
        title: Text(api.isSeller ? 'Seller Hub' : 'ShopFlow'),
        automaticallyImplyLeading: false,
        actions: [
          if (api.hasBothRoles)
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: ActionChip(
                backgroundColor: AppConstants.kAccent,
                avatar: Icon(api.isSeller ? Icons.person : Icons.store, size: 16, color: Colors.white),
                label: Text(api.isSeller ? 'Shop Mode' : 'Stock Mode', style: const TextStyle(color: Colors.white, fontSize: 12)),
                onPressed: () { api.toggleRole(); _load(); },
              ),
            ),
          if (!api.isSeller) CartBadge(count: api.cartCount, onTap: () => Navigator.pushNamed(context, '/cart')),
          IconButton(icon: const Icon(Icons.logout), onPressed: () async { await api.logout(); if (mounted) Navigator.pushReplacementNamed(context, '/login'); }),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Hello, ${api.displayName ?? 'User'}!', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppConstants.kPrimary)),
              const SizedBox(height: 4),
              Text(api.isSeller ? 'Track your store earnings' : 'Handpicked suggestions (80/20)', style: TextStyle(color: Colors.grey[600])),
              const SizedBox(height: 24),
              
              if (api.isSeller) ...[
                 _FinancialOverview(data: _financials),
                 const SizedBox(height: 24),
                 ElevatedButton.icon(onPressed: () => Navigator.pushNamed(context, '/seller-dashboard'), icon: const Icon(Icons.dashboard_customize), label: const Text('Manage Store & Stock')),
              ] else ...[
                 _QuickNavRow(),
                 const SizedBox(height: 28),
                 if (_loading) const Center(child: CircularProgressIndicator())
                 else _RecommendationSection(recs: _recs),
              ]
            ],
          ),
        ),
      ),
    );
  }
}

// Widget to display high-level financial stats for sellers.
// It takes a map of financial data and presents total gains and sales count.
class _FinancialOverview extends StatelessWidget {
  final Map<String, dynamic>? data;
  const _FinancialOverview({this.data});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppConstants.kPrimary, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Expanded(child: _Stat(label: 'TOTAL GAIN', val: '\$${(data?['totalGained'] ?? 0.0).toStringAsFixed(2)}')),
        Container(width: 1, height: 40, color: Colors.white24),
        Expanded(child: _Stat(label: 'SALES', val: '${data?['salesCount'] ?? 0}')),
      ]),
    );
  }
}

// Small reusable component for displaying a labeled statistic.
class _Stat extends StatelessWidget {
  final String label, val;
  const _Stat({required this.label, required this.val});
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      Text(val, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
    ]);
  }
}

// Displays a grid of recommended products for buyers.
// PURPOSE: It shows a subset of products picked by the recommendation algorithm.
// It uses ProductCard widgets to represent each item and navigates to the detail screen on tap.
class _RecommendationSection extends StatelessWidget {
  final Map<String, dynamic>? recs;
  const _RecommendationSection({this.recs});
  @override
  Widget build(BuildContext context) {
    final list = (recs?['recommendedProducts'] as List?) ?? [];
    if (list.isEmpty) return const Center(child: Text('No recommendations yet.\nKeep searching!'));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Picked For You (Limit 10)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      GridView.builder(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.72),
        itemCount: list.length,
        itemBuilder: (_, i) {
          final p = Product.fromJson(list[i] as Map<String, dynamic>);
          return ProductCard(product: p, onTap: () {
            Navigator.pushNamed(context, '/product-detail', arguments: p.productId);
          });
        },
      )
    ]);
  }
}

// A standard visual representation of a product in the grid.
// It displays the product image, name, price, and average rating.
class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  const ProductCard({super.key, required this.product, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          Expanded(child: Image.network(product.imageUrl, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image, size: 40))),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(product.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('\$${product.price}', style: const TextStyle(color: AppConstants.kAccent, fontWeight: FontWeight.bold)),
                if (product.ratings.isNotEmpty) Row(children: [const Icon(Icons.star, size: 12, color: Colors.orange), Text(product.ratingAverage.toStringAsFixed(1), style: const TextStyle(fontSize: 12))]),
              ]),
            ]),
          )
        ]),
      ),
    );
  }
}

// Row providing quick navigation buttons to browse products or view orders.
class _QuickNavRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      _QuickNav(label: 'Browse', icon: Icons.search, onTap: () => Navigator.pushNamed(context, '/products')),
      const SizedBox(width: 12),
      _QuickNav(label: 'My Orders', icon: Icons.history, onTap: () => Navigator.pushNamed(context, '/cart')),
    ]);
  }
}

// Individual navigation button used in _QuickNavRow.
class _QuickNav extends StatelessWidget {
  final String label; final IconData icon; final VoidCallback onTap;
  const _QuickNav({required this.label, required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Expanded(child: InkWell(onTap: onTap, child: Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [Icon(icon, color: AppConstants.kPrimary), const SizedBox(height: 4), Text(label)]))));
  }
}

// Full-screen widget to show critical system errors (like registry conflicts).
// Provides a logout button to allow the user to clear their session.
class _ErrorScreen extends StatelessWidget {
  final String message; const _ErrorScreen({required this.message});
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.warning, color: Colors.red, size: 60), Text(message, textAlign: TextAlign.center), const SizedBox(height: 20), ElevatedButton(onPressed: () => context.read<ApiService>().logout(), child: const Text('Logout'))]))));
}

// An icon button with a notification badge showing the number of items in the cart.
class CartBadge extends StatelessWidget {
  final int count; final VoidCallback onTap;
  const CartBadge({super.key, required this.count, required this.onTap});
  @override
  Widget build(BuildContext context) => Stack(children: [IconButton(icon: const Icon(Icons.shopping_cart), onPressed: onTap), if (count > 0) Positioned(right: 5, top: 5, child: CircleAvatar(radius: 8, backgroundColor: Colors.red, child: Text('$count', style: const TextStyle(fontSize: 10, color: Colors.white))))]);
}
