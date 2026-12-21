import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/profile_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/cart/cart_screen.dart';
import '../features/catalog/home_screen.dart';
import '../features/catalog/product_detail_screen.dart';
import '../features/catalog/product_list_screen.dart';
import '../features/diy/designer_screen.dart';
import '../features/diy/diy_screen.dart';
import '../features/diy/new_design_screen.dart';
import '../features/favorites/favorites_screen.dart';
import '../features/orders/checkout_screen.dart';
import '../features/orders/orders_screen.dart';
import '../features/shell/shell_screen.dart';

/// Routes that require a signed-in user (mirrors the web PrivateRoute set).
const _protectedPrefixes = ['/cart', '/favorites', '/diy', '/checkout', '/orders'];

final routerProvider = Provider<GoRouter>((ref) {
  // Re-evaluate redirects when auth state changes, without rebuilding the router.
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      if (auth.isLoading) return null;
      final signedIn = auth.value != null;
      final path = state.uri.path;
      final needsAuth = _protectedPrefixes.any(path.startsWith);
      if (needsAuth && !signedIn) {
        return '/login?from=${Uri.encodeComponent(state.uri.toString())}';
      }
      return null;
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellScreen(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/products', builder: (_, _) => const ProductListScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/diy', builder: (_, _) => const DiyScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
          ]),
        ],
      ),
      GoRoute(
        path: '/products/:id',
        builder: (_, s) => ProductDetailScreen(productId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/favorites', builder: (_, _) => const FavoritesScreen()),
      GoRoute(
        path: '/login',
        builder: (_, s) => LoginScreen(returnTo: s.uri.queryParameters['from']),
      ),
      GoRoute(path: '/diy/new', builder: (_, _) => const NewDesignScreen()),
      GoRoute(
        path: '/diy/design/:id',
        builder: (_, s) => DesignerScreen(projectId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/checkout', builder: (_, _) => const CheckoutScreen()),
      GoRoute(path: '/orders', builder: (_, _) => const OrdersScreen()),
      GoRoute(
        path: '/orders/placed/:shortId',
        builder: (_, s) => OrderPlacedScreen(shortId: s.pathParameters['shortId']!),
      ),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
    ],
  );
});
