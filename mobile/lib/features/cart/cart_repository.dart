import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'cart_models.dart';

class CartRepository {
  CartRepository(this._dio);
  final Dio _dio;

  Future<List<CartItem>> items() async {
    try {
      final res = await _dio.get('/cart');
      final list = (res.data as Map<String, dynamic>)['data'] as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map(CartItem.fromJson)
          .whereType<CartItem>()
          .toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<void> add(String productId, int quantity, {String? size, String? color}) async {
    try {
      await _dio.post('/cart', data: {
        'productId': productId,
        'quantity': quantity,
        'size': ?size,
        'color': ?color,
      });
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<void> update(String itemId, int quantity) async {
    try {
      await _dio.put('/cart/$itemId', data: {'quantity': quantity});
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<void> remove(String itemId) async {
    try {
      await _dio.delete('/cart/$itemId');
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<void> clear() async {
    try {
      await _dio.delete('/cart');
    } catch (e) {
      throw toApiException(e);
    }
  }
}

final cartRepositoryProvider =
    Provider<CartRepository>((ref) => CartRepository(ref.watch(dioProvider)));
