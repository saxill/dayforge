import SwiftUI
import CoreImage.CIFilterBuiltins
import UIKit

/// Dayforge design system: warm off-white paper, deep charcoal ink and four muted accents.
/// Brand colour sets the user can switch between. Each keeps the same dusty, earthy saturation so any
/// preset sits with the quiet blue and yellow supporting tints.
enum ThemePreset: String, CaseIterable, Codable, Identifiable {
    case moss, terracotta, ocean, dusk, sakura, sunset, teal, graphite, midnight, forest, ember, amoled, mono, snow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .moss: return "Moss"
        case .terracotta: return "Terracotta"
        case .ocean: return "Ocean"
        case .dusk: return "Dusk"
        case .sakura: return "Sakura"
        case .sunset: return "Sunset"
        case .teal: return "Teal"
        case .graphite: return "Graphite"
        case .midnight: return "Midnight"
        case .forest: return "Forest"
        case .ember: return "Ember"
        case .amoled: return "Amoled"
        case .mono: return "Mono"
        case .snow: return "Snow"
        }
    }

    /// Dark themes flip the page, cards and text; the app follows with a dark system appearance.
    /// Mono is full black, Snow is full white, and every other theme tints the whole page with its own colour.
    var isDark: Bool { [.dusk, .graphite, .midnight, .forest, .ember, .amoled, .mono].contains(self) }

    /// The main colour: buttons, selected states, the Pulse card.
    var brand: Color {
        switch self {
        case .moss: return Color(red: 0.404, green: 0.490, blue: 0.357)
        case .terracotta: return Color(red: 0.722, green: 0.420, blue: 0.314)
        case .ocean: return Color(red: 0.388, green: 0.510, blue: 0.616)
        case .dusk: return Color(red: 0.690, green: 0.600, blue: 0.894)
        case .sakura: return Color(red: 0.776, green: 0.447, blue: 0.525)
        case .sunset: return Color(red: 0.827, green: 0.490, blue: 0.267)
        case .teal: return Color(red: 0.200, green: 0.514, blue: 0.518)
        case .graphite: return Color(red: 0.557, green: 0.647, blue: 0.776)
        case .midnight: return Color(red: 0.384, green: 0.639, blue: 0.949)
        case .forest: return Color(red: 0.494, green: 0.784, blue: 0.553)
        case .ember: return Color(red: 0.953, green: 0.451, blue: 0.329)
        case .amoled: return Color(red: 0.918, green: 0.761, blue: 0.388)
        case .mono: return Color(red: 0.95, green: 0.95, blue: 0.96)
        case .snow: return Color(red: 0.12, green: 0.12, blue: 0.13)
        }
    }

    /// The single warm highlight (badges, resume buttons).
    var highlight: Color {
        switch self {
        case .moss, .dusk: return Color(red: 0.722, green: 0.420, blue: 0.314)
        case .terracotta: return Color(red: 0.404, green: 0.490, blue: 0.357)
        case .ocean: return Color(red: 0.824, green: 0.671, blue: 0.318)
        case .sakura: return Color(red: 0.404, green: 0.490, blue: 0.357)
        case .sunset: return Color(red: 0.490, green: 0.318, blue: 0.439)
        case .teal: return Color(red: 0.827, green: 0.490, blue: 0.267)
        case .graphite: return Color(red: 0.824, green: 0.671, blue: 0.318)
        case .midnight: return Color(red: 0.949, green: 0.722, blue: 0.286)
        case .forest: return Color(red: 0.929, green: 0.69, blue: 0.318)
        case .ember: return Color(red: 0.949, green: 0.753, blue: 0.337)
        case .amoled: return Color(red: 0.451, green: 0.678, blue: 0.902)
        case .mono: return Color(red: 0.80, green: 0.80, blue: 0.82)
        case .snow: return Color(red: 0.89, green: 0.26, blue: 0.20)
        }
    }

    /// The screen background. Every theme tints the whole page with its own colour, not just the accents.
    var paper: Color {
        switch self {
        case .moss: return Color(red: 0.918, green: 0.945, blue: 0.906)
        case .terracotta: return Color(red: 0.984, green: 0.913, blue: 0.855)
        case .ocean: return Color(red: 0.882, green: 0.929, blue: 0.976)
        case .dusk: return Color(red: 0.110, green: 0.086, blue: 0.176)
        case .sakura: return Color(red: 0.992, green: 0.894, blue: 0.918)
        case .sunset: return Color(red: 0.992, green: 0.894, blue: 0.784)
        case .teal: return Color(red: 0.851, green: 0.941, blue: 0.929)
        case .graphite: return Color(red: 0.075, green: 0.078, blue: 0.090)
        case .midnight: return Color(red: 0.043, green: 0.078, blue: 0.149)
        case .forest: return Color(red: 0.051, green: 0.098, blue: 0.075)
        case .ember: return Color(red: 0.125, green: 0.063, blue: 0.067)
        case .amoled, .mono: return Color(red: 0, green: 0, blue: 0)
        case .snow: return Color(red: 1, green: 1, blue: 1)
        }
    }

    /// Cards and sheets sitting on the background, a step away from the page (lighter on light themes, lifted on dark ones).
    var surface: Color {
        switch self {
        case .moss: return Color(red: 0.961, green: 0.980, blue: 0.949)
        case .terracotta: return Color(red: 0.996, green: 0.957, blue: 0.925)
        case .ocean: return Color(red: 0.957, green: 0.980, blue: 0.996)
        case .dusk: return Color(red: 0.176, green: 0.145, blue: 0.267)
        case .sakura: return Color(red: 0.998, green: 0.953, blue: 0.965)
        case .sunset: return Color(red: 0.998, green: 0.949, blue: 0.894)
        case .teal: return Color(red: 0.941, green: 0.984, blue: 0.976)
        case .graphite: return Color(red: 0.133, green: 0.137, blue: 0.157)
        case .midnight: return Color(red: 0.082, green: 0.122, blue: 0.208)
        case .forest: return Color(red: 0.09, green: 0.157, blue: 0.122)
        case .ember: return Color(red: 0.2, green: 0.106, blue: 0.11)
        case .amoled: return Color(red: 0.082, green: 0.082, blue: 0.086)
        case .mono: return Color(red: 0.085, green: 0.085, blue: 0.095)
        case .snow: return Color(red: 0.958, green: 0.958, blue: 0.965)
        }
    }

    /// Primary text and icon colour.
    var text: Color {
        switch self {
        case .dusk: return Color(red: 0.953, green: 0.941, blue: 0.984)
        case .graphite: return Color(red: 0.930, green: 0.934, blue: 0.945)
        case .midnight: return Color(red: 0.929, green: 0.945, blue: 0.984)
        case .forest: return Color(red: 0.929, green: 0.961, blue: 0.937)
        case .ember: return Color(red: 0.984, green: 0.945, blue: 0.929)
        case .amoled: return Color(red: 0.96, green: 0.96, blue: 0.96)
        case .mono: return Color(red: 0.96, green: 0.96, blue: 0.97)
        case .snow: return Color(red: 0.05, green: 0.05, blue: 0.06)
        default: return Color(red: 0.141, green: 0.149, blue: 0.169)
        }
    }

    /// Dark end of the brand gradients.
    var deep: Color {
        switch self {
        case .moss: return Color(red: 0.231, green: 0.286, blue: 0.247)
        case .terracotta: return Color(red: 0.302, green: 0.204, blue: 0.165)
        case .ocean: return Color(red: 0.204, green: 0.271, blue: 0.333)
        case .dusk: return Color(red: 0.271, green: 0.243, blue: 0.325)
        case .sakura: return Color(red: 0.396, green: 0.224, blue: 0.282)
        case .sunset: return Color(red: 0.384, green: 0.216, blue: 0.133)
        case .teal: return Color(red: 0.102, green: 0.263, blue: 0.267)
        case .graphite: return Color(red: 0.165, green: 0.188, blue: 0.231)
        case .midnight: return Color(red: 0.063, green: 0.137, blue: 0.286)
        case .forest: return Color(red: 0.067, green: 0.2, blue: 0.133)
        case .ember: return Color(red: 0.325, green: 0.114, blue: 0.094)
        case .amoled: return Color(red: 0.2, green: 0.169, blue: 0.09)
        case .mono: return Color(red: 0.62, green: 0.62, blue: 0.64)
        case .snow: return Color(red: 0.30, green: 0.30, blue: 0.32)
        }
    }
}

enum Theme {
    /// Set from the profile; the app rebuilds its views when it changes.
    static var preset: ThemePreset = .moss

    static var background: Color { preset.paper }
    static var card: Color { preset.surface }
    static var ink: Color { preset.text }
    static var inkSoft: Color { ink.opacity(0.62) }
    /// The colour for text and icons that sit on top of `ink` (buttons, selected chips).
    static var onInk: Color { preset.isDark ? preset.paper : .white }

    /// Black or white text, whichever reads better on `color`.
    static func readable(on color: Color) -> Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0.2126 * r + 0.7152 * g + 0.0722 * b) > 0.72 ? Color(red: 0.05, green: 0.05, blue: 0.06) : .white
    }

    /// Sets the window's light or dark style to match the theme. Sheets, pickers, text fields and toggles all take
    /// their default text colour from the window, so this is what keeps them readable on the dark themes.
    static func applyInterfaceStyle() {
        let style: UIUserInterfaceStyle = preset.isDark ? .dark : .light
        // The pull-to-refresh spinner is grey by default, which disappears on dark themes.
        UIRefreshControl.appearance().tintColor = UIColor(Theme.ink)
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows { Self.tintRefreshControls(in: window) }
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows { window.overrideUserInterfaceStyle = style }
        }
    }

    private static func tintRefreshControls(in view: UIView) {
        if let control = view as? UIRefreshControl { control.tintColor = UIColor(Theme.ink) }
        for sub in view.subviews { tintRefreshControls(in: sub) }
    }

    /// Text on the brand colour (the Pulse card, filled buttons).
    static var onBrand: Color { readable(on: preset.brand) }
    // Palette rule: moss is the brand colour, clay is the single warm highlight, blue and yellow are quiet
    // supporting tints. All four share one dusty, earthy saturation so any pair sits together.
    static var moss: Color { preset.brand }
    static var clay: Color { preset.highlight }
    static let blue = Color(red: 0.388, green: 0.510, blue: 0.616)
    static let yellow = Color(red: 0.824, green: 0.671, blue: 0.318)
    /// Deep moss, used as the dark end of gradients so cards stay in the same family.
    static var deep: Color { preset.deep }
    /// Warm brown for shadows and hairlines instead of pure black.
    static var shadow: Color { preset.isDark ? .black : Color(red: 0.239, green: 0.169, blue: 0.098) }
    static var hairline: Color { preset.isDark ? Color.white.opacity(0.13) : Color(red: 0.239, green: 0.169, blue: 0.098).opacity(0.10) }

    static func title(_ size: CGFloat = 28) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func number(_ size: CGFloat = 34) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }
}

enum Accent: String, CaseIterable, Hashable, Codable {
    case moss, clay, blue, yellow

    var color: Color {
        switch self {
        case .moss: return Theme.moss
        case .clay: return Theme.clay
        case .blue: return Theme.blue
        case .yellow: return Theme.yellow
        }
    }

    var soft: Color { color.opacity(0.16) }
}

extension Color {
    /// 0xRRGGBB convenience used by the local manga artwork.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

struct DayCardStyle: ViewModifier {
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .shadow(color: Theme.shadow.opacity(0.07), radius: 14, x: 0, y: 7)
    }
}

extension View {
    func dayCard(padding: CGFloat = 18) -> some View {
        modifier(DayCardStyle(padding: padding))
    }

    /// Keeps scrolled content readable under the clock and battery: whatever scrolls up there is blurred, fading out
    /// into the sharp page below. Apply it to a tab's ScrollView.
    func statusBarScrim() -> some View {
        modifier(StatusBarBlur())
    }
}

/// A blur (not a solid colour) behind the status bar. It only shows once content has scrolled under it, so at the
/// top of the page nothing is blurred.
private struct StatusBarBlur: ViewModifier {
    @State private var scrolled = false

    func body(content: Content) -> some View {
        content
            .modifier(ScrolledWatcher(scrolled: $scrolled))
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear
                    .frame(height: 0)
                    .background {
                        VariableBlur(radius: 14)
                            .padding(.bottom, -28)
                            .ignoresSafeArea(edges: .top)
                            .opacity(scrolled ? 1 : 0)
                            .animation(.easeOut(duration: 0.2), value: scrolled)
                            .allowsHitTesting(false)
                    }
            }
    }
}

/// A blur that is strongest at the top and fades to none at the bottom, with no tint, so content under it looks out
/// of focus but keeps its own colours. It switches the blur filter of a `UIVisualEffectView` for a variable one,
/// which iOS does not offer as public API, so if the filter is ever missing it draws nothing instead.
private struct VariableBlur: UIViewRepresentable {
    var radius: CGFloat

    func makeUIView(context: Context) -> VariableBlurView { VariableBlurView(radius: radius) }
    func updateUIView(_ view: VariableBlurView, context: Context) {}
}

private final class VariableBlurView: UIVisualEffectView {
    init(radius: CGFloat) {
        super.init(effect: UIBlurEffect(style: .regular))
        isUserInteractionEnabled = false
        guard let filterClass = NSClassFromString("CAFilter") as? NSObject.Type,
              let filter = filterClass.perform(NSSelectorFromString("filterWithType:"), with: "variableBlur")?
                  .takeUnretainedValue() as? NSObject,
              let backdrop = subviews.first?.layer,
              let mask = Self.fadeMask() else {
            effect = nil
            return
        }
        filter.setValue(radius, forKey: "inputRadius")
        filter.setValue(mask, forKey: "inputMaskImage")
        filter.setValue(true, forKey: "inputNormalizeEdges")
        backdrop.filters = [filter]
        // The other layers are what adds the colour; without them it is only the blur.
        for layer in subviews.dropFirst() { layer.alpha = 0 }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window, let backdrop = subviews.first?.layer else { return }
        backdrop.setValue(window.traitCollection.displayScale, forKey: "scale")
    }

    /// Opaque at the top, clear at the bottom.
    private static func fadeMask() -> CGImage? {
        let gradient = CIFilter.linearGradient()
        gradient.color0 = CIColor.black
        gradient.color1 = CIColor.clear
        gradient.point0 = CGPoint(x: 0, y: 100)
        gradient.point1 = CGPoint(x: 0, y: 0)
        guard let image = gradient.outputImage else { return nil }
        return CIContext().createCGImage(image, from: CGRect(x: 0, y: 0, width: 100, height: 100))
    }
}

/// Reports whether the scroll view has moved off the top. Before iOS 18 there is no way to read that, so the
/// blur stays on.
private struct ScrolledWatcher: ViewModifier {
    @Binding var scrolled: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > 2
            } action: { _, isScrolled in
                scrolled = isScrolled
            }
        } else {
            content.onAppear { scrolled = true }
        }
    }
}

struct FilledButtonStyle: ButtonStyle {
    var tint: Color = Theme.ink
    var foreground: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(foreground ?? Theme.readable(on: tint))
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(tint, in: Capsule())
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct SoftButtonStyle: ButtonStyle {
    var tint: Color = Theme.moss

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(tint)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(tint.opacity(0.14), in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

extension Theme {
    /// Colours for the SwiftPieces Ring Breakdown that follow the app theme, so the figure and legend stay readable.
    static var ringStyle: RingBreakdownStyle {
        RingBreakdownStyle(blocks: [moss, blue, yellow, clay], rest: ink.opacity(0.14), ink: onBrand, text: ink, muted: inkSoft)
    }
}
