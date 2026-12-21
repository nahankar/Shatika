import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import 'cart_models.dart';
import 'cart_repository.dart';

/// Server-backed cart (stored on the User document). Every mutation refetches,
/// because the write endpoints return only a message, not the cart.
class CartController extends AsyncNotifier<List<CartItem>> {
  @override
  Future<List<CartItem>> build() async {
    final user = ref.watch(authControllerProvider).value;
    if (user == null) return const [];
    return ref.read(cartRepositoryProvider).items();
  }

  Future<void> _mutate(Future<void> Function(CartRepository r) op) async {
    final repo = ref.read(cartRepositoryProvider);
    await op(repo);
    state = AsyncData(await repo.items());
  }

  Future<void> add(String productId, int qty) => _mutate((r) => r.add(productId, qty));
  Future<void> setQuantity(String itemId, int qty) =>
      _mutate((r) => r.update(itemId, qty));
  Future<void> remove(String itemId) => _mutate((r) => r.remove(itemId));
  Future<void> clear() => _mutate((r) => r.clear());
}

final cartControllerProvider =
    AsyncNotifierProvider<CartController, List<CartItem>>(CartController.new);

final cartCountProvider = Provider<int>((ref) {
  final items = ref.watch(cartControllerProvider).value ?? const [];
  return items.fold<int>(0, (sum, i) => sum + i.quantity);
});
