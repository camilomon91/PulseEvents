import Foundation

enum UserRole: String, CaseIterable {
    case buyer
    case seller

    var title: String {
        switch self {
        case .buyer:
            return "Buyer"
        case .seller:
            return "Seller"
        }
    }
}
