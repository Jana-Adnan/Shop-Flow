// lib/services/a.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'b.dart';

/// ABI for System A: The ONLY authority allowed to talk to Registry/Order Firebase collections.
class ABIA {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Saves a new buyer's data to the 'system_a_users' collection in Firestore.
  // It communicates directly with the database using the provided UID as the document ID.
  Future<void> dbSaveBuyer(String uid, Map<String, dynamic> data) async =>
      await _firestore.collection('system_a_users').doc(uid).set(data);

  // Updates specific fields for a buyer in the 'system_a_users' collection.
  Future<void> dbUpdateBuyer(String uid, Map<String, dynamic> data) async =>
      await _firestore.collection('system_a_users').doc(uid).update(data);

  // Retrieves buyer data from Firestore using their unique ID.
  // Returns a Map of data or null if the document does not exist.
  Future<Map<String, dynamic>?> dbFetchBuyer(String uid) async {
    final doc = await _firestore.collection('system_a_users').doc(uid).get();
    return doc.data();
  }

  // Creates a new order record in the 'system_a_orders' collection.
  Future<void> dbCreateOrder(String id, Map<String, dynamic> data) async =>
      await _firestore.collection('system_a_orders').doc(id).set(data);

  // Fetches all order documents from Firestore where the 'userId' matches the given UID.
  Future<List<Map<String, dynamic>>> dbFetchOrders(String uid) async {
    final snap = await _firestore.collection('system_a_orders').where('userId', isEqualTo: uid).get();
    return snap.docs.map((e) => e.data()).toList();
  }

  // Deletes all documents in both the 'system_a_users' and 'system_a_orders' collections.
  // PURPOSE: This is an administrative tool for resetting the system state.
  // EDGE CASE: If there are thousands of documents, this loop-based deletion might hit Firestore's timeout or rate limits.
  // This part needs to be fixed because it is doing a document-by-document delete instead of using a batch or a cloud function for efficiency.
  Future<void> dbExecuteRegistryWipe() async {
    final users = await _firestore.collection('system_a_users').get();
    for (var d in users.docs) await d.reference.delete();
    final orders = await _firestore.collection('system_a_orders').get();
    for (var d in orders.docs) await d.reference.delete();
  }
}

/// System A: Registry & Buyer logic. Interacts with System B via API, not Database.
class SystemA {
  final ABIA _abi = ABIA();
  final SystemB _inventoryAPI = SystemB();

  // Initializes a new buyer account document with default fields (role, empty cart, empty tags).
  Future<void> createBuyerAccount(String uid, String name, String email) async {
    await _abi.dbSaveBuyer(uid, {
      'uid': uid, 'name': name, 'email': email, 'role': 'buyer',
      'cart_item_ids': [], 'viewed_tags': [],
    });
  }

  // Updates the buyer's persistent cart in System A's database with a list of product IDs.
  Future<void> persistCartState(String uid, List<String> ids) async =>
      await _abi.dbUpdateBuyer(uid, {'cart_item_ids': ids});

  // Generates a unique order ID, prepares the order data structure, and saves it to System A's database.
  // Returns the prepared order data map.
  Future<Map<String, dynamic>> finalizeOrderRecord(String uid, List<Map<String, dynamic>> items, double total) async {
    final id = 'ORD_${DateTime.now().millisecondsSinceEpoch}';
    final data = {
      'orderId': id, 'userId': uid, 'items': items, 'totalAmount': total,
      'createdAt': DateTime.now().toIso8601String(),
      'arrivalTime': DateTime.now().add(const Duration(days: 3)).toIso8601String(),
      'status': 'confirmed',
    };
    await _abi.dbCreateOrder(id, data);
    return data;
  }

  // Requests inventory data from System B's API. It can filter by tag path if provided.
  // PURPOSE: This facilitates cross-system communication without direct database access to System B's collections.
  Future<List<Map<String, dynamic>>> requestInventoryData({String? path}) async {
    return path != null 
        ? await _inventoryAPI.apiProvideProductsByTag(path)
        : await _inventoryAPI.apiProvideAllProducts();
  }

  // Returns the profile data for a specific buyer.
  Future<Map<String, dynamic>?> getRegistryProfile(String uid) async => await _abi.dbFetchBuyer(uid);
  
  // Returns all historical orders for a specific buyer.
  Future<List<Map<String, dynamic>>> getBuyerLedger(String uid) async => await _abi.dbFetchOrders(uid);

  // Appends a tag to the user's 'viewed_tags' array to track interests for recommendations.
  // FUTURE IMPROVEMENT: This part needs to be fixed because it is doing an arrayUnion which might grow indefinitely. 
  // A capped list or frequency map would be more robust.
  Future<void> trackTagInterest(String uid, String tag) async {
    await _abi.dbUpdateBuyer(uid, {
      'viewed_tags': FieldValue.arrayUnion([tag]),
    });
  }

  // Marks a user's account as verified in the database.
  Future<void> verifyUser(String uid, String code) async {
    await _abi.dbUpdateBuyer(uid, {'emailVerified': true});
  }

  // Orchestrates a global wipe of System A's data.
  Future<void> authorizeGlobalWipe() async => await _abi.dbExecuteRegistryWipe();
}
