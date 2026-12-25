import AVFoundation
import PhotosUI
import SwiftUI
import YardCore

extension Nutrient {
    var title: String { rawValue.capitalized }
    static let formOrder: [Nutrient] = [.carbs, .sodium, .caffeine, .calories, .potassium, .magnesium, .fluids]
}

extension [Nutrient] {
    /// "carbs, sodium and caffeine"
    var sentence: String { map(\.rawValue).formatted(.list(type: .and)) }
}

/// Which page of the Foods question is showing. nil is the list.
enum FoodPage {
    /// nil adds a food. A kind adds a supplement in that category.
    case add(SupplementKind? = nil)
    case barcode(SupplementKind? = nil)
    /// Opens the camera straight away, to photograph a label.
    case photo(SupplementKind? = nil)
    case check(Food, isNew: Bool, note: String?, status: CheckStatus? = nil)
}

/// How a food was found, shown at the top of its check page.
enum CheckStatus: Equatable {
    case found
    case nameOnly
}

struct Card<Content: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .foregroundStyle(Color(theme.cardInk))
            .padding(.horizontal, 16).padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background { RoundedRectangle(cornerRadius: 18).fill(Color(theme.card)).shadow(color: .black.opacity(0.07), radius: 9, y: 5) }
    }
}

/// The athlete's foods, each with a star and a tap to edit.
struct FoodList: View {
    @Environment(\.theme) private var theme
    @Binding var foods: [Food]
    /// Setup shows only the names, with the page's message at the top. The Foods tab keeps the descriptions.
    var compact = false
    let open: (FoodPage) -> Void

    var body: some View {
        // Every section is on this one page, so the athlete can see where each item goes.
        section("Food and drinks", "Meals and drinks. The app can suggest these to reach your goals.",
                foods.indices.filter { foods[$0].canSuggest }, addTitle: "Add a food", kind: nil)
        section("Electrolytes", "Salt tablets, electrolyte mixes and drinks. Each one gets a schedule.",
                supplements(.electrolytes), addTitle: "Add electrolytes", kind: .electrolytes)
        section("Caffeine", "Caffeine gels, pills and drinks. Each one gets its times on the schedule.",
                supplements(.caffeine), addTitle: "Add caffeine", kind: .caffeine)
        section("Carb powder", "Powders and mixes for carbs. Each one gets a schedule.",
                supplements(.carbPowder), addTitle: "Add carb powder", kind: .carbPowder)
        section("Other supplements", "Gels and anything else you take on a schedule.",
                supplements(.gel, .other), addTitle: "Add another supplement", kind: .other)
    }

    private func supplements(_ kinds: SupplementKind...) -> [Int] {
        foods.indices.filter { !foods[$0].canSuggest && kinds.contains(foods[$0].kind) }
    }

    private func section(_ title: String, _ detail: String, _ rows: [Int], addTitle: String, kind: SupplementKind?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.yard(18, bold: true)).padding(.top, 6)
            if !compact { Text(detail).font(.yard(13)).foregroundStyle(Color(theme.mutedInk)) }
            if rows.isEmpty {
                if !compact { Text("None yet.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk)) }
            } else {
                Card {
                    ForEach(Array(rows.enumerated()), id: \.offset) { position, index in
                        if position > 0 { Rectangle().fill(Color(theme.line)).frame(height: 1) }
                        row($foods[index])
                    }
                }
            }
            Button(addTitle) { open(.add(kind)) }.buttonStyle(OutlineButton())
        }
    }

    private func row(_ food: Binding<Food>) -> some View {
        let f = food.wrappedValue
        return HStack(spacing: 10) {
            Button { open(.check(f, isNew: false, note: nil)) } label: {
                HStack(spacing: 10) {
                    Image(systemName: f.canSuggest ? "fork.knife" : "pills.fill")
                        .font(.system(size: 17, weight: .semibold)).frame(width: 38, height: 38)
                        .background(Color(theme.card.mixed(with: theme.farHill, 0.32)), in: .rect(cornerRadius: 12))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(f.name).font(.yard(14.5, bold: true))
                        if !compact {
                            Text(details(f)).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                            if !f.neededForSuggestions.isEmpty {
                                Text("Add \(f.neededForSuggestions.sentence) so it can be suggested.").font(.yard(13, bold: true)).foregroundStyle(Color(theme.accent))
                            }
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(StillButton())
            .accessibilityHint("Opens it for editing")
            if f.canSuggest {
                Button { food.wrappedValue.isFavorite.toggle() } label: {
                    Image(systemName: f.isFavorite ? "star.fill" : "star").font(.system(size: 22)).frame(width: 46, height: 46).contentShape(.rect)
                }
                .buttonStyle(StillButton())
                .foregroundStyle(Color(f.isFavorite ? theme.accent : theme.cardMutedInk))
                .accessibilityLabel("Favorite: \(f.name)").accessibilityAddTraits(f.isFavorite ? .isSelected : [])
            }
        }
        .padding(.vertical, 9)
    }

    private func details(_ f: Food) -> String {
        let amounts = Nutrient.formOrder.compactMap { n in
            f.label[n].flatMap { $0 > 0 ? "\($0.formatted(.number.precision(.fractionLength(0...1))))\(n.unit.isEmpty ? "" : " " + n.unit) \(n.rawValue)" : nil }
        }
        let serving = (f.serving ?? "").isEmpty ? "Per serving" : "Per \(f.serving!)"
        return serving + ": " + (amounts.isEmpty ? "nothing listed" : amounts.prefix(3).joined(separator: ", "))
    }
}

/// Three ways to add a food.
struct AddFoodPage: View {
    @Environment(\.theme) private var theme
    /// The category a new supplement goes into. nil for a food.
    var kind: SupplementKind? = nil
    let back: () -> Void
    let open: (FoodPage) -> Void
    /// Opens the camera as soon as the page appears.
    var startsWithPhoto = false
    @State private var openedPhoto = false
    @State private var showsCamera = false
    @State private var showsPhotos = false
    @State private var picked: PhotosPickerItem?
    @State private var isReading = false
    @State private var problem: String?

    private func takePhoto() {
        problem = nil
        if PhotoCamera.works { showsCamera = true } else { showsPhotos = true }
    }

    var body: some View {
        SetupPage(title: kind.map { $0 == .other ? "Add a supplement" : "Add \($0.title.lowercased())" } ?? "Add a food", back: back) {
            Tile(title: "Scan the barcode", detail: "Fills in the nutrition for you. Needs internet.", icon: "barcode.viewfinder", isOn: false) { open(.barcode(kind)) }
            Tile(title: "Photograph the label", detail: "For anything the barcode doesn't find", icon: "camera", isOn: false) { takePhoto() }
            Tile(title: "Type it in", detail: "Works with no signal", icon: "pencil", isOn: false) { open(.check(Food.new(kind: kind), isNew: true, note: nil)) }
            if PhotoCamera.works { Button("Choose a label photo") { problem = nil; showsPhotos = true }.buttonStyle(OutlineButton()) }
            if isReading { ProgressView("Reading the label") }
            if let problem { Text(problem).font(.yard(13.5)) }
        } footer: { EmptyView() }
        .disabled(isReading)
        .task {
            if startsWithPhoto, !openedPhoto { openedPhoto = true; takePhoto() }
        }
        .photosPicker(isPresented: $showsPhotos, selection: $picked, matching: .images)
        .onChange(of: picked) {
            guard let item = picked else { return }
            picked = nil
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                await read(data.flatMap(UIImage.init(data:)))
            }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            PhotoCamera { photo in
                showsCamera = false
                if let photo { Task { await read(photo) } }
            }
            .ignoresSafeArea()
        }
    }

    private func read(_ photo: UIImage?) async {
        isReading = true
        defer { isReading = false }
        guard let image = photo?.cgImage else { problem = "That photo couldn't be opened. Try another one."; return }
        let orientation = CGImagePropertyOrientation(photo!.imageOrientation)
        let result = await Task.detached { try? LabelReader.read(image, orientation: orientation) }.value
        guard let result, result.label != NutritionLabel() else {
            problem = "No nutrition numbers were found. Try again with the label flat, close and well lit, or type it in."
            return
        }
        open(.check(Food.new(serving: result.serving, label: result.label, kind: kind), isNew: true,
                    note: "Read from your photo. Check every number against the label."))
    }
}

struct BarcodePage: View {
    @Environment(\.theme) private var theme
    /// The category a new supplement goes into. nil for a food.
    var kind: SupplementKind? = nil
    let back: () -> Void
    let open: (FoodPage) -> Void
    @State private var canScan = false
    @State private var typed = ""
    @State private var isSearching = false
    @State private var problem: String?
    /// What the database couldn't give, so the athlete is offered a label photo.
    @State private var missing: Missing?

    private enum Missing {
        case notFound
        case nameOnly(ScannedFood)
    }

    var body: some View {
        SetupPage(title: "Scan the barcode", back: back) {
            if canScan {
                BarcodeScanner { find($0) }
                    .overlay { Viewfinder(isBusy: isSearching) }
                    .frame(height: 240).clipShape(.rect(cornerRadius: 22))
                    .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color(theme.card), lineWidth: 3))
                    .accessibilityLabel("Camera. Point it at the barcode.")
                Text("Hold the phone about a hand's width from the barcode. Keep it flat and in the light.")
                    .font(.yard(13)).foregroundStyle(Color(theme.mutedInk)).multilineTextAlignment(.center)
            } else {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "camera.fill").font(.system(size: 17, weight: .semibold)).frame(width: 40, height: 40)
                        .background(Color(theme.card), in: .rect(cornerRadius: 12))
                        .accessibilityHidden(true)
                    Text("The camera isn't available. Type the number under the barcode, or allow the camera in the Settings app.")
                        .font(.yard(13.5)).foregroundStyle(Color(theme.cardInk))
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(theme.card), in: .rect(cornerRadius: 18))
            }
            Field(label: canScan ? "Or type the number" : "Barcode number") {
                TextField("Barcode number", text: $typed, prompt: Text("Barcode number").foregroundStyle(Color(theme.cardMutedInk))).keyboardType(.numberPad).accessibilityLabel("Barcode number")
            }
            if let problem {
                Text(problem).font(.yard(13.5))
                Button("Type it in instead") { open(.check(Food.new(kind: kind), isNew: true, note: nil)) }.buttonStyle(OutlineButton())
            }
        } footer: {
            Button { find(typed) } label: { if isSearching { ProgressView().tint(Color(theme.onButton)) } else { Text("Look it up") } }
                .buttonStyle(MainButton()).disabled(typed.isEmpty || isSearching)
        }
        .task {
            if BarcodeScanner.isSupported, await AVCaptureDevice.requestAccess(for: .video) { canScan = BarcodeScanner.works }
        }
        .alert(missingTitle, isPresented: Binding(get: { missing != nil }, set: { if !$0 { missing = nil } })) {
            Button("Take a photo") { open(.photo(kind)) }
            Button("Type it in") { typeIn() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(missingMessage)
        }
    }

    private var missingTitle: String {
        if case .nameOnly? = missing { return "Nutrition not in the database" }
        return "Not in the database"
    }

    private var missingMessage: String {
        if case .nameOnly? = missing { return "The database has the name but not the carbs or calories. Take a photo of the label for better info." }
        return "This food isn't in the database. Take a photo of the label for better info."
    }

    /// Carries on by hand, with whatever the database did give.
    private func typeIn() {
        switch missing {
        case .nameOnly(let food):
            open(.check(Food.new(name: food.name, serving: food.serving, label: food.label, kind: kind), isNew: true,
                        note: "Name from Open Food Facts. Copy the nutrition from the package.", status: .nameOnly))
        case .notFound, nil:
            open(.check(Food.new(kind: kind), isNew: true, note: nil))
        }
    }

    private func find(_ text: String) {
        guard !isSearching else { return }
        let codes = Barcode.candidates(text)
        guard !codes.isEmpty else { problem = "That number doesn't look right. Check each digit, including the small ones at the ends."; return }
        isSearching = true
        problem = nil
        Task {
            let result = await FoodLookup.find(codes)
            isSearching = false
            guard !Task.isCancelled else { return }
            switch result {
            case .notFound: missing = .notFound
            case .noAnswer: problem = "The food database couldn't be reached. Check your signal and try again, or type it in."
            case .found(let food) where food.label[.carbs] == nil && food.label[.calories] == nil:
                missing = .nameOnly(food)
            case .found(let food):
                let hasCarbs = food.label[.carbs] != nil
                let note = hasCarbs
                    ? "From Open Food Facts, which anyone can edit. Check every number against the package."
                    : "The database doesn't have the carbs. Copy them from the package."
                open(.check(Food.new(name: food.name, serving: food.serving, label: food.label, kind: kind), isNew: true,
                            note: note, status: hasCarbs ? .found : nil))
            }
        }
    }
}

/// Corner brackets and a sweeping line over the camera, so it's clear where the barcode goes.
struct Viewfinder: View {
    let isBusy: Bool
    @State private var sweeps = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height, c: CGFloat = 30
            Path { p in
                p.move(to: CGPoint(x: 0, y: c)); p.addLine(to: .zero); p.addLine(to: CGPoint(x: c, y: 0))
                p.move(to: CGPoint(x: w - c, y: 0)); p.addLine(to: CGPoint(x: w, y: 0)); p.addLine(to: CGPoint(x: w, y: c))
                p.move(to: CGPoint(x: w, y: h - c)); p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: w - c, y: h))
                p.move(to: CGPoint(x: c, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.addLine(to: CGPoint(x: 0, y: h - c))
            }
            .stroke(.white, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            .shadow(color: .black.opacity(0.35), radius: 3)

            if !isBusy {
                Rectangle().fill(.white.opacity(0.85)).frame(width: w - 60, height: 2)
                    .shadow(color: .white, radius: 4)
                    .position(x: w / 2, y: sweeps ? h - 50 : 50)
                    .onAppear { withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { sweeps = true } }
            }
            if isBusy {
                ProgressView().controlSize(.large).tint(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.black.opacity(0.35))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Every number for one food, checked by the athlete before saving.
struct FoodForm: View {
    @Environment(\.theme) private var theme
    @State var food: Food
    let isNew: Bool
    let note: String?
    var status: CheckStatus? = nil
    let back: () -> Void
    let save: (Food) -> Void
    let delete: () -> Void
    @State private var confirmsDelete = false

    /// Carbs and calories must be entered before saving. 0 counts as entered.
    private var missingRequired: [Nutrient] { [Nutrient.carbs, .calories].filter { food.label[$0] == nil } }
    private var tooHigh: [Nutrient] { food.shownNutrients.filter { n in food.label[n].map { !n.isPlausible($0) } ?? false } }
    private var name: String { food.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        SetupPage(title: isNew ? (note == nil ? "Type it in" : "Check the label") : "Edit food", message: note, back: back) {
            if let status { statusLine(status) }
            Field(label: "Name") { TextField("Name", text: $food.name, prompt: Text("Name").foregroundStyle(Color(theme.cardMutedInk))).textInputAutocapitalization(.words).submitLabel(.done).accessibilityLabel("Name") }
            Field(label: "One serving is") {
                TextField("One serving is", text: Binding { food.serving ?? "" } set: { food.serving = $0 },
                          prompt: Text("1 gel, 1 scoop, 1 can").foregroundStyle(Color(theme.cardMutedInk)))
                    .textInputAutocapitalization(.never).submitLabel(.done).accessibilityLabel("One serving is")
            }
            Segments(options: [("Food or drink", true), ("Supplement", false)], selection: $food.canSuggest)
            if !food.canSuggest {
                Field(label: "Is it a gel?") {
                    Picker("Is it a gel?", selection: Binding(get: { food.supplementKind == .gel ? SupplementKind.gel : .other }, set: { food.supplementKind = $0 })) {
                        Text("Gel").tag(SupplementKind.gel)
                        Text("Not a gel").tag(SupplementKind.other)
                    }
                    .pickerStyle(.segmented).labelsHidden()
                }
                Text("Goes under \(food.kind.title). The app moves it by what the label says.")
                    .font(.yard(13)).foregroundStyle(Color(theme.mutedInk))
            }
            Text(food.canSuggest ? "The app can suggest this to reach the goals." : "Gels, carb powder, electrolytes, caffeine and pills. You choose when to take it later.")
                .font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            nutritionPanel
            if !tooHigh.isEmpty { Text("Check \(tooHigh.sentence). That's too high for one serving.").font(.yard(13.5, bold: true)) }
            if !missingRequired.isEmpty { Text("Enter \(missingRequired.sentence) to save.").font(.yard(13.5, bold: true)) }
            if !food.neededForSuggestions.isEmpty {
                Text("You can save now, but it won't be suggested until \(food.neededForSuggestions.sentence) \(food.neededForSuggestions.count == 1 ? "is" : "are") filled in.")
                    .font(.yard(13.5))
            }
            if !isNew { Button("Delete food") { confirmsDelete = true }.buttonStyle(OutlineButton()) }
        } footer: {
            Button("Save food") {
                food.name = name
                food.serving = food.serving?.trimmingCharacters(in: .whitespacesAndNewlines)
                if !food.canSuggest { food.isFavorite = false }
                save(food)
            }
            .buttonStyle(MainButton()).disabled(name.isEmpty || !tooHigh.isEmpty || !missingRequired.isEmpty)
        }
        .confirmationDialog("Delete \(name)?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: delete)
        }
    }

    /// Says whether the database found the food, so the athlete knows if the scan worked.
    private func statusLine(_ status: CheckStatus) -> some View {
        let found = status == .found
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: found ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color(theme.accent))
                .accessibilityHidden(true)
            Text(found ? "Found in the database. Check the numbers against the package."
                       : "Name only. Take a photo of the label for the numbers, or type them in.")
                .font(.yard(13.5, bold: true))
                .foregroundStyle(Color(theme.cardInk))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(theme.card), in: .rect(cornerRadius: 16))
    }

    /// Styled like a package's nutrition label: one row per nutrient, a count of what's filled in.
    private var nutritionPanel: some View {
        let shown = food.shownNutrients
        let filled = shown.filter { food.label[$0] != nil }.count
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Nutrition").font(.yard(20, bold: true))
                Spacer(minLength: 8)
                Text("\(filled) of \(shown.count) filled").font(.yard(12.5, bold: true)).foregroundStyle(Color(theme.cardMutedInk))
            }
            if food.canSuggest {
                Segments(options: [("Food", false), ("Drink", true)], selection: Binding(get: { food.isDrink == true }, set: { food.isDrink = $0 }))
            }
            ProgressView(value: Double(filled), total: Double(shown.count))
                .tint(Color(theme.accent))
                .accessibilityLabel("\(filled) of \(shown.count) nutrients filled")
            Text("Per one serving. Carbs and calories are required. Enter 0 if there are none. Leave other rows empty if the label doesn't list them.")
                .font(.yard(12.5)).foregroundStyle(Color(theme.cardMutedInk))
                .padding(.bottom, 4)
            Card {
                ForEach(shown, id: \.self) { n in
                    if n != shown.first { Rectangle().fill(Color(theme.line)).frame(height: 1) }
                    nutrientRow(n)
                }
            }
        }
        .padding(.top, 6)
    }

    private func nutrientRow(_ n: Nutrient) -> some View {
        let high = tooHigh.contains(n)
        return HStack(spacing: 12) {
            Image(systemName: n.symbol)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 36, height: 36)
                .background(Color(theme.card.mixed(with: theme.farHill, 0.32)), in: .rect(cornerRadius: 12))
                .foregroundStyle(high ? Color.red : Color(theme.cardInk))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(n.title).font(.yard(15, bold: true))
                Text(high ? "Too high for one serving" : (n.unit.isEmpty ? "Count" : n.unit))
                    .font(.yard(12.5, bold: high))
                    .foregroundStyle(high ? Color.red : Color(theme.cardMutedInk))
            }
            Spacer(minLength: 8)
            NumberField(label: n.unit.isEmpty ? n.title : "\(n.title), \(n.unit)", prompt: n == .carbs || n == .calories ? "Required" : "Not listed", inline: true, value: $food.label[n])
        }
        .padding(.vertical, 11)
    }
}

extension Food {
    /// A new food, or a new supplement in the given category.
    static func new(name: String = "", serving: String? = nil, label: NutritionLabel = NutritionLabel(), kind: SupplementKind? = nil) -> Food {
        var food = Food(name: name, serving: serving, label: label, canSuggest: kind == nil)
        food.supplementKind = kind
        return food
    }

    /// Only what matters for this food. Food: carbs and calories. Drinks add fluids and caffeine.
    /// Pills, powders and other schedule items keep every nutrient, since a sodium pill has to be entered somewhere.
    var shownNutrients: [Nutrient] {
        if !canSuggest { return Nutrient.formOrder }
        return isDrink == true ? [.carbs, .calories, .fluids, .caffeine] : [.carbs, .calories]
    }
}

extension Nutrient {
    /// The icon beside its row on the nutrition panel.
    var symbol: String {
        switch self {
        case .carbs: "leaf.fill"
        case .sodium: "burst.fill"
        case .caffeine: "cup.and.saucer.fill"
        case .calories: "flame.fill"
        case .potassium: "bolt.fill"
        case .magnesium: "sparkle"
        case .fluids: "drop.fill"
        }
    }
}
