import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../auth/auth_controller.dart';
import 'order_models.dart';

class OrderRepository {
  OrderRepository(this._dio);
  final Dio _dio;

  Map<String, dynamic> _data(Response res) =>
      (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;

  /// POST /orders - server builds the order from the user's cart (COD) and clears it.
  Future<Order> place(ShippingAddress address, {String? notes}) async {
    try {
      final res = await _dio.post('/orders', data: {
        'shippingAddress': address.toJson(),
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      });
      return Order.fromJson(_data(res));
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<List<Order>> mine() async {
    try {
      final res = await _dio.get('/orders');
      return ((res.data as Map<String, dynamic>)['data'] as List)
          .whereType<Map<String, dynamic>>()
          .map(Order.fromJson)
          .toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<Order> cancel(String id) async {
    try {
      return Order.fromJson(_data(await _dio.patch('/orders/$id/cancel')));
    } catch (e) {
      throw toApiException(e);
    }
  }
}

final orderRepositoryProvider =
    Provider<OrderRepository>((ref) => OrderRepository(ref.watch(dioProvider)));

final ordersProvider = FutureProvider<List<Order>>((ref) async {
  if (ref.watch(authControllerProvider).value == null) return const [];
  return ref.watch(orderRepositoryProvider).mine();
});
