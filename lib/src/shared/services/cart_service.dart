import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cart_item.dart';
import '../models/product.dart';

class CartController extends StateNotifier<List<CartItem>> {
  CartController() : super([]) {
    _load();
  }

  static const _key = 'cart_items';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    final list = (jsonDecode(raw) as List)
        .map((e) => CartItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    state = list;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(state.map((e) => e.toMap()).toList()),
    );
  }

  double get subtotal => state.fold(0, (sum, i) => sum + i.lineTotal);
  int get itemCount => state.fold(0, (sum, i) => sum + i.quantity);

  /// Add a product (optionally a specific weight tier) to the cart. Variants
  /// of the same product at different weights are tracked as separate lines.
  Future<void> add(
    Product product, {
    int qty = 1,
    WeightTier? tier,
  }) async {
    final newItem = CartItem.fromProduct(
      product,
      quantity: qty,
      tier: tier,
    );
    final idx = state.indexWhere((i) => i.lineKey == newItem.lineKey);
    if (idx >= 0) {
      final updated = [...state];
      updated[idx] = updated[idx].copyWith(
        quantity: updated[idx].quantity + qty,
      );
      state = updated;
    } else {
      state = [...state, newItem];
    }
    await _persist();
  }

  Future<void> setQuantity(String lineKey, int qty) async {
    if (qty <= 0) {
      await remove(lineKey);
      return;
    }
    state = [
      for (final i in state)
        if (i.lineKey == lineKey) i.copyWith(quantity: qty) else i,
    ];
    await _persist();
  }

  Future<void> remove(String lineKey) async {
    state = state.where((i) => i.lineKey != lineKey).toList();
    await _persist();
  }

  Future<void> clear() async {
    state = [];
    await _persist();
  }
}

final cartProvider =
    StateNotifierProvider<CartController, List<CartItem>>((ref) {
  return CartController();
});
