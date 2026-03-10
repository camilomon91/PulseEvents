import Foundation

enum CurrencyFormatter {
    private static var formatterCache: [String: NumberFormatter] = [:]
    private static let cacheLock = NSLock()

    static func string(cents: Int64, currencyCode: String) -> String {
        let code = currencyCode.uppercased()
        let amount = Decimal(cents) / 100
        let formatter = formatter(for: code)
        return formatter.string(from: amount as NSDecimalNumber) ?? "\(code) \(amount)"
    }

    private static func formatter(for currencyCode: String) -> NumberFormatter {
        cacheLock.lock()
        defer { cacheLock.unlock() }

        if let cached = formatterCache[currencyCode] {
            return cached
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatterCache[currencyCode] = formatter
        return formatter
    }
}
