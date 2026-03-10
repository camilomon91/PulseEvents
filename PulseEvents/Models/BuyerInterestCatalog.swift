import Foundation

struct BuyerInterestCatalog {
    static let defaults: [String] = [
        "Music",
        "Nightlife",
        "Dance",
        "DJ Sets",
        "Live Bands",
        "Latin",
        "Hip-Hop",
        "Afrobeats",
        "EDM",
        "R&B",
        "Food & Drinks",
        "Art & Culture",
        "Comedy",
        "Networking"
    ]

    static func normalized(_ values: [String]) -> [String] {
        var seen = Set<String>()

        return values
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .compactMap { value in
                let key = value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                guard seen.insert(key).inserted else { return nil }
                return value
            }
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
}
