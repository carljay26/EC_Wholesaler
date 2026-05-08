// lib/models/user_model.dart
class UserModel {
  final String id;
  String fullName;
  String username;
  String email;
  String password;
  String? profileImage;
  String? dateOfBirth;
  String gender;
  bool notificationsEnabled;

  UserModel({
    required this.id,
    required this.fullName,
    required this.username,
    required this.email,
    required this.password,
    this.profileImage,
    this.dateOfBirth,
    this.gender = 'Male',
    this.notificationsEnabled = true,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'fullName': fullName,
    'username': username,
    'email': email,
    'password': password,
    'profileImage': profileImage,
    'dateOfBirth': dateOfBirth,
    'gender': gender,
    'notificationsEnabled': notificationsEnabled,
  };

  factory UserModel.fromMap(Map<String, dynamic> m) => UserModel(
    id: m['id'],
    fullName: m['fullName'],
    username: m['username'],
    email: m['email'],
    password: m['password'],
    profileImage: m['profileImage'],
    dateOfBirth: m['dateOfBirth'],
    gender: m['gender'] ?? 'Male',
    notificationsEnabled: m['notificationsEnabled'] ?? true,
  );
}

// lib/models/product_model.dart
class ProductModel {
  final String id;
  String name;
  String category;
  double price;
  double? _profit;
  double get profit => _profit ?? 0;
  set profit(double? value) => _profit = value ?? 0;
  int stock;
  int quantity;

  /// Absolute path to a locally stored image file (see [ProductImageStorage]).
  String imagePath;
  DateTime createdAt;
  DateTime updatedAt;

  ProductModel({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    double? profit,
    required this.stock,
    required this.quantity,
    this.imagePath = '',
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now(),
       _profit = profit ?? 0;

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'category': category,
    'price': price,
    'profit': profit,
    'stock': stock,
    'quantity': quantity,
    'imagePath': imagePath,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory ProductModel.fromMap(Map<String, dynamic> m) {
    final path = m['imagePath'];
    return ProductModel(
      id: m['id'],
      name: m['name'],
      category: m['category'],
      price: (m['price'] as num).toDouble(),
      profit: (m['profit'] as num?)?.toDouble() ?? 0,
      stock: m['stock'],
      quantity: m['quantity'],
      imagePath: path is String ? path : '',
      createdAt: DateTime.parse(m['createdAt']),
      updatedAt: DateTime.parse(m['updatedAt']),
    );
  }

  ProductModel copyWith({
    String? name,
    String? category,
    double? price,
    double? profit,
    int? stock,
    int? quantity,
    String? imagePath,
  }) => ProductModel(
    id: id,
    name: name ?? this.name,
    category: category ?? this.category,
    price: price ?? this.price,
    profit: profit ?? this.profit,
    stock: stock ?? this.stock,
    quantity: quantity ?? this.quantity,
    imagePath: imagePath ?? this.imagePath,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
  );
}

// lib/models/order_model.dart
class OrderItem {
  final ProductModel product;
  int quantity;
  double get subtotal => product.price * quantity;

  OrderItem({required this.product, required this.quantity});

  Map<String, dynamic> toMap() => {
    'product': product.toMap(),
    'quantity': quantity,
    'subtotal': subtotal,
  };
}

class OrderModel {
  final String id;
  final List<OrderItem> items;
  final double totalAmount;
  final double cashReceived;
  final double change;
  final DateTime createdAt;
  String status;

  OrderModel({
    required this.id,
    required this.items,
    required this.totalAmount,
    required this.cashReceived,
    required this.change,
    required this.createdAt,
    this.status = 'Completed',
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'items': items.map((i) => i.toMap()).toList(),
    'totalAmount': totalAmount,
    'cashReceived': cashReceived,
    'change': change,
    'createdAt': createdAt.toIso8601String(),
    'status': status,
  };

  factory OrderModel.fromMap(Map<String, dynamic> m) {
    final items = (m['items'] as List).map((i) {
      final product = ProductModel.fromMap(
        i['product'] as Map<String, dynamic>,
      );
      return OrderItem(product: product, quantity: i['quantity']);
    }).toList();
    return OrderModel(
      id: m['id'],
      items: items,
      totalAmount: (m['totalAmount'] as num).toDouble(),
      cashReceived: (m['cashReceived'] as num).toDouble(),
      change: (m['change'] as num).toDouble(),
      createdAt: DateTime.parse(m['createdAt']),
      status: m['status'] ?? 'Completed',
    );
  }
}
