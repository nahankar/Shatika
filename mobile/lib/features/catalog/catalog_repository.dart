import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'catalog_models.dart';

class CatalogRepository {
  CatalogRepository(this._dio);
  final Dio _dio;

  List<Map<String, dynamic>> _list(Response res) =>
      ((res.data as Map<String, dynamic>)['data'] as List)
          .whereType<Map<String, dynamic>>()
          .toList();

  /// GET /products returns every product (including inactive) with no paging;
  /// we hide inactive ones here, as the web client does.
  Future<List<Product>> products() async {
    try {
      final res = await _dio.get('/products');
      return _list(res)
          .map(Product.fromJson)
          .where((p) => p.isActive)
          .toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<Product> product(String id) async {
    try {
      final res = await _dio.get('/products/$id');
      return Product.fromJson(
          (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<List<NamedRef>> _names(String path) async {
    try {
      final res = await _dio.get(path);
      return _list(res).map((m) => NamedRef.from(m)!).toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<List<NamedRef>> categories() => _names('/categories');
  Future<List<NamedRef>> materials() => _names('/materials');
  Future<List<NamedRef>> arts() => _names('/arts');

  Future<List<HomeSection>> homeSections() async {
    try {
      final res = await _dio.get('/home-sections');
      final all = _list(res).map(HomeSection.fromJson).where((s) => s.isActive).toList()
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      return all;
    } catch (e) {
      throw toApiException(e);
    }
  }
}

final catalogRepositoryProvider =
    Provider<CatalogRepository>((ref) => CatalogRepository(ref.watch(dioProvider)));
