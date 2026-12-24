import AVFoundation
import PhotosUI
import SwiftUI
import YardCore

extension Nutrient {
    var title: String { rawValue.capitalized }
    var unit: String {
        switch self {
        case .carbs: "g"
        case .calories: ""
        case .fluids: "ml"
        default: "mg"
        }
    }
    static let formOrder: [Nutrient] = [.carbs, .sodium, .caffeine, .calories, .potassium, .magnesium, .fluids]
}

extension [Nutrient] {
    /// "carbs, sodium and caffeine"
    var sentence: String { map(\.rawValue).formatted(.list(type: .and)) }
}

/// Which page of the Foods question is showing. nil is the list.
enum FoodPage {
    case add
    case barcode
    case check(Food, isNew: Bool, note: String?)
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
    let open: (FoodPage) -> Void

    var body: some View {
        Button("Add a food") { open(.add) }.buttonStyle(OutlineButton())
        if !foods.isEmpty {
            Card {
                ForEach($foods) { $food in
                    if food.id != foods.first?.id { Rectangle().fill(Color(theme.line)).frame(height: 1) }
                    row($food)
                }
            }
        }
    }

    private func row(_ food: Binding<Food>) -> some View {
        let f = food.wrappedValue
        return HStack(spacing: 10) {
            Button { open(.check(f, isNew: false, note: nil)) } label: {
                HStack(spacing: 10) {
                    Image(systemName: f.canSuggest ? "fork.knife" : "clock")
                        .font(.system(size: 17, weight: .semibold)).frame(width: 38, height: 38)
                        .background(Color(theme.card.mixed(with: theme.farHill, 0.32)), in: .rect(cornerRadius: 12))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(f.name).font(.yard(14.5, bold: true))
                        Text(details(f)).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
                        if !f.neededForSuggestions.isEmpty {
                            Text("Add \(f.neededForSuggestions.sentence) so it can be suggested.").font(.yard(13, bold: true)).foregroundStyle(Color(theme.accent))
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
    let back: () -> Void
    let open: (FoodPage) -> Void
    @State private var showsCamera = false
    @State private var showsPhotos = false
    @State private var picked: PhotosPickerItem?
    @State private var isReading = false
    @State private var problem: String?

    var body: some View {
        SetupPage(title: "Add a food", back: back) {
            Tile(title: "Scan the barcode", detail: "Fills in the nutrition for you. Needs internet.", icon: "barcode.viewfinder", isOn: false) { open(.barcode) }
            Tile(title: "Photograph the label", detail: "For anything the barcode doesn't find", icon: "camera", isOn: false) {
                problem = nil
                if PhotoCamera.works { showsCamera = true } else { showsPhotos = true }
            }
            Tile(title: "Type it in", detail: "Works with no signal", icon: "pencil", isOn: false) { open(.check(Food(name: ""), isNew: true, note: nil)) }
            if PhotoCamera.works { Button("Choose a label photo") { problem = nil; showsPhotos = true }.buttonStyle(OutlineButton()) }
            if isReading { ProgressView("Reading the label") }
            if let problem { Text(problem).font(.yard(13.5)) }
        } footer: { EmptyView() }
        .disabled(isReading)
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
        open(.check(Food(name: "", serving: result.serving, label: result.label), isNew: true,
                    note: "Read from your photo. Check every number against the label."))
    }
}

struct BarcodePage: View {
    @Environment(\.theme) private var theme
    let back: () -> Void
    let open: (FoodPage) -> Void
    @State private var canScan = false
    @State private var typed = ""
    @State private var isSearching = false
    @State private var problem: String?

    var body: some View {
        SetupPage(title: "Scan the barcode", back: back) {
            if canScan {
                BarcodeScanner { find($0) }
                    .frame(height: 230).clipShape(.rect(cornerRadius: 18))
                    .accessibilityLabel("Camera. Point it at the barcode.")
            } else {
                Text("The camera isn't available. You can type the number under the barcode, or allow the camera in the Settings app.")
                    .font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            }
            Field(label: canScan ? "Or type the number" : "Barcode number") {
                TextField("Barcode number", text: $typed).keyboardType(.numberPad).accessibilityLabel("Barcode number")
            }
            if let problem {
                Text(problem).font(.yard(13.5))
                Button("Type it in instead") { open(.check(Food(name: ""), isNew: true, note: nil)) }.buttonStyle(OutlineButton())
            }
        } footer: {
            Button { find(typed) } label: { if isSearching { ProgressView().tint(Color(theme.onButton)) } else { Text("Look it up") } }
                .buttonStyle(MainButton()).disabled(typed.isEmpty || isSearching)
        }
        .task {
            if BarcodeScanner.isSupported, await AVCaptureDevice.requestAccess(for: .video) { canScan = BarcodeScanner.works }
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
            case .notFound: problem = "This one isn't in the food database. Go back to photograph the label, or type it in."
            case .noAnswer: problem = "The food database couldn't be reached. Check your signal and try again, or type it in."
            case .found(let food):
                let note = food.label[.carbs] == nil
                    ? "The database doesn't have the amounts per serving. Copy them from the package."
                    : "From Open Food Facts, which anyone can edit. Check every number against the package."
                open(.check(Food(name: food.name, serving: food.serving, label: food.label), isNew: true, note: note))
            }
        }
    }
}

/// Every number for one food, checked by the athlete before saving.
struct FoodForm: View {
    @Environment(\.theme) private var theme
    @State var food: Food
    let isNew: Bool
    let note: String?
    let back: () -> Void
    let save: (Food) -> Void
    let delete: () -> Void
    @State private var confirmsDelete = false

    private var tooHigh: [Nutrient] { Nutrient.formOrder.filter { n in food.label[n].map { !n.isPlausible($0) } ?? false } }
    private var name: String { food.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        SetupPage(title: isNew ? (note == nil ? "Type it in" : "Check the label") : "Edit food", message: note, back: back) {
            Field(label: "Name") { TextField("Name", text: $food.name).textInputAutocapitalization(.words).submitLabel(.done).accessibilityLabel("Name") }
            Field(label: "One serving is") {
                TextField("One serving is", text: Binding { food.serving ?? "" } set: { food.serving = $0 },
                          prompt: Text("1 gel, 1 scoop, 1 can").foregroundStyle(Color(theme.cardMutedInk)))
                    .textInputAutocapitalization(.never).submitLabel(.done).accessibilityLabel("One serving is")
            }
            Segments(options: [("Food or drink", true), ("On a schedule", false)], selection: $food.canSuggest)
            Text(food.canSuggest ? "The app can suggest this to reach the goals." : "For pills, powders and water. You'll set when to take it later.")
                .font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            Text("In one serving").font(.yard(16, bold: true)).padding(.top, 4)
            Text("Leave a box empty if the label doesn't list it. Enter 0 only if there's none.").font(.yard(13.5)).foregroundStyle(Color(theme.mutedInk))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 12) {
                ForEach(Nutrient.formOrder, id: \.self) { n in
                    NumberField(label: n.unit.isEmpty ? n.title : "\(n.title), \(n.unit)", prompt: "Not listed", value: $food.label[n])
                }
            }
            if !tooHigh.isEmpty { Text("Check \(tooHigh.sentence). That's too high for one serving.").font(.yard(13.5, bold: true)) }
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
            .buttonStyle(MainButton()).disabled(name.isEmpty || !tooHigh.isEmpty)
        }
        .confirmationDialog("Delete \(name)?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: delete)
        }
    }
}
