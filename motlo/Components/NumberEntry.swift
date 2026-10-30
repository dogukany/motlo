import MotloKit
import SwiftUI

// The pieces of the sheets that take a number with their own keypad, the
// odometer's and the expense's alike: iOS's own bar, so every device lays it
// out; the number in a tinted card, the details as labelled rows, the content
// scrolling when the screen is short (iPhone Duo open), the keys held at the
// bottom. Blue says where the keys type.

/// A detail as a row: a muted symbol, its name, what it holds on the right,
/// and a line under it when there is one to say. Blue while the keys type it.
struct EntryRow<Value: View, Below: View>: View {
    let systemImage: String
    let title: Text
    var isActive = false
    @ViewBuilder let value: Value
    @ViewBuilder var below: Below

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(isActive ? Color.brand : Color.inkMuted)
                    .frame(width: 26)
                title.foregroundStyle(isActive ? Color.brand : Color.ink)
                Spacer(minLength: 12)
                value
            }
            below.padding(.leading, 40)
        }
        .font(.body)
        .lineLimit(1)
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .contentShape(.rect)
    }
}

extension EntryRow where Below == EmptyView {
    init(systemImage: String, title: Text, isActive: Bool = false, @ViewBuilder value: () -> Value) {
        self.init(systemImage: systemImage, title: title, isActive: isActive, value: value, below: { EmptyView() })
    }
}

/// A day as a row ("Today", "Yesterday", "25 October", "16 November 2027");
/// the calendar opens under it.
struct DateRow: View {
    var title: LocalizedStringKey = "Date"
    @Binding var date: Date
    @Binding var choosesDay: Bool
    /// Past days only for what happened; documents' periods run ahead.
    var range: ClosedRange<Date> = .distantPast ... .now

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { choosesDay.toggle() }
            } label: {
                EntryRow(systemImage: "calendar", title: Text(title), isActive: choosesDay) {
                    HStack(spacing: 4) {
                        Text(verbatim: date.dayTitle).foregroundStyle(choosesDay ? Color.brand : Color.ink)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.inkMuted)
                            .rotationEffect(.degrees(choosesDay ? 180 : 0))
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(verbatim: date.dayTitle))
            if choosesDay {
                EntryCalendar(date: $date, choosesDay: $choosesDay, range: range)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }
        }
    }
}

/// A form's date on the tinted card the amount and the reading sit on: what
/// it is, the day large, and how far off it is. What is left stays muted: a
/// close one is said in Coming Up.
struct DateCard: View {
    let title: Text
    /// Nil for a document that doesn't expire.
    let date: Date?

    var body: some View {
        VStack(spacing: 8) {
            title
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.numberMuted)
            Text(verbatim: date?.formatted(.dateTime.day().month(.wide).year()) ?? String(localized: "No end"))
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Color.numberInk)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            if let date {
                Text(verbatim: Due.remainingText(until: date))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.numberMuted)
            }
        }
        .accessibilityElement(children: .combine)
        .animation(.snappy(duration: 0.2), value: date)
        .entryCard(isActive: true)
    }
}

/// The calendar under the date; picking a day closes it.
private struct EntryCalendar: View {
    @Binding var date: Date
    @Binding var choosesDay: Bool
    var range: ClosedRange<Date> = .distantPast ... .now

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DatePicker("Date", selection: $date, in: range, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(Color.brand)
            .sensoryFeedback(.selection, trigger: date)
            .onChange(of: date) {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { choosesDay = false }
            }
    }
}

/// The number alone and large on its card, grouped as it reads; faint
/// while it only shows what to type over, red when it can't be.
struct EntryNumber: View {
    let text: String
    var prefix: String?
    var suffix: String?
    var isPlaceholder = false
    var isWrong = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if let prefix {
                Text(verbatim: prefix)
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(Color.numberMuted)
            }
            HStack(spacing: 3) {
                Text(verbatim: text)
                    .font(.system(size: 56, weight: .semibold))
                    .tracking(-1.5)
                    .monospacedDigit()
                    .foregroundStyle(isWrong ? Color.numberWrong : Color.numberInk.opacity(isPlaceholder ? 0.55 : 1))
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.5)
                EntryCaret(height: 44)
            }
            if let suffix {
                Text(verbatim: suffix)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.numberMuted)
                    .padding(.leading, 2)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
    }
}

/// Where the next digit goes, blinking as a field's would.
struct EntryCaret: View {
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(Color.brand)
            .frame(width: height > 30 ? 2.5 : 2, height: height)
            .phaseAnimator([1.0, 0.0]) { caret, phase in
                caret.opacity(reduceMotion ? 1 : phase)
            } animation: { _ in
                .easeInOut(duration: 0.5)
            }
    }
}

/// The sheet's own keypad rather than the system's, so the sheet stays one
/// piece: grey keys a step darker than the canvas, the separator (when the
/// number takes one) and delete bare beside them.
struct Keypad: View {
    /// Nil for whole numbers.
    var separator: String?
    var canDelete = true
    let onKey: (Character) -> Void
    let onDelete: () -> Void

    fileprivate static let keyHeight: CGFloat = 54
    private static let spacing: CGFloat = 8
    static let height: CGFloat = 4 * keyHeight + 3 * spacing

    var body: some View {
        Grid(horizontalSpacing: Self.spacing, verticalSpacing: Self.spacing) {
            ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]], id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { key($0) }
                }
            }
            GridRow {
                if let separator {
                    key(separator, isBare: true)
                } else {
                    Color.clear.frame(height: Self.keyHeight)
                }
                key("0")
                Button(action: onDelete) {
                    Image(systemName: "delete.backward")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(canDelete ? Color.ink : Color.inkMuted)
                }
                .buttonStyle(KeyStyle(isBare: true))
                .disabled(!canDelete)
                .accessibilityLabel(Text("Delete"))
            }
        }
        .frame(height: Self.height)
    }

    private func key(_ text: String, isBare: Bool = false) -> some View {
        Button { text.forEach(onKey) } label: {
            Text(verbatim: text)
                .font(.system(size: 25, weight: .regular))
                .foregroundStyle(Color.ink)
        }
        .buttonStyle(KeyStyle(isBare: isBare))
    }
}

private struct KeyStyle: ButtonStyle {
    let isBare: Bool

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 12, style: .continuous) }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, minHeight: Keypad.keyHeight, maxHeight: Keypad.keyHeight)
            .background(isBare ? Color.clear : Color.key, in: shape)
            .overlay { shape.fill(Color.ink.opacity(configuration.isPressed ? 0.08 : 0)) }
            .contentShape(shape)
    }
}

/// A reading alone and large on its card: until something is typed, the
/// car's last one, faint, to type over.
struct ReadingNumber: View {
    let vehicle: Vehicle
    /// Nil while nothing is typed.
    let reading: Int?
    let isWrong: Bool

    var body: some View {
        let unit = vehicle.distanceUnit
        EntryNumber(text: (reading ?? vehicle.odometer ?? 0).formatted(), suffix: unit.symbol,
                    isPlaceholder: reading == nil, isWrong: isWrong)
            .shakesWhenWrong(isWrong)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Odometer"))
            .accessibilityValue(Text(verbatim: reading.map(unit.format) ?? ""))
    }
}

/// The one quiet line under a typed reading: how far the car has gone and
/// in how many days, the last reading while nothing is typed, or which way
/// it is off.
struct ReadingLine: View {
    let vehicle: Vehicle
    /// Nil while nothing is typed.
    let reading: Int?
    let date: Date
    /// The record being edited, which doesn't count against itself.
    var excluding: VehicleRecord?
    let isWrong: Bool
    /// Drawn on the number's tinted card rather than a white row.
    var onCard = false

    var body: some View {
        let unit = vehicle.distanceUnit
        Group {
            if isWrong {
                wrong.foregroundStyle(onCard ? Color.numberWrong : Color.overdue)
            } else if let current = vehicle.odometer, let reading, reading > current {
                driven(unit.format(reading - current)).foregroundStyle(onCard ? Color.numberAccent : Color.brand)
            } else if let current = vehicle.odometer {
                let day = vehicle.odometerDate.map { Text(verbatim: " · \($0.short)") } ?? Text(verbatim: "")
                (Text("Last reading \(unit.format(current))") + day).foregroundStyle(quiet)
            } else {
                Text("The first reading for this car.").foregroundStyle(quiet)
            }
        }
        .font(.subheadline.weight(.medium))
        .contentTransition(.numericText())
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private var quiet: Color { onCard ? .numberMuted : .inkMuted }

    /// Which way it is off, in one line: "Can't be below 78,758 km".
    private var wrong: Text {
        let bounds = vehicle.readingBounds(on: date, excluding: excluding)
        let unit = vehicle.distanceUnit
        let reading = reading ?? 0
        if let floor = bounds.floor, reading < floor { return Text("Can't be below \(unit.format(floor))") }
        if let ceiling = bounds.ceiling, reading > ceiling { return Text("Can't be above \(unit.format(ceiling))") }
        return Text("This reading doesn't fit the readings before and after this day.")
    }

    /// "+1,240 km in 2 days", counted from the day of the last reading.
    private func driven(_ distance: String) -> Text {
        let days = vehicle.daysSinceReading(to: date)
        return switch days {
        case ...0: Text("+\(distance) today")
        case 1: Text("+\(distance) in a day")
        default: Text("+\(distance) in \(days) days")
        }
    }
}

extension View {
    /// The keypad held at the bottom, under content that scrolls.
    func entryKeypad(isShown: Bool, @ViewBuilder keypad: () -> some View) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if isShown {
                keypad()
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 4)
                    .background(Color.canvas)
            }
        }
    }

    /// A small muted line under a group, as a form section's footer.
    func entryFooter() -> some View {
        font(.footnote)
            .foregroundStyle(Color.inkMuted)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The number's card, a pale tint of the brand blue; dimmed while the
    /// keys type something else.
    func entryCard(isActive: Bool) -> some View {
        padding(.vertical, 22)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .background(Color.numberTint, in: .rect(cornerRadius: 16, style: .continuous))
            .opacity(isActive ? 1 : 0.5)
    }

    /// Rows in a white group, as a form's section.
    func entryGroup() -> some View {
        background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
    }

    /// Shakes sideways, with the error tap, each time a typed number turns wrong.
    func shakesWhenWrong(_ isWrong: Bool) -> some View {
        modifier(Shake(isWrong: isWrong))
    }

    /// The sheet these pieces sit in: on the grey canvas the other forms
    /// stand on, the size of what it holds, or full height when there is
    /// more than the number (an expense). (2026-10-27: white read as bare.)
    func entrySheet(height: CGFloat? = nil) -> some View {
        presentationDetents([height.map(PresentationDetent.height) ?? .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Color.canvas)
    }
}

private struct Shake: ViewModifier {
    let isWrong: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shakes = 0

    func body(content: Content) -> some View {
        content
            .phaseAnimator([0.0, -10, 10, -6, 6, 0], trigger: shakes) { view, offset in
                view.offset(x: reduceMotion ? 0 : offset)
            } animation: { _ in
                .linear(duration: 0.06)
            }
            .sensoryFeedback(.error, trigger: shakes)
            .onChange(of: isWrong) { _, wrong in
                if wrong { shakes += 1 }
            }
    }
}
