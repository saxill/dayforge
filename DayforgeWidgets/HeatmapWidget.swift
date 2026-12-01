import SwiftUI
import WidgetKit

struct HeatmapEntry: TimelineEntry {
    var date: Date
    var counts: [Date: Int]
    var streak: Int
    var total: Int
}

struct HeatmapProvider: TimelineProvider {
    func placeholder(in context: Context) -> HeatmapEntry { HeatmapEntry(date: Date(), counts: [:], streak: 0, total: 0) }
    func getSnapshot(in context: Context, completion: @escaping (HeatmapEntry) -> Void) { completion(Self.read()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<HeatmapEntry>) -> Void) {
        // The grid is days, so a refresh just after midnight is enough. The app also reloads it on every change.
        let next = Calendar.current.nextDate(after: Date(), matching: DateComponents(hour: 0, minute: 2), matchingPolicy: .nextTime) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [Self.read()], policy: .after(next)))
    }

    static func read() -> HeatmapEntry {
        let counts = HabitDayLog.counts()
        return HeatmapEntry(date: Date(), counts: counts, streak: HabitDayLog.currentStreak(), total: counts.values.filter { $0 > 0 }.count)
    }
}

struct HabitHeatmapWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeHeatmap", provider: HeatmapProvider()) { entry in
            HeatmapWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color(red: 0.105, green: 0.105, blue: 0.115) }
        }
        .configurationDisplayName("Habit streak")
        .description("Habits finished per day, from your real history.")
        .supportedFamilies([.systemMedium])
    }
}

struct HeatmapWidgetView: View {
    var entry: HeatmapEntry

    var body: some View {
        let palette = WidgetPaletteStore.palette
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: entry.date)
        // Weeks run Monday to Sunday down the rows; the last column is this week.
        let weekday = (calendar.component(.weekday, from: today) + 5) % 7 // Monday = 0
        let weeks = 18
        let maxCount = max(1, entry.counts.values.max() ?? 1)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Canvas { context, size in
                    DotFont.draw("HABIT STREAK", in: CGRect(origin: .zero, size: size), color: .white, maxPitch: 3, context: context)
                }
                .frame(width: 130, height: 22)
                Spacer()
                Text(entry.streak == 0 ? "no streak yet" : "\(entry.streak) day\(entry.streak == 1 ? "" : "s")")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
            }
            Canvas { context, size in
                let gap: CGFloat = 3
                let cell = min((size.width - gap * CGFloat(weeks - 1)) / CGFloat(weeks), (size.height - gap * 6) / 7)
                let gridWidth = cell * CGFloat(weeks) + gap * CGFloat(weeks - 1)
                let originX = (size.width - gridWidth) / 2
                for week in 0..<weeks {
                    for row in 0..<7 {
                        let offset = (weeks - 1 - week) * 7 + (weekday - row)
                        guard offset >= 0, let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
                        let count = entry.counts[day] ?? 0
                        let rect = CGRect(x: originX + CGFloat(week) * (cell + gap), y: CGFloat(row) * (cell + gap), width: cell, height: cell)
                        let level = count == 0 ? 0 : min(4, 1 + Int((Double(count) / Double(maxCount)) * 3.0))
                        let color: Color = level == 0 ? .white.opacity(0.09) : palette.lightColor.opacity(0.28 + 0.18 * Double(level))
                        context.fill(Path(roundedRect: rect, cornerRadius: cell * 0.28), with: .color(color))
                        if calendar.isDate(day, inSameDayAs: today) {
                            context.stroke(Path(roundedRect: rect.insetBy(dx: -1, dy: -1), cornerRadius: cell * 0.3), with: .color(palette.highlightColor), lineWidth: 1.2)
                        }
                    }
                }
            }
            if entry.total == 0 {
                Text("It fills in as you finish habits.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }
}
