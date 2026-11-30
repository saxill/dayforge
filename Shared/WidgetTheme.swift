import SwiftUI
import UIKit

/// The app's chosen colour set, shared with the widgets so they change when the theme changes.
struct WidgetPalette: Codable, Equatable {
    var brand: [Double]
    var highlight: [Double]
    var deep: [Double]
    /// Widget background and text colours for themes that change them (Midnight, Mono). Empty means the default paper.
    var paper: [Double] = []
    var ink: [Double] = []

    static let moss = WidgetPalette(brand: [0.404, 0.490, 0.357], highlight: [0.722, 0.420, 0.314], deep: [0.231, 0.286, 0.247])

    enum CodingKeys: String, CodingKey { case brand, highlight, deep, paper, ink }

    init(brand: [Double], highlight: [Double], deep: [Double], paper: [Double] = [], ink: [Double] = []) {
        self.brand = brand; self.highlight = highlight; self.deep = deep; self.paper = paper; self.ink = ink
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(brand: try c.decode([Double].self, forKey: .brand), highlight: try c.decode([Double].self, forKey: .highlight),
                  deep: try c.decode([Double].self, forKey: .deep),
                  paper: try c.decodeIfPresent([Double].self, forKey: .paper) ?? [],
                  ink: try c.decodeIfPresent([Double].self, forKey: .ink) ?? [])
    }

    /// The colour for text on the widget background.
    var inkColor: Color {
        ink.count == 3 ? Color(red: ink[0], green: ink[1], blue: ink[2]) : Color(red: 0.141, green: 0.149, blue: 0.169)
    }

    var brandColor: Color { Color(red: brand[0], green: brand[1], blue: brand[2]) }
    var highlightColor: Color { Color(red: highlight[0], green: highlight[1], blue: highlight[2]) }
    var deepColor: Color { Color(red: deep[0], green: deep[1], blue: deep[2]) }

    /// Warm paper tinted a little toward the theme's brand colour, so each theme gives its own background.
    var paperColor: Color {
        if paper.count == 3 { return Color(red: paper[0], green: paper[1], blue: paper[2]) }
        let base = [0.965, 0.949, 0.918]
        return Color(red: base[0] * 0.88 + brand[0] * 0.12, green: base[1] * 0.88 + brand[1] * 0.12, blue: base[2] * 0.88 + brand[2] * 0.12)
    }

    private func mix(_ a: [Double], _ b: [Double], _ amount: Double) -> Color {
        Color(red: a[0] * (1 - amount) + b[0] * amount, green: a[1] * (1 - amount) + b[1] * amount, blue: a[2] * (1 - amount) + b[2] * amount)
    }

    /// The "focus" blue, pulled toward the theme so older widgets match too. Monochrome themes drop the hue.
    var supportBlue: Color {
        if paper.count == 3 { return paper[0] > 0.5 ? brandColor : lightColor }
        return mix([0.388, 0.510, 0.616], brand, 0.45)
    }

    /// The "alarm" yellow, pulled toward the theme's highlight.
    var supportYellow: Color {
        if paper.count == 3 { return highlightColor }
        return mix([0.824, 0.671, 0.318], highlight, 0.35)
    }

    /// The paper tinted toward `accent`, so each widget gets its own colour instead of all sharing one background.
    /// Monochrome themes keep their exact background.
    func paperTinted(by accent: Color, amount: Double = 0.14) -> Color {
        if paper.count == 3 { return paperColor }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(accent).getRed(&r, green: &g, blue: &b, alpha: &a)
        let base = [0.965, 0.949, 0.918]
        return Color(red: base[0] * (1 - amount) + Double(r) * amount,
                     green: base[1] * (1 - amount) + Double(g) * amount,
                     blue: base[2] * (1 - amount) + Double(b) * amount)
    }

    /// The brand colour pulled toward white, for dots and text on dark widgets.
    var lightColor: Color {
        Color(red: brand[0] * 0.45 + 0.55, green: brand[1] * 0.45 + 0.55, blue: brand[2] * 0.45 + 0.55)
    }

    /// A very dark version of the deep colour, for dark widget backgrounds.
    var nightColor: Color { Color(red: deep[0] * 0.38, green: deep[1] * 0.38, blue: deep[2] * 0.38) }
}

enum WidgetPaletteStore {
    private static var defaults: UserDefaults { UserDefaults(suiteName: "group.com.omnirush.dayforge") ?? .standard }

    static var palette: WidgetPalette {
        get {
            guard let data = defaults.data(forKey: "widgetPalette"),
                  let value = try? JSONDecoder().decode(WidgetPalette.self, from: data),
                  value.brand.count == 3, value.highlight.count == 3, value.deep.count == 3 else { return .moss }
            return value
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "widgetPalette") }
    }
}
