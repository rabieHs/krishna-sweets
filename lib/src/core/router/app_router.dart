import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/account/presentation/account_screen.dart';
import '../../features/account/presentation/address_edit_screen.dart';
import '../../features/account/presentation/addresses_screen.dart';
import '../../features/account/presentation/wishlist_screen.dart';
import '../../features/admin/presentation/admin_banners_screen.dart';
import '../../features/admin/presentation/admin_categories_screen.dart';
import '../../features/admin/presentation/admin_contact_info_screen.dart';
import '../../features/admin/presentation/admin_dashboard_screen.dart';
import '../../features/admin/presentation/admin_delivery_screen.dart';
import '../../features/admin/presentation/admin_payments_screen.dart';
import '../../features/admin/presentation/admin_qr_screen.dart';
import '../../features/admin/presentation/admin_splash_screen.dart';
import '../../features/admin/presentation/admin_orders_screen.dart';
import '../../features/admin/presentation/admin_product_edit_screen.dart';
import '../../features/admin/presentation/admin_products_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/cart/presentation/cart_screen.dart';
import '../../features/cart/presentation/checkout_screen.dart';
import '../../features/cart/presentation/offers_screen.dart';
import '../../features/cart/presentation/order_detail_screen.dart';
import '../../features/cart/presentation/orders_screen.dart';
import '../../features/contact/presentation/contact_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/product/presentation/product_detail_screen.dart';
import '../../features/product/presentation/product_list_screen.dart';
import '../../features/product/presentation/reviews_screen.dart';
import '../../features/product/presentation/search_screen.dart';
import '../../features/shop/presentation/shop_screen.dart';
import '../../shared/models/address.dart';
import '../../shared/models/product.dart';
import '../../shared/widgets/main_scaffold.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
      GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
      GoRoute(path: '/checkout', builder: (_, _) => const CheckoutScreen()),
      GoRoute(path: '/orders', builder: (_, _) => const OrdersScreen()),
      GoRoute(path: '/wishlist', builder: (_, _) => const WishlistScreen()),
      GoRoute(
        path: '/addresses',
        builder: (_, _) => const AddressesScreen(),
      ),
      GoRoute(
        path: '/addresses/new',
        builder: (_, _) => const AddressEditScreen(),
      ),
      GoRoute(
        path: '/addresses/edit',
        builder: (_, state) => AddressEditScreen(
          initial: state.extra as DeliveryAddress?,
        ),
      ),
      GoRoute(
        path: '/order/:id',
        builder: (_, state) => OrderDetailScreen(
          orderId: state.pathParameters['id']!,
          justPlaced: state.uri.queryParameters['placed'] == '1',
        ),
      ),
      GoRoute(
        path: '/product/:id',
        builder: (_, state) => ProductDetailScreen(
          productId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/product/:id/reviews',
        builder: (_, state) => ReviewsScreen(
          productId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/category/:id',
        builder: (_, state) => ProductListScreen(
          categoryId: state.pathParameters['id']!,
        ),
      ),

      // Admin area (protected by AdminGuard inside each screen)
      GoRoute(
        path: '/admin',
        builder: (_, _) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/admin/products',
        builder: (_, _) => const AdminProductsScreen(),
      ),
      GoRoute(
        path: '/admin/products/new',
        builder: (_, _) => const AdminProductEditScreen(),
      ),
      GoRoute(
        path: '/admin/products/edit',
        builder: (_, state) => AdminProductEditScreen(
          initial: state.extra as Product?,
        ),
      ),
      GoRoute(
        path: '/admin/categories',
        builder: (_, _) => const AdminCategoriesScreen(),
      ),
      GoRoute(
        path: '/admin/banners',
        builder: (_, _) => const AdminBannersScreen(),
      ),
      GoRoute(
        path: '/admin/contact',
        builder: (_, _) => const AdminContactInfoScreen(),
      ),
      GoRoute(
        path: '/admin/delivery',
        builder: (_, _) => const AdminDeliveryScreen(),
      ),
      GoRoute(
        path: '/admin/payments',
        builder: (_, _) => const AdminPaymentsScreen(),
      ),
      GoRoute(
        path: '/admin/splash',
        builder: (_, _) => const AdminSplashScreen(),
      ),
      GoRoute(
        path: '/admin/qr',
        builder: (_, _) => const AdminQrScreen(),
      ),
      GoRoute(
        path: '/admin/orders',
        builder: (_, _) => const AdminOrdersScreen(),
      ),

      GoRoute(path: '/contact', builder: (_, _) => const ContactScreen()),
      ShellRoute(
        builder: (context, state, child) => MainScaffold(
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          GoRoute(path: '/shop', builder: (_, _) => const ShopScreen()),
          GoRoute(path: '/offers', builder: (_, _) => const OffersScreen()),
          GoRoute(path: '/account', builder: (_, _) => const AccountScreen()),
        ],
      ),
    ],
    errorBuilder: (_, state) =>
        Scaffold(body: Center(child: Text('Not found: ${state.uri}'))),
  );
});
