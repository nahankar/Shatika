class ShippingAddress {
  const ShippingAddress({
    required this.fullName,
    required this.phone,
    required this.line1,
    this.line2,
    required this.city,
    required this.state,
    required this.pincode,
  });

  final String fullName;
  final String phone;
  final String line1;
  final String? line2;
  final String city;
  final String state;
  final String pincode;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'phone': phone,
        'line1': line1,
        if (line2 != null && line2!.isNotEmpty) 'line2': line2,
        'city': city,
        'state': state,
        'pincode': pincode,
      };

  factory ShippingAddress.fromJson(Map<String, dynamic> j) => ShippingAddress(
        fullName: (j['fullName'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        line1: (j['line1'] ?? '').toString(),
        line2: j['line2'] as String?,
        city: (j['city'] ?? '').toString(),
        state: (j['state'] ?? '').toString(),
        pincode: (j['pincode'] ?? '').toString(),
      );
}

class OrderItem {
  const OrderItem({
    required this.name,
    required this.price,
    required this.quantity,
    this.image,
  });

  final String name;
  final double price;
  final int quantity;
  final String? image;

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        name: (j['name'] ?? '').toString(),
        price: (j['price'] as num?)?.toDouble() ?? 0,
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        image: j['image'] as String?,
      );
}

class Order {
  const Order({
    required this.id,
    required this.status,
    required this.total,
    required this.items,
    required this.address,
    required this.createdAt,
    required this.paymentMethod,
  });

  final String id;
  final String status; // placed | confirmed | shipped | delivered | cancelled
  final double total;
  final List<OrderItem> items;
  final ShippingAddress address;
  final DateTime? createdAt;
  final String paymentMethod;

  bool get canCancel => status == 'placed';
  String get shortId => id.length > 6 ? id.substring(id.length - 6).toUpperCase() : id;

  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: (j['_id'] ?? '').toString(),
        status: (j['status'] ?? 'placed').toString(),
        total: (j['total'] as num?)?.toDouble() ?? 0,
        paymentMethod: (j['paymentMethod'] ?? 'COD').toString(),
        createdAt: DateTime.tryParse((j['createdAt'] ?? '').toString())?.toLocal(),
        items: ((j['items'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(OrderItem.fromJson)
            .toList(),
        address: ShippingAddress.fromJson(
            (j['shippingAddress'] as Map?)?.cast<String, dynamic>() ?? const {}),
      );
}
