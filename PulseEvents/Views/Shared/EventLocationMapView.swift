import MapKit
import SwiftUI

struct EventLocationMapView: View {
    let locationName: String
    let latitude: Double
    let longitude: Double

    @State private var cameraPosition: MapCameraPosition

    init(locationName: String, latitude: Double, longitude: Double) {
        self.locationName = locationName
        self.latitude = latitude
        self.longitude = longitude

        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        _cameraPosition = State(
            initialValue: .camera(MapCamera(centerCoordinate: coordinate, distance: 1800))
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Location Map")
                .font(AppTheme.caption(12))
                .foregroundStyle(AppColors.textMuted)

            Map(position: $cameraPosition) {
                Marker(locationName, coordinate: coordinate)
                    .tint(AppColors.primary)
            }
            .mapStyle(.standard)
            .frame(height: 200)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(AppColors.stroke.opacity(0.45), lineWidth: 1)
            }
        }
    }

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
