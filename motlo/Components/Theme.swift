//
//  Theme.swift
//  motlo
//
//  The look the screens share: the brand blue, cards on the grouped background,
//  and DIN for figures, the face of the plate.
//

import SwiftUI

extension Color {
    /// The top of the brand gradient; also the Garage's navigation bar. `#4B9DFD`.
    static let brand = Color(red: 0x4B / 255, green: 0x9D / 255, blue: 0xFD / 255)
    /// The bottom of the brand gradient. `#1E6DE9`.
    static let brandDeep = Color(red: 0x1E / 255, green: 0x6D / 255, blue: 0xE9 / 255)
}

extension ShapeStyle where Self == LinearGradient {
    /// The brand gradient: `#4B9DFD` → `#1E6DE9`, top to bottom.
    static var brandGradient: LinearGradient {
        LinearGradient(colors: [.brand, .brandDeep], startPoint: .top, endPoint: .bottom)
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

    /// A card on the grouped background, same as `card()` but with a tighter, list-row radius.
    /// Flat on purpose: no border, no shadow. The fill against the grouped canvas is what
    /// reads as "raised" — a stroke and a shadow on top of that is decoration, not signal.
    func floatingCard(cornerRadius: CGFloat = 16) -> some View {
        background(Color(.systemBackground), in: .rect(cornerRadius: cornerRadius, style: .continuous))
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
        .buttonStyle(.scale)
    }
}

/// A button that gently scales down while held and taps back — for the app's actual
/// controls (pills, the floating add button), not for a row whose tap just navigates.
struct ScaleButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
            .sensoryFeedback(trigger: configuration.isPressed) { _, isPressed in
                isPressed ? .impact(weight: .light) : nil
            }
    }
}

extension ButtonStyle where Self == ScaleButtonStyle {
    static var scale: ScaleButtonStyle { ScaleButtonStyle() }
}
