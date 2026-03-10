import Combine
import MapKit

struct LocationSuggestion: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String

    var displayText: String {
        subtitle.isEmpty ? title : "\(title), \(subtitle)"
    }
}

@MainActor
final class LocationSearchViewModel: NSObject, ObservableObject {
    @Published var suggestions: [LocationSuggestion] = []
    @Published var isSearching = false
    @Published var errorMessage: String?

    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address
    }

    func updateQuery(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        errorMessage = nil

        guard trimmed.count >= 2 else {
            suggestions = []
            completer.queryFragment = ""
            return
        }

        completer.queryFragment = trimmed
    }

    func clearSuggestions() {
        suggestions = []
    }

    func resolveSuggestion(_ suggestion: LocationSuggestion) async -> (name: String, coordinate: CLLocationCoordinate2D)? {
        await resolveSearch(
            naturalLanguageQuery: suggestion.displayText,
            titleFallback: suggestion.title
        )
    }

    func resolveQuery(_ query: String) async -> (name: String, coordinate: CLLocationCoordinate2D)? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Enter a location to preview it on the map."
            return nil
        }
        return await resolveSearch(naturalLanguageQuery: trimmed, titleFallback: trimmed)
    }

    private func resolveSearch(naturalLanguageQuery: String, titleFallback: String) async -> (name: String, coordinate: CLLocationCoordinate2D)? {
        isSearching = true
        defer { isSearching = false }
        errorMessage = nil

        do {
            let mapItem = try await firstResult(for: naturalLanguageQuery)
            let locationName = mapItem.name ?? titleFallback
            return (locationName, mapItem.placemark.coordinate)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    private func firstResult(for query: String) async throws -> MKMapItem {
        try await withCheckedThrowingContinuation { continuation in
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query

            MKLocalSearch(request: request).start { response, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let mapItem = response?.mapItems.first else {
                    continuation.resume(
                        throwing: NSError(
                            domain: "LocationSearch",
                            code: 0,
                            userInfo: [NSLocalizedDescriptionKey: "No matching locations were found."]
                        )
                    )
                    return
                }
                continuation.resume(returning: mapItem)
            }
        }
    }
}

extension LocationSearchViewModel: MKLocalSearchCompleterDelegate {
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let mapped = completer.results.map { result in
            LocationSuggestion(
                id: "\(result.title)|\(result.subtitle)",
                title: result.title,
                subtitle: result.subtitle
            )
        }

        Task { @MainActor in
            self.suggestions = mapped
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in
            self.errorMessage = error.localizedDescription
            self.suggestions = []
        }
    }
}
