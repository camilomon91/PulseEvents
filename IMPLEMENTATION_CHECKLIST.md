# PulseEvents Implementation Checklist

## Completed in code
- Core Data redeclaration conflict fixed (`manual/none` codegen in model).
- Removed generated Core Data Swift class files; app now relies on Firebase runtime models.
- Role-based auth flow (buyer/seller) with Firebase email auth.
- Buyer flow:
  - Explore events
  - Open event detail
  - Select ticket types/quantities
  - Create order
  - Open Stripe PaymentSheet
  - Confirm purchase
  - View order history
  - View issued e-tickets (QR image)
- Seller flow:
  - Create events with ticket types
  - Edit events (without ticket detail edits)
  - Delete events with real cascade deletion of related orders/tickets paths
  - View seller orders
  - Disable tickets from order detail
  - Scan QR code with camera to validate/disable
  - Update seller profile category/description

## Local mode (no paid Firebase deployment)

### 1. Firebase setup in console
- Enable Authentication > Email/Password.
- Create Realtime Database.
- Paste rules from `/Firebase/database.rules.json` into Realtime Database Rules tab and publish.

### 2. iOS plist setup
In `/PulseEvents/Info.plist`, set:
- `STRIPE_BACKEND_URL` (for simulator use `http://localhost:4242`)
- `STRIPE_PUBLISHABLE_KEY`
- `STRIPE_SECRET_KEY` (local dev only)
- `NSCameraUsageDescription`

### 3. Local Stripe backend
From `/Backend`:
1. `npm install`
2. `npm start`

The app calls `POST /create-payment-intent` locally.

## Remaining production hardening
- Remove `STRIPE_SECRET_KEY` from `Info.plist` (server env only in production).
- Move payment confirmation to secure backend webhook pipeline.
- Add transaction-safe inventory decrement for high concurrency.
- Add automated tests for auth, checkout, ticket issue, and scan validation.
- Complete App Store compliance artifacts (privacy manifest, disclosures, policy text).
