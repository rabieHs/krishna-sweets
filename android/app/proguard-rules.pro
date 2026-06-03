# ─── flutter_stripe ──────────────────────────────────────────────────────
# Stripe's optional push-provisioning module (virtual card → Apple/Google
# Wallet) is referenced by the React Native bridge that flutter_stripe
# wraps, but we never use it and don't add the dependency. R8 sees the
# dangling references and refuses to shrink the APK. Tell it that's fine.
-dontwarn com.stripe.android.pushProvisioning.**
-keep class com.stripe.android.pushProvisioning.** { *; }

# Stripe core SDK occasionally relies on reflection for model classes.
# Keep them so they survive R8.
-keep class com.stripe.android.** { *; }
-keep class com.reactnativestripesdk.** { *; }
