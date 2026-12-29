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

/// Which food page is open over the list.
enum FoodPage {
    /// The scanner, with the other ways to add below it. A kind adds a supplement in that category.
    case add(SupplementKind? = nil)
    case search(SupplementKind? = nil)
    /// Opens the camera straight away, to photograph a label.
    case photo(SupplementKind? = nil)
    case past
    /// The source keeps a found food's serving sizes, so another one can be picked.
    case check(Food, isNew: Bool, note: String?, status: CheckStatus? = nil, source: ScannedFood? = nil)
}

/// Adding and editing foods, the same in the profile, setup and the Foods tab.
struct FoodFlow: View {
    @Binding var foods: [Food]
    @Binding var page: FoodPage?
    let allergies: [String]
    let past: [Food]
    let remove: (UUID) -> Void

    var body: some View {
        switch page {
        case nil: EmptyView()
        case .add(let kind): AddFoodPage(kind: kind, back: { page = nil }, open: { page = $0 })
        case .search(let kind): SearchPage(kind: kind, back: { page = .add(kind) }, open: { page = $0 })
        case .photo(let kind): LabelPhotoPage(kind: kind, back: { page = .add(kind) }, open: { page = $0 })
        case .past: PastFoodsPage(past: past, allergies: allergies, back: { page = nil }) { foods += $0; page = nil }
        case .check(let food, let isNew, let note, let status, let source):
            FoodForm(food: food, isNew: isNew, note: note, allergies: allergies, status: status, source: source, back: { page = isNew ? .add(food.canSuggest ? nil : food.supplementKind) : nil }) { saved in
                if let i = foods.firstIndex(where: { $0.id == saved.id }) { foods[i] = saved } else { foods.append(saved) }
                page = nil
            } delete: {
                remove(food.id)
                page = nil
            }
        }
    }
}

/// How a food was found, shown at the top of its check page.
enum CheckStatus: Equatable {
    case found
    /// Everything but the caffeine, for something that usually has it.
    case noCaffeine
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
            .background { RoundedRectangle(cornerRadius: 16).fill(Color(theme.card)).shadow(color: .black.opacity(0.07), radius: 9, y: 5) }
    }
}

/// Shown wherever a food's name matches one of the athlete's allergies. It never says a food is safe.
struct AllergyWarning: View {
    @Environment(\.theme) private var theme
    let food: String
    let allergies: [String]
    var body: some View {
        let found = AllergyCheck.matches(food, allergies: allergies)
        if !found.isEmpty {
            Label("Allergy: \(found.formatted(.list(type: .and))). Check the label.", systemImage: "exclamationmark.triangle.fill")
                .font(.yard(13, bold: true)).foregroundStyle(Color(theme.cardHighlight)).multilineTextAlignment(.leading)
        }
    }
}

/// The athlete's foods, each with a star and a tap to edit. Only sections with something in them show.
struct FoodList: View {
    @Environment(\.theme) private var theme
    @Binding var foods: [Food]
    var allergies: [String] = []
    /// Shows "Add from past races".
    var hasPast = false
    /// In the profile, every food is a favorite already.
    var hasStars = true
    let open: (FoodPage) -> Void

    var body: some View {
        // Typed in a hurry, so the totals are short until these are filled in.
        section("Needs nutrition", foods.indices.filter { foods[$0].needsNutrition })
        section("Food and drinks", foods.indices.filter { foods[$0].listKind == nil && !foods[$0].needsNutrition })
        ForEach([SupplementKind.electrolytes, .caffeine, .carbPowder, .gel, .other], id: \.self) { kind in
            section(kind == .other ? "Other supplements" : kind.title, foods.indices.filter { !foods[$0].needsNutrition && foods[$0].listKind == kind })
        }
        Button("Add food or supplement") { open(.add()) }.buttonStyle(SecondButton())
        if hasPast { Button("Add from past races") { open(.past) }.buttonStyle(SecondButton()) }
        if !allergies.isEmpty { Text("Allergy warnings go by a food's name and can miss some. Always check the label.").font(.yard(13)) }
    }

    @ViewBuilder private func section(_ title: String, _ rows: [Int]) -> some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.yard(16, bold: true)).padding(.top, 6).accessibilityAddTraits(.isHeader)
                Card {
                    ForEach(rows, id: \.self) { index in
                        if index != rows.first { RowLine() }
                        row(index)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ index: Int) -> some View {
        let f = foods[index]
        return HStack(spacing: 10) {
            Button { open(.check(f, isNew: false, note: nil)) } label: {
                HStack(spacing: 10) {
                    Image(systemName: f.canSuggest ? "fork.knife" : "pills.fill")
                        .font(.system(size: 17, weight: .semibold)).frame(width: 38, height: 38)
                        .background(Color(theme.card.mixed(with: theme.farHill, 0.32)), in: .rect(cornerRadius: 12))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(f.name).font(.yard(16, bold: true))
                        Text(details(f)).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                        if f.needsNutrition { Text("Tap to add what's on the label.").font(.yard(13, bold: true)).foregroundStyle(Color(theme.cardHighlight)) }
                        AllergyWarning(food: f.name, allergies: allergies)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(StillButton())
            .accessibilityHint("Opens it for editing")
            if f.isSuggested || (f.canSuggest && f.needsCaffeine), hasStars {
                Button { foods[index].isFavorite.toggle() } label: {
                    Image(systemName: f.isFavorite ? "star.fill" : "star").font(.system(size: 22)).frame(width: 46, height: 46).contentShape(.rect)
                }
                .buttonStyle(StillButton())
                .foregroundStyle(Color(f.isFavorite ? theme.accent : theme.cardMutedInk))
                .accessibilityLabel("Favorite: \(f.name)").accessibilityAddTraits(f.isFavorite ? .isSelected : [])
            }
        }
        .padding(.vertical, 9)
    }

    /// Carbs and sodium, plus caffeine when it has some.
    private func details(_ f: Food) -> String { foodDetails(f) }
}

func foodDetails(_ f: Food) -> String {
    let main = [Nutrient.carbs, .sodium].map { n in f.label[n].map { "\(n.text($0, mayBeMore: false)) \(n.rawValue)" } ?? "\(n.rawValue) not listed" }
    let caffeine = f.needsCaffeine ? "caffeine not listed" : f.label[.caffeine].flatMap { $0 > 0 ? "\(Nutrient.caffeine.text($0, mayBeMore: false)) caffeine" : nil }
    return (main + [caffeine].compactMap { $0 }).joined(separator: ", ")
}

extension SupplementKind {
    /// What belongs in it.
    var hint: String {
        switch self {
        case .electrolytes: "Salt tabs, sodium pills, electrolyte powders and drink mixes."
        case .caffeine: "Caffeine pills, energy drinks and anything else you take for the caffeine."
        case .carbPowder: "Powders you mix into the bottle for carbs."
        case .gel: "Energy gels."
        case .other: "Anything else, such as ginger or magnesium."
        }
    }
}

/// Every category in one row of buttons. nil is a food or drink.
struct KindPicker: View {
    @Binding var kind: SupplementKind?

    var body: some View {
        Flow {
            Chip(title: "Food or drink", isOn: kind == nil, hugs: true, minHeight: 44) { kind = nil }
            ForEach([SupplementKind.electrolytes, .caffeine, .carbPowder, .gel, .other], id: \.self) { k in
                Chip(title: k == .gel ? "Gel" : k == .other ? "Other supplement" : k.title, isOn: kind == k, hugs: true, minHeight: 44) { kind = k }
            }
        }
    }
}

/// The scanner, ready to go, with the other ways to add a food below it.
struct AddFoodPage: View {
    @Environment(\.theme) private var theme
    /// What's being added. nil is a food or drink. The label decides later if it says something else.
    @State var kind: SupplementKind?
    let back: () -> Void
    let open: (FoodPage) -> Void
    @State private var canScan = false
    @State private var isSearching = false
    @State private var problem: String?
    /// What the database couldn't give, so the athlete is offered a label photo.
    @State private var missing: Missing?

    private enum Missing {
        case notFound
        case nameOnly(ScannedFood)
    }

    var body: some View {
        SetupPage(title: "What are you adding?", back: back) {
            KindPicker(kind: $kind)
            if let kind { Text(kind.hint).font(.yard(13)) }
            if canScan { Text("Point the camera at the barcode.").font(.yard(13)) }
            if canScan {
                BarcodeScanner { find($0) }
                    .overlay { Viewfinder(isBusy: isSearching) }
                    .frame(height: 220).clipShape(.rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(theme.card), lineWidth: 3))
                    .accessibilityLabel("Camera. Point it at the barcode.")
            } else {
                Card {
                    Label("The camera isn't available for scanning. Allow it in the Settings app, or use a choice below.", systemImage: "camera.fill")
                        .font(.yard(13)).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
                }
            }
            if let problem { Text(problem).font(.yard(16, bold: true)) }
            Button { open(.search(kind)) } label: { Label("Search by name", systemImage: "magnifyingglass") }.buttonStyle(MainButton())
            Button { open(.photo(kind)) } label: { Label("Photograph the label", systemImage: "camera") }.buttonStyle(SecondButton())
            Button { open(.check(Food.new(kind: kind), isNew: true, note: nil)) } label: { Label("Type it in", systemImage: "pencil") }.buttonStyle(SecondButton())
        } footer: { EmptyView() }
        .task {
            if BarcodeScanner.isSupported, await AVCaptureDevice.requestAccess(for: .video) { canScan = BarcodeScanner.works }
        }
        .alert(missingTitle, isPresented: Binding(get: { missing != nil }, set: { if !$0 { missing = nil } })) {
            Button("Take a photo") { open(.photo(kind)) }
            Button("Search by name") { open(.search(kind)) }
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
        return "This food isn't in the database. Take a photo of the label to fill it in."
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
        guard !codes.isEmpty else { problem = "That barcode didn't read right. Try again, a little closer."; return }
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
            case .found(let food): open(FoodPage.found(food, kind: kind, source: "Open Food Facts, which anyone can edit"))
            }
        }
    }
}

extension FoodPage {
    /// The check page for something a database knew.
    static func found(_ food: ScannedFood, kind: SupplementKind?, source: String) -> FoodPage {
        let hasCarbs = food.label[.carbs] != nil, new = Food.new(name: food.name, serving: food.serving, label: food.label, kind: kind)
        return .check(new, isNew: true,
                      note: hasCarbs ? "From \(food.source ?? source). Check every number against the package." : "The database doesn't have the carbs. Copy them from the package.",
                      status: !hasCarbs ? nil : new.needsCaffeine ? .noCaffeine : .found, source: food.sizes.isEmpty ? nil : food)
    }
}

/// Suggests foods in a drop-down while the name is typed. Brands are one tap further, at the end of the list.
struct SearchPage: View {
    @Environment(\.theme) private var theme
    var kind: SupplementKind? = nil
    let back: () -> Void
    let open: (FoodPage) -> Void
    @State private var words = ""
    @State private var suggested: [FoodLookup.Hit] = []
    @State private var brands: [FoodLookup.Hit]?
    @State private var isSearching = false
    @State private var problem: String?
    @FocusState private var isTyping: Bool

    private var query: String { words.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        SetupPage(title: "Search by name", message: "Start typing, then tap a food.", back: back) {
            VStack(spacing: 8) {
                Field(label: "Food") {
                    TextField("Food", text: $words, prompt: Text("Banana").foregroundStyle(Color(theme.cardMutedInk)))
                        .submitLabel(.search).autocorrectionDisabled().accessibilityLabel("Food").focused($isTyping).onSubmit(findBrands)
                }
                if query.count >= 2 { dropDown }
            }
            if let problem { Text(problem).font(.yard(16, bold: true)) }
            if query.count >= 2 {
                Text("Not here?").font(.yard(16, bold: true)).padding(.top, 6)
                Button { open(.photo(kind)) } label: { Label("Photograph the label", systemImage: "camera") }.buttonStyle(SecondButton())
                Button { open(.check(Food.new(name: query, kind: kind), isNew: true, note: nil)) } label: { Label("Type it in", systemImage: "pencil") }.buttonStyle(SecondButton())
            }
        } footer: { EmptyView() }
        .onAppear { isTyping = true }
        .onChange(of: query) { brands = nil; problem = nil }
        .task(id: query) {
            let found = query.count >= 2 ? await FoodLookup.suggestions(query) : []
            if !Task.isCancelled { suggested = found }
        }
    }

    private var dropDown: some View {
        Card {
            if let brands {
                if brands.isEmpty { Text("No brands found for that name.").font(.yard(16, bold: true)).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading) }
                ForEach(brands) { hit in
                    if hit.id > 0 { RowLine() }
                    PlanRow(title: hit.food.name, detail: hit.detail(kind)) { open(.found(hit.food, kind: kind, source: "Open Food Facts, which anyone can edit")) }
                }
            } else {
                ForEach(suggested) { hit in
                    PlanRow(title: hit.food.name, detail: hit.detail(kind)) { open(.found(hit.food, kind: kind, source: "the USDA food database")) }
                    RowLine()
                }
                Button(action: findBrands) {
                    HStack(spacing: 10) {
                        if isSearching { ProgressView() } else { Image(systemName: "magnifyingglass").accessibilityHidden(true) }
                        Text("Find brands named \u{201C}\(query)\u{201D}").multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .font(.yard(16, bold: true)).frame(minHeight: 52).contentShape(.rect)
                }
                .buttonStyle(StillButton())
            }
        }
    }

    private func findBrands() {
        let asked = query
        guard asked.count >= 2, !isSearching else { return }
        isTyping = false; isSearching = true; problem = nil
        Task {
            let found = await FoodLookup.brands(asked)
            isSearching = false
            // An answer to something typed before is no use.
            guard asked == query else { return }
            if let found { brands = found } else { problem = "The brand list couldn't be reached. Check your signal and try again." }
        }
    }
}

/// Reads the numbers from a photo of the label.
struct LabelPhotoPage: View {
    var kind: SupplementKind? = nil
    let back: () -> Void
    let open: (FoodPage) -> Void
    @State private var openedCamera = false
    @State private var showsCamera = false
    @State private var showsPhotos = false
    @State private var picked: PhotosPickerItem?
    @State private var isReading = false
    @State private var problem: String?

    var body: some View {
        SetupPage(title: "Photograph the label", message: "Hold it flat, close and in good light.", back: back) {
            if isReading { ProgressView("Reading the label").font(.yard(16)) }
            if let problem { Text(problem).font(.yard(16, bold: true)) }
            if PhotoCamera.works { Button("Take a photo") { problem = nil; showsCamera = true }.buttonStyle(MainButton()) }
            Button("Choose a label photo") { problem = nil; showsPhotos = true }.buttonStyle(SecondButton())
            Button("Type it in") { open(.check(Food.new(kind: kind), isNew: true, note: nil)) }.buttonStyle(SecondButton())
        } footer: { EmptyView() }
        .disabled(isReading)
        .task { if !openedCamera, PhotoCamera.works { openedCamera = true; showsCamera = true } }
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

/// Foods from races before this one.
struct PastFoodsPage: View {
    @Environment(\.theme) private var theme
    let past: [Food]
    let allergies: [String]
    let back: () -> Void
    let add: ([Food]) -> Void
    @State private var chosen: Set<UUID> = []

    var body: some View {
        SetupPage(title: "From past races", message: "Tap everything you're using this time.", back: back) {
            Card {
                ForEach(past) { food in
                    let isOn = chosen.contains(food.id)
                    if food.id != past.first?.id { RowLine() }
                    Button { if isOn { chosen.remove(food.id) } else { chosen.insert(food.id) } } label: {
                        HStack(spacing: 12) {
                            Image(systemName: isOn ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(Color(isOn ? theme.accent : theme.cardMutedInk))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(food.name).font(.yard(16, bold: true))
                                Text(foodDetails(food)).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                                AllergyWarning(food: food.name, allergies: allergies)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 9).contentShape(.rect)
                    }
                    .buttonStyle(StillButton()).accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        } footer: {
            Button(chosen.isEmpty ? "Add" : "Add \(chosen.count)") { add(past.filter { chosen.contains($0.id) }) }.buttonStyle(MainButton()).disabled(chosen.isEmpty)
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
    var allergies: [String] = []
    var status: CheckStatus? = nil
    var source: ScannedFood? = nil
    let back: () -> Void
    let save: (Food) -> Void
    let delete: () -> Void
    @State private var confirmsDelete = false
    @State private var showsMore = false
    /// Which serving size is picked. The one past the end is plain grams.
    @State private var size = 0
    @State private var count: Double? = 1
    /// The weight the numbers are for now. nil until the serving is changed.
    @State private var measured: Double?

    /// These must be entered before saving. 0 counts as entered.
    private var required: [Nutrient] { [.carbs, .sodium] + (food.mayHaveCaffeine ? [.caffeine] : []) + [.calories] }
    private var missingRequired: [Nutrient] { required.filter { food.label[$0] == nil } }
    private var tooHigh: [Nutrient] { Nutrient.formOrder.filter { n in food.label[n].map { !n.isPlausible($0) } ?? false } }
    private var name: String { food.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        SetupPage(title: isNew ? (note == nil ? "Type it in" : "Check the label") : "Edit food", message: note, back: back) {
            if let status { statusLine(status) }
            FieldGroup {
            Field(label: "Name") { TextField("Name", text: $food.name, prompt: Text("Name").foregroundStyle(Color(theme.cardMutedInk))).textInputAutocapitalization(.words).submitLabel(.done).accessibilityLabel("Name") }
            RowLine()
            if let source { sizePicker(source) } else {
            Field(label: "One serving is") {
                TextField("One serving is", text: Binding { food.serving ?? "" } set: { food.serving = $0 },
                          prompt: Text("1 gel, 1 scoop, 1 can").foregroundStyle(Color(theme.cardMutedInk)))
                    .textInputAutocapitalization(.never).submitLabel(.done).accessibilityLabel("One serving is")
            }
            }
            }
            if !AllergyCheck.matches(food.name, allergies: allergies).isEmpty {
                AllergyWarning(food: food.name, allergies: allergies).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color(theme.card), in: .rect(cornerRadius: 16))
            }
            Text("Where does it go?").font(.yard(16, bold: true)).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
            KindPicker(kind: Binding { food.canSuggest ? nil : food.supplementKind ?? food.kind } set: { food.canSuggest = $0 == nil; food.supplementKind = $0; food.choseKind = true })
                .onChange(of: food.name) { if isNew { food.sortByName() } }
            if !food.canSuggest, let picked = food.supplementKind, food.kind != picked {
                Text(food.kind == .caffeine ? "It has caffeine, so it goes under Caffeine." : "Goes under \(food.kind.title), because of what the label says.").font(.yard(13, bold: true))
            }
            Text(food.canSuggest && food.hasCaffeineDose ? "It has caffeine, so the app won't suggest it as food. You choose the times on the schedule page." : food.canSuggest ? "The app can suggest this to reach the goals." : "\(food.kind.hint) You choose when to take it later.")
                .font(.yard(13)).foregroundStyle(Color(theme.mutedInk))
            nutritionPanel
            if !tooHigh.isEmpty { Text("Check \(tooHigh.sentence). That's too high for one serving.").font(.yard(13, bold: true)) }
            if !missingRequired.isEmpty { Text("Enter \(missingRequired.sentence) to save.").font(.yard(13, bold: true)) }
            if !isNew { Button("Delete food") { confirmsDelete = true }.buttonStyle(SecondButton()) }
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

    @ViewBuilder private func sizePicker(_ source: ScannedFood) -> some View {
        let isWeight = size == source.sizes.count
        Field(label: "Serving size") {
            Picker("Serving size", selection: $size) {
                ForEach(Array(source.sizes.enumerated()), id: \.offset) { i, s in Text(s.name).tag(i) }
                Text(food.label[.fluids] == nil ? "Grams" : "Milliliters").tag(source.sizes.count)
            }
            .labelsHidden().pickerStyle(.menu)
        }
        RowLine()
        StepField(label: isWeight ? (food.label[.fluids] == nil ? "How many grams" : "How many milliliters") : "How many", step: isWeight ? 10 : 0.5, least: isWeight ? 1 : 0.5, value: $count)
        Text("One serving in your plan: \(food.serving ?? "")").font(.yard(13, bold: true)).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 10)
            .onChange(of: size) { count = isGrams(source) ? source.sizes[0].grams.rounded() : 1; measure(source) }
            .onChange(of: count) { measure(source) }
    }

    private func isGrams(_ source: ScannedFood) -> Bool { size == source.sizes.count }

    /// Works the nutrition out again for the size and number picked.
    private func measure(_ source: ScannedFood) {
        guard let count, count > 0 else { return }
        let shown = count.formatted(.number.precision(.fractionLength(0...2))), unit = source.label[.fluids] == nil ? "g" : "mL"
        let grams = count * (isGrams(source) ? 1 : source.sizes[size].grams), before = measured ?? source.sizes[0].grams
        var label = source.label(grams: grams)
        // Numbers typed in because the database didn't have them follow the serving too, instead of being lost.
        for n in Nutrient.allCases where source.label[n] == nil { label[n] = food.label[n].map { ($0 * grams / before * 10).rounded() / 10 } }
        food.label = label; measured = grams
        food.serving = isGrams(source) ? "\(shown) \(unit)" : count == 1 ? source.sizes[size].name : "\(shown) \u{00D7} \(source.sizes[size].name)"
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
                 : status == .noCaffeine ? "The database doesn't list the caffeine. Copy it from the can or package before you save."
                 : "Name only. Take a photo of the label for the numbers, or type them in.")
                .font(.yard(13, bold: true))
                .foregroundStyle(Color(theme.cardInk))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(theme.card), in: .rect(cornerRadius: 16))
    }

    /// Styled like a package's nutrition label: one row per nutrient, a count of what's filled in.
    private var nutritionPanel: some View {
        // Anything already filled in shows, so nothing counts without the athlete seeing it.
        let shown = Nutrient.formOrder.filter { food.shownNutrients.contains($0) || required.contains($0) || showsMore || (food.label[$0] ?? 0) > 0 }
        let filled = shown.filter { food.label[$0] != nil }.count
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Nutrition").font(.yard(16, bold: true))
                Spacer(minLength: 8)
                Text("\(filled) of \(shown.count) filled").font(.yard(13, bold: true))
            }
            if food.canSuggest {
                Segments(options: [("Food", false), ("Drink", true)], selection: Binding(get: { food.isDrink == true }, set: { food.isDrink = $0 }))
            }
            ProgressView(value: Double(filled), total: Double(shown.count))
                .tint(Color(theme.accent))
                .accessibilityLabel("\(filled) of \(shown.count) nutrients filled")
            Text("Per one serving. \(required.sentence.prefix(1).uppercased() + required.sentence.dropFirst()) are required. Enter 0 if there are none. Leave other rows empty if the label doesn't list them.")
                .font(.yard(13))
                .padding(.bottom, 4)
            Card {
                ForEach(shown, id: \.self) { n in
                    if n != shown.first { Rectangle().fill(Color(theme.line)).frame(height: 1) }
                    nutrientRow(n)
                }
                if shown.count < Nutrient.formOrder.count {
                    RowLine()
                    Button("More") { showsMore = true }.buttonStyle(SecondButton()).padding(.vertical, 8)
                        .accessibilityLabel("More nutrients")
                }
            }
        }
        .padding(.top, 6)
    }

    /// Fluids are typed in the athlete's unit and kept in milliliters.
    private func amount(_ n: Nutrient) -> Binding<Double?> {
        guard n == .fluids else { return $food.label[n] }
        return Binding { food.label[n].map { (FluidUnit.current.shown($0) * 100).rounded() / 100 } } set: { food.label[n] = $0.map(FluidUnit.current.milliliters) }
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
                Text(n.title).font(.yard(16, bold: true))
                Text(high ? "Too high for one serving" : (n.unit.isEmpty ? "Count" : n.unit))
                    .font(.yard(13, bold: high))
                    .foregroundStyle(high ? Color.red : Color(theme.cardMutedInk))
            }
            Spacer(minLength: 8)
            NumberField(label: n.unit.isEmpty ? n.title : "\(n.title), \(n.unit)", prompt: required.contains(n) ? "Required" : "Not listed", inline: true, value: amount(n))
        }
        .padding(.vertical, 11)
    }
}

extension Food {
    /// A new food, or a new supplement in the given category.
    static func new(name: String = "", serving: String? = nil, label: NutritionLabel = NutritionLabel(), kind: SupplementKind? = nil) -> Food {
        var food = Food(name: name, serving: serving, label: label, canSuggest: kind == nil)
        food.supplementKind = kind
        food.sortByName()
        return food
    }

    /// The section it's listed under. nil is food and drinks. A drink with caffeine goes under caffeine, the same as on the schedule page.
    var listKind: SupplementKind? { hasCaffeineDose ? .caffeine : canSuggest ? nil : kind }

    /// What shows at first. "More" shows the rest. Supplements show everything.
    var shownNutrients: [Nutrient] {
        if !canSuggest { return Nutrient.formOrder }
        return isDrink == true ? [.carbs, .sodium, .calories, .fluids] : [.carbs, .sodium, .calories]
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
