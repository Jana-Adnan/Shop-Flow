// lib/services/b.dart
import 'package:cloud_firestore/cloud_firestore.dart';

/// ABIB: Sole authority for Inventory and Sales database collections.
class ABIB {
  final FirebaseFirestore _fs = FirebaseFirestore.instance;

  // Writes seller profile data to the 'system_b_sellers' collection.
  Future<void> dbWriteSeller(String uid, Map<String, dynamic> data) async => await _fs.collection('system_b_sellers').doc(uid).set(data);

  // Reads seller profile data from the 'system_b_sellers' collection using UID.
  Future<Map<String, dynamic>?> dbReadSeller(String uid) async => (await _fs.collection('system_b_sellers').doc(uid).get()).data();

  // Creates a new product document in the 'system_b_products' collection.
  Future<void> dbWriteProduct(String id, Map<String, dynamic> data) async => await _fs.collection('system_b_products').doc(id).set(data);

  // Updates an existing product document in the 'system_b_products' collection.
  Future<void> dbUpdateProduct(String id, Map<String, dynamic> data) async => await _fs.collection('system_b_products').doc(id).update(data);

  // Fetches a single product's data by its ID from the 'system_b_products' collection.
  Future<Map<String, dynamic>?> dbReadProduct(String id) async => (await _fs.collection('system_b_products').doc(id).get()).data();

  // Fetches all product documents from the 'system_b_products' collection.
  // FUTURE BREAK: This part needs to be fixed because it is doing a full table scan. 
  // As the catalog grows, this will become extremely slow and expensive in Firestore.
  Future<List<Map<String, dynamic>>> dbReadAllProducts() async => (await _fs.collection('system_b_products').get()).docs.map((e) => e.data()).toList();

  // Adds a numerical rating to the product's 'ratings' array using atomic arrayUnion.
  Future<void> dbAddRating(String id, int score) async => await _fs.collection('system_b_products').doc(id).update({'ratings': FieldValue.arrayUnion([score])});

  // Creates a new 'pending' approval request for a restricted product purchase.
  Future<void> dbRequestApproval(String pid, String uid, String name) async => await _fs.collection('system_b_approvals').add({'pid': pid, 'uid': uid, 'uname': name, 'status': 'pending'});

  // Fetches all 'pending' approval requests. 
  // EDGE CASE: This currently returns ALL pending requests in the system, not just for a specific seller.
  // This part needs to be fixed because it is communicating data to the wrong seller if not filtered by 'sellerId'.
  Future<List<Map<String, dynamic>>> dbReadApprovals(String sid) async => (await _fs.collection('system_b_approvals').where('status', isEqualTo: 'pending').get()).docs.map((e) => {...e.data(), 'requestId': e.id}).toList();

  // Updates the status (e.g., 'accepted', 'denied') of an approval request.
  Future<void> dbUpdateApproval(String id, String status) async => await _fs.collection('system_b_approvals').doc(id).update({'status': status});

  // Records a completed sale transaction in the 'system_b_sales' collection.
  Future<void> dbWriteSale(Map<String, dynamic> data) async => await _fs.collection('system_b_sales').add(data);

  // Fetches all sale records associated with a specific seller ID.
  Future<List<Map<String, dynamic>>> dbReadSales(String sid) async => (await _fs.collection('system_b_sales').where('sellerId', isEqualTo: sid).get()).docs.map((e) => e.data()).toList();

  // Deletes all documents across all System B collections.
  // PURPOSE: System-wide reset for testing.
  // This part needs to be fixed because it is doing sequential deletes which is inefficient for large datasets.
  Future<void> dbWipeAll() async {
    for (var c in ['system_b_products', 'system_b_sellers', 'system_b_tags', 'system_b_sales', 'system_b_approvals']) {
      final s = await _fs.collection(c).get();
      for (var d in s.docs) await d.reference.delete();
    }
  }
}

/// System B: Handles Inventory, Sales logs, and Tag hierarchies.
class SystemB {
  final ABIB _abi = ABIB();

  // Creates a seller profile in System B's database.
  Future<void> createSellerAccount(String uid, String name, String email) async => await _abi.dbWriteSeller(uid, {'uid': uid, 'name': name, 'email': email, 'role': 'seller'});
  
  // Retrieves a seller's registry entry.
  Future<Map<String, dynamic>?> getSellerRegistryEntry(String uid) async => await _abi.dbReadSeller(uid);

  // Formats and saves a new product to the inventory.
  Future<void> addProduct({required String sid, required String name, required String desc, required double pr, required int qty, required String tag, required String img, required String exp, required bool req}) async {
    final id = 'P_${DateTime.now().millisecondsSinceEpoch}';
    await _abi.dbWriteProduct(id, {'productId': id, 'sellerId': sid, 'name': name, 'description': desc, 'price': pr, 'quantity': qty, 'tagPath': tag, 'imageUrl': img, 'expiryDate': exp, 'requiresApproval': req, 'ratings': []});
  }

  // Submits a request to purchase a restricted item.
  Future<void> requestToBuy(String pid, String uid, String name) async => await _abi.dbRequestApproval(pid, uid, name);
  
  // Gets all pending purchase requests for a seller.
  Future<List<Map<String, dynamic>>> getPendingRequests(String sid) async => await _abi.dbReadApprovals(sid);
  
  // Updates the status of a purchase request.
  Future<void> resolveRequest(String rid, String status) async => await _abi.dbUpdateApproval(rid, status);
  
  // Submits a user rating for a product.
  Future<void> submitRating(String id, int score) async => await _abi.dbAddRating(id, score);
  
  // Checks if the requested quantity is available in stock for a product.
  Future<bool> verifyStock(String id, int q) async => (((await _abi.dbReadProduct(id))?['quantity'] as num?)?.toInt() ?? 0) >= q;
  
  // Atomically reduces the stock quantity of a product after a purchase.
  Future<void> commitStockReduction(String id, int q) async => await _abi.dbUpdateProduct(id, {'quantity': FieldValue.increment(-q)});
  
  // Atomically increases the stock quantity of a product.
  Future<void> updateExistingStock(String id, int added) async => await _abi.dbUpdateProduct(id, {'quantity': FieldValue.increment(added)});
  
  // Logs a sale event, including buyer details and total amount, for seller tracking.
  Future<void> logExternalSale(String sid, String buyer, String prod, int qty, double amt) async =>
      await _abi.dbWriteSale({'sellerId': sid, 'buyerName': buyer, 'productName': prod, 'quantity': qty, 'totalAmount': amt, 'soldAt': DateTime.now().toIso8601String()});

  // Aggregates total earnings and sale counts for a specific seller.
  Future<Map<String, dynamic>> getSellerFinancials(String sid) async {
    final sales = await _abi.dbReadSales(sid);
    double total = sales.fold(0.0, (sum, s) => sum + (s['totalAmount'] as num).toDouble());
    return {'totalGained': total, 'salesCount': sales.length};
  }

  // API endpoint for System A to fetch all products.
  Future<List<Map<String, dynamic>>> apiProvideAllProducts() async => await _abi.dbReadAllProducts();
  
  // API endpoint for System A to fetch specific product details.
  Future<Map<String, dynamic>?> apiProvideProductDetail(String id) async => await _abi.dbReadProduct(id);
  
  // API endpoint for System A to fetch products matching a specific tag path prefix.
  // This part needs to be fixed because it is fetching ALL products and then filtering in memory.
  // FUTURE BREAK: This will cause high latency as the database grows.
  Future<List<Map<String, dynamic>>> apiProvideProductsByTag(String path) async {
    final all = await _abi.dbReadAllProducts();
    return all.where((p) => (p['tagPath'] as String).startsWith(path)).toList();
  }

  // Authorizes the deletion of all inventory data.
  Future<void> authorizeInventoryWipe() async => await _abi.dbWipeAll();
}
