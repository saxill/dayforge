import WidgetKit
import SwiftUI
import UIKit

// Dot-matrix style widgets. Every colour comes from the app's theme through WidgetPaletteStore, so changing
// the theme in Dayforge restyles them.

private var palette: WidgetPalette { WidgetPaletteStore.palette }

private var nightBackground: some View {
    LinearGradient(colors: [palette.deepColor, palette.nightColor], startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct DotTimeEntry: TimelineEntry {
    var date: Date
}

// MARK: Days remaining

struct DaysRemainingProvider: TimelineProvider {
    func placeholder(in context: Context) -> DotTimeEntry { DotTimeEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (DotTimeEntry) -> Void) { completion(DotTimeEntry(date: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<DotTimeEntry>) -> Void) {
        let midnight = Calendar.current.nextDate(after: Date(), matching: DateComponents(hour: 0, minute: 1), matchingPolicy: .nextTime) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [DotTimeEntry(date: Date())], policy: .after(midnight)))
    }
}

struct DaysRemainingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeDaysRemaining", provider: DaysRemainingProvider()) { entry in
            DaysRemainingView(date: entry.date)
                .containerBackground(for: .widget) { nightBackground }
        }
        .configurationDisplayName("Days remaining")
        .description("The year as a grid of dots in your theme colours. Today glows.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct DaysRemainingView: View {
    @Environment(\.widgetFamily) private var family
    var date: Date

    private var calendar: Calendar { .current }
    private var year: Int { calendar.component(.year, from: date) }
    private var totalDays: Int { calendar.range(of: .day, in: .year, for: date)?.count ?? 365 }
    private var dayOfYear: Int { calendar.ordinality(of: .day, in: .year, for: date) ?? 1 }

    var body: some View {
        let columns = family == .systemSmall ? 19 : 30
        let past = palette.lightColor
        let today = palette.highlightColor
        VStack(spacing: 7) {
            Canvas { context, size in
                let rows = Int((Double(totalDays) / Double(columns)).rounded(.up))
                let step = min(size.width / CGFloat(columns), size.height / CGFloat(rows))
                let dot = step * 0.4
                let originX = (size.width - step * CGFloat(columns)) / 2
                for index in 0..<totalDays {
                    let center = CGPoint(x: originX + step * (CGFloat(index % columns) + 0.5), y: step * (CGFloat(index / columns) + 0.5))
                    if index + 1 == dayOfYear {
                        let halo = dot * 2.6
                        context.fill(Path(ellipseIn: CGRect(x: center.x - halo / 2, y: center.y - halo / 2, width: halo, height: halo)),
                                     with: .color(today.opacity(0.28)))
                        let size = dot * 1.5
                        context.fill(Path(ellipseIn: CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)), with: .color(today))
                    } else {
                        let color = index + 1 < dayOfYear ? past : past.opacity(0.2)
                        context.fill(Path(ellipseIn: CGRect(x: center.x - dot / 2, y: center.y - dot / 2, width: dot, height: dot)), with: .color(color))
                    }
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(String(year))
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(totalDays - dayOfYear)")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(today)
                Text("days left")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
    }
}

// MARK: Analogue clock

struct ClockProvider: TimelineProvider {
    func placeholder(in context: Context) -> DotTimeEntry { DotTimeEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (DotTimeEntry) -> Void) { completion(DotTimeEntry(date: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<DotTimeEntry>) -> Void) {
        // One entry at the start of every minute for the next 6 hours, so the hands are right to the minute.
        let now = Date()
        let start = Date(timeIntervalSince1970: floor(now.timeIntervalSince1970 / 60) * 60)
        let entries = (0..<360).map { DotTimeEntry(date: start.addingTimeInterval(Double($0) * 60)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct AnalogueClockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeClock", provider: ClockProvider()) { entry in
            ClockRoot(date: entry.date)
                .containerBackground(for: .widget) { Color(red: 0.105, green: 0.105, blue: 0.115) }
        }
        .configurationDisplayName("Analogue clock")
        .description("A minimal dark clock with a live red seconds ring.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct ClockFace: View {
    var date: Date

    var body: some View {
        let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        // The minute hand steps once a minute (it does not creep with the seconds), like a quartz watch.
        let minute = Double(parts.minute ?? 0)
        let hour = Double((parts.hour ?? 0) % 12) + minute / 60
        let day = Calendar.current.component(.day, from: date)
        let accent = Color(red: 0.92, green: 0.16, blue: 0.13)
        let tint = palette.lightColor
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) / 2
            func point(_ angle: Double, _ length: CGFloat) -> CGPoint {
                CGPoint(x: c.x + CGFloat(sin(angle)) * length, y: c.y - CGFloat(cos(angle)) * length)
            }
            // Faint spokes across the whole face.
            for spoke in 0..<12 {
                let angle = Double(spoke) / 12 * 2 * .pi
                var line = Path()
                line.move(to: c)
                line.addLine(to: point(angle, r * 1.6))
                context.stroke(line, with: .color(tint.opacity(0.08)), lineWidth: 0.7)
            }
            // Short marks at 12, 3 and 9 around the centre.
            for angle in [0.0, .pi / 2, 3 * .pi / 2] {
                var mark = Path()
                mark.move(to: point(angle, r * 0.2))
                mark.addLine(to: point(angle, r * 0.45))
                context.stroke(mark, with: .color(.white.opacity(0.92)), lineWidth: 1.3)
            }
            // Fine minute ring around the edge.
            for tick in 0..<60 where tick % 5 != 0 {
                let angle = Double(tick) / 60 * 2 * .pi
                var mark = Path()
                mark.move(to: point(angle, r * 0.93))
                mark.addLine(to: point(angle, r * 0.97))
                context.stroke(mark, with: .color(tint.opacity(0.3)), lineWidth: 0.8)
            }
            func hand(_ fraction: Double, _ length: CGFloat, _ tail: CGFloat, _ width: CGFloat, _ color: Color, outline: Bool = true) {
                let angle = fraction * 2 * .pi
                var path = Path()
                path.move(to: point(angle + .pi, r * tail))
                path.addLine(to: point(angle, r * length))
                // A dark edge keeps the hand readable where it crosses the date.
                if outline { context.stroke(path, with: .color(Color(red: 0.105, green: 0.105, blue: 0.115)), style: StrokeStyle(lineWidth: width + 2.5, lineCap: .round)) }
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            hand(hour / 12, 0.42, 0.0, 3.6, .white)
            hand(minute / 60, 0.78, 0.0, 3.6, .white)
            let ring = r * 0.065
            context.fill(Path(ellipseIn: CGRect(x: c.x - ring, y: c.y - ring, width: ring * 2, height: ring * 2)), with: .color(palette.nightColor))
            context.stroke(Path(ellipseIn: CGRect(x: c.x - ring, y: c.y - ring, width: ring * 2, height: ring * 2)), with: .color(accent), lineWidth: 2)
        }
        .overlay {
            // WidgetKit cannot redraw every second, but a timer-driven ProgressView is animated by the system
            // itself. Each minute's entry starts a 60 second red ring that sweeps the rim, so the seconds are
            // live without depending on timeline refreshes.
            let minuteStart = Date(timeIntervalSince1970: floor(date.timeIntervalSince1970 / 60) * 60)
            ProgressView(timerInterval: minuteStart...minuteStart.addingTimeInterval(60), countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.circular)
            .tint(Color(red: 0.92, green: 0.16, blue: 0.13))
            .padding(2)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: 0) {
                Text(date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(.system(size: 8, weight: .semibold, design: .rounded)).tracking(1)
                    .foregroundStyle(tint.opacity(0.7))
                Text("\(day)")
                    .font(.system(size: 16, weight: .regular, design: .rounded))
                    .foregroundStyle(.white)
            }
            .padding(.bottom, 20)
        }
    }
}

// MARK: Battery hearts

struct BatteryEntry: TimelineEntry {
    var date: Date
    var level: Double?
    var charging: Bool
    var lowPower: Bool
}

struct BatteryProvider: TimelineProvider {
    func placeholder(in context: Context) -> BatteryEntry { BatteryEntry(date: Date(), level: 0.72, charging: false, lowPower: false) }
    func getSnapshot(in context: Context, completion: @escaping (BatteryEntry) -> Void) { completion(Self.read()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<BatteryEntry>) -> Void) {
        completion(Timeline(entries: [Self.read()], policy: .after(Date().addingTimeInterval(10 * 60))))
    }

    static func read() -> BatteryEntry {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let value = Double(UIDevice.current.batteryLevel)
        let state = UIDevice.current.batteryState
        return BatteryEntry(date: Date(), level: value >= 0 ? value : nil,
                            charging: state == .charging || state == .full,
                            lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }
}

struct BatteryHeartsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeBatteryHearts", provider: BatteryProvider()) { entry in
            BatteryHeartsView(entry: entry)
                .containerBackground(for: .widget) { nightBackground }
        }
        .configurationDisplayName("Battery hearts")
        .description("Battery as 25 dotted hearts in your theme colours. Refreshes about every 10 minutes.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct HeartGrid: View {
    var level: Double
    var lit: Color
    var dim: Color

    private static let heart: [[Bool]] = [
        [false, true, false, true, false],
        [true, true, true, true, true],
        [true, true, true, true, true],
        [false, true, true, true, false],
        [false, false, true, false, false]
    ]

    var body: some View {
        // 25 hearts; the last lit heart is only part-filled so every percent is visible.
        let exact = level * 25
        Canvas { context, size in
            let cell = min(size.width, size.height) / 5
            let dot = cell / 5.6
            for heartIndex in 0..<25 {
                let originX = CGFloat(heartIndex % 5) * cell + (cell - dot * 5) / 2
                let originY = CGFloat(heartIndex / 5) * cell + (cell - dot * 5) / 2
                let fill = min(1, max(0, exact - Double(heartIndex)))
                for (row, line) in Self.heart.enumerated() {
                    for (column, on) in line.enumerated() where on {
                        let rect = CGRect(x: originX + CGFloat(column) * dot + dot * 0.12, y: originY + CGFloat(row) * dot + dot * 0.12,
                                          width: dot * 0.76, height: dot * 0.76)
                        // Fill a heart from the bottom up.
                        let rowFraction = 1 - Double(row) / 5
                        let on = fill >= 1 || (fill > 0 && rowFraction <= fill + 0.1)
                        context.fill(Path(ellipseIn: rect), with: .color(on ? lit : dim))
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private struct BatteryHeartsView: View {
    @Environment(\.widgetFamily) private var family
    var entry: BatteryEntry

    private var level: Double { entry.level ?? 0.5 }
    private var percent: Int { Int((level * 100).rounded()) }
    private var low: Bool { entry.level != nil && level <= 0.2 && !entry.charging }
    private var lit: Color { low ? palette.highlightColor : palette.lightColor }

    private var status: String {
        if entry.level == nil { return "Battery unavailable" }
        if entry.charging { return level >= 1 ? "Fully charged" : "Charging" }
        if entry.lowPower { return "Low Power Mode" }
        return low ? "Running low" : "On battery"
    }

    var body: some View {
        if family == .systemMedium {
            HStack(spacing: 16) {
                HeartGrid(level: level, lit: lit, dim: palette.lightColor.opacity(0.14))
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.level == nil ? "--" : "\(percent)%")
                        .font(.system(size: 44, weight: .bold, design: .monospaced))
                        .foregroundStyle(lit)
                        .minimumScaleFactor(0.6)
                    HStack(spacing: 5) {
                        if entry.charging { Image(systemName: "bolt.fill").font(.system(size: 11, weight: .bold)) }
                        Text(status).font(.system(size: 12, weight: .medium, design: .monospaced))
                    }
                    .foregroundStyle(.white.opacity(0.75))
                }
                Spacer(minLength: 0)
            }
        } else {
            HeartGrid(level: level, lit: lit, dim: palette.lightColor.opacity(0.14))
                .overlay(alignment: .bottomTrailing) {
                    if entry.charging {
                        Image(systemName: "bolt.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(palette.highlightColor)
                    }
                }
        }
    }
}

// MARK: Water tracking

struct WaterEntry: TimelineEntry {
    var date: Date
    var habit: HabitWidgetItem?
}

struct WaterProvider: TimelineProvider {
    func placeholder(in context: Context) -> WaterEntry {
        WaterEntry(date: Date(), habit: HabitWidgetItem(id: "water", title: "Drink water", detail: "", icon: "drop.fill", accent: "blue", streak: 0, isDone: false, target: 8, count: 3, unit: "glasses"))
    }
    func getSnapshot(in context: Context, completion: @escaping (WaterEntry) -> Void) { completion(Self.read()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<WaterEntry>) -> Void) {
        completion(Timeline(entries: [Self.read()], policy: .after(Date().addingTimeInterval(5 * 60))))
    }

    /// The water habit if there is one, otherwise the first counter habit.
    static func read() -> WaterEntry {
        let items = HabitsWidgetStore.snapshot.items
        // The habit you count water with: the built-in one, else any counter that looks like water, else the
        // first counter. Without the middle step a different counter habit could be shown instead.
        let habit = HabitsWidgetStore.lastCounterID.flatMap { id in items.first { $0.id == id && $0.isCounter } }
            ?? items.first { $0.isCounter && $0.title.lowercased().contains("drink water") }
            ?? items.first { $0.id == "water" && $0.isCounter }
            ?? items.first { $0.isCounter && ($0.icon == "drop.fill" || $0.title.lowercased().contains("water")) }
            ?? items.first { $0.isCounter }
        return WaterEntry(date: Date(), habit: habit)
    }
}

struct WaterTrackingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeWater", provider: WaterProvider()) { entry in
            WaterRoot(habit: entry.habit)
                .containerBackground(Color(red: 0.105, green: 0.105, blue: 0.115), for: .widget)
        }
        .configurationDisplayName("Water tracking")
        .description("Tap to add a glass. It fills as you drink and resets every day.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WaterTrackingView: View {
    var habit: HabitWidgetItem?

    var body: some View {
        if let habit {
            // One dot for every unit of the goal, so the dots fill exactly as the count does. Only a huge goal is
            // shrunk to `CountDots.maxDots` and filled in proportion.
            let dots = max(1, min(CountDots.maxDots, habit.target))
            let filled = habit.target <= CountDots.maxDots
                ? min(dots, habit.count)
                : min(dots, Int((Double(habit.count) / Double(max(habit.target, 1)) * Double(dots)).rounded(.down)))
            let lit = palette.lightColor
            HStack(alignment: .center, spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(habit.count)")
                        .font(.system(size: 52, weight: .regular, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.6)
                    Text(habit.unit.isEmpty ? "of \(habit.target)" : habit.unit)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.65))
                    if habit.target > 0 {
                        Text("goal \(habit.target)")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.4))
                            .padding(.top, 2)
                    }
                }
                .layoutPriority(1)
                CountDots(total: dots, filled: filled, isDone: habit.isDone, lit: lit)
                    // Room for the minus button above the dots.
                    .padding(.top, 20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay { Button(intent: AddHabitCountIntent(habitID: habit.id, delta: 1)) { Color.clear }.buttonStyle(.plain) }
            .overlay(alignment: .topTrailing) {
                if habit.count > 0 {
                    Button(intent: AddHabitCountIntent(habitID: habit.id, delta: -1)) {
                        Image(systemName: "minus.circle.fill").font(.system(size: 16)).foregroundStyle(.white.opacity(0.35))
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: "drop.fill").font(.system(size: 22)).foregroundStyle(palette.lightColor)
                Text("Add a counting habit in Dayforge")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
    }
}

/// One dot per unit of a goal, packed into whatever room there is: two columns while they fit at full size, then
/// more columns and smaller dots, so a goal of 9 and a goal of 40 both show every dot.
struct CountDots: View {
    /// Beyond this many units the dots stop being one each (they would be too small to tell apart).
    static let maxDots = 60
    private static let fullSize: CGFloat = 13

    let total: Int
    let filled: Int
    let isDone: Bool
    let lit: Color

    var body: some View {
        GeometryReader { proxy in
            let layout = Self.layout(total: total, in: proxy.size)
            let rows = (total + layout.columns - 1) / layout.columns
            VStack(alignment: .trailing, spacing: layout.size * 0.5) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: layout.size * 0.5) {
                        ForEach(0..<layout.columns, id: \.self) { column in
                            let index = row * layout.columns + column
                            if index < total {
                                Circle()
                                    .fill(index < filled || isDone ? lit : Color.white.opacity(0.2))
                                    .frame(width: layout.size, height: layout.size)
                            } else {
                                Color.clear.frame(width: layout.size, height: layout.size)
                            }
                        }
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .trailing)
        }
    }

    /// The fewest columns, starting at two, whose dots fit at full size; if none do, the columns that give the
    /// biggest dots. The gap between dots is half a dot.
    static func layout(total: Int, in size: CGSize) -> (columns: Int, size: CGFloat) {
        guard total > 0, size.width > 0, size.height > 0 else { return (2, fullSize) }
        var best = (columns: 2, size: CGFloat(0))
        for columns in 2...max(2, total) {
            let rows = (total + columns - 1) / columns
            let fit = min(size.width / (1.5 * CGFloat(columns) - 0.5), size.height / (1.5 * CGFloat(rows) - 0.5))
            if fit >= fullSize { return (columns, fullSize) }
            if fit > best.size { best = (columns, fit) }
        }
        return best
    }
}

// MARK: Dot-matrix text and the daily budget widget

/// A 5x7 dot-matrix font, drawn as circles.
enum DotFont {
    static let glyphs: [Character: [String]] = [
        "A": [".XXX.", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
        "B": ["XXXX.", "X...X", "X...X", "XXXX.", "X...X", "X...X", "XXXX."],
        "C": [".XXX.", "X...X", "X....", "X....", "X....", "X...X", ".XXX."],
        "D": ["XXXX.", "X...X", "X...X", "X...X", "X...X", "X...X", "XXXX."],
        "E": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "XXXXX"],
        "F": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "X...."],
        "G": [".XXX.", "X...X", "X....", "X.XXX", "X...X", "X...X", ".XXX."],
        "H": ["X...X", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
        "I": [".XXX.", "..X..", "..X..", "..X..", "..X..", "..X..", ".XXX."],
        "J": ["..XXX", "...X.", "...X.", "...X.", "...X.", "X..X.", ".XX.."],
        "K": ["X...X", "X..X.", "X.X..", "XX...", "X.X..", "X..X.", "X...X"],
        "L": ["X....", "X....", "X....", "X....", "X....", "X....", "XXXXX"],
        "M": ["X...X", "XX.XX", "X.X.X", "X.X.X", "X...X", "X...X", "X...X"],
        "N": ["X...X", "XX..X", "X.X.X", "X..XX", "X...X", "X...X", "X...X"],
        "O": [".XXX.", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
        "P": ["XXXX.", "X...X", "X...X", "XXXX.", "X....", "X....", "X...."],
        "Q": [".XXX.", "X...X", "X...X", "X...X", "X.X.X", "X..X.", ".XX.X"],
        "R": ["XXXX.", "X...X", "X...X", "XXXX.", "X.X..", "X..X.", "X...X"],
        "S": [".XXXX", "X....", "X....", ".XXX.", "....X", "....X", "XXXX."],
        "T": ["XXXXX", "..X..", "..X..", "..X..", "..X..", "..X..", "..X.."],
        "U": ["X...X", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
        "V": ["X...X", "X...X", "X...X", "X...X", "X...X", ".X.X.", "..X.."],
        "W": ["X...X", "X...X", "X...X", "X.X.X", "X.X.X", "XX.XX", "X...X"],
        "X": ["X...X", "X...X", ".X.X.", "..X..", ".X.X.", "X...X", "X...X"],
        "Y": ["X...X", "X...X", ".X.X.", "..X..", "..X..", "..X..", "..X.."],
        "Z": ["XXXXX", "....X", "...X.", "..X..", ".X...", "X....", "XXXXX"],
        "0": [".XXX.", "X...X", "X..XX", "X.X.X", "XX..X", "X...X", ".XXX."],
        "1": ["..X..", ".XX..", "..X..", "..X..", "..X..", "..X..", ".XXX."],
        "2": [".XXX.", "X...X", "....X", "...X.", "..X..", ".X...", "XXXXX"],
        "3": ["XXXX.", "....X", "....X", ".XXX.", "....X", "....X", "XXXX."],
        "4": ["...X.", "..XX.", ".X.X.", "X..X.", "XXXXX", "...X.", "...X."],
        "5": ["XXXXX", "X....", "XXXX.", "....X", "....X", "X...X", ".XXX."],
        "6": [".XXX.", "X....", "X....", "XXXX.", "X...X", "X...X", ".XXX."],
        "7": ["XXXXX", "....X", "...X.", "..X..", ".X...", ".X...", ".X..."],
        "8": [".XXX.", "X...X", "X...X", ".XXX.", "X...X", "X...X", ".XXX."],
        "9": [".XXX.", "X...X", "X...X", ".XXXX", "....X", "....X", ".XXX."],
        ".": [".....", ".....", ".....", ".....", ".....", ".XX..", ".XX.."],
        ",": [".....", ".....", ".....", ".....", ".XX..", "..X..", ".X..."],
        "-": [".....", ".....", ".....", "XXXXX", ".....", ".....", "....."],
        "'": ["..X..", "..X..", ".X...", ".....", ".....", ".....", "....."],
        "$": ["..X..", ".XXXX", "X.X..", ".XXX.", "..X.X", "XXXX.", "..X.."],
        "\u{20B9}": ["XXXXX", "..X..", "XXXXX", "..X.X", ".XXX.", "..X..", "..X.."],
        "\u{20AC}": ["..XXX", ".X...", "XXXX.", ".X...", "XXXX.", ".X...", "..XXX"],
        "\u{00A3}": ["..XX.", ".X..X", ".X...", "XXXX.", ".X...", ".X...", "XXXXX"],
        " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."]
    ]

    /// Draws `text` centred in `rect`, as large as fits (capped by `maxPitch`).
    static func draw(_ text: String, in rect: CGRect, color: Color, maxPitch: CGFloat = 12, context: GraphicsContext) {
        let chars = Array(text.uppercased())
        guard !chars.isEmpty else { return }
        let columns = CGFloat(chars.count * 6 - 1)
        let pitch = min(rect.width / columns, rect.height / 7, maxPitch)
        let dot = pitch * 0.74
        let width = columns * pitch
        let originX = rect.midX - width / 2
        let originY = rect.midY - pitch * 3.5
        for (index, character) in chars.enumerated() {
            let glyph = glyphs[character] ?? glyphs[" "]!
            for (row, line) in glyph.enumerated() {
                for (column, mark) in line.enumerated() where mark == "X" {
                    let x = originX + (CGFloat(index * 6 + column) + 0.5) * pitch
                    let y = originY + (CGFloat(row) + 0.5) * pitch
                    context.fill(Path(ellipseIn: CGRect(x: x - dot / 2, y: y - dot / 2, width: dot, height: dot)), with: .color(color))
                }
            }
        }
    }
}

struct DailyBudgetView: View {
    var snapshot: FinanceSnapshot

    var daysLeft: Int {
        let calendar = Calendar.current
        let day = calendar.component(.day, from: Date())
        let total = calendar.range(of: .day, in: .month, for: Date())?.count ?? 30
        return max(1, total - day + 1)
    }

    /// What you can still spend today: the rest of the month's budget spread over the days left, minus today's spending.
    var leftToday: Double {
        let beforeToday = snapshot.monthSpend - snapshot.todaySpend
        let allowance = (snapshot.budget - beforeToday) / Double(daysLeft)
        return allowance - snapshot.todaySpend
    }

    var symbol: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = snapshot.currencyCode
        let value = formatter.currencySymbol ?? "$"
        return DotFont.glyphs[Character(String(value.prefix(1)))] != nil && value.count == 1 ? value : "$"
    }

    var amountText: String {
        let value = leftToday
        let sign = value < 0 ? "-" : ""
        let magnitude = abs(value)
        let number = magnitude >= 1000 ? String(format: "%.0f", magnitude) : String(format: "%.2f", magnitude)
        return sign + symbol + number
    }

    var body: some View {
        let over = leftToday < 0
        let ink = over ? palette.highlightColor : Color.white
        VStack(spacing: 0) {
            Canvas { context, size in
                DotFont.draw("TODAY'S BUDGET", in: CGRect(origin: .zero, size: size), color: .white.opacity(0.92), maxPitch: 4, context: context)
            }
            .frame(height: 22)
            Canvas { context, size in
                DotFont.draw(amountText, in: CGRect(origin: .zero, size: size), color: ink, maxPitch: 9, context: context)
            }
            .frame(maxHeight: .infinity)
            HStack {
                Button(intent: OpenBudgetIntent()) {
                    Image(systemName: "gearshape.fill").font(.system(size: 17)).foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                Spacer()
                Text("\(daysLeft) days left")
                    .font(.system(size: 13, weight: .regular, design: .serif))
                    .foregroundStyle(.white.opacity(0.65))
                Spacer()
                Button(intent: OpenAddExpenseIntent()) {
                    Image(systemName: "plus").font(.system(size: 19, weight: .semibold)).foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: Word clock

/// "IT IS FIVE TO TWO PM", spelled out by lighting letters in an 11 x 11 grid. Updates every five minutes.
enum WordClockLayout {
    static let rows = ["ITLISASAMPM", "ACQUARTERDC", "TWENTYFIVEX", "HALFBTENFTO", "PASTERUNINE", "ONESIXTHREE",
                       "FOURFIVETWO", "EIGHTELEVEN", "SEVENTWELVE", "TENSEOCLOCK", "MIDNIGHTNOO"]

    typealias Word = (row: Int, col: Int, length: Int)

    static let it: Word = (0, 0, 2), isWord: Word = (0, 3, 2), am: Word = (0, 7, 2), pm: Word = (0, 9, 2)
    static let aWord: Word = (1, 0, 1), quarter: Word = (1, 2, 7)
    static let twenty: Word = (2, 0, 6), minuteFive: Word = (2, 6, 4)
    static let half: Word = (3, 0, 4), minuteTen: Word = (3, 5, 3), to: Word = (3, 9, 2)
    static let past: Word = (4, 0, 4), oclock: Word = (9, 5, 6)
    static let hours: [Word] = [
        (8, 5, 6),   // 12
        (5, 0, 3),   // 1
        (6, 8, 3),   // 2
        (5, 6, 5),   // 3
        (6, 0, 4),   // 4
        (6, 4, 4),   // 5
        (5, 3, 3),   // 6
        (8, 0, 5),   // 7
        (7, 0, 5),   // 8
        (4, 7, 4),   // 9
        (9, 0, 3),   // 10
        (7, 5, 6)    // 11
    ]

    /// The set of (row, column) cells to light for a given time.
    static func lit(for date: Date) -> Set<Int> {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = parts.hour ?? 0
        let minute = ((parts.minute ?? 0) / 5) * 5
        let shownHour = (parts.minute ?? 0) >= 33 ? (hour + 1) % 24 : hour
        var words: [Word] = [it, isWord, shownHour < 12 ? am : pm]
        switch minute {
        case 0: words.append(oclock)
        case 5: words += [minuteFive, past]
        case 10: words += [minuteTen, past]
        case 15: words += [aWord, quarter, past]
        case 20: words += [twenty, past]
        case 25: words += [twenty, minuteFive, past]
        case 30: words += [half, past]
        case 35: words += [twenty, minuteFive, to]
        case 40: words += [twenty, to]
        case 45: words += [aWord, quarter, to]
        case 50: words += [minuteTen, to]
        default: words += [minuteFive, to]
        }
        let shown = minute > 30 ? hour + 1 : hour
        words.append(hours[shown % 12])
        var cells = Set<Int>()
        for word in words { for offset in 0..<word.length { cells.insert(word.row * 11 + word.col + offset) } }
        return cells
    }
}

struct WordClockProvider: TimelineProvider {
    func placeholder(in context: Context) -> DotTimeEntry { DotTimeEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (DotTimeEntry) -> Void) { completion(DotTimeEntry(date: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<DotTimeEntry>) -> Void) {
        // The face only changes every five minutes, so one entry per five-minute step for the next 3 hours,
        // starting at the step we are in now. A short timeline is refreshed by iOS far more reliably than a day-long one.
        let now = Date()
        let step: Double = 300
        let start = Date(timeIntervalSince1970: floor(now.timeIntervalSince1970 / step) * step)
        let entries = (0..<36).map { DotTimeEntry(date: start.addingTimeInterval(Double($0) * step)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct WordClockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeWordClock", provider: WordClockProvider()) { entry in
            WordRoot(date: entry.date)
                .containerBackground(Color(red: 0.105, green: 0.105, blue: 0.115), for: .widget)
        }
        .configurationDisplayName("Word clock")
        .description("The time, spelled out in lit letters. Updates every five minutes.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WordClockView: View {
    var date: Date

    var body: some View {
        let lit = WordClockLayout.lit(for: date)
        VStack(spacing: 2) {
            ForEach(0..<11, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<11, id: \.self) { column in
                        let letter = Array(WordClockLayout.rows[row])[column]
                        let on = lit.contains(row * 11 + column)
                        Text(String(letter))
                            .font(.system(size: 11, weight: on ? .heavy : .regular, design: .rounded))
                            .foregroundStyle(on ? Color.white : Color.white.opacity(0.17))
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}
