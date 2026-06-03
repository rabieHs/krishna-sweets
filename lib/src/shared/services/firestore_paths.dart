class FirestorePaths {
  FirestorePaths._();

  static String users() => 'users';
  static String user(String uid) => 'users/$uid';
  static String addresses(String uid) => 'users/$uid/addresses';
  static String cart(String uid) => 'users/$uid/cart';

  static String categories() => 'categories';
  static String products() => 'products';
  static String product(String id) => 'products/$id';
  static String reviews(String productId) => 'products/$productId/reviews';

  static String orders() => 'orders';
  static String banners() => 'banners';
  static String config() => 'config/app';
  static String contactConfig() => 'config/contact';
  static String deliveryConfig() => 'config/delivery';
  static String paymentsConfig() => 'config/payments';
  static String splashConfig() => 'config/splash';
  static String qrConfig() => 'config/qr';
  static String adminNotifications() => 'admin_notifications';
}
