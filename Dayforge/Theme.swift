import SwiftUI
import UIKit

/// Dayforge design system: warm off-white paper, deep charcoal ink and four muted accents.
/// Brand colour sets the user can switch between. Each keeps the same dusty, earthy saturation so any
/// preset sits with the quiet blue and yellow supporting tints.
enum ThemePreset: String, CaseIterable, Codable, Identifiable {
    case moss, terracotta, ocean, dusk, midnight, mono, snow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .moss: return "Moss"
        case .terracotta: return "Terracotta"
        case .ocean: return "Ocean"
        case .dusk: return "Dusk"
        case .midnight: return "Midnight"
        case .mono: return "Mono"
        case .snow: return "Snow"
        }
    }

    /// Midnight and Mono are full-black themes; Snow is full white; the rest are warm light themes.
    var isDark: Bool { self == .midnight || self == .mono }

    /// The main colour: buttons, selected states, the Pulse card.
    var brand: Color {
        switch self {
        case .moss: return Color(red: 0.404, green: 0.490, blue: 0.357)
        case .terracotta: return Color(red: 0.722, green: 0.420, blue: 0.314)
        case .ocean: return Color(red: 0.388, green: 0.510, blue: 0.616)
        case .dusk: return Color(red: 0.478, green: 0.431, blue: 0.557)
        case .midnight: return Color(red: 0.34, green: 0.34, blue: 0.37)
        case .mono: return Color(red: 0.95, green: 0.95, blue: 0.96)
        case .snow: return Color(red: 0.12, green: 0.12, blue: 0.13)
        }
    }

    /// The single warm highlight (badges, resume buttons).
    var highlight: Color {
        switch self {
        case .mono: return Color(red: 0.80, green: 0.80, blue: 0.82)
        case .midnight, .snow: return Color(red: 0.89, green: 0.26, blue: 0.20)
        case .moss, .dusk: return Color(red: 0.722, green: 0.420, blue: 0.314)
        case .terracotta: return Color(red: 0.404, green: 0.490, blue: 0.357)
        case .ocean: return Color(red: 0.824, green: 0.671, blue: 0.318)
        }
    }

    /// The screen background.
    var paper: Color {
        switch self {
        case .midnight, .mono: return .black
        case .snow: return .white
        default: return Color(red: 0.965, green: 0.949, blue: 0.918)
        }
    }

    /// Cards and sheets sitting on the background.
    var surface: Color {
        switch self {
        case .midnight, .mono: return Color(red: 0.085, green: 0.085, blue: 0.095)
        case .snow: return Color(red: 0.958, green: 0.958, blue: 0.965)
        default: return Color(red: 0.992, green: 0.984, blue: 0.965)
        }
    }

    /// Primary text and icon colour.
    var text: Color {
        switch self {
        case .midnight, .mono: return Color(red: 0.96, green: 0.96, blue: 0.97)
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
        case .midnight: return Color(red: 0.10, green: 0.10, blue: 0.11)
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
    static var onInk: Color { preset.isDark ? .black : .white }

    /// Black or white text, whichever reads better on `color`.
    static func readable(on color: Color) -> Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (0.2126 * r + 0.7152 * g + 0.0722 * b) > 0.72 ? Color(red: 0.05, green: 0.05, blue: 0.06) : .white
    }

    /// Sets the window's light or dark style to match the theme. Sheets, pickers, text fields and toggles all take
    /// their default text colour from the window, so this is what keeps them readable on Midnight and Mono.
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
