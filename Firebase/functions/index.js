const admin = require("firebase-admin");
const { onRequest } = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");
const Stripe = require("stripe");

admin.initializeApp();
const db = admin.database();

function getStripeClient() {
  const secret = process.env.STRIPE_SECRET_KEY;
  if (!secret) {
    throw new Error("Missing STRIPE_SECRET_KEY");
  }
  return new Stripe(secret, { apiVersion: "2024-06-20" });
}

async function requireAuth(req) {
  const header = req.headers.authorization || "";
  if (!header.startsWith("Bearer ")) {
    throw new Error("Missing bearer token");
  }
  const token = header.slice("Bearer ".length);
  return admin.auth().verifyIdToken(token);
}

exports.createPaymentIntent = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  try {
    const identity = await requireAuth(req);
    const stripe = getStripeClient();
    const publishableKey = process.env.STRIPE_PUBLISHABLE_KEY;
    if (!publishableKey) {
      throw new Error("Missing STRIPE_PUBLISHABLE_KEY");
    }

    const { orderId, amount, currency } = req.body || {};
    if (!orderId) {
      res.status(400).json({ error: "Missing orderId" });
      return;
    }

    const orderSnap = await db.ref(`orders/${orderId}`).get();
    if (!orderSnap.exists()) {
      res.status(404).json({ error: "Order not found" });
      return;
    }
    const order = orderSnap.val();
    if (order.buyerId !== identity.uid) {
      res.status(403).json({ error: "Unauthorized order access" });
      return;
    }
    if (["canceled", "failed", "refunded"].includes(order.status)) {
      res.status(409).json({ error: `Order is not payable from status: ${order.status}` });
      return;
    }

    const expectedAmount = Number(order.totalCents || 0);
    const expectedCurrency = String(order.currencyCode || "usd").toLowerCase();
    if (!Number.isInteger(expectedAmount) || expectedAmount <= 0) {
      res.status(400).json({ error: "Invalid order total" });
      return;
    }

    if ((amount && Number(amount) !== expectedAmount) || (currency && String(currency).toLowerCase() !== expectedCurrency)) {
      res.status(400).json({ error: "Order amount/currency mismatch" });
      return;
    }

    const intent = await stripe.paymentIntents.create({
      amount: expectedAmount,
      currency: expectedCurrency,
      metadata: {
        orderId,
        buyerId: identity.uid,
      },
      automatic_payment_methods: { enabled: true },
    }, {
      idempotencyKey: `order_${orderId}`,
    });

    await db.ref(`orders/${orderId}`).update({
      paymentIntentId: intent.id,
      status: "payment_pending",
      updatedAt: Date.now(),
    });

    res.status(200).json({
      paymentIntentClientSecret: intent.client_secret,
      paymentIntentId: intent.id,
      publishableKey,
    });
  } catch (error) {
    logger.error("createPaymentIntent failed", error);
    res.status(500).json({ error: error.message });
  }
});

exports.verifyPayment = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  try {
    const identity = await requireAuth(req);
    const stripe = getStripeClient();
    const { orderId, paymentIntentId } = req.body || {};
    if (!orderId) {
      res.status(400).json({ error: "Missing orderId" });
      return;
    }

    const orderSnap = await db.ref(`orders/${orderId}`).get();
    if (!orderSnap.exists()) {
      res.status(404).json({ error: "Order not found" });
      return;
    }
    const order = orderSnap.val();
    if (order.buyerId !== identity.uid) {
      res.status(403).json({ error: "Unauthorized order access" });
      return;
    }
    const resolvedPaymentIntentId = paymentIntentId || order.paymentIntentId;
    if (!resolvedPaymentIntentId) {
      res.status(200).json({ paid: false, status: "not_found", paymentIntentId: null });
      return;
    }

    const intent = await stripe.paymentIntents.retrieve(resolvedPaymentIntentId);
    const paid = intent.status === "succeeded";

    if (paid && order.status !== "confirmed" && order.status !== "processing") {
      await db.ref(`orders/${orderId}`).update({
        status: "payment_pending",
        updatedAt: Date.now(),
      });
    }
    if (intent.status === "canceled" || intent.status === "requires_payment_method") {
      await db.ref(`orders/${orderId}`).update({
        status: "failed",
        updatedAt: Date.now(),
      });
    }

    res.status(200).json({
      paid,
      status: intent.status,
      paymentIntentId: intent.id,
    });
  } catch (error) {
    logger.error("verifyPayment failed", error);
    res.status(500).json({ error: error.message });
  }
});

exports.stripeWebhook = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).send("Method not allowed");
    return;
  }

  try {
    const stripe = getStripeClient();
    const webhookSecret = process.env.STRIPE_WEBHOOK_SECRET;
    if (!webhookSecret) {
      throw new Error("Missing STRIPE_WEBHOOK_SECRET");
    }
    const signature = req.headers["stripe-signature"];
    const event = stripe.webhooks.constructEvent(req.rawBody, signature, webhookSecret);

    if (event.type === "payment_intent.succeeded") {
      const paymentIntent = event.data.object;
      const orderId = paymentIntent.metadata.orderId;
      if (orderId) {
        await db.ref(`orders/${orderId}`).update({
          status: "payment_pending",
          updatedAt: Date.now(),
        });
      }
    }

    if (event.type === "payment_intent.payment_failed") {
      const paymentIntent = event.data.object;
      const orderId = paymentIntent.metadata.orderId;
      if (orderId) {
        await db.ref(`orders/${orderId}`).update({
          status: "failed",
          updatedAt: Date.now(),
        });
      }
    }

    res.status(200).send("ok");
  } catch (error) {
    logger.error("stripeWebhook failed", error);
    res.status(400).send(error.message);
  }
});

exports.validateTicket = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  try {
    const identity = await requireAuth(req);
    const { ticketCode } = req.body || {};
    if (!ticketCode) {
      res.status(400).json({ error: "Missing ticketCode" });
      return;
    }

    const ticketsSnap = await db.ref("tickets").orderByChild("code").equalTo(ticketCode).get();
    if (!ticketsSnap.exists()) {
      res.status(404).json({ valid: false, reason: "Ticket not found" });
      return;
    }

    const [ticketId, ticket] = Object.entries(ticketsSnap.val())[0];
    if (ticket.sellerId !== identity.uid) {
      res.status(403).json({ valid: false, reason: "Unauthorized seller" });
      return;
    }
    if (ticket.status !== "active") {
      res.status(409).json({ valid: false, reason: "Ticket already used or disabled" });
      return;
    }

    await db.ref(`tickets/${ticketId}`).update({
      status: "disabled",
      disabledAt: Date.now(),
      updatedAt: Date.now(),
    });

    res.status(200).json({ valid: true, ticketId });
  } catch (error) {
    logger.error("validateTicket failed", error);
    res.status(500).json({ valid: false, reason: error.message });
  }
});
