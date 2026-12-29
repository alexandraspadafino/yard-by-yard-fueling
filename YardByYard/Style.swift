import SwiftUI
import YardCore

extension Color {
    init(_ c: RGB) { self.init(.sRGB, red: c.r, green: c.g, blue: c.b) }
}

extension Theme {
    /// Colored words on a card. At night the accent is too dark to read there, so they stay light.
    var cardHighlight: RGB { hasDarkCards ? cardInk : accent }
}

private struct ThemeKey: EnvironmentKey { static let defaultValue = Theme(.midday) }
extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension Font {
    /// Verdana that grows with the phone's text size setting. Only the logo's name and the launch animation use Barlow.
    static func yard(_ size: CGFloat, bold: Bool = false, as style: TextStyle = .body) -> Font {
        .custom(bold ? "Verdana-Bold" : "Verdana", size: size, relativeTo: style)
    }
}

private struct GoHomeKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
private struct TightnessKey: EnvironmentKey { static let defaultValue = 0 }
private struct LaunchingKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Set wherever a Home button belongs. nil during a race, so nobody leaves it by accident.
    var goHome: (() -> Void)? {
        get { self[GoHomeKey.self] }
        set { self[GoHomeKey.self] = newValue }
    }
    /// How closely the Race tab is packed so it fits without scrolling: 0 is roomy, 4 is the closest.
    var tightness: Int {
        get { self[TightnessKey.self] }
        set { self[TightnessKey.self] = newValue }
    }
    /// True while the launch animation covers the first screen.
    var isLaunching: Bool {
        get { self[LaunchingKey.self] }
        set { self[LaunchingKey.self] = newValue }
    }
}

/// The shape behind everything to tap that isn't the main button. The thin edge keeps it visible where its color is close to the page's.
struct ButtonShape: View {
    @Environment(\.theme) private var theme
    var isOn = false
    var body: some View {
        RoundedRectangle(cornerRadius: 16).fill(Color(isOn ? theme.chosen : theme.choice))
            .strokeBorder(isOn ? Color(theme.onChosen) : Color(theme.accent).opacity(0.6), lineWidth: isOn ? 2 : 1)
    }
}

/// Text or an icon on a button-colored capsule, for the buttons at the top of a page.
struct Pill<Content: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder let content: Content
    var body: some View {
        content.font(.yard(13, bold: true)).foregroundStyle(Color(theme.onChoice))
            .padding(.horizontal, 14).frame(minWidth: 48, minHeight: 44).background(ButtonShape())
    }
}

/// Shows only where the page is allowed to go home.
struct HomeButton: View {
    @Environment(\.goHome) private var goHome
    var body: some View {
        if let goHome {
            Button(action: goHome) { Pill { Image(systemName: "house.fill").font(.system(size: 16, weight: .semibold)) } }
                .buttonStyle(.plain).accessibilityLabel("Home")
        }
    }
}

/// Rarely used actions, out of the way at the top of a race page.
struct MoreMenu<Items: View>: View {
    @ViewBuilder let items: Items
    var body: some View {
        Menu { items } label: { Pill { Image(systemName: "ellipsis").font(.system(size: 18, weight: .bold)) } }
            .buttonStyle(.plain).accessibilityLabel("More options")
    }
}

/// Answers to tick, with "None" and a box for anything not listed. nil means the question hasn't been answered.
struct ChoiceList: View {
    @Environment(\.theme) private var theme
    let label: String
    let options: [String]
    let addPrompt: String
    @Binding var selection: [String]?
    @State private var typed = ""
    /// What the box added so far, replaced with every key so nothing is lost if the page is left mid-word.
    @State private var added = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(label).font(.yard(16, bold: true)).accessibilityAddTraits(.isHeader)
                Flow {
                    chip("None", isOn: selection == []) { selection = selection == [] ? nil : []; typed = ""; added = "" }
                    ForEach(options + (selection ?? []).filter { !options.contains($0) && $0 != added }, id: \.self) { option in
                        chip(option, isOn: selection?.contains(option) == true) { toggle(option) }
                    }
                }
                RowLine()
                TextField(addPrompt, text: $typed, prompt: Text(addPrompt).foregroundStyle(Color(theme.cardMutedInk)))
                    .font(.yard(16)).foregroundStyle(Color(theme.cardInk)).tint(Color(theme.cardHighlight)).submitLabel(.done)
                    .focused($isTyping)
                    .frame(minHeight: 36)
                    // The whole row, not only the line of text in it.
                    .contentShape(.rect).onTapGesture { isTyping = true }
                    .accessibilityLabel("\(label): \(addPrompt)")
                    .onChange(of: typed) { keepTyped() }
                    .onSubmit { typed = ""; added = "" }
            }
            .multilineTextAlignment(.leading).padding(.top, 10)
        }
    }

    private func toggle(_ option: String) {
        let now = selection ?? []
        let next = now.contains(option) ? now.filter { $0 != option } : now + [option]
        // Unticking the last one leaves the question unanswered. "None" has to be chosen.
        selection = next.isEmpty ? nil : next
    }

    private func keepTyped() {
        let word = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard word != added else { return }
        if word.isEmpty, added.isEmpty { return }
        // Cleared by the return key: what was typed stays, as one of the choices.
        if typed.isEmpty, selection?.contains(added) == true, added.count > 1 { return }
        var next = (selection ?? []).filter { $0 != added }
        if !word.isEmpty, !next.contains(word) { next.append(word) }
        added = word
        selection = next.isEmpty ? nil : next
    }

    private func chip(_ title: String, isOn: Bool, _ action: @escaping () -> Void) -> some View { Chip(title: title, isOn: isOn, hugs: true, minHeight: 44, action: action) }
}

/// One answer to tap. The picked one is darker, outlined and ticked, so it doesn't depend on color alone.
struct Chip: View {
    @Environment(\.theme) private var theme
    let title: String
    let isOn: Bool
    /// Less room at the sides, for four in a row.
    var isSmall = false
    /// Only as wide as its words.
    var hugs = false
    var minHeight: CGFloat = 48
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.yard(13, bold: true)).multilineTextAlignment(.center)
                .padding(.horizontal, isSmall ? 4 : hugs ? 14 : 8).padding(.vertical, 6)
                .frame(maxWidth: hugs ? nil : .infinity, minHeight: minHeight)
                .foregroundStyle(Color(isOn ? theme.onChosen : theme.onChoice))
                .background(ButtonShape(isOn: isOn))
                .overlay(alignment: .topTrailing) {
                    if isOn { Image(systemName: "checkmark").font(.system(size: 9, weight: .black)).foregroundStyle(Color(theme.onChosen)).padding(6).accessibilityHidden(true) }
                }
                .contentShape(.rect)
        }
        .buttonStyle(StillButton()).accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A small button inside a card, such as "Edit" or "Change".
struct CardButton: ButtonStyle {
    @Environment(\.theme) private var theme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.yard(13, bold: true)).padding(.horizontal, 16).frame(minHeight: 44)
            .foregroundStyle(Color(theme.onChoice)).background(ButtonShape())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A published range, with its source, always marked as information only.
struct RangeNote: View {
    @Environment(\.theme) private var theme
    let lines: [String]
    let source: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Recommendation only, not medical advice", systemImage: "info.circle.fill").font(.yard(13, bold: true)).foregroundStyle(Color(theme.cardHighlight))
            ForEach(lines, id: \.self) { Text($0).font(.yard(13)) }
            Text("Source: \(source)").font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk))
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(Color(theme.cardInk))
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(theme.card), in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(theme.accent), lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}

struct MainButton: ButtonStyle {
    var onCard = false
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.yard(16, bold: true))
            .frame(maxWidth: .infinity, minHeight: 58)
            .padding(.horizontal, 8)
            .foregroundStyle(Color(onCard ? theme.onAccent : theme.onButton))
            .background(Color(onCard ? theme.accent : theme.button), in: .rect(cornerRadius: 16))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}

/// The second most important button.
struct SecondButton: ButtonStyle {
    @Environment(\.theme) private var theme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.yard(16, bold: true))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(Color(theme.onChoice))
            .background(ButtonShape())
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// No press effect. Used with animation turned off, or a tapped tile slides when the page changes under it.
struct StillButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.contentShape(.rect) }
}

/// A choice shown as a card with an icon.
struct Tile: View {
    @Environment(\.theme) private var theme
    let title: String
    var detail: String?
    let icon: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Group {
            VStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 42, height: 42)
                    .foregroundStyle(Color(theme.cardInk))
                    .background(Color(theme.card), in: .rect(cornerRadius: 12))
                Text(title).font(.yard(13, bold: true))
                if let detail { Text(detail).font(.yard(13)) }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(isOn ? theme.onChosen : theme.onChoice))
            .padding(.horizontal, 4).padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 112, maxHeight: .infinity)
            .background(ButtonShape(isOn: isOn).shadow(color: .black.opacity(0.07), radius: 9, y: 5))
        }
        // Not a Button: its built-in tap animation makes the tile slide when the page changes under it.
        .contentShape(.rect)
        .onTapGesture(perform: action)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, action)
    }
}

/// Related fields in one card, with thin lines between them instead of a box around each.
struct FieldGroup<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View { Card { content }.environment(\.isGrouped, true) }
}

private struct GroupedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var isGrouped: Bool {
        get { self[GroupedKey.self] }
        set { self[GroupedKey.self] = newValue }
    }
}

struct Field<Content: View>: View {
    @Environment(\.theme) private var theme
    @Environment(\.isGrouped) private var isGrouped
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: isGrouped ? 0 : 6) {
            Text(label).font(.yard(13, bold: true)).foregroundStyle(Color(isGrouped ? theme.cardMutedInk : theme.ink)).accessibilityHidden(true)
            content
                .font(.yard(16))
                .multilineTextAlignment(.leading)
                .foregroundStyle(Color(theme.cardInk))
                .tint(Color(theme.cardHighlight))
                // Pickers draw their own text, so they need to know how dark the card is, not the page.
                .environment(\.colorScheme, theme.hasDarkCards ? .dark : .light)
                .padding(.horizontal, isGrouped ? 0 : 12)
                .frame(maxWidth: .infinity, minHeight: isGrouped ? 44 : 52, alignment: .leading)
                .background { if !isGrouped { RoundedRectangle(cornerRadius: 16).fill(Color(theme.card)) } }
                .overlay { if !isGrouped { RoundedRectangle(cornerRadius: 16).strokeBorder(Color(theme.cardMutedInk).opacity(0.6), lineWidth: 1) } }
        }
        .padding(.vertical, isGrouped ? 8 : 0)
    }
}

/// Places small buttons one after another, starting a new row when one is full.
struct Flow: Layout {
    var spacing: CGFloat = 8

    private func place(_ views: Subviews, width: CGFloat) -> (spots: [CGRect], height: CGFloat) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, spots: [CGRect] = []
        for view in views {
            var size = view.sizeThatFits(.unspecified)
            if size.width > width { size = view.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if x > 0, x + size.width > width { x = 0; y += row + spacing; row = 0 }
            spots.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing; row = max(row, size.height)
        }
        return (spots, y + row)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 340
        return CGSize(width: width, height: place(subviews, width: width).height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, spot) in zip(subviews, place(subviews, width: bounds.width).spots) {
            view.place(at: CGPoint(x: bounds.minX + spot.minX, y: bounds.minY + spot.minY), proposal: ProposedViewSize(spot.size))
        }
    }
}

/// A number box that updates with every key, so nothing typed is lost if Save is tapped with the keyboard still open. Empty is nil.
struct NumberField: View {
    @Environment(\.theme) private var theme
    let label: String
    var prompt = ""
    /// A box on the right of a row, with no label above it.
    var inline = false
    @Binding var value: Double?
    @State private var text = ""

    private static let separator = Locale.current.decimalSeparator ?? "."
    private static func parse(_ text: String) -> Double? { Double(text.replacingOccurrences(of: separator, with: ".")) }
    private static func show(_ value: Double?) -> String {
        value?.formatted(.number.precision(.fractionLength(0...2)).grouping(.never)) ?? ""
    }

    var body: some View {
        if inline {
            entry
                .font(.yard(16, bold: true))
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Color(theme.cardInk))
                .tint(Color(theme.accent))
                .frame(width: 112)
        } else {
            Field(label: label) { entry }
        }
    }

    private var entry: some View {
        TextField(label, text: $text, prompt: Text(prompt).foregroundStyle(Color(theme.cardMutedInk)))
            .keyboardType(.decimalPad)
            .accessibilityLabel(label)
            .onAppear { text = Self.show(value) }
            .onChange(of: text) {
                let allowed = text.filter { $0.isNumber || String($0) == Self.separator }
                if allowed != text { text = allowed } else if Self.show(value) != text { value = Self.parse(text) }
            }
            .onChange(of: value) { if Self.parse(text) != value { text = Self.show(value) } }
    }
}

/// A few answers side by side, one of them picked.
struct Segments<Value: Hashable>: View {
    let options: [(String, Value)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.1) { title, value in
                Chip(title: title, isOn: selection == value) { selection = value }
            }
        }
        .transaction { $0.animation = nil }
    }
}
