import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WishlistController extends StateNotifier<Set<String>> {
  WishlistController() : super(<String>{}) {
    _load();
  }

  static const _key = 'wishlist_ids';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = (prefs.getStringList(_key) ?? const []).toSet();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, state.toList());
  }

  bool contains(String productId) => state.contains(productId);

  Future<void> toggle(String productId) async {
    final next = {...state};
    if (!next.add(productId)) {
      next.remove(productId);
    }
    state = next;
    await _persist();
  }

  Future<void> remove(String productId) async {
    state = {...state}..remove(productId);
    await _persist();
  }
}

final wishlistProvider =
    StateNotifierProvider<WishlistController, Set<String>>((ref) {
  return WishlistController();
});
