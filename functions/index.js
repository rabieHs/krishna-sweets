/**
 * Cloud Functions for Krishna Sweets & Snacks
 *
 *  1. notifyAdminsOnNewOrder — push to admins when a new order doc lands
 *  2. createPaymentIntent    — server-side Stripe PaymentIntent creation
 *                              (called by the client via Firebase Callable)
 *
 * Stripe secret key:
 *   Stored on Firestore doc `config/payments.stripeSecretKey`. The admin
 *   pastes it from the Stripe dashboard via the in-app Admin → Payments
 *   screen and can rotate it without redeploying functions.
 */

const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { setGlobalOptions } = require("firebase-functions");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");

admin.initializeApp();

// Cap concurrency so a flash sale can't blow up our Cloud Functions bill.
setGlobalOptions({ maxInstances: 10, region: "us-central1" });

// ─── Push notifications ─────────────────────────────────────────────────
exports.notifyAdminsOnNewOrder = onDocumentCreated(
  "admin_notifications/{notifId}",
  async (event) => {
    const snap = event.data;
    if (!snap) {
      logger.warn("notifyAdminsOnNewOrder: no snapshot");
      return;
    }

    const data = snap.data() || {};
    const type = data.type || "new_order";
    const orderId = data.orderId || "";
    const customer = data.customerName || "A customer";
    const total = typeof data.total === "number" ? data.total : 0;
    const itemCount = typeof data.itemCount === "number" ? data.itemCount : 0;

    if (type !== "new_order") {
      logger.info("notifyAdminsOnNewOrder: skipping unknown type", { type });
      return;
    }

    const title = "New order received";
    const body =
      `${customer} · ${itemCount} item${itemCount === 1 ? "" : "s"} · ` +
      `€ ${total.toFixed(2)}`;

    const message = {
      topic: "admins",
      notification: { title, body },
      data: {
        type,
        orderId,
        click_action: "FLUTTER_NOTIFICATION_CLICK",
        route: orderId ? `/order/${orderId}` : "/admin/orders",
      },
      android: {
        priority: "high",
        notification: { channelId: "krishna_orders", sound: "default" },
      },
      apns: {
        payload: { aps: { sound: "default", badge: 1 } },
      },
    };

    try {
      const response = await admin.messaging().send(message);
      logger.info("notifyAdminsOnNewOrder: sent", { orderId, messageId: response });
      await snap.ref.update({
        delivered: true,
        deliveredAt: admin.firestore.FieldValue.serverTimestamp(),
        messageId: response,
      });
    } catch (err) {
      logger.error("notifyAdminsOnNewOrder: send failed", {
        orderId,
        error: err.message,
      });
      await snap.ref.update({
        delivered: false,
        deliveryError: err.message || String(err),
      });
    }
  }
);

// ─── Stripe PaymentIntent creation ──────────────────────────────────────
//
// The client computes the grand total on its side (subtotal + delivery + VAT)
// for display, but we MUST NOT trust that number on the server — it's the
// user's device. We re-compute the amount here from the cart items the
// client sent + the admin-set delivery config + VAT rate in Firestore.
exports.createPaymentIntent = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "You must be signed in.");
  }

  const db = admin.firestore();

  // Pull Stripe secret + delivery config in parallel.
  const [paymentsSnap, deliverySnap] = await Promise.all([
    db.doc("config/payments").get(),
    db.doc("config/delivery").get(),
  ]);

  const payments = paymentsSnap.data() || {};
  const stripeSecret = payments.stripeSecretKey;
  if (!stripeSecret) {
    throw new HttpsError(
      "failed-precondition",
      "Stripe secret key is not configured.",
    );
  }
  const stripe = require("stripe")(stripeSecret);

  const delivery = deliverySnap.data() || {};
  const standardPrice = Number(delivery.standardPrice ?? 5);
  const expressPrice = Number(delivery.expressPrice ?? 8);
  const homeFreeRadiusKm = Number(delivery.homeFreeRadiusKm ?? 25);
  const homeBracketKm = Number(delivery.homeBracketKm ?? 10);
  const homePerBracketPrice = Number(delivery.homePerBracketPrice ?? 5);
  const vatRate = Number(delivery.vatRate ?? 0.055);

  const data = request.data || {};
  const items = Array.isArray(data.items) ? data.items : [];
  const allowedOptions = new Set(["standard", "express", "home"]);
  const deliveryOption = allowedOptions.has(data.deliveryOption)
    ? data.deliveryOption
    : "standard";

  let deliveryFee;
  if (deliveryOption === "standard") {
    deliveryFee = standardPrice;
  } else if (deliveryOption === "express") {
    deliveryFee = expressPrice;
  } else {
    // Home Delivery — distance-based.
    const distanceKm = Number(data.distanceKm ?? NaN);
    if (!isFinite(distanceKm) || distanceKm < 0) {
      throw new HttpsError(
        "invalid-argument",
        "Home Delivery requires a valid distance.",
      );
    }
    if (distanceKm <= homeFreeRadiusKm) {
      deliveryFee = 0;
    } else {
      const extra = distanceKm - homeFreeRadiusKm;
      const brackets = Math.ceil(extra / homeBracketKm);
      deliveryFee = brackets * homePerBracketPrice;
    }
  }

  if (items.length === 0) {
    throw new HttpsError("invalid-argument", "Cart is empty.");
  }

  // Recompute subtotal from the cart items the client sent.
  let subtotal = 0;
  for (const it of items) {
    const price = Number(it.price ?? 0);
    const qty = Number(it.quantity ?? 0);
    if (!isFinite(price) || price < 0 || !isFinite(qty) || qty <= 0) {
      throw new HttpsError("invalid-argument", "Invalid cart item.");
    }
    subtotal += price * qty;
  }

  const taxable = subtotal + deliveryFee;
  const vatAmount = taxable * vatRate;
  const total = taxable + vatAmount;

  if (total < 0.5) {
    // Stripe rejects amounts under 0.50 EUR.
    throw new HttpsError("invalid-argument", "Order total is too small.");
  }

  const amountInCents = Math.round(total * 100);

  try {
    const customer = await stripe.customers.create({
      metadata: { firebaseUid: request.auth.uid },
    });
    const ephemeralKey = await stripe.ephemeralKeys.create(
      { customer: customer.id },
      { apiVersion: "2024-06-20" },
    );
    const intent = await stripe.paymentIntents.create({
      amount: amountInCents,
      currency: "eur",
      customer: customer.id,
      // Card only — automatic_payment_methods would enable Apple Pay /
      // Google Pay too, which require merchant identifiers we haven't
      // set up, and cause the iOS PaymentSheet to silently fail to
      // present.
      payment_method_types: ["card"],
      metadata: {
        firebaseUid: request.auth.uid,
        deliveryOption,
      },
    });

    return {
      clientSecret: intent.client_secret,
      paymentIntentId: intent.id,
      ephemeralKey: ephemeralKey.secret,
      customerId: customer.id,
      amount: amountInCents,
      currency: "eur",
    };
  } catch (err) {
    logger.error("createPaymentIntent: stripe failed", {
      error: err.message,
      type: err.type,
    });
    throw new HttpsError("internal", err.message || "Stripe error");
  }
});

// ─── Refund / cancel order ──────────────────────────────────────────────
//
// Called by the admin when they approve a customer's cancellation request.
// Issues a Stripe refund (only when the order was paid by card) and
// transitions the order to `cancelled` + `payment_status: refunded`. For
// cash orders it just updates the status.
exports.refundOrder = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required.");
  }

  const data = request.data || {};
  const orderId = data.orderId;
  if (!orderId || typeof orderId !== "string") {
    throw new HttpsError("invalid-argument", "Missing orderId.");
  }

  const db = admin.firestore();

  // Caller must be admin.
  const callerSnap = await db.doc(`users/${request.auth.uid}`).get();
  const callerData = callerSnap.data() || {};
  if (callerData.role !== "admin") {
    throw new HttpsError("permission-denied", "Admins only.");
  }

  const orderRef = db.collection("orders").doc(orderId);
  const orderSnap = await orderRef.get();
  if (!orderSnap.exists) {
    throw new HttpsError("not-found", "Order not found.");
  }
  const order = orderSnap.data() || {};

  const paymentMethod = order.paymentMethod || "cashOnDelivery";
  const paymentStatus = order.payment_status || "pending";
  const paymentIntentId = order.paymentIntentId;

  // Stripe path — only when this was a successful card payment.
  let refundId = null;
  if (paymentMethod === "card") {
    if (!paymentIntentId) {
      throw new HttpsError(
        "failed-precondition",
        "Card order has no paymentIntentId — cannot refund.",
      );
    }
    if (paymentStatus !== "paid") {
      // Defensive: don't refund a card order that never actually charged.
      logger.warn("refundOrder: skipping Stripe refund, status not paid", {
        orderId,
        paymentStatus,
      });
    } else {
      // Pull Stripe secret from config/payments (same source as
      // createPaymentIntent above).
      const cfgDoc = await db.doc("config/payments").get();
      const cfg = cfgDoc.data() || {};
      const stripeSecret = cfg.stripeSecretKey;
      if (!stripeSecret) {
        throw new HttpsError(
          "failed-precondition",
          "Stripe secret key is not configured.",
        );
      }
      const stripe = require("stripe")(stripeSecret);
      try {
        const refund = await stripe.refunds.create({
          payment_intent: paymentIntentId,
          metadata: {
            orderId,
            requestedBy: request.auth.uid,
          },
        });
        refundId = refund.id;
        logger.info("refundOrder: Stripe refund issued", {
          orderId,
          refundId,
        });
      } catch (err) {
        logger.error("refundOrder: stripe refund failed", {
          orderId,
          error: err.message,
          type: err.type,
        });
        throw new HttpsError(
          "internal",
          `Stripe refund failed: ${err.message || err}`,
        );
      }
    }
  }

  // Update order in one write — even for cash orders we mark cancelled.
  await orderRef.update({
    status: "cancelled",
    statusBeforeCancellationRequest:
        admin.firestore.FieldValue.delete(),
    cancellationDeclineReason: admin.firestore.FieldValue.delete(),
    payment_status: paymentMethod === "card" && paymentStatus === "paid"
      ? "refunded"
      : paymentStatus,
    refundId: refundId || admin.firestore.FieldValue.delete(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  return {
    refundId,
    status: "cancelled",
  };
});
