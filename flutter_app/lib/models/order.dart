// lib/models/order.dart
class AppOrder {
  final String id;
  final String userId;
  final List<OrderItemDetail> items;
  final double totalAmount;
  final DateTime createdAt;
  final DateTime arrivalTime;
  final String status;

  AppOrder({
    required this.id,
    required this.userId,
    required this.items,
    required this.totalAmount,
    required this.createdAt,
    required this.arrivalTime,
    this.status = 'pending',
  });

  // Alias for the order ID.
  String get orderId => id;

  // Simple check to see if the order status is currently 'confirmed'.
  bool get isConfirmed => status == 'confirmed';

  // Constructs an AppOrder from a JSON Map. 
  // It handles nested OrderItemDetail objects and parses ISO8601 date strings.
  // It provides fallbacks for missing dates (defaulting to current time or +3 days for arrival).
  factory AppOrder.fromJson(Map<String, dynamic> j) => AppOrder(
        id: j['orderId'] as String? ?? j['id'] as String? ?? '',
        userId: j['userId'] as String? ?? '',
        items: (j['items'] as List? ?? [])
            .map((e) => OrderItemDetail.fromJson(e as Map<String, dynamic>))
            .toList(),
        totalAmount: (j['totalAmount'] as num?)?.toDouble() ?? 0.0,
        createdAt: j['createdAt'] != null 
            ? (j['createdAt'] is String ? DateTime.parse(j['createdAt'].toString()) : DateTime.now()) 
            : DateTime.now(),
        arrivalTime: j['arrivalTime'] != null 
            ? (j['arrivalTime'] is String ? DateTime.parse(j['arrivalTime'].toString()) : DateTime.now()) 
            : DateTime.now().add(const Duration(days: 3)),
        status: j['status'] as String? ?? 'pending',
      );

  // Serializes the AppOrder object into a Map for storage or network transmission.
  Map<String, dynamic> toJson() => {
        'id': id, 'orderId': id, 'userId': userId,
        'items': items.map((i) => i.toJson()).toList(),
        'totalAmount': totalAmount,
        'createdAt': createdAt.toIso8601String(),
        'arrivalTime': arrivalTime.toIso8601String(),
        'status': status,
      };
}

class OrderItemDetail {
  final String productId;
  final String productName;
  final String imageUrl; // Registry property for history display
  final int quantity;
  final double priceAtPurchase;

  OrderItemDetail({
    required this.productId,
    required this.productName,
    required this.imageUrl,
    required this.quantity,
    required this.priceAtPurchase,
  });

  // Calculates the subtotal for this item based on the price locked at the time of purchase.
  double get lineTotal => quantity * priceAtPurchase;

  // Constructs an OrderItemDetail from a JSON Map.
  factory OrderItemDetail.fromJson(Map<String, dynamic> j) => OrderItemDetail(
        productId: j['productId'] as String? ?? '',
        productName: j['productName'] as String? ?? 'Product',
        imageUrl: j['imageUrl'] as String? ?? '',
        quantity: (j['quantity'] as num?)?.toInt() ?? 0,
        priceAtPurchase: (j['priceAtPurchase'] as num?)?.toDouble() ?? 0.0,
      );

  // Converts the item detail into a JSON Map for serialization.
  Map<String, dynamic> toJson() => {
        'productId': productId, 'productName': productName, 'imageUrl': imageUrl,
        'quantity': quantity, 'priceAtPurchase': priceAtPurchase,
      };
}
