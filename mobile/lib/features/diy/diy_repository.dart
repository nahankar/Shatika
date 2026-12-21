import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_repository.dart';
import 'design_models.dart';

class ProjectSummary {
  const ProjectSummary(this.id, this.name, this.description, this.thumbnail);
  final String id;
  final String name;
  final String description;
  final String? thumbnail;
}

/// Everything the editor needs to open a project.
class DesignBootstrap {
  const DesignBootstrap({
    required this.projectId,
    required this.name,
    required this.description,
    required this.fabricProductId,
    required this.fabricImage,
    required this.elements,
    required this.document,
  });
  final String projectId;
  final String name;
  final String description;
  final String? fabricProductId;
  final String? fabricImage;
  final List<DesignElement> elements;
  final DesignDocument document;
}

class DiyRepository {
  DiyRepository(this._dio, this._catalog);
  final Dio _dio;
  final CatalogRepository _catalog;

  Map<String, dynamic> _data(Response res) =>
      (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;

  /// GET /projects (current user's projects)
  Future<List<ProjectSummary>> projects() async {
    try {
      final res = await _dio.get('/projects');
      return ((res.data as Map<String, dynamic>)['data'] as List)
          .whereType<Map<String, dynamic>>()
          .map((j) => ProjectSummary(
                (j['_id'] ?? '').toString(),
                (j['name'] ?? '').toString(),
                (j['description'] ?? '').toString(),
                (j['designThumbnail'] as String?)?.isNotEmpty == true
                    ? j['designThumbnail'] as String
                    : j['fabricImage'] as String?,
              ))
          .toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  /// GET /design-elements (public). Inactive elements are hidden, as on web.
  Future<List<DesignElement>> elements() async {
    try {
      final res = await _dio.get('/design-elements');
      return ((res.data as Map<String, dynamic>)['data'] as List)
          .whereType<Map<String, dynamic>>()
          .where((j) => j['isActive'] != false)
          .map(DesignElement.fromJson)
          .toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<DesignBootstrap> open(String projectId) async {
    try {
      final results = await Future.wait([
        _dio.get('/projects/$projectId'),
        elements(),
      ]);
      final project = _data(results[0] as Response);
      final elements_ = results[1] as List<DesignElement>;

      String? productId;
      String? fabricImage;
      final sp = project['selectedProductId'];
      if (sp is Map) {
        productId = (sp['_id'] ?? '').toString();
        final imgs = (sp['images'] as List?) ?? const [];
        if (imgs.isNotEmpty) fabricImage = imgs.first.toString();
      } else if (sp is String && sp.isNotEmpty) {
        productId = sp;
        try {
          fabricImage = (await _catalog.product(sp)).firstImage;
        } catch (_) {/* fall back to project.fabricImage */}
      }
      final direct = project['fabricImage'] as String?;
      if ((fabricImage == null || fabricImage.isEmpty) && direct != null && direct.isNotEmpty) {
        fabricImage = direct;
      }

      return DesignBootstrap(
        projectId: projectId,
        name: (project['name'] ?? '').toString(),
        description: (project['description'] ?? '').toString(),
        fabricProductId: productId,
        fabricImage: fabricImage,
        elements: elements_,
        document: DesignDocument.parse(
            project['designData'] as String?, {for (final e in elements_) e.id: e}),
      );
    } catch (e) {
      throw toApiException(e);
    }
  }

  /// POST /projects (multipart, same fields as the web's AddProject).
  Future<String> create({
    required String name,
    required String description,
    required String fabricCategory,
    String? materialId,
    String? materialName,
    required String selectedProductId,
  }) async {
    try {
      final res = await _dio.post('/projects',
          data: FormData.fromMap({
            'name': name,
            'description': description,
            'fabricCategory': fabricCategory,
            'materialId': ?materialId,
            'materialName': ?materialName,
            'selectedProductId': selectedProductId,
          }));
      return (_data(res)['_id'] ?? '').toString();
    } catch (e) {
      throw toApiException(e);
    }
  }

  /// PATCH /projects/:id (multipart). Sends `selectedProductId`, which is the
  /// field the server reads (the web editor sends `productId`, which it ignores).
  Future<void> save({
    required String projectId,
    required String name,
    required String description,
    required String designData,
    String? selectedProductId,
    Uint8List? thumbnailPng,
  }) async {
    try {
      await _dio.patch('/projects/$projectId',
          data: FormData.fromMap({
            'name': name,
            'description': description,
            'designData': designData,
            'selectedProductId': ?selectedProductId,
            if (thumbnailPng != null)
              'designThumbnail':
                  MultipartFile.fromBytes(thumbnailPng, filename: 'thumbnail.png'),
          }));
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<void> delete(String projectId) async {
    try {
      await _dio.delete('/projects/$projectId');
    } catch (e) {
      throw toApiException(e);
    }
  }
}

final diyRepositoryProvider = Provider<DiyRepository>((ref) =>
    DiyRepository(ref.watch(dioProvider), ref.watch(catalogRepositoryProvider)));

final diyProjectsProvider = FutureProvider<List<ProjectSummary>>(
    (ref) => ref.watch(diyRepositoryProvider).projects());

final designBootstrapProvider = FutureProvider.autoDispose.family<DesignBootstrap, String>(
    (ref, id) => ref.watch(diyRepositoryProvider).open(id));
