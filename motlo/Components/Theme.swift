//
//  Theme.swift
//  motlo
//
//  The look the screens share: the brand blue, cards on the grouped background,
//  and DIN for figures, the face of the plate.
//

import SwiftUI

extension Color {
    /// The top of the brand gradient; also the Garage's navigation bar.
    static let brand = Color(red: 0.10, green: 0.61, blue: 1.0)
}

extension ShapeStyle where Self == LinearGradient {
    /// Starts as the navigation bar's blue, so the two meet without a seam, then deepens
    /// into a richer navy.
    static var brandGradient: LinearGradient {
        LinearGradient(stops: [
            .init(color: .brand, location: 0),
            .init(color: .brand, location: 0.35),
            .init(color: Color(red: 0.03, green: 0.42, blue: 0.92), location: 0.7),
            .init(color: Color(red: 0.01, green: 0.22, blue: 0.62), location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }
}

extension Date {
    /// "7 Oct", with the year when it isn't this year.
    var dayAndMonth: String {
        Calendar.current.isDate(self, equalTo: .now, toGranularity: .year)
            ? formatted(.dateTime.day().month())
            : formatted(.dateTime.day().month().year())
    }
}

extension Font {
    /// Mileage and money, in the plate's DIN.
    static func figures(_ size: CGFloat, relativeTo style: TextStyle = .title) -> Font {
        .custom(PlateView.fontName, size: size, relativeTo: style)
    }
}

extension View {
    /// A rounded card on the grouped background.
    func card() -> some View {
        background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22, style: .continuous))
    }

    /// A white card that lifts softly off a plain background with a hairline border and a shadow.
    func floatingCard(cornerRadius: CGFloat = 16) -> some View {
        background(Color(.systemBackground), in: .rect(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color(.separator).opacity(0.25), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
    }
}

/// A small capsule button: filled for the main action, grey beside it.
struct PillButton: View {
    let title: String
    let systemImage: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .foregroundStyle(prominent ? .white : .primary)
                .background(prominent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color(.tertiarySystemFill)), in: .capsule)
        }
        .buttonStyle(.pressable)
    }
}

/// Scales down and dims slightly on press, for rows and buttons that don't use a system style.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}
