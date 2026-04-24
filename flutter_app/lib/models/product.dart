// lib/models/product.dart
class Product {
  final String productId;
  final String name;
  final String description;
  final double price;
  final int quantity;
  final List<String> tags;
  final String imageUrl;
  final String? sellerId;
  final String expiryDate; // Either a number or "No expiry date"
  final bool requiresApproval; // "Requirement" logic
  final List<int> ratings; 

  const Product({
    required this.productId,
    required this.name,
    required this.description,
    required this.price,
    required this.quantity,
    required this.tags,
    required this.expiryDate,
    required this.requiresApproval,
    this.imageUrl = 'https://via.placeholder.com/150',
    this.sellerId,
    this.ratings = const [],
  });

  // Calculates the average rating of the product.
  // It sums up all integers in the 'ratings' list and divides by its length.
  // PURPOSE: To provide a single numerical value representing user feedback.
  double get ratingAverage => ratings.isEmpty ? 0.0 : ratings.reduce((a, b) => a + b) / ratings.length;

  // Constructs a Product instance from a JSON-style Map.
  // This is used for deserializing data received from Firestore or sub-systems.
  // It provides safe defaults for missing or null fields.
  factory Product.fromJson(Map<String, dynamic> j) => Product(
    productId: j['productId'] as String? ?? '',
    name: j['name'] as String? ?? 'Unknown',
    description: j['description'] as String? ?? '',
    price: (j['price'] as num?)?.toDouble() ?? 0.0,
    quantity: (j['quantity'] as num?)?.toInt() ?? 0,
    tags: (j['tags'] as List?)?.map((e) => e.toString()).toList() ?? [],
    imageUrl: j['imageUrl'] as String? ?? 'https://via.placeholder.com/150',
    sellerId: j['sellerId'] as String?,
    expiryDate: j['expiryDate'] as String? ?? 'No expiry date',
    requiresApproval: j['requiresApproval'] as bool? ?? false,
    ratings: (j['ratings'] as List?)?.map((e) => (e as num).toInt()).toList() ?? [],
  );

  // Converts the Product instance into a JSON-style Map.
  // This is used for serializing the object when sending data back to sub-systems or Firestore.
  Map<String, dynamic> toJson() => {
    'productId': productId, 'name': name, 'description': description,
    'price': price, 'quantity': quantity, 'tags': tags, 'imageUrl': imageUrl,
    'sellerId': sellerId, 'expiryDate': expiryDate, 'requiresApproval': requiresApproval,
    'ratings': ratings,
  };
}
