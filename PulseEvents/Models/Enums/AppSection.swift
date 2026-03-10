import Foundation

enum AppSection: String, CaseIterable {
    case explore
    case orders
    case tickets
    case profile
    case dashboard
    case organizer
    case events
    case scanner

    var title: String {
        switch self {
        case .explore:
            return "Explore"
        case .orders:
            return "Orders"
        case .tickets:
            return "Tickets"
        case .profile:
            return "Profile"
        case .dashboard:
            return "Dashboard"
        case .organizer:
            return "Organizer"
        case .events:
            return "Events"
        case .scanner:
            return "Scanner"
        }
    }

    var systemImage: String {
        switch self {
        case .explore:
            return "sparkles"
        case .orders:
            return "receipt"
        case .tickets:
            return "qrcode"
        case .profile:
            return "person.crop.circle"
        case .dashboard:
            return "chart.bar"
        case .organizer:
            return "person.text.rectangle"
        case .events:
            return "calendar"
        case .scanner:
            return "camera.viewfinder"
        }
    }
}
