import SwiftData
import SwiftUI

/// A new reading in a light blue sheet over the Garage. One thing to look at, the
/// number, with the last reading waiting faintly in its place and one quiet
/// line of how far the car has gone; its own keypad, and Save under the
/// thumb. The day is part of the title ("Today"), and choosing another puts a
/// calendar where the keypad was. Blue only where something happens: the
/// caret, the distance gained, the day, Save (2026-10-27: an all-blue sheet
/// smothered; a form's Cancel and a floating date chip didn't belong).
struct OdometerEditor: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool
    @State private var reading = ""
    @State private var date = Date.now
    /// The calendar in the keypad's place.
    @State private var choosesDay = false
    /// Counts the times the number turned wrong, to shake it each time.
    @State private var shakes = 0
    @State private var saved = false
    @State private var failure: PersistenceFailure?

    /// 9,999,999: more than any car is driven, and still fits the width.
    private static let maxDigits = 7

    var body: some View {
        VStack(spacing: 0) {
            bar
            // The calendar takes the number's place as well as the keypad's,
            // so the sheet keeps its height either way.
            if choosesDay {
                calendar.frame(height: Self.readoutHeight + Self.padHeight)
            } else {
                VStack(spacing: 8) {
                    number
                    change
                }
                .frame(height: Self.readoutHeight)
                keypad.frame(height: Self.padHeight)
            }
            saveButton.padding(.top, 14)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .foregroundStyle(Color.ink)
        .presentationDetents([.height(590)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.sheet)
        .persistenceAlert($failure)
        .sensoryFeedback(.selection, trigger: reading)
        .sensoryFeedback(.error, trigger: shakes)
        .sensoryFeedback(.success, trigger: saved)
        .onChange(of: isWrong) { _, wrong in
            if wrong { shakes += 1 }
        }
        // A hardware keyboard types too.
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(characters: .decimalDigits) { press in
            press.characters.forEach(type)
            return .handled
        }
        .onKeyPress(.delete) {
            delete()
            return .handled
        }
        .onAppear { focused = true }
    }

    /// The title with its day under it, and a close button, as on the
    /// system's own half sheets; pulling the sheet down closes it too.
    private var bar: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Odometer").font(.title3.weight(.bold))
                Button {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { choosesDay.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Text(verbatim: dayTitle)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.bold))
                            .rotationEffect(.degrees(choosesDay ? 180 : 0))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.brand)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Date"))
                .accessibilityValue(Text(verbatim: dayTitle))
            }
            Spacer()
            Button("Close", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.brand)
                .frame(width: 30, height: 30)
                .background(Color.brand.opacity(0.1), in: .circle)
                .buttonStyle(.plain)
        }
    }

    /// "Today", "Yesterday", or the day itself.
    private var dayTitle: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return String(localized: "Today") }
        if calendar.isDateInYesterday(date) { return String(localized: "Yesterday") }
        return date.formatted(.dateTime.day().month(.wide))
    }

    /// Picking a day puts the keypad back.
    private var calendar: some View {
        DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(Color.brand)
            .onChange(of: date) {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { choosesDay = false }
            }
    }

    private var saveButton: some View {
        Button(action: save) {
            // Faint until there is a reading to save, then the one solid block.
            Text("Save")
                .font(.headline)
                .foregroundStyle(fits ? Color.white : Color.brand.opacity(0.4))
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(fits ? Color.brand : Color.brand.opacity(0.1), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .disabled(!fits)
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: fits)
    }

    // MARK: - The number

    /// Grouped as it reads ("79,998"); what is typed is kept as bare digits.
    private var number: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            HStack(spacing: 2) {
                Text(verbatim: shown.formatted())
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(reading.isEmpty ? Color.inkMuted.opacity(0.4) : isWrong ? Color.overdue : Color.ink)
                    .contentTransition(.numericText(value: Double(shown)))
                    .minimumScaleFactor(0.6)
                caret
            }
            Text(verbatim: vehicle.distanceUnit.symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.inkMuted)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .phaseAnimator([0.0, -10, 10, -6, 6, 0], trigger: shakes) { number, offset in
            number.offset(x: reduceMotion ? 0 : offset)
        } animation: { _ in
            .linear(duration: 0.06)
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: shown)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Odometer"))
        .accessibilityValue(Text(verbatim: reading.isEmpty ? "" : vehicle.distanceUnit.format(value)))
    }

    /// The typed number, or until then the last reading to type over.
    private var shown: Int {
        reading.isEmpty ? vehicle.odometer ?? 0 : value
    }

    /// Where the next digit goes, blinking as a field's would.
    private var caret: some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(Color.brand)
            .frame(width: 3, height: 44)
            .phaseAnimator([1.0, 0.0]) { caret, phase in
                caret.opacity(reduceMotion ? 1 : phase)
            } animation: { _ in
                .easeInOut(duration: 0.5)
            }
    }

    // MARK: - How far since the last reading

    @ViewBuilder
    private var change: some View {
        if let current = vehicle.odometer {
            let unit = vehicle.distanceUnit
            if isWrong {
                line(wrong, systemImage: "exclamationmark.circle.fill", tint: .overdue)
            } else if value > current {
                line(driven(unit.format(value - current)), systemImage: "arrow.up.right", tint: .brand)
            } else {
                line(lastReading(unit.format(current)), systemImage: "gauge.with.dots.needle.33percent", tint: .inkMuted)
            }
        } else {
            line(Text("The first reading for this car."), systemImage: "gauge.with.dots.needle.33percent", tint: .inkMuted)
        }
    }

    /// Which way it is off, in one line: "Can't be below 78,758 km".
    private var wrong: Text {
        let bounds = vehicle.readingBounds(on: date)
        let unit = vehicle.distanceUnit
        if let floor = bounds.floor, value < floor { return Text("Can't be below \(unit.format(floor))") }
        if let ceiling = bounds.ceiling, value > ceiling { return Text("Can't be above \(unit.format(ceiling))") }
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

    /// "Last reading 78,758 km · 25 Oct".
    private func lastReading(_ distance: String) -> Text {
        let day = vehicle.odometerDate.map { Text(verbatim: " · \($0.short)") } ?? Text(verbatim: "")
        return Text("Last reading \(distance)") + day
    }

    /// One quiet line under the number, in the colour of what it says.
    private func line(_ text: Text, systemImage: String, tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
            text.contentTransition(.numericText())
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(tint)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(minHeight: 36)
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: value)
    }

    // MARK: - The keypad

    /// Its own rather than the system's: the sheet stays one piece and
    /// nothing slides up over the Garage. Bare digits, as on a
    /// phone's keypad; a soft circle shows under the one pressed.
    private var keypad: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 4) {
            ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]], id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { digit in key(digit) }
                }
            }
            GridRow {
                Color.clear.frame(height: Self.keyHeight)
                key("0")
                Button(action: delete) {
                    Image(systemName: "delete.backward")
                        .font(.title3.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: Self.keyHeight)
                        .contentShape(.rect)
                }
                .buttonStyle(KeyStyle())
                .disabled(reading.isEmpty)
                .accessibilityLabel(Text("Delete"))
            }
        }
    }

    private static let keyHeight: CGFloat = 66
    private static let padHeight: CGFloat = 4 * keyHeight + 3 * 4
    /// The number and the line under it.
    private static let readoutHeight: CGFloat = 150

    private func key(_ digit: String) -> some View {
        Button { type(Character(digit)) } label: {
            Text(verbatim: digit)
                .font(.system(size: 30, weight: .medium, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: Self.keyHeight)
        }
        .buttonStyle(KeyStyle())
    }

    private func type(_ digit: Character) {
        guard digit.isWholeNumber, reading.count < Self.maxDigits else { return }
        // No leading zero: an odometer never reads "0123".
        if reading.isEmpty, digit == "0" { return }
        reading.append(digit)
    }

    private func delete() {
        if !reading.isEmpty { reading.removeLast() }
    }

    // MARK: - The rule

    private var value: Int { NumberText.positiveInt(reading) ?? 0 }

    /// The same rule as every other reading: none on an earlier day higher,
    /// none on a later day lower. A day in the past can take a lower one.
    private var fits: Bool {
        value > 0 && vehicle.readingFits(value, on: date)
    }

    /// Said only once as many digits are typed as the last reading has, or
    /// more: before that it is a number still being typed, not a mistake.
    private var isWrong: Bool {
        guard value > 0, !fits, let current = vehicle.odometer else { return false }
        return String(value).count >= String(current).count
    }

    private func save() {
        let entry = VehicleRecord(vehicle: vehicle, kind: .odometer, date: date)
        entry.odometer = value
        context.insert(entry)
        do {
            try context.saveOrRollback()
            saved = true
            dismiss()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}

/// A key of the keypad: the bare digit, a soft circle behind it while pressed.
private struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.ink)
            .background {
                Circle()
                    .fill(Color.brand.opacity(configuration.isPressed ? 0.12 : 0))
                    .frame(width: 64, height: 64)
            }
            .contentShape(.rect)
    }
}
