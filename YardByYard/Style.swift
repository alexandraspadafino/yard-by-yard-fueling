import SwiftUI
import YardCore

extension Color {
    init(_ c: RGB) { self.init(.sRGB, red: c.r, green: c.g, blue: c.b) }
}

private struct ThemeKey: EnvironmentKey { static let defaultValue = Theme(.midday) }
extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension Font {
    /// Verdana that grows with the phone's text size setting.
    static func yard(_ size: CGFloat, bold: Bool = false, as style: TextStyle = .body) -> Font {
        .custom(bold ? "Verdana-Bold" : "Verdana", size: size, relativeTo: style)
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
            .background(Color(onCard ? theme.accent : theme.button), in: .rect(cornerRadius: 18))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}

struct OutlineButton: ButtonStyle {
    var onCard = false
    @Environment(\.theme) private var theme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.yard(15, bold: true))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(Color(onCard ? theme.cardInk : theme.ink))
            .background(RoundedRectangle(cornerRadius: 18).strokeBorder(Color(onCard ? theme.cardInk : theme.ink), lineWidth: 2))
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
                    .foregroundStyle(Color(isOn ? theme.onAccent : theme.cardInk))
                    .background(Color(isOn ? theme.accent : theme.card.mixed(with: theme.farHill, 0.32)), in: .rect(cornerRadius: 14))
                Text(title).font(.yard(13.5, bold: true))
                if let detail { Text(detail).font(.yard(13)).foregroundStyle(Color(theme.cardMutedInk)) }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(theme.cardInk))
            .padding(.horizontal, 4).padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 112, maxHeight: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 20).fill(Color(theme.card.mixed(with: theme.accent, isOn ? 0.09 : 0)))
                    .shadow(color: .black.opacity(0.07), radius: 9, y: 5)
            }
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color(theme.accent), lineWidth: isOn ? 2.5 : 0))
        }
        // Not a Button: its built-in tap animation makes the tile slide when the page changes under it.
        .contentShape(.rect)
        .onTapGesture(perform: action)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, action)
    }
}

struct Field<Content: View>: View {
    @Environment(\.theme) private var theme
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 6) {
            Text(label).font(.yard(14.5, bold: true)).foregroundStyle(Color(theme.ink)).accessibilityHidden(true)
            content
                .font(.yard(16))
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(theme.cardInk))
                .tint(Color(theme.accent))
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Color(theme.card), in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(theme.cardMutedInk), lineWidth: 1.5))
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
                .font(.yard(17, bold: true))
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

struct Segments<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    let options: [(String, Value)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.1) { title, value in
                let isOn = selection == value
                Button { selection = value } label: {
                    Text(title).font(.yard(13.5, bold: true))
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .foregroundStyle(Color(isOn ? theme.onAccent : theme.cardInk))
                        .background(isOn ? Color(theme.accent) : .clear, in: .rect(cornerRadius: 11))
                        .contentShape(.rect)
                }
                .buttonStyle(StillButton())
        .transaction { $0.animation = nil }
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color(theme.card), in: .rect(cornerRadius: 14))
    }
}
