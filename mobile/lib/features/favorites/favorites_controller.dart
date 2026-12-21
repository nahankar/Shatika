import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../auth/auth_controller.dart';
import '../catalog/catalog_models.dart';

/// GET /favorites -> populated products; POST /favorites {productId};
/// DELETE /favorites/:productId.
class FavoritesController extends AsyncNotifier<List<Product>> {
  @override
  Future<List<Product>> build() async {
    final user = ref.watch(authControllerProvider).value;
    if (user == null) return const [];
    return _fetch();
  }

  Future<List<Product>> _fetch() async {
    final dio = ref.read(dioProvider);
    try {
      final res = await dio.get('/favorites');
      return ((res.data as Map<String, dynamic>)['data'] as List)
          .whereType<Map<String, dynamic>>()
          .map(Product.fromJson)
          .toList();
    } catch (e) {
      throw toApiException(e);
    }
  }

  Future<void> toggle(String productId) async {
    final dio = ref.read(dioProvider);
    final isFav = (state.value ?? const []).any((p) => p.id == productId);
    try {
      if (isFav) {
        await dio.delete('/favorites/$productId');
      } else {
        await dio.post('/favorites', data: {'productId': productId});
      }
    } catch (e) {
      throw toApiException(e);
    }
    state = AsyncData(await _fetch());
  }
}

final favoritesControllerProvider =
    AsyncNotifierProvider<FavoritesController, List<Product>>(FavoritesController.new);

final favoriteIdsProvider = Provider<Set<String>>((ref) {
  final list = ref.watch(favoritesControllerProvider).value ?? const [];
  return {for (final p in list) p.id};
});

/// Shared UI action: prompts sign-in when needed, surfaces errors as snackbars.
Future<void> toggleFavorite(BuildContext context, WidgetRef ref, String productId) async {
  if (ref.read(authControllerProvider).value == null) {
    context.push('/login');
    return;
  }
  try {
    await ref.read(favoritesControllerProvider.notifier).toggle(productId);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(toApiException(e).message)));
    }
  }
}
