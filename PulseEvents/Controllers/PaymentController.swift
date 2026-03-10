import FirebaseAuth
import Foundation
import Observation
import StripePaymentSheet

@Observable
final class PaymentController {
    var paymentSheet: PaymentSheet?
    var paymentResult: PaymentSheetResult?
    var preparedOrderId: String?
    var preparedPaymentIntentId: String?
    var isPreparing = false
    var errorMessage: String?

    func preparePaymentSheet(orderId: String, amountCents: Int64, currency: String) async {
        let backendURL = (Bundle.main.object(forInfoDictionaryKey: "STRIPE_BACKEND_URL") as? String) ?? "http://localhost:4242"

        isPreparing = true
        defer { isPreparing = false }

        do {
            let response = try await createPaymentIntent(
                backendURL: backendURL,
                orderId: orderId,
                amountCents: amountCents,
                currency: currency
            )
            let localPublishableKey = (Bundle.main.object(forInfoDictionaryKey: "STRIPE_PUBLISHABLE_KEY") as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            StripeAPI.defaultPublishableKey = localPublishableKey?.isEmpty == false ? localPublishableKey! : response.publishableKey
            paymentSheet = PaymentSheet(paymentIntentClientSecret: response.paymentIntentClientSecret, configuration: response.configuration)
            preparedOrderId = orderId
            preparedPaymentIntentId = response.paymentIntentId
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clear() {
        paymentSheet = nil
        paymentResult = nil
        preparedOrderId = nil
        preparedPaymentIntentId = nil
        errorMessage = nil
    }

    func verifyPaymentSucceeded(orderId: String, paymentIntentId: String? = nil) async throws -> PaymentVerificationResponse {
        let backendURL = (Bundle.main.object(forInfoDictionaryKey: "STRIPE_BACKEND_URL") as? String) ?? "http://localhost:4242"
        guard let url = URL(string: "\(backendURL)/verify-payment") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let user = Auth.auth().currentUser {
            let token = try await user.getIDToken()
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let secretFromPlist = (Bundle.main.object(forInfoDictionaryKey: "STRIPE_SECRET_KEY") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var body: [String: Any] = ["orderId": orderId]
        if let paymentIntentId, !paymentIntentId.isEmpty {
            body["paymentIntentId"] = paymentIntentId
        }
        if let secretFromPlist, !secretFromPlist.isEmpty {
            body["secretKey"] = secretFromPlist
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let message = String(data: data, encoding: .utf8) ?? "Verify endpoint failed (\(http.statusCode))"
            throw NSError(domain: "PulseEvents", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: message])
        }
        let decoder = JSONDecoder()
        return try decoder.decode(PaymentVerificationResponse.self, from: data)
    }

    private func createPaymentIntent(backendURL: String, orderId: String, amountCents: Int64, currency: String) async throws -> PaymentSheetResponse {
        guard let url = URL(string: "\(backendURL)/create-payment-intent") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let user = Auth.auth().currentUser {
            let token = try await user.getIDToken()
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let secretFromPlist = (Bundle.main.object(forInfoDictionaryKey: "STRIPE_SECRET_KEY") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var body: [String: Any] = [
            "orderId": orderId,
            "amount": amountCents,
            "currency": currency
        ]
        if let secretFromPlist, !secretFromPlist.isEmpty {
            body["secretKey"] = secretFromPlist
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let message = String(data: data, encoding: .utf8) ?? "Payment endpoint failed (\(http.statusCode))"
            throw NSError(domain: "PulseEvents", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: message])
        }
        let decoder = JSONDecoder()
        return try decoder.decode(PaymentSheetResponse.self, from: data)
    }
}

struct PaymentSheetResponse: Decodable {
    let paymentIntentClientSecret: String
    let paymentIntentId: String?
    let publishableKey: String
    let customerId: String?
    let customerEphemeralKeySecret: String?

    var configuration: PaymentSheet.Configuration {
        var configuration = PaymentSheet.Configuration()
        configuration.merchantDisplayName = "Pulse Events"
        if let customerId, let customerEphemeralKeySecret {
            configuration.customer = .init(id: customerId, ephemeralKeySecret: customerEphemeralKeySecret)
        }
        return configuration
    }
}

struct PaymentVerificationResponse: Decodable {
    let paid: Bool
    let status: String
    let paymentIntentId: String?
}
