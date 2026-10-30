import MapKit
import SwiftUI

/// A trip's route on the map: drawn in the brand blue, cased in white so it
/// reads over any road. Live, it follows the car; afterwards it frames the route.
struct TripMap: View {
    let coordinates: [CLLocationCoordinate2D]
    var isLive = false
    /// Panned and zoomed by hand, as on its own full screen.
    var isExplorable = false
    /// Lets a location button outside the map follow this one.
    var scope: Namespace.ID?

    @State private var position: MapCameraPosition

    init(coordinates: [CLLocationCoordinate2D], isLive: Bool = false, isExplorable: Bool = false,
         scope: Namespace.ID? = nil) {
        self.coordinates = coordinates
        self.isLive = isLive
        self.isExplorable = isExplorable
        self.scope = scope
        _position = State(initialValue: isLive ? .userLocation(fallback: .automatic) : .automatic)
    }

    var body: some View {
        Map(position: $position, interactionModes: isLive || isExplorable ? .all : [], scope: scope) {
            if coordinates.count > 1 {
                MapPolyline(coordinates: coordinates)
                    .stroke(.white, style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                MapPolyline(coordinates: coordinates)
                    .stroke(Color.brand, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            if let start = coordinates.first {
                Annotation("", coordinate: start) { dot(.white) }
            }
            if isLive {
                UserAnnotation()
            } else if coordinates.count > 1, let end = coordinates.last {
                Annotation("", coordinate: end) { dot(Color.brand) }
            }
        }
        // Muted, so the route stands out; no places, which only crowd a drive.
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .accessibilityHidden(!isLive)
    }

    private func dot(_ fill: Color) -> some View {
        Circle()
            .fill(fill)
            .stroke(fill == .white ? Color.brand : .white, lineWidth: 2.5)
            .frame(width: 12, height: 12)
    }
}

extension View {
    /// A panel or button floating over a map: Liquid Glass from iOS 26, a
    /// blurred material before it.
    @ViewBuilder
    func floatingGlass(in shape: some Shape) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.regularMaterial, in: shape)
                .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        }
    }

    /// A see-through bar over a map: iOS 26 would otherwise soften the map
    /// under it into a pale band.
    @ViewBuilder
    func barClearOverMap() -> some View {
        if #available(iOS 26, *) {
            scrollEdgeEffectHidden(true, for: .top)
        } else {
            self
        }
    }
}
