import MapKit
import SwiftUI

/// The trip under way, as GPS trackers show it: the map from edge to edge and
/// one glass panel floating over it, speed first. Under the panel in portrait,
/// beside it in landscape, where the phone sits in a holder.
struct LiveTripView: View {
    let trip: Trip

    @Environment(TripTracker.self) private var tracker
    @Environment(AppRouter.self) private var router
    @Environment(\.currency) private var currency
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Namespace private var mapScope

    private var isRecordedHere: Bool { tracker.trip?.id == trip.id }
    private var unit: DistanceUnit { trip.vehicle?.distanceUnit ?? .kilometers }
    private var isLandscape: Bool { verticalSizeClass == .compact }

    var body: some View {
        ZStack(alignment: isLandscape ? .bottomTrailing : .bottom) {
            TripMap(coordinates: isRecordedHere ? tracker.coordinates : trip.coordinates, isLive: true, scope: mapScope)
                .mapControls {}
                .ignoresSafeArea()
                .barClearOverMap()
            panel
                .frame(maxWidth: isLandscape ? 320 : .infinity)
                .padding(.horizontal, 12)
                .padding(.bottom, isLandscape ? 12 : 8)
        }
        // Only the floating buttons over the map: a title there read as a stray bar.
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            // Down, as it came up: the trip goes on recording behind it.
            ToolbarItem(placement: .topBarLeading) {
                Button("Close", systemImage: "chevron.down") { dismiss() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                MapUserLocationButton(scope: mapScope)
            }
        }
        .mapScope(mapScope)
        .onChange(of: trip.isUnderWay) { _, isUnderWay in
            if !isUnderWay { dismiss() }
        }
        .turnsWithThePhone()
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .lastTextBaseline) {
                speed
                Spacer(minLength: 12)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: unit.format(distance: trip.distance))
                        .font(.title2.bold())
                        .figure()
                        .contentTransition(.numericText())
                    Text("Distance").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            HStack {
                stat(Text(trip.startedAt, style: .timer), title: "Time")
                stat(Text(verbatim: trip.averageSpeed.map(unit.format(speed:)) ?? "—"), title: "Average")
                stat(Text(verbatim: Money.format(trip.spent, currency: currency)), title: "Spent")
            }
            if !isRecordedHere {
                note(Text("This trip is being recorded on another iPhone."))
            } else if tracker.isDenied {
                Button { openURL(URL(string: UIApplication.openSettingsURLString)!) } label: {
                    note(Text("Location is off for motlo, so the route isn't recorded. Turn it on in Settings."))
                }
                .buttonStyle(.plain)
            }
            buttons
        }
        .padding(20)
        .floatingGlass(in: .rect(cornerRadius: 28, style: .continuous))
    }

    /// Now, from this iPhone's GPS; faint until GPS knows, and on a trip recorded elsewhere.
    private var speed: some View {
        let now = isRecordedHere ? tracker.speed : nil
        return HStack(alignment: .lastTextBaseline, spacing: 4) {
            Text(Int((now ?? 0).rounded()), format: .number)
                .font(.system(size: 56, weight: .bold))
                .foregroundStyle(now == nil ? .tertiary : .primary)
                .figure()
                .contentTransition(.numericText())
                .animation(.snappy, value: now)
            Text(verbatim: unit.speedSymbol)
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Speed"))
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            if let vehicle = trip.vehicle {
                Button { router.sheet = .expense(vehicle, trip: trip) } label: {
                    Label("Expense", systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            Button { router.sheet = .endingTrip(trip) } label: {
                Text("End").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .lineLimit(1)
        .controlSize(.large)
        .buttonBorderShape(.capsule)
        .tint(Color.brand)
    }

    private func stat(_ value: Text, title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            value
                .font(.headline)
                .monospacedDigit()
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func note(_ text: Text) -> some View {
        text
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
