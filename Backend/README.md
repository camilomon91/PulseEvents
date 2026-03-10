#Stripe Backend

## Setup
1. Install Node.
2. From this folder:
   - `npm install`
3. Create a `.env` file and add:
   - `STRIPE_PUBLISHABLE_KEY=`
   - `STRIPE_SECRET_KEY=`
4. Start the server:
   - `npm start`

## Endpoint
POST `http://localhost:4242/create-payment-intent`

Payload:
```
{
  "orderId": "...",
  "amount": 1500,
  "currency": "usd",
  "secretKey": "sk_test_... (optional, for local plist mode)"
}
```

If `secretKey` is not sent, backend falls back to `STRIPE_SECRET_KEY` from `.env`.
