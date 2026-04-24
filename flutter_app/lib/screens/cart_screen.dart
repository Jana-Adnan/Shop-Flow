// lib/screens/cart_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/order.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  List<AppOrder> _orders = [];

  // Initializes the screen state, setting up a TabController for 'Cart' and 'History' views.
  // It also triggers the initial loading of the user's order history.
  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _loadOrders();
  }

  // Fetches the buyer's order history from the ApiService (System A ledger).
  // PURPOSE: To populate the 'History' tab with previous purchase records.
  Future<void> _loadOrders() async {
    final list = await context.read<ApiService>().getOrderHistory();
    if (mounted) setState(() => _orders = list);
  }

  // Orchestrates the checkout process. It shows a progress dialog while communicating 
  // with the ApiService to finalize the order. 
  // Upon success, it displays an order confirmation with ID and estimated arrival.
  // Upon failure, it catches exceptions and shows a SnackBar with the error message.
  // FUTURE IMPROVEMENT: This part needs to be fixed because it uses a simple Alert for success; 
  // a dedicated order-success screen might provide a better user experience.
  Future<void> _checkout() async {
    // 4. REQUIREMENT: Show checking out message
    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));
    
    try {
      final result = await context.read<ApiService>().createOrder();
      if (!mounted) return;
      Navigator.pop(context); // Remove progress indicator

      // 5. REQUIREMENT: Success message with Order ID and Arrival
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Text('Success!'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 64),
            const Text('Your product has been successfully ordered.'),
            const Divider(),
            Text('Order ID: ${result.orderId}'),
            Text('Amount: \$${result.totalAmount.toStringAsFixed(2)}'),
            Text('Arrival Est: ${result.arrivalTime.toString().split(' ').first}'),
          ]),
          actions: [ElevatedButton(onPressed: () { Navigator.pop(context); _tabs.animateTo(1); _loadOrders(); }, child: const Text('View History'))],
        ),
      );
    } catch (e) {
      if (mounted) { Navigator.pop(context); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    }
  }

  // Builds the main Scaffold for the screen, containing the AppBar with Tabs and the TabBarView body.
  @override
  Widget build(BuildContext context) {
    final api = context.watch<ApiService>();
    return Scaffold(
      appBar: AppBar(title: const Text('My Orders'), bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'Cart'), Tab(text: 'History')])),
      body: TabBarView(controller: _tabs, children: [_buildCartTab(api), _buildHistoryTab()]),
    );
  }

  // Helper widget to build the active shopping cart view.
  // It lists items currently in the local cart and provides a checkout button.
  // Users can also remove items directly from here.
  Widget _buildCartTab(ApiService api) {
    final items = api.cart.values.toList();
    if (items.isEmpty) return const Center(child: Text('Empty cart'));
    return Column(children: [
      Expanded(child: ListView.builder(itemCount: items.length, itemBuilder: (ctx, i) => ListTile(
        leading: Image.network(items[i].product.imageUrl, width: 40, errorBuilder: (_, __, ___) => const Icon(Icons.image)),
        title: Text(items[i].product.name),
        subtitle: Text('\$${items[i].product.price} x ${items[i].quantity}'),
        trailing: IconButton(icon: const Icon(Icons.delete), onPressed: () => api.removeFromCart(items[i].product.productId)),
      ))),
      ElevatedButton(onPressed: _checkout, child: const Text('Check Out'))
    ]);
  }

  // Helper widget to build the order history view using an ExpansionTile for each order.
  // Each tile expands to show individual items within that historical order.
  Widget _buildHistoryTab() {
    if (_orders.isEmpty) return const Center(child: Text('No orders yet'));
    return ListView.builder(itemCount: _orders.length, itemBuilder: (ctx, i) {
      final o = _orders[i];
      return ExpansionTile(
        title: Text('Order #${o.id.substring(0,6)}'),
        subtitle: Text('Total: \$${o.totalAmount}'),
        children: o.items.map((item) => ListTile(
          title: Text(item.productName),
          subtitle: Text('Qty: ${item.quantity} | Price: \$${item.priceAtPurchase}'),
        )).toList(),
      );
    });
  }
}
