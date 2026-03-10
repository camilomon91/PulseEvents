import Foundation

enum OrderStatus: String, CaseIterable {
    case pending
    case confirmed
    case canceled
    case refunded
}
