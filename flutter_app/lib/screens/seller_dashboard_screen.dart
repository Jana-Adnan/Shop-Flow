// lib/screens/seller_dashboard_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/product.dart';
import '../utils/constants.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});
  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  List<Product> _inventory = [];
  List<Map<String, dynamic>> _pendingApprovals = [];
  bool _loading = false;

  // Initializes the state, creating a TabController for 'Add', 'Stock', and 'Requests' tabs.
  // It also triggers the initial data fetch for the dashboard.
  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  // Fetches both the seller's inventory and any pending purchase approvals in parallel.
  // PURPOSE: To synchronize the dashboard UI with the current state of System B's data.
  // It updates the local state once both requests complete.
  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<ApiService>();
    final results = await Future.wait([api.getSellerInventory(), api.getPendingApprovals()]);
    if (mounted) setState(() { _inventory = results[0] as List<Product>; _pendingApprovals = results[1] as List<Map<String, dynamic>>; _loading = false; });
  }

  // Builds the dashboard Scaffold with a TabBar for navigating between management functions.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Seller Management'), bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'Add'), Tab(text: 'Stock'), Tab(text: 'Requests')])),
      body: TabBarView(controller: _tabs, children: [_AddProductTab(onAdded: _load), _InventoryTab(products: _inventory, onRefresh: _load), _ApprovalsTab(requests: _pendingApprovals, onRefresh: _load)]),
    );
  }
}

class _AddProductTab extends StatefulWidget {
  final VoidCallback onAdded;
  const _AddProductTab({required this.onAdded});
  @override
  State<_AddProductTab> createState() => _AddProductTabState();
}

class _AddProductTabState extends State<_AddProductTab> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(), _desc = TextEditingController(), _price = TextEditingController(), _qty = TextEditingController(), _tags = TextEditingController(), _img = TextEditingController(), _exp = TextEditingController();
  bool _requiresApproval = false;

  // The _submit function gathers product details from form fields and calls ApiService.addProduct.
  // It handles input validation and price/quantity parsing.
  // PURPOSE: Allows a seller to introduce new items into System B's inventory.
  // This part needs to be fixed because it is using double.parse and int.parse without error handling, 
  // which will crash the app if the user enters non-numeric text.
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      await context.read<ApiService>().addProduct(
        name: _name.text, desc: _desc.text, price: double.parse(_price.text), quantity: int.parse(_qty.text),
        tagPath: _tags.text, imageUrl: _img.text, expiry: _exp.text.isEmpty ? 'No expiry date' : _exp.text, approval: _requiresApproval,
      );
      widget.onAdded();
    } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  // Renders a scrollable form for product entry.
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(padding: const EdgeInsets.all(20), child: Form(key: _formKey, child: Column(children: [
      TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Product Name')),
      TextFormField(controller: _desc, decoration: const InputDecoration(labelText: 'Description')),
      TextFormField(controller: _price, decoration: const InputDecoration(labelText: 'Price')),
      TextFormField(controller: _qty, decoration: const InputDecoration(labelText: 'Quantity')),
      TextFormField(controller: _tags, decoration: const InputDecoration(labelText: 'Tag Path (A/B/C)')),
      TextFormField(controller: _img, decoration: const InputDecoration(labelText: 'Image URL')),
      TextFormField(controller: _exp, decoration: const InputDecoration(labelText: 'Expiry (Leave blank for none)')),
      SwitchListTile(title: const Text('Requires Approval'), value: _requiresApproval, onChanged: (v) => setState(() => _requiresApproval = v)),
      const SizedBox(height: 20),
      ElevatedButton(onPressed: _submit, child: const Text('Create Product'))
    ])));
  }
}

// Simple list view displaying the seller's current inventory items.
class _InventoryTab extends StatelessWidget {
  final List<Product> products; final VoidCallback onRefresh;
  const _InventoryTab({required this.products, required this.onRefresh});
  
  // Renders each product with its name, quantity, and price.
  @override
  Widget build(BuildContext context) => ListView.builder(itemCount: products.length, itemBuilder: (ctx, i) => ListTile(title: Text(products[i].name), subtitle: Text('Stock: ${products[i].quantity}'), trailing: Text('\$${products[i].price}')));
}

// Tab for managing pending purchase requests from buyers.
class _ApprovalsTab extends StatelessWidget {
  final List<Map<String, dynamic>> requests; final VoidCallback onRefresh;
  const _ApprovalsTab({required this.requests, required this.onRefresh});
  
  // Renders a list of requests. Each item has a check (accept) and close (deny) button.
  // These buttons communicate with ApiService.processApproval.
  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) return const Center(child: Text('No pending requests'));
    return ListView.builder(itemCount: requests.length, itemBuilder: (ctx, i) => ListTile(
      title: Text('Request from ${requests[i]['uname']}'),
      subtitle: Text('Product ID: ${requests[i]['pid']}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(icon: const Icon(Icons.check, color: Colors.green), onPressed: () async { await context.read<ApiService>().processApproval(requests[i]['requestId'], requests[i]['uid'], requests[i]['pid'], true); onRefresh(); }),
        IconButton(icon: const Icon(Icons.close, color: Colors.red), onPressed: () async { await context.read<ApiService>().processApproval(requests[i]['requestId'], requests[i]['uid'], requests[i]['pid'], false); onRefresh(); }),
      ]),
    ));
  }
}
