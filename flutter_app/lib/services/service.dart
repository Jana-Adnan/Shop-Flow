// lib/services/service.dart
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'a.dart';
import 'b.dart';
import '../models/product.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import '../models/tag.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

enum UserSystemStatus { none, buyerOnly, sellerOnly, both }

/// Orchestrator: Acts as the only point of contact for the Frontend.
class ApiService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final SystemA _buyerSystem = SystemA();
  final SystemB _inventorySystem = SystemB();

  User? _fbUser;
  String? _userId;
  String? _displayName;
  final Map<String, CartItem> _cart = {};

  UserSystemStatus _status = UserSystemStatus.none;
  bool _isViewingAsSeller = false;
  String? _systemErrorMessage;

  // The constructor initializes the authentication listener. It reacts to Firebase Auth state changes
  // by updating the local user ID and fetching the corresponding user profile from sub-systems.
  // If the user logs out, it resets the internal state and clears the cart.
  ApiService() {
    _auth.authStateChanges().listen((user) async {
      _fbUser = user;
      if (user != null) {
        _userId = user.uid;
        await _fetchUserProfile();
      } else {
        _userId = null; _status = UserSystemStatus.none; _isViewingAsSeller = false; _cart.clear();
      }
      notifyListeners();
    });
  }

  bool get isAuthenticated => _fbUser != null;
  bool get isLoggedIn => _fbUser != null;
  bool get isSeller => _isViewingAsSeller;
  bool get hasBothRoles => _status == UserSystemStatus.both;
  String? get systemErrorMessage => _systemErrorMessage;
  String? get displayName => _displayName;
  String? get userId => _userId;
  Map<String, CartItem> get cart => _cart;
  int get cartCount => _cart.values.fold(0, (s, i) => s + i.quantity);
  double get cartTotal => _cart.values.fold(0, (s, i) => s + (i.product.price * i.quantity));

  // Toggles the user's view between 'Buyer' and 'Seller' modes. 
  // This only works if the user has both roles assigned in the system.
  void toggleRole() { if (hasBothRoles) { _isViewingAsSeller = !_isViewingAsSeller; notifyListeners(); } }

  // Manually initializes the service by checking the current user. Useful for persistent login sessions.
  Future<void> init() async { if (_auth.currentUser != null) { _userId = _auth.currentUser!.uid; await _fetchUserProfile(); } }

  // Internal method to fetch and synchronize the user profile across System A (Buyer) and System B (Seller).
  // It determines the UserSystemStatus and handles automatic buyer account creation for sellers.
  // EDGE CASE: If a user exists in neither registry, it sets a system error message.
  // FUTURE IMPROVEMENT: This part needs to be fixed because it is doing a synchronous-looking check 
  // on two different systems which might lead to race conditions if not handled with proper error boundaries.
  Future<void> _fetchUserProfile() async {
    if (_userId == null) return;
    _systemErrorMessage = null;
    final aProfile = await _buyerSystem.getRegistryProfile(_userId!);
    final bProfile = await _inventorySystem.getSellerRegistryEntry(_userId!);

    if (aProfile != null && bProfile != null) {
      _status = UserSystemStatus.both; _isViewingAsSeller = true; _displayName = bProfile['name'];
    } else if (aProfile != null) {
      _status = UserSystemStatus.buyerOnly; _isViewingAsSeller = false; _displayName = aProfile['name'];
      await _syncCartFromA();
    } else if (bProfile != null) {
      await _buyerSystem.createBuyerAccount(_userId!, bProfile['name'] ?? 'Seller', _fbUser?.email ?? '');
      _status = UserSystemStatus.both; _isViewingAsSeller = true; _displayName = bProfile['name'];
    } else {
      _status = UserSystemStatus.none; _systemErrorMessage = "Registry conflict: User not found.";
    }
    notifyListeners();
  }

  // Registers a new user in Firebase Auth and then creates corresponding records in System A and optionally System B.
  // It communicates with Firebase and both local system abstractions.
  // OVERCOMPLICATED: Role handling is string-based ('seller'); using an enum would be safer.
  Future<void> register({required String displayName, required String email, required String password, required String role}) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
      await _buyerSystem.createBuyerAccount(cred.user!.uid, displayName, email);
      if (role == 'seller') await _inventorySystem.createSellerAccount(cred.user!.uid, displayName, email);
      await _fetchUserProfile();
    } catch (e) { throw ApiException(e.toString()); }
  }

  // Logs in an existing user via Firebase and triggers the profile sync.
  Future<void> login({required String email, required String password}) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
      _userId = cred.user!.uid;
      await _fetchUserProfile();
    } catch (e) { throw ApiException('Login failed'); }
  }

  // Retrieves products from System A (Inventory Data Request). 
  // It adjusts the available quantity by subtracting items already in the user's local cart.
  // It also supports optional tag-based path filtering and keyword search.
  // PURPOSE: To provide a real-time view of available stock to the buyer.
  Future<List<Product>> getProducts({String? tagPath, String? query}) async {
    final data = await _buyerSystem.requestInventoryData(path: tagPath);
    var list = data.map((e) => Product.fromJson(e)).toList();
    for (int i = 0; i < list.length; i++) {
      final inCart = _cart[list[i].productId]?.quantity ?? 0;
      final reflected = list[i].quantity - inCart;
      list[i] = Product(
        productId: list[i].productId, name: list[i].name, description: list[i].description,
        price: list[i].price, quantity: max(0, reflected), tags: list[i].tags,
        imageUrl: list[i].imageUrl, sellerId: list[i].sellerId,
        expiryDate: list[i].expiryDate, requiresApproval: list[i].requiresApproval,
        ratings: list[i].ratings
      );
    }
    if (query != null && query.isNotEmpty) list = list.where((p) => p.name.toLowerCase().contains(query.toLowerCase())).toList();
    return list;
  }

  // Generates product recommendations using an 80/20 weighted random selection.
  // 80% of the time it picks from 'relevant' products (matching user's viewed tags), 
  // 20% of the time it picks from a 'random pool'.
  // FUTURE BREAK: If the product list grows very large, fetching 'allProducts' here will cause performance issues.
  // This part needs to be fixed because it is doing an in-memory filter of the entire catalog.
  Future<Map<String, dynamic>> getRecommendations() async {
    if (_userId == null) return {'recommendedProducts': []};
    final profile = await _buyerSystem.getRegistryProfile(_userId!);
    final userTags = List<String>.from(profile?['viewed_tags'] ?? []);
    final allProducts = await _inventorySystem.apiProvideAllProducts();
    List<Map<String, dynamic>> relevant = [];
    List<Map<String, dynamic>> randomPool = [];
    final rand = Random();
    for (var p in allProducts) {
      final pTags = List<String>.from(p['tags'] ?? []);
      pTags.any((t) => userTags.contains(t)) ? relevant.add(p) : randomPool.add(p);
    }
    List<Map<String, dynamic>> finalRecs = [];
    for (int i = 0; i < 10; i++) {
      if (relevant.isNotEmpty && rand.nextDouble() < 0.8) {
        finalRecs.add(relevant.removeAt(rand.nextInt(relevant.length)));
      } else if (randomPool.isNotEmpty) {
        finalRecs.add(randomPool.removeAt(rand.nextInt(randomPool.length)));
      } else if (relevant.isNotEmpty) {
        finalRecs.add(relevant.removeAt(rand.nextInt(relevant.length)));
      }
      if (relevant.isEmpty && randomPool.isEmpty) break;
    }
    return {'recommendedProducts': finalRecs};
  }

  // Finalizes the purchase by verifying stock in System B, reducing stock, logging the sale for the seller,
  // and recording the order in System A's buyer ledger. It then clears the local and persistent cart.
  // EDGE CASE: If stock verification fails for any item, the entire order is aborted.
  Future<AppOrder> createOrder() async {
    if (_userId == null || _cart.isEmpty) throw ApiException('Empty cart');
    final profile = await _buyerSystem.getRegistryProfile(_userId!);
    for (var item in _cart.values) {
      if (!await _inventorySystem.verifyStock(item.product.productId, item.quantity)) throw ApiException('Out of stock');
    }
    for (var item in _cart.values) {
      await _inventorySystem.commitStockReduction(item.product.productId, item.quantity);
      await _inventorySystem.logExternalSale(item.product.sellerId ?? 'sys', profile?['name'] ?? 'Guest', item.product.name, item.quantity, item.product.price * item.quantity);
    }
    final order = await _buyerSystem.finalizeOrderRecord(_userId!, _cart.values.map((e) => {'productId': e.product.productId, 'productName': e.product.name, 'imageUrl': e.product.imageUrl, 'quantity': e.quantity, 'priceAtPurchase': e.product.price}).toList(), cartTotal);
    _cart.clear(); await _buyerSystem.persistCartState(_userId!, []);
    notifyListeners(); return AppOrder.fromJson(order);
  }

  // Fetches detailed product information by ID from System B's inventory.
  Future<Product> getProductById(String id) async {
    final data = await _inventorySystem.apiProvideProductDetail(id);
    if (data == null) throw ApiException('Not found');
    return Product.fromJson(data);
  }

  // Adds a product to the user's cart after checking approval requirements and stock availability in System B.
  // It synchronizes the cart state with System A's persistent storage.
  Future<void> addToCart(Product p, int q) async {
    if (_userId == null) return;
    if (p.requiresApproval) throw ApiException('Approval required');
    if (!await _inventorySystem.verifyStock(p.productId, (_cart[p.productId]?.quantity ?? 0) + q)) throw ApiException('Exceeded');
    _cart.containsKey(p.productId) ? _cart[p.productId]!.quantity += q : _cart[p.productId] = CartItem(product: p, quantity: q);
    await _buyerSystem.persistCartState(_userId!, _cart.keys.toList());
    notifyListeners();
  }

  // Removes a product from the local cart and updates System A's persistent cart state.
  Future<void> removeFromCart(String id) async { if (_userId == null) return; _cart.remove(id); await _buyerSystem.persistCartState(_userId!, _cart.keys.toList()); notifyListeners(); }
  
  // Retrieves the history of finalized orders for the current user from System A.
  Future<List<AppOrder>> getOrderHistory() async => (await _buyerSystem.getBuyerLedger(_userId!)).map((e) => AppOrder.fromJson(e)).toList();
  
  // Aggregates all unique tag paths from all products in System B and returns them as AppTag objects.
  // This part needs to be fixed because it is splitting strings repeatedly in a map operation.
  Future<List<AppTag>> getAllTags() async {
    final data = await _inventorySystem.apiProvideAllProducts();
    final paths = data.map((e) => e['tagPath'] as String? ?? 'General').toSet();
    return paths.map((p) => AppTag(tagId: p, name: p.split('/').last, childCount: 0, productCount: 0)).toList();
  }
  
  // Searches products specifically by their tag path.
  Future<List<Product>> searchByTag(String path) => getProducts(tagPath: path);

  // Submits a numerical rating for a product to System B.
  // PURPOSE: Allows users to rate products, but only after they have successfully purchased them.
  Future<void> addRating(String productId, int score) async {
    final orders = await getOrderHistory();
    if (!orders.any((o) => o.items.any((i) => i.productId == productId))) throw ApiException('Must buy first');
    await _inventorySystem.submitRating(productId, score);
    notifyListeners();
  }

  // Sends a request to the seller (System B) to purchase a product that requires explicit approval.
  Future<void> requestProduct(String productId) async => await _inventorySystem.requestToBuy(productId, _userId!, _displayName ?? 'Buyer');
  
  // Fetches all 'pending' purchase requests directed at the current seller from System B.
  Future<List<Map<String, dynamic>>> getPendingApprovals() async => await _inventorySystem.getPendingRequests(_userId!);
  
  // Processes a seller's decision on a purchase request. If accepted, the product is automatically
  // added to the buyer's cart and persisted in System A.
  Future<void> processApproval(String rid, String bid, String pid, bool ok) async {
    await _inventorySystem.resolveRequest(rid, ok ? 'accepted' : 'denied');
    if (ok) {
      final d = await _inventorySystem.apiProvideProductDetail(pid);
      if (d != null) {
        _cart[pid] = CartItem(product: Product.fromJson(d), quantity: 1);
        await _buyerSystem.persistCartState(bid, _cart.keys.toList());
      }
    }
  }

  // Communicates with System A to mark a user's email as verified.
  Future<void> verifyEmail({required String userId, required String code}) async => await _buyerSystem.verifyUser(userId, code);
  
  // Returns a mock verification code. 
  // FUTURE IMPROVEMENT: This needs to be changed to a real backend trigger for sending emails.
  Future<Map<String, dynamic>> resendCode({required String userId}) async => {'verificationCode': '123456'};

  // Internal helper to restore the user's cart from System A's IDs by fetching full product details from System B.
  Future<void> _syncCartFromA() async {
    if (_userId == null) return;
    final p = await _buyerSystem.getRegistryProfile(_userId!);
    final ids = List<String>.from(p?['cart_item_ids'] ?? []);
    _cart.clear();
    for (var id in ids) {
      final d = await _inventorySystem.apiProvideProductDetail(id);
      if (d != null) _cart[id] = CartItem(product: Product.fromJson(d), quantity: 1);
    }
  }

  // Allows a seller to add a new product to System B's inventory.
  Future<void> addProduct({required String name, required String desc, required double price, required int quantity, required String tagPath, required String imageUrl, required String expiry, required bool approval}) async {
    await _inventorySystem.addProduct(sid: _userId!, name: name, desc: desc, pr: price, qty: quantity, tag: tagPath, img: imageUrl, exp: expiry, req: approval);
    notifyListeners();
  }

  // Allows a seller to increase the stock level for an existing product in System B.
  Future<void> addStock({required String productId, required int quantityToAdd}) async {
    await _inventorySystem.updateExistingStock(productId, quantityToAdd);
    notifyListeners();
  }

  // Returns all products in System B that were created by the current seller.
  Future<List<Product>> getSellerInventory() async => (await _inventorySystem.apiProvideAllProducts()).where((e) => e['sellerId'] == _userId).map((e) => Product.fromJson(e)).toList();
  
  // Fetches financial metrics (total earnings and sales count) for the seller from System B.
  Future<Map<String, dynamic>> getSellerFinancials() async => await _inventorySystem.getSellerFinancials(_userId!);
  
  // Triggers a complete data wipe in both System A and System B. 
  // DANGER: This is likely for development/testing and should be restricted in production.
  Future<void> deleteAllData() async { await _buyerSystem.authorizeGlobalWipe(); await _inventorySystem.authorizeInventoryWipe(); notifyListeners(); }
  
  // Logs the user out of Firebase and notifies listeners to update the UI.
  Future<void> logout() async { await _auth.signOut(); notifyListeners(); }
  
  // Updates the user's 'viewed_tags' in System A to improve future recommendations.
  void trackActivity(String type, {String? entityId, String? tag}) { if (_userId != null && tag != null) _buyerSystem.trackTagInterest(_userId!, tag); }
}
