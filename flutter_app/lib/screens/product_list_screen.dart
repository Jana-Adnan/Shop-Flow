// lib/screens/product_list_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/product.dart';
import '../models/tag.dart';
import 'home_screen.dart' show CartBadge, ProductCard;

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});
  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  List<Product> _products = [];
  List<AppTag>  _tags     = [];
  String? _activeTagId;
  bool    _loading = true;
  String? _error;

  // The initState function sets up the screen by scheduling the _init call.
  // Using addPostFrameCallback ensures ModalRoute arguments are available.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  // The _init function performs the initial data load for the screen.
  // It extracts navigation arguments (like a pre-selected tag) and fetches both tags and products.
  // It uses Future.wait to execute independent data requests in parallel.
  Future<void> _init() async {
    final args = ModalRoute.of(context)?.settings.arguments as Map?;
    final tagId = args?['tagId'] as String?;
    await Future.wait([_loadTags(), _loadProducts(tagId: tagId)]);
  }

  // Fetches the list of all available categories (tags) from the ApiService.
  // PURPOSE: To populate the horizontal category filter at the top of the screen.
  Future<void> _loadTags() async {
    try {
      final t = await context.read<ApiService>().getAllTags();
      if (mounted) setState(() => _tags = t);
    } catch (_) {}
  }

  // Fetches products from the ApiService, optionally filtered by a tag ID.
  // It manages loading and error states to update the UI correctly.
  // PURPOSE: To display the product catalog to the user.
  Future<void> _loadProducts({String? tagId}) async {
    setState(() { _loading = true; _error = null; });
    try {
      final api = context.read<ApiService>();
      final result = await api.getProducts(tagPath: tagId);
      if (mounted) setState(() { _products = result; _loading = false; _activeTagId = tagId; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  // The build method renders the product list interface.
  // It includes a horizontal tag filter, a loading indicator, and a grid of products.
  // It also tracks user activity when a tag is selected or a product is clicked.
  @override
  Widget build(BuildContext context) {
    final api = context.watch<ApiService>();
    return Scaffold(
      appBar: AppBar(
        title: Text(_activeTagId ?? 'All Products'),
        actions: [if (!api.isSeller) CartBadge(count: api.cartCount, onTap: () => Navigator.pushNamed(context, '/cart'))],
      ),
      body: Column(children: [
        if (_tags.isNotEmpty)
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _activeTagId == null,
                  onSelected: (_) => _loadProducts(),
                ),
                ..._tags.map((tag) => Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text(tag.name),
                    selected: tag.tagId == _activeTagId,
                    onSelected: (_) {
                      api.trackActivity('tag_view', tag: tag.tagId);
                      _loadProducts(tagId: tag.tagId);
                    },
                  ),
                )),
              ],
            ),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: () => _loadProducts(tagId: _activeTagId),
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.72),
                    itemCount: _products.length,
                    itemBuilder: (_, i) => ProductCard(
                      product: _products[i],
                      onTap: () {
                        api.trackActivity('product_click', tag: _products[i].tags.isNotEmpty ? _products[i].tags.first : null);
                        Navigator.pushNamed(context, '/product-detail', arguments: _products[i].productId);
                      },
                    ),
                  ),
                ),
        ),
      ]),
    );
  }
}
