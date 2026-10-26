import SwiftData
import SwiftUI

struct VehicleEditor: View {
    let vehicle: Vehicle?
    var onSave: (Vehicle) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var plate = ""
    @State private var make = ""
    @State private var model = ""
    @State private var modelYear: Int?
    @State private var odometer: Int?
    @State private var nickname = ""
    @State private var unit = DistanceUnit.device
    @State private var showsMore = false
    @State private var deleting: Vehicle?
    @State private var failure: PersistenceFailure?
    @FocusState private var focus: Field?

    private enum Field {
        case plate, make, model, year, odometer, nickname
    }

    /// Model years motlo accepts: from the first cars anyone still drives to next year's.
    private static let years = 1900...(Calendar.current.component(.year, from: .now) + 1)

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
            .toolbar { toolbar }
            .confirmsDelete($deleting, title: Text("Delete this vehicle?"),
                            message: Text("Everything written down for it is deleted too, on every device that syncs with it."),
                            button: Text("Delete Vehicle")) { dismiss() }
            .persistenceAlert($failure)
            .onAppear(perform: load)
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

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save).disabled(make.nonEmpty == nil)
        }
        // The number pad has no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .year || focus == .odometer {
                Spacer()
                Button(nextField == nil ? "Done" : "Next", action: next)
            }
        }
    }

    // MARK: - The preview

    /// The plate and name as they will read in the Garage, filling in as you type.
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
                // Latin letters whatever language the keyboard is in: a
                // Turkish layout otherwise hands back İ for I.
                .keyboardType(.asciiCapable)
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
                    // A Golf is not a Ford: another make drops a model it doesn't have.
                    if !VehicleCatalogue.models(for: picked).contains(model) { model = "" }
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
            // No grouping: "2.020" would read back wrong in locales that group with a dot.
            TextField("Year", value: $modelYear, format: .number.grouping(.never), prompt: Text(verbatim: "2020"))
                .keyboardType(.numberPad)
                .focused($focus, equals: .year)
        }
    }

    /// A new vehicle's first reading, its unit picked beside it.
    private var odometerField: some View {
        InputField(title: "Odometer", isFocused: focus == .odometer) {
            HStack(spacing: 8) {
                TextField("Odometer", value: $odometer, format: .number.grouping(.never), prompt: Text(verbatim: "0"))
                    .keyboardType(.numberPad)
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

    /// The nickname: rarely set, so out of the way until asked for.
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

    /// The plate as it is stored: upper case, Latin letters (the İ a Turkish
    /// keyboard can still paste in becomes I), single spaces. Rewriting the field
    /// itself on every keystroke would move the cursor and drop fast typing.
    private var cleanPlate: String {
        plate.replacingOccurrences(of: "İ", with: "I").uppercased()
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // MARK: - Load and save

    private func load() {
        guard let vehicle else { return }
        plate = vehicle.plate ?? ""
        make = vehicle.make
        model = vehicle.model ?? ""
        modelYear = vehicle.modelYear
        nickname = vehicle.nickname ?? ""
        showsMore = !nickname.isEmpty
    }

    private func save() {
        let target = vehicle ?? Vehicle(distanceUnit: unit)
        if vehicle == nil { context.insert(target) }
        target.make = make.trimmed
        target.model = model.nonEmpty
        target.modelYear = modelYear.flatMap { Self.years.contains($0) ? $0 : nil }
        target.nickname = nickname.nonEmpty
        target.plate = cleanPlate.nonEmpty
        if vehicle == nil, let odometer, odometer > 0 {
            let reading = VehicleRecord(vehicle: target, kind: .odometer)
            reading.odometer = odometer
            context.insert(reading)
        }
        do {
            try context.saveOrRollback()
            onSave(target)
            dismiss()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}

struct InputField<Field: View>: View {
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
struct SuggestionChips: View {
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
