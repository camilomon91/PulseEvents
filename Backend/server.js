const http = require("http");
const Stripe = require("stripe");
require("dotenv").config();

const stripePublishableKey = process.env.STRIPE_PUBLISHABLE_KEY;
if (!stripePublishableKey) {
    console.warn("Missing STRIPE_PUBLISHABLE_KEY in env. The app can still provide it from Info.plist.");
}

const server = http.createServer(async (req, res) => {
    if (req.method !== "POST" || (req.url !== "/create-payment-intent" && req.url !== "/verify-payment")) {
        res.writeHead(404);
        res.end();
        return;
    }

    let body = "";
    req.on("data", chunk => {
        body += chunk.toString();
    });

    req.on("end", async () => {
        try {
            const payload = JSON.parse(body || "{}");
            const { orderId, amount, currency, paymentIntentId, secretKey } = payload;

            const resolvedSecret = secretKey || process.env.STRIPE_SECRET_KEY;
            if (!resolvedSecret) {
                res.writeHead(400, { "Content-Type": "application/json" });
                res.end(JSON.stringify({ error: "Missing STRIPE secret key (env or request body)." }));
                return;
            }

            const stripe = new Stripe(resolvedSecret, { apiVersion: "2024-06-20" });
            if (req.url === "/create-payment-intent") {
                if (!orderId || !amount || !currency) {
                    res.writeHead(400, { "Content-Type": "application/json" });
                    res.end(JSON.stringify({ error: "Missing orderId, amount, or currency" }));
                    return;
                }

                const intent = await stripe.paymentIntents.create({
                    amount,
                    currency,
                    metadata: { orderId }
                }, {
                    idempotencyKey: `order_${orderId}`
                });

                res.writeHead(200, { "Content-Type": "application/json" });
                res.end(
                    JSON.stringify({
                        paymentIntentClientSecret: intent.client_secret,
                        paymentIntentId: intent.id,
                        publishableKey: stripePublishableKey || ""
                    })
                );
                return;
            }

            if (!orderId) {
                res.writeHead(400, { "Content-Type": "application/json" });
                res.end(JSON.stringify({ error: "Missing orderId." }));
                return;
            }

            let latest = null;
            if (paymentIntentId) {
                latest = await stripe.paymentIntents.retrieve(paymentIntentId);
            } else {
                try {
                    const search = await stripe.paymentIntents.search({
                        query: `metadata['orderId']:'${orderId}'`,
                        limit: 1
                    });
                    latest = search.data[0] || null;
                } catch (_) {
                    const list = await stripe.paymentIntents.list({ limit: 100 });
                    latest = list.data.find((intent) => intent.metadata?.orderId === orderId) || null;
                }
            }
            const status = latest?.status ?? "not_found";
            const paid = status === "succeeded";

            res.writeHead(200, { "Content-Type": "application/json" });
            res.end(JSON.stringify({
                paid,
                status,
                paymentIntentId: latest?.id ?? null
            }));
        } catch (error) {
            res.writeHead(500, { "Content-Type": "application/json" });
            res.end(JSON.stringify({ error: error.message }));
        }
    });
});

server.listen(4242, () => {
    console.log("Stripe dev server running at http://localhost:4242");
});
