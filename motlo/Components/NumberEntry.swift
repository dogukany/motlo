import SwiftUI

// The pieces of the sheets that take one number with their own keypad
// (2026-10-27, after a run of tinted, boxed and titled versions): a plain
// sheet, no title; a small line of context over the number ("Today ⌄"), the
// number alone and large, one line under it, bare digits, Save. Blue only
// for the caret, a distance gained and Save.

/// The line of context over the number, centred, and a small close button
/// at the corner; pulling the sheet down closes it too.
struct EntryBar<Context: View>: View {
    @ViewBuilder let context: Context

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            HStack(spacing: 6) { context }
                .font(.subheadline.weight(.semibold))
            Button("Close", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.inkMuted)
                .frame(width: 28, height: 28)
                .background(Color.tile, in: .circle)
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

/// "Today ⌄": the day as a word, opening a calendar in place of the keypad.
struct DayButton: View {
    @Binding var date: Date
    @Binding var choosesDay: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { choosesDay.toggle() }
        } label: {
            ContextLabel(text: date.dayTitle, isOpen: choosesDay)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Date"))
        .accessibilityValue(Text(verbatim: date.dayTitle))
    }
}

/// A word of context and the small chevron that says it can change.
struct ContextLabel: View {
    let text: String
    var isOpen = false

    var body: some View {
        HStack(spacing: 3) {
            Text(verbatim: text).foregroundStyle(Color.ink)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Color.inkMuted)
                .rotationEffect(.degrees(isOpen ? 180 : 0))
        }
        .contentShape(.rect)
    }
}

/// The calendar in the number's and the keypad's place; picking a day puts
/// them back.
struct EntryCalendar: View {
    @Binding var date: Date
    @Binding var choosesDay: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(Color.brand)
            .onChange(of: date) {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { choosesDay = false }
            }
    }
}

/// The number alone and large, grouped as it reads; faint while it only
/// shows what to type over, red when it can't be.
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
                    .foregroundStyle(Color.inkMuted)
            }
            HStack(spacing: 3) {
                Text(verbatim: text)
                    .font(.system(size: 60, weight: .semibold))
                    .tracking(-1.5)
                    .monospacedDigit()
                    .foregroundStyle(isPlaceholder ? Color.inkMuted.opacity(0.35) : isWrong ? Color.overdue : Color.ink)
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.5)
                EntryCaret()
            }
            if let suffix {
                Text(verbatim: suffix)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.inkMuted)
                    .padding(.leading, 2)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
    }
}

/// Where the next digit goes, blinking as a field's would.
struct EntryCaret: View {
    var height: CGFloat = 46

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
/// piece: round grey keys as on the phone's own keypad, darker while
/// pressed, and the decimal separator when the number takes one
/// (2026-10-27: bare digits read as too plain).
struct Keypad: View {
    /// Nil for whole numbers.
    var separator: String?
    var canDelete = true
    let onKey: (Character) -> Void
    let onDelete: () -> Void

    static let keySize: CGFloat = 66
    private static let rowSpacing: CGFloat = 12
    static let height: CGFloat = 4 * keySize + 3 * rowSpacing

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: Self.rowSpacing) {
            ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]], id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { key($0) }
                }
            }
            GridRow {
                if let separator {
                    key(separator)
                } else {
                    Color.clear.frame(height: Self.keySize)
                }
                key("0")
                Button(action: onDelete) {
                    Image(systemName: "delete.backward")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(canDelete ? Color.ink : Color.inkMuted)
                        .frame(maxWidth: .infinity, minHeight: Self.keySize)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(!canDelete)
                .accessibilityLabel(Text("Delete"))
            }
        }
        .frame(height: Self.height)
    }

    private func key(_ text: String) -> some View {
        Button { text.forEach(onKey) } label: {
            Text(verbatim: text)
                .font(.system(size: 30, weight: .medium, design: .rounded))
                .foregroundStyle(Color.ink)
        }
        .buttonStyle(KeyStyle())
        .frame(maxWidth: .infinity)
    }
}

private struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: Keypad.keySize, height: Keypad.keySize)
            .background(configuration.isPressed ? Color.hairline : Color.tile, in: .circle)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.12), value: configuration.isPressed)
            .contentShape(.circle)
    }
}

/// The one solid blue block, grey until there is something to save.
struct EntrySaveButton: View {
    let isEnabled: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Text("Save")
                .font(.headline)
                .foregroundStyle(isEnabled ? Color.white : Color.inkMuted)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(isEnabled ? Color.brand : Color.tile, in: .rect(cornerRadius: 16, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: isEnabled)
    }
}

/// The one quiet line under a typed reading: how far the car has gone and
/// in how many days, the last reading while nothing is typed, or which way
/// it is off.
struct ReadingLine: View {
    let vehicle: Vehicle
    /// 0 while nothing is typed.
    let reading: Int
    let date: Date
    /// The record being edited, which doesn't count against itself.
    var excluding: VehicleRecord?

    var body: some View {
        let unit = vehicle.distanceUnit
        Group {
            if Self.isWrong(reading, vehicle: vehicle, on: date, excluding: excluding) {
                wrong.foregroundStyle(Color.overdue)
            } else if let current = vehicle.odometer, reading > current {
                driven(unit.format(reading - current)).foregroundStyle(Color.brand)
            } else if let current = vehicle.odometer {
                let day = vehicle.odometerDate.map { Text(verbatim: " · \($0.short)") } ?? Text(verbatim: "")
                (Text("Last reading \(unit.format(current))") + day).foregroundStyle(Color.inkMuted)
            } else {
                Text("The first reading for this car.").foregroundStyle(Color.inkMuted)
            }
        }
        .font(.subheadline.weight(.medium))
        .contentTransition(.numericText())
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    /// Said only once as many digits are typed as the last reading has, or
    /// more: before that it is a number still being typed, not a mistake.
    static func isWrong(_ reading: Int, vehicle: Vehicle, on date: Date, excluding: VehicleRecord? = nil) -> Bool {
        guard reading > 0, !vehicle.readingFits(reading, on: date, excluding: excluding) else { return false }
        let floor = vehicle.readingBounds(on: date, excluding: excluding).floor ?? vehicle.odometer ?? 0
        return String(reading).count >= String(floor).count
    }

    /// Which way it is off, in one line: "Can't be below 78,758 km".
    private var wrong: Text {
        let bounds = vehicle.readingBounds(on: date, excluding: excluding)
        let unit = vehicle.distanceUnit
        if let floor = bounds.floor, reading < floor { return Text("Can't be below \(unit.format(floor))") }
        if let ceiling = bounds.ceiling, reading > ceiling { return Text("Can't be above \(unit.format(ceiling))") }
        return Text("This reading doesn't fit the readings before and after this day.")
    }

    /// "+1,240 km in 2 days", counted from the day of the last reading.
    private func driven(_ distance: String) -> Text {
        let calendar = Calendar.current
        let days = vehicle.odometerDate.map {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: $0), to: calendar.startOfDay(for: date)).day ?? 0
        } ?? 0
        return switch days {
        case ...0: Text("+\(distance) today")
        case 1: Text("+\(distance) in a day")
        default: Text("+\(distance) in \(days) days")
        }
    }
}

extension View {
    /// Shakes sideways each time `trigger` goes up: a number that can't be.
    func shakes(_ trigger: Int) -> some View {
        modifier(Shake(trigger: trigger))
    }

    /// The sheet these pieces sit in: plain, the size of what it holds, or
    /// full height when there is more than the number (an expense).
    func entrySheet(height: CGFloat? = nil) -> some View {
        presentationDetents([height.map(PresentationDetent.height) ?? .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Color.surface)
    }
}

private struct Shake: ViewModifier {
    let trigger: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .phaseAnimator([0.0, -10, 10, -6, 6, 0], trigger: trigger) { view, offset in
                view.offset(x: reduceMotion ? 0 : offset)
            } animation: { _ in
                .linear(duration: 0.06)
            }
    }
}
