import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../../core/logging/app_logger.dart';
import '../models/cart_item.dart';
import '../models/delivery.dart';

/// Result returned to checkout after a Stripe payment attempt.
class StripeChargeResult {
  StripeChargeResult({required this.success, this.paymentIntentId, this.error});
  final bool success;
  final String? paymentIntentId;
  final String? error;
}

class StripeService {
  StripeService(this._functions);
  final FirebaseFunctions _functions;

  bool _publishableInitialised = false;

  /// Sets the publishable key on Stripe's SDK. Called once before the first
  /// PaymentSheet is shown. Safe to call multiple times — only the first
  /// call actually does anything.
  Future<void> ensureInit(String publishableKey) async {
    if (_publishableInitialised) return;
    if (publishableKey.isEmpty) {
      throw StateError(
        'Stripe is enabled in admin settings but no publishable key was set. '
        'Add it under Admin → Payments.',
      );
    }
    // Cheap sanity check — Stripe keys always start with pk_test_ or pk_live_.
    if (!publishableKey.startsWith('pk_test_') &&
        !publishableKey.startsWith('pk_live_')) {
      throw StateError(
        'The Stripe publishable key looks wrong (must start with pk_test_ '
        'or pk_live_). Check Admin → Payments.',
      );
    }
    AppLogger.info('stripe.ensureInit.start');
    Stripe.publishableKey = publishableKey;
    // applySettings has been known to hang on iOS when the platform plugin
    // isn't ready. Add a watchdog so we surface a real error instead of an
    // endless loader.
    await Stripe.instance.applySettings().timeout(
      const Duration(seconds: 15),
      onTimeout: () => throw StateError(
        'Stripe SDK initialization timed out. Stop and re-run the app '
        '(hot reload doesn\'t reload native plugins).',
      ),
    );
    _publishableInitialised = true;
    AppLogger.info('stripe.ensureInit.done');
  }

  /// Calls the `createPaymentIntent` Cloud Function, then displays Stripe's
  /// PaymentSheet. Returns success/failure so the caller can decide whether
  /// to actually place the order.
  Future<StripeChargeResult> chargeCart({
    required List<CartItem> items,
    required DeliveryOption deliveryOption,
    required String publishableKey,
    double? distanceKm,
  }) async {
    try {
      AppLogger.info('stripe.chargeCart.start', data: {
        'option': deliveryOption.name,
        'items': items.length,
        'distanceKm': distanceKm,
      });

      await ensureInit(publishableKey);

      // Cloud Function call — wrap in a real timeout so a stuck network or
      // a misconfigured callable surface as an error instead of a spinner.
      AppLogger.info('stripe.callFunction.start');
      final callable = _functions.httpsCallable(
        'createPaymentIntent',
        options: HttpsCallableOptions(
          timeout: const Duration(seconds: 25),
        ),
      );
      final res = await callable.call<Map<String, dynamic>>({
        'items': items
            .map((i) => {
                  'productId': i.productId,
                  'price': i.price,
                  'quantity': i.quantity,
                })
            .toList(),
        'deliveryOption': deliveryOption.name,
        'distanceKm': ?distanceKm,
      });
      AppLogger.info('stripe.callFunction.done');

      final data = Map<String, dynamic>.from(res.data);

      final clientSecret = data['clientSecret'] as String?;
      final paymentIntentId = data['paymentIntentId'] as String?;
      final ephemeralKey = data['ephemeralKey'] as String?;
      final customerId = data['customerId'] as String?;

      if (clientSecret == null) {
        return StripeChargeResult(
          success: false,
          error: 'Missing client secret from server.',
        );
      }

      AppLogger.info('stripe.initPaymentSheet.start');
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          customerEphemeralKeySecret: ephemeralKey,
          customerId: customerId,
          // Plain ASCII — special chars (& é …) have been known to hang
          // presentPaymentSheet on iOS 17+ in flutter_stripe 11.x.
          merchantDisplayName: 'Krishna Sweets',
          style: ThemeMode.light,
          allowsDelayedPaymentMethods: false,
        ),
      );
      AppLogger.info('stripe.initPaymentSheet.done');

      // Yield one frame so iOS can finish whatever transition the
      // "Pay" button kicked off (SnackBars, button state changes).
      // Calling presentPaymentSheet while iOS is still animating is one of
      // the documented causes of a silent hang.
      await Future<void>.delayed(const Duration(milliseconds: 60));

      AppLogger.info('stripe.presentPaymentSheet.start');
      await Stripe.instance.presentPaymentSheet().timeout(
        const Duration(minutes: 5),
        onTimeout: () => throw StateError(
          'PaymentSheet did not respond. iOS may have failed to present '
          'the sheet — try restarting the app.',
        ),
      );
      AppLogger.info('stripe.presentPaymentSheet.done');

      return StripeChargeResult(
        success: true,
        paymentIntentId: paymentIntentId,
      );
    } on FirebaseFunctionsException catch (e, s) {
      AppLogger.error('stripe.callFunction.firebase',
          error: e,
          stack: s,
          context: {'code': e.code, 'message': e.message, 'details': e.details});
      return StripeChargeResult(
        success: false,
        error: 'Server error (${e.code}): ${e.message ?? "unknown"}',
      );
    } on StripeException catch (e, s) {
      AppLogger.error('stripe.presentPaymentSheet',
          error: e, stack: s, context: {'code': e.error.code.name});
      // User cancellation isn't an "error" worth flashing.
      if (e.error.code == FailureCode.Canceled) {
        return StripeChargeResult(success: false, error: 'cancelled');
      }
      return StripeChargeResult(
        success: false,
        error: e.error.localizedMessage ?? e.error.message,
      );
    } catch (e, s) {
      AppLogger.error('stripe.chargeCart', error: e, stack: s);
      return StripeChargeResult(success: false, error: e.toString());
    }
  }
}

final stripeServiceProvider = Provider<StripeService>((ref) {
  return StripeService(FirebaseFunctions.instanceFor(region: 'us-central1'));
});
