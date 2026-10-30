import SwiftData
import SwiftUI

struct VehicleEditor: View {
    let vehicle: Vehicle?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    /// A new vehicle comes forward; editing one never changes which is shown.
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @State private var plate: String
    @State private var make: String
    @State private var model: String
    // Text, as every number in motlo is typed (`NumberField`): read as it is
    // typed, not only once the field is left, so Save never misses it.
    @State private var yearText: String
    @State private var odometerText = ""
    @State private var nickname: String
    @State private var unit = DistanceUnit.device
    /// The nickname is rarely set, so it waits behind "More Details".
    @State private var showsMore: Bool
    @State private var deleting: Vehicle?
    @State private var failure: PersistenceFailure?
    @FocusState private var focus: Field?

    private enum Field {
        case plate, make, model, year, odometer, nickname
    }

    /// Model years motlo accepts: from the first cars anyone still drives to next year's.
    private static let years = 1900...(Calendar.current.component(.year, from: .now) + 1)

    init(vehicle: Vehicle?) {
        self.vehicle = vehicle
        _plate = State(initialValue: vehicle?.plate ?? "")
        _make = State(initialValue: vehicle?.make ?? "")
        _model = State(initialValue: vehicle?.model ?? "")
        _yearText = State(initialValue: vehicle?.modelYear.map(String.init) ?? "")
        _nickname = State(initialValue: vehicle?.nickname ?? "")
        _showsMore = State(initialValue: vehicle?.nickname?.nonEmpty != nil)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    preview
                    plateField
                    makeField
                    modelField
                    HStack(alignment: .top, spacing: 12) {
                        yearField
                        if vehicle == nil { odometerField }
                    }
                    // Said once the year is whole or left, not at its first digit.
                    if !yearFits, yearText.count >= 4 || focus != .year {
                        Text("The year goes from \(String(Self.years.lowerBound)) to \(String(Self.years.upperBound)).")
                            .font(.footnote)
                            .foregroundStyle(Color.overdue)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }
                    if vehicle == nil {
                        Text("The odometer is kept in the records as the first reading.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }
                    moreDetails
                    if vehicle != nil { deleteButton }
                }
                .padding(16)
                .animation(.snappy(duration: 0.2), value: focus)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.canvas)
            .onSubmit(next)
            .navigationTitle(vehicle == nil ? "New Vehicle" : "Edit Vehicle")
            .navigationBarTitleDisplayMode(.inline)
            .entryToolbar(canSave: make.nonEmpty != nil && yearFits, hasChanges: hasChanges, save: save)
            .toolbar { keyboardBar }
            .confirmsDelete($deleting) { dismiss() }
            .persistenceAlert($failure)
            // Tidied once the plate is left, when nothing is being typed into it.
            .onChange(of: focus) { old, _ in
                if old == .plate { plate = cleanPlate }
            }
            .task {
                // Not while the sheet is still sliding up: the form would jump.
                guard vehicle == nil else { return }
                try? await Task.sleep(for: .milliseconds(500))
                focus = .plate
            }
        }
        .presentationBackground(Color.canvas)
    }

    private var hasChanges: Bool {
        plate != (vehicle?.plate ?? "") || make != (vehicle?.make ?? "") || model != (vehicle?.model ?? "")
            || yearText != (vehicle?.modelYear.map(String.init) ?? "") || !odometerText.isEmpty
            || nickname != (vehicle?.nickname ?? "")
    }

    @ToolbarContentBuilder
    private var keyboardBar: some ToolbarContent {
        // The number pad has no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .year || focus == .odometer {
                Spacer()
                Button(nextField == nil ? "Done" : "Next", action: next)
            }
        }
    }

    // MARK: - The preview

    private var preview: some View {
        VStack(spacing: 10) {
            PlateView(text: cleanPlate.nonEmpty ?? String(localized: "ABC 123"), height: 44)
                .opacity(cleanPlate.isEmpty ? 0.3 : 1)
                .onTapGesture { focus = .plate }
            previewName
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .accessibilityHidden(true)
    }

    private var previewName: Text {
        let makeText = make.nonEmpty.map { Text(verbatim: $0) } ?? Text("Make").foregroundStyle(.tertiary)
        let modelText = model.nonEmpty.map { Text(verbatim: $0) } ?? Text("Model").foregroundStyle(.tertiary)
        let yearText = modelYear.map { Text(verbatim: String($0)).foregroundStyle(.secondary) }
            ?? Text("Year").foregroundStyle(.tertiary)
        return Text("\(makeText) \(modelText) · \(yearText)")
    }

    // MARK: - Fields

    private var plateField: some View {
        InputField(title: "Plate", isFocused: focus == .plate) {
            // The example is translated, not the field: plates are stored as
            // typed and motlo does not know a country's format.
            TextField("Plate", text: $plate, prompt: Text("ABC 123"))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .focused($focus, equals: .plate)
                .submitLabel(.next)
        }
    }

    private var makeField: some View {
        VStack(alignment: .leading, spacing: 8) {
            InputField(title: "Make", isFocused: focus == .make) {
                TextField("Make", text: $make, prompt: Text(verbatim: "Toyota"))
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .make)
                    .submitLabel(.next)
            }
            let options = VehicleCatalogue.suggestions(for: make, in: VehicleCatalogue.makes)
            if focus == .make, !options.isEmpty {
                SuggestionChips(options: options) { picked in
                    // A Golf is not a Ford: another make drops a model of the old
                    // one's list; a model typed by hand stays.
                    let isListed = { (make: String) in
                        VehicleCatalogue.models(for: make).contains { $0.caseInsensitiveCompare(model) == .orderedSame }
                    }
                    if isListed(make), !isListed(picked) { model = "" }
                    make = picked
                    focus = .model
                }
            }
        }
    }

    private var modelField: some View {
        VStack(alignment: .leading, spacing: 8) {
            InputField(title: "Model", isFocused: focus == .model) {
                TextField("Model", text: $model, prompt: Text(verbatim: "Corolla"))
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .model)
                    .submitLabel(.next)
            }
            let options = VehicleCatalogue.suggestions(for: model, in: VehicleCatalogue.models(for: make))
            if focus == .model, !options.isEmpty {
                SuggestionChips(options: options) { picked in
                    model = picked
                    focus = .year
                }
            }
        }
    }

    private var yearField: some View {
        InputField(title: "Year", isFocused: focus == .year) {
            NumberField(title: "Year", text: $yearText, maxDigits: 4, prompt: Text(verbatim: "2020"))
                .focused($focus, equals: .year)
        }
    }

    private var odometerField: some View {
        InputField(title: "Odometer", isFocused: focus == .odometer) {
            HStack(spacing: 8) {
                NumberField(title: "Odometer", text: $odometerText, maxDigits: OdometerEditor.maxDigits,
                            prompt: Text(verbatim: "0"))
                    .focused($focus, equals: .odometer)
                unitMenu
            }
        }
    }

    private var unitMenu: some View {
        Menu {
            Picker("Distance Unit", selection: $unit) {
                ForEach(DistanceUnit.allCases, id: \.self) { Text($0.title).tag($0) }
            }
        } label: {
            HStack(spacing: 3) {
                Text(verbatim: unit.symbol)
                Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold))
            }
            .foregroundStyle(.secondary)
            .contentShape(.rect)
        }
        .accessibilityLabel(Text("Distance Unit"))
        .accessibilityValue(Text(unit.title))
    }

    private var moreDetails: some View {
        VStack(alignment: .leading, spacing: 18) {
            Button {
                withAnimation(.snappy(duration: 0.25)) { showsMore.toggle() }
            } label: {
                HStack {
                    Text("More Details")
                    Spacer()
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(showsMore ? 180 : 0))
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            if showsMore {
                InputField(title: "Nickname", isFocused: focus == .nickname) {
                    TextField("Nickname", text: $nickname, prompt: Text("Optional"))
                        .focused($focus, equals: .nickname)
                        .submitLabel(.done)
                }
            }
        }
    }

    private var deleteButton: some View {
        Button("Delete Vehicle", role: .destructive) { deleting = vehicle }
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Color.surface, in: .rect(cornerRadius: 14, style: .continuous))
            .padding(.top, 8)
    }

    /// Asked, not dropped on saving: "20250" says nothing without it.
    private var yearFits: Bool {
        modelYear.map(Self.years.contains) ?? true
    }

    private var modelYear: Int? {
        NumberText.positiveInt(yearText)
    }

    // MARK: - Moving down the form

    private var order: [Field] {
        [.plate, .make, .model, .year] + (vehicle == nil ? [.odometer] : []) + (showsMore ? [.nickname] : [])
    }

    private var nextField: Field? {
        guard let focus, let index = order.firstIndex(of: focus), index + 1 < order.count else { return nil }
        return order[index + 1]
    }

    private func next() {
        focus = nextField
    }

    /// The plate as it is stored: upper case, single spaces, any script (a
    /// Turkish keyboard's İ becomes I, as plates write it). Rewriting the field
    /// itself on every keystroke would move the cursor and drop fast typing.
    private var cleanPlate: String {
        plate.replacingOccurrences(of: "İ", with: "I").uppercased()
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // MARK: - Save

    /// Asks the rule once more before writing, whatever the button showed.
    private func save() -> Bool {
        guard make.nonEmpty != nil, yearFits else { return false }
        let target = vehicle ?? Vehicle(distanceUnit: unit)
        if vehicle == nil { context.insert(target) }
        target.make = make.trimmed
        target.model = model.nonEmpty
        target.modelYear = modelYear
        target.nickname = nickname.nonEmpty
        target.plate = cleanPlate.nonEmpty
        if vehicle == nil, let odometer = NumberText.positiveInt(odometerText) {
            let reading = VehicleRecord(vehicle: target, kind: .odometer)
            reading.odometer = odometer
            context.insert(reading)
        }
        do {
            try context.saveOrRollback()
            if vehicle == nil { selectedVehicleID = target.id.uuidString }
            return true
        } catch {
            failure = PersistenceFailure(error)
            return false
        }
    }
}

private struct InputField<Field: View>: View {
    let label: Text
    var isFocused = false
    @ViewBuilder let field: Field

    init(title: LocalizedStringKey, isFocused: Bool = false, @ViewBuilder field: () -> Field) {
        self.label = Text(title)
        self.isFocused = isFocused
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            label
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            field
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .frame(minHeight: 50)
                .background(Color.surface, in: .rect(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.brand, lineWidth: 1.5)
                        .opacity(isFocused ? 1 : 0)
                }
                .animation(.snappy(duration: 0.15), value: isFocused)
        }
    }
}

/// Names to take instead of typing the rest, in one row that scrolls. Ignoring
/// them keeps what was typed.
private struct SuggestionChips: View {
    let options: [String]
    let pick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { option in
                    Chip(title: Text(verbatim: option)) { pick(option) }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        // Edge to edge, past the form's margins.
        .padding(.horizontal, -16)
        .transition(.opacity)
    }
}
