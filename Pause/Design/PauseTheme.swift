import SwiftUI

enum PauseTheme {
    static let cream = adaptive(light: (0.973, 0.965, 0.925), dark: (0.07, 0.11, 0.09))
    static let paper = adaptive(light: (0.995, 0.99, 0.965), dark: (0.12, 0.17, 0.14))
    static let ink = adaptive(light: (0.035, 0.067, 0.047), dark: (0.95, 0.96, 0.92))
    static let forest = Color(red: 0.12, green: 0.23, blue: 0.16)
    static let sage = Color(red: 0.78, green: 0.82, blue: 0.72)
    static let muted = adaptive(light: (0.32, 0.37, 0.33), dark: (0.68, 0.75, 0.70))
    static let orange = adaptive(light: (0.75, 0.29, 0.12), dark: (1, 0.64, 0.45))
    static let coral = Color(red: 0.88, green: 0.42, blue: 0.23)
    static let indigo = Color(red: 0.18, green: 0.14, blue: 0.48)
    static let violet = Color(red: 0.42, green: 0.30, blue: 0.72)
    static let mint = Color(red: 0.55, green: 0.84, blue: 0.66)
    static let sky = Color(red: 0.32, green: 0.62, blue: 0.78)
    static let background = cream
    static let card = paper
    static let elevated = Color.white.opacity(0.72)
    static let heroGradient = LinearGradient(colors: [orange, coral], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let socialGradient = LinearGradient(colors: [forest, sage], startPoint: .topLeading, endPoint: .bottomTrailing)

    private static func adaptive(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(uiColor: UIColor { traits in
            let (r, g, b) = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: r, green: g, blue: b, alpha: 1)
        })
    }
}

struct PauseBackground: View {
    var body: some View { PauseTheme.cream.ignoresSafeArea().accessibilityHidden(true) }
}

struct EditorialCard<Content: View>: View {
    var color: Color = PauseTheme.paper
    var padding: CGFloat = 20
    @ViewBuilder var content: Content
    var body: some View {
        content.frame(maxWidth: .infinity, alignment: .leading).padding(padding)
            .background(color, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(PauseTheme.ink.opacity(0.08)))
    }
}

typealias PauseCard = EditorialCard

struct PauseIcon: View {
    let systemName: String
    var color: Color = PauseTheme.orange
    var size: CGFloat = 46
    var body: some View {
        Image(systemName: systemName).font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(color).frame(width: size, height: size)
            .background(color.opacity(0.13), in: Circle())
    }
}

struct PauseSectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var action: (() -> Void)? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.title2.weight(.bold)).foregroundStyle(PauseTheme.ink)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(PauseTheme.muted) }
            }
            Spacer()
            if let action {
                Button(action: action) {
                    Image(systemName: "plus").frame(width: 36, height: 36).background(PauseTheme.sage, in: Circle())
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Add to \(title)")
            }
        }
    }
}

struct MetricPill: View {
    let value: String
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.title3.bold()).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(PauseTheme.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).frame(maxWidth: .infinity).padding(.vertical, 16)
            .foregroundStyle(.white).background(Color(red: 0.67, green: 0.23, blue: 0.09), in: Capsule())
            .opacity(configuration.isPressed ? 0.78 : 1).scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

struct SoftButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 13)
            .foregroundStyle(PauseTheme.forest).background(PauseTheme.sage.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
    }
}

/// A serif font that grows and shrinks with the reader's text size (Dynamic Type).
/// Growth stops at 1.5× so large headings wrap between words, not inside them.
private struct ScaledSerif: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let baseSize: CGFloat
    private let weight: Font.Weight

    init(size: CGFloat, weight: Font.Weight, relativeTo style: Font.TextStyle) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        baseSize = size
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: min(size, baseSize * 1.5), weight: weight, design: .serif))
    }
}

extension View {
    func serifFont(_ size: CGFloat, weight: Font.Weight = .bold, relativeTo style: Font.TextStyle = .title) -> some View {
        modifier(ScaledSerif(size: size, weight: weight, relativeTo: style))
    }
}
