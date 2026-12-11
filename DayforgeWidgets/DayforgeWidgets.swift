import WidgetKit
import SwiftUI
import AppIntents
import ActivityKit

// The app's palette, repeated here because the widget is a separate process.
private var paper: Color { WidgetPaletteStore.palette.paperColor }
private var ink: Color { WidgetPaletteStore.palette.inkColor }
private var moss: Color { WidgetPaletteStore.palette.brandColor }
private var clay: Color { WidgetPaletteStore.palette.highlightColor }
private var blue: Color { WidgetPaletteStore.palette.supportBlue }
private var yellow: Color { WidgetPaletteStore.palette.supportYellow }
private var deep: Color { WidgetPaletteStore.palette.deepColor }

@main
struct DayforgeWidgetBundle: WidgetBundle {
    var body: some Widget {
        SpendingWidget()
        FocusWidget()
        HabitsWidget()
        AlarmWidget()
        AIBriefWidget()
        BrainTrainingWidget()
        DaysRemainingWidget()
        BatteryHeartsWidget()
        WaterTrackingWidget()
        WordClockWidget()
        PulseScoreWidget()
        HabitHeatmapWidget()
        MangaWatchListWidget()
        BrainScoreWidget()
        FocusLiveActivity()
    }
}

// MARK: Spending home-screen widget

struct SpendingEntry: TimelineEntry {
    var date: Date
    var snapshot: FinanceSnapshot
}

struct SpendingProvider: TimelineProvider {
    func placeholder(in context: Context) -> SpendingEntry {
        SpendingEntry(date: Date(), snapshot: FinanceSnapshot(monthKey: "", monthSpend: 0, todaySpend: 0, budget: 600, currencyCode: "USD"))
    }

    func getSnapshot(in context: Context, completion: @escaping (SpendingEntry) -> Void) {
        completion(SpendingEntry(date: Date(), snapshot: FinanceStore.snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SpendingEntry>) -> Void) {
        // The app and the intents reload the widget whenever spending changes.
        completion(Timeline(entries: [SpendingEntry(date: Date(), snapshot: FinanceStore.snapshot)], policy: .never))
    }
}

struct SpendingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeSpending", provider: SpendingProvider()) { entry in
            SpendingWidgetView(snapshot: entry.snapshot)
                .widgetURL(URL(string: "dayforge://spending"))
        }
        .configurationDisplayName("Spending")
        .description("Small: what you can still spend today, in dots. Medium: this month, with quick adds.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct SpendingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var snapshot: FinanceSnapshot

    var body: some View {
        content.containerBackground(for: .widget) {
            if family == .systemSmall { Color(red: 0.105, green: 0.105, blue: 0.115) }
            else { WidgetPaletteStore.palette.paperTinted(by: clay) }
        }
    }

    @ViewBuilder
    private var content: some View {
        if family.isAccessory {
            LockBudgetView(snapshot: snapshot)
        } else if family == .systemSmall {
            DailyBudgetView(snapshot: snapshot)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                header
                bar
                HStack(spacing: 8) {
                    ForEach([50.0, 100.0, 250.0], id: \.self) { amount in
                        Button(intent: QuickExpenseIntent(amount: amount, category: .other)) {
                            Text("+\(Int(amount))")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .frame(maxWidth: .infinity).padding(.vertical, 8)
                                .background(moss.opacity(0.16), in: Capsule()).foregroundStyle(moss)
                        }
                        .buttonStyle(.plain)
                    }
                    Button(intent: OpenAddExpenseIntent()) {
                        Label("Add", systemImage: "plus")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                            .background(clay, in: Capsule()).foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("THIS MONTH").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(1).foregroundStyle(ink.opacity(0.55))
            Text(snapshot.money(snapshot.monthSpend))
                .font(.system(size: family == .systemSmall ? 24 : 30, weight: .bold, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.6).lineLimit(1).foregroundStyle(ink)
            Text("of \(snapshot.money(snapshot.budget)) · \(snapshot.money(snapshot.todaySpend)) today")
                .font(.system(size: 11, design: .rounded)).foregroundStyle(ink.opacity(0.6)).lineLimit(1)
        }
    }

    private var bar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(ink.opacity(0.08))
                Capsule().fill(snapshot.progress > 0.9 ? clay : moss).frame(width: max(6, proxy.size.width * snapshot.progress))
            }
        }
        .frame(height: 8)
    }
}

// MARK: Focus home-screen widget

struct FocusEntry: TimelineEntry {
    var date: Date
    var snapshot: FocusWidgetSnapshot
}

struct FocusProvider: TimelineProvider {
    func placeholder(in context: Context) -> FocusEntry {
        FocusEntry(date: Date(), snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (FocusEntry) -> Void) {
        completion(FocusEntry(date: Date(), snapshot: FocusWidgetStore.snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FocusEntry>) -> Void) {
        completion(Timeline(entries: [FocusEntry(date: Date(), snapshot: FocusWidgetStore.snapshot)], policy: .never))
    }
}

struct FocusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeFocus", provider: FocusProvider()) { entry in
            FocusWidgetView(snapshot: entry.snapshot)
                .containerBackground(WidgetPaletteStore.palette.paperTinted(by: blue), for: .widget)
                .widgetURL(URL(string: "dayforge://focus"))
        }
        .configurationDisplayName("Focus")
        .description("Your current focus timer and session status.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FocusWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var snapshot: FocusWidgetSnapshot

    var body: some View {
        if family == .systemSmall {
            VStack(alignment: .leading, spacing: 6) {
                Label("Focus", systemImage: "timer")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(blue)
                Spacer(minLength: 0)
                Text(snapshot.clockText)
                    .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(ink)
                Text(snapshot.phase.title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(snapshot.phase == .finished ? moss : ink.opacity(0.62))
                ProgressView(value: snapshot.progress).tint(blue)
            }
        } else {
            HStack(spacing: 16) {
                ZStack {
                    Circle().stroke(ink.opacity(0.10), lineWidth: 8)
                    Circle().trim(from: 0, to: snapshot.progress)
                        .stroke(snapshot.phase == .finished ? moss : blue,
                                style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: snapshot.phase == .finished ? "checkmark" : "timer")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(snapshot.phase == .finished ? moss : blue)
                }
                .frame(width: 70, height: 70)
                VStack(alignment: .leading, spacing: 4) {
                    Text("FOCUS").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(1).foregroundStyle(ink.opacity(0.55))
                    Text(snapshot.clockText)
                        .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(ink)
                    Text(snapshot.status).font(.system(size: 12, design: .rounded)).foregroundStyle(ink.opacity(0.62)).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: Habits home-screen widget

struct HabitsEntry: TimelineEntry {
    var date: Date
    var snapshot: HabitsWidgetSnapshot
}

struct HabitsProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitsEntry {
        HabitsEntry(date: Date(), snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitsEntry) -> Void) {
        completion(HabitsEntry(date: Date(), snapshot: HabitsWidgetStore.snapshot.asOf(Date())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitsEntry>) -> Void) {
        let snapshot = HabitsWidgetStore.snapshot
        let now = Date()
        var entries = [HabitsEntry(date: now, snapshot: snapshot.asOf(now))]
        // A second entry at midnight clears the ticks, so tomorrow never opens on today's checklist.
        let calendar = Calendar.current
        if let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
            entries.append(HabitsEntry(date: midnight, snapshot: snapshot.asOf(midnight)))
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(5 * 60))))
    }
}

struct HabitsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeHabits", provider: HabitsProvider()) { entry in
            HabitsRoot(snapshot: entry.snapshot)
                .containerBackground(WidgetPaletteStore.palette.paperTinted(by: moss), for: .widget)
                .widgetURL(URL(string: "dayforge://habits"))
        }
        .configurationDisplayName("Habits")
        .description("Tick habits and count water right from the Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct HabitsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var snapshot: HabitsWidgetSnapshot

    private var rowLimit: Int {
        switch family {
        case .systemSmall: return 3
        case .systemMedium: return 4
        default: return 7
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Habits", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(moss)
                Spacer()
                Text("\(snapshot.completed)/\(snapshot.total)")
                    .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(ink.opacity(0.62))
            }
            ProgressView(value: snapshot.progress).tint(moss)
            ForEach(Array(snapshot.items.prefix(rowLimit))) { item in
                HabitWidgetRow(item: item, compact: family == .systemSmall)
            }
            if snapshot.items.isEmpty {
                Text("No habits yet").font(.system(size: 12, design: .rounded)).foregroundStyle(ink.opacity(0.62))
            }
            Spacer(minLength: 0)
        }
    }
}

/// One tappable habit. Plain habits tick on and off; counter habits (water) add one per tap, with a minus on the
/// wider sizes. Taps run without opening the app.
struct HabitWidgetRow: View {
    var item: HabitWidgetItem
    var compact: Bool

    private var rowLabel: some View {
        HStack(spacing: 7) {
                    if item.isCounter {
                        ZStack {
                            Circle().stroke(moss.opacity(0.2), lineWidth: 3)
                            Circle().trim(from: 0, to: CGFloat(item.count) / CGFloat(max(1, item.target)))
                                .stroke(moss, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Image(systemName: item.isDone ? "checkmark" : "plus")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(moss)
                        }
                        .frame(width: 18, height: 18)
                    } else {
                        Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 17))
                            .foregroundStyle(item.isDone ? moss : ink.opacity(0.35))
                    }
                    Text(item.title)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(item.isDone ? ink.opacity(0.52) : ink)
                        .strikethrough(item.isDone)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if item.isCounter {
                        Text("\(item.count)/\(item.target)")
                            .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(ink.opacity(0.55))
                    }
                }
                .contentShape(Rectangle())
    }

    var body: some View {
        HStack(spacing: 7) {
            if item.isCounter {
                Button(intent: AnyIntent.add(item.id, 1)) { rowLabel }
                    .buttonStyle(.plain)
            } else {
                Button(intent: AnyIntent.toggle(item.id)) { rowLabel }
                    .buttonStyle(.plain)
            }
            if item.isCounter && !compact && item.count > 0 {
                Button(intent: AnyIntent.add(item.id, -1)) {
                    Image(systemName: "minus.circle")
                        .font(.system(size: 16))
                        .foregroundStyle(ink.opacity(0.4))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Small helpers so the row code reads cleanly.
enum AnyIntent {
    static func toggle(_ id: String) -> ToggleHabitIntent { ToggleHabitIntent(habitID: id) }
    static func add(_ id: String, _ delta: Int) -> AddHabitCountIntent { AddHabitCountIntent(habitID: id, delta: delta) }
}

// MARK: Alarm home-screen widget

struct AlarmEntry: TimelineEntry {
    var date: Date
    var snapshot: AlarmWidgetSnapshot
}

struct AlarmProvider: TimelineProvider {
    func placeholder(in context: Context) -> AlarmEntry {
        AlarmEntry(date: Date(), snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (AlarmEntry) -> Void) {
        completion(AlarmEntry(date: Date(), snapshot: AlarmWidgetStore.snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AlarmEntry>) -> Void) {
        completion(Timeline(entries: [AlarmEntry(date: Date(), snapshot: AlarmWidgetStore.snapshot)], policy: .after(Date().addingTimeInterval(60))))
    }
}

struct AlarmWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeAlarm", provider: AlarmProvider()) { entry in
            AlarmWidgetView(snapshot: entry.snapshot)
                .containerBackground(WidgetPaletteStore.palette.paperTinted(by: yellow, amount: 0.18), for: .widget)
                .widgetURL(URL(string: "dayforge://alarm"))
        }
        .configurationDisplayName("Alarm")
        .description("Your next Dayforge wake-up.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct AlarmWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var snapshot: AlarmWidgetSnapshot

    var body: some View {
        if family == .systemSmall {
            VStack(alignment: .leading, spacing: 5) {
                Label("Alarm", systemImage: snapshot.isOn ? "alarm.fill" : "alarm")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(snapshot.isOn ? yellow : ink.opacity(0.55))
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(snapshot.clockText).font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                    Text(snapshot.periodText).font(.system(size: 13, weight: .bold, design: .rounded))
                }
                Text(snapshot.isOn ? snapshot.countdownText() : "Off")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(snapshot.isOn ? yellow : ink.opacity(0.58))
            }
        } else {
            HStack(spacing: 14) {
                Image(systemName: snapshot.isOn ? "alarm.fill" : "alarm")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(snapshot.isOn ? yellow : ink.opacity(0.48))
                VStack(alignment: .leading, spacing: 3) {
                    Text("ALARM").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(1).foregroundStyle(ink.opacity(0.55))
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(snapshot.clockText).font(.system(size: 29, weight: .bold, design: .rounded).monospacedDigit())
                        Text(snapshot.periodText).font(.system(size: 14, weight: .bold, design: .rounded))
                    }
                    Text("\(snapshot.label) · \(snapshot.repeatText)")
                        .font(.system(size: 12, design: .rounded)).foregroundStyle(ink.opacity(0.62)).lineLimit(1)
                }
                Spacer(minLength: 0)
                Text(snapshot.isOn ? snapshot.countdownText() : "Off")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(snapshot.isOn ? yellow : ink.opacity(0.58))
                    .multilineTextAlignment(.trailing)
            }
        }
    }
}

// MARK: Curated AI brief home-screen widget

struct AIBriefEntry: TimelineEntry {
    var date: Date
    var snapshot: AIBriefWidgetSnapshot
}

struct AIBriefProvider: TimelineProvider {
    func placeholder(in context: Context) -> AIBriefEntry {
        AIBriefEntry(date: Date(), snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (AIBriefEntry) -> Void) {
        completion(AIBriefEntry(date: Date(), snapshot: AIBriefWidgetStore.snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AIBriefEntry>) -> Void) {
        // The app owns network refreshes and writes the App Group snapshot. Re-read it
        // periodically as a safety net, while app-triggered reloads update it immediately.
        completion(Timeline(entries: [AIBriefEntry(date: Date(), snapshot: AIBriefWidgetStore.snapshot)],
                            policy: .after(Date().addingTimeInterval(6 * 60 * 60))))
    }
}

/// Opens the article the widget is showing (or the news card when the snapshot predates article ids).
private func newsURL(for snapshot: AIBriefWidgetSnapshot) -> URL? {
    var components = URLComponents()
    components.scheme = "dayforge"
    components.host = "news"
    if let id = snapshot.articleID { components.queryItems = [URLQueryItem(name: "id", value: id)] }
    return components.url
}

struct AIBriefWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeAIBrief", provider: AIBriefProvider()) { entry in
            AIBriefWidgetView(snapshot: entry.snapshot)
                .containerBackground(WidgetPaletteStore.palette.paperTinted(by: WidgetPaletteStore.palette.deepColor, amount: 0.16), for: .widget)
                .widgetURL(newsURL(for: entry.snapshot))
        }
        .configurationDisplayName("AI Brief")
        .description("A short, curated Dayforge read.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct AIBriefWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var snapshot: AIBriefWidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label(snapshot.tag.uppercased(), systemImage: snapshot.icon)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(0.7)
                    .foregroundStyle(clay)
                Spacer()
                Text("\(snapshot.minutes) min")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(ink.opacity(0.55))
            }
            Text(snapshot.title)
                .font(.system(size: family == .systemSmall ? 17 : 20, weight: .bold, design: .rounded))
                .foregroundStyle(ink)
                .lineLimit(family == .systemSmall ? 4 : 3)
            if family == .systemMedium && !snapshot.summary.isEmpty {
                Text(snapshot.summary)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(ink.opacity(0.65))
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
            if !snapshot.summary.isEmpty {
                Label("Read the brief", systemImage: "arrow.up.right")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(clay)
            }
        }
    }
}

// MARK: Brain-training home-screen widget

struct BrainTrainingEntry: TimelineEntry {
    var date: Date
    var snapshot: BrainTrainingWidgetSnapshot
}

struct BrainTrainingProvider: TimelineProvider {
    func placeholder(in context: Context) -> BrainTrainingEntry {
        BrainTrainingEntry(date: Date(), snapshot: BrainTrainingWidgetSnapshot(
            dailyDate: DayforgeDayKey.today,
            dailyScore: 11,
            dailyStreak: 3,
            bestSprint: 28,
            bestMarathon: 17,
            rounds: 12
        ))
    }

    func getSnapshot(in context: Context, completion: @escaping (BrainTrainingEntry) -> Void) {
        completion(BrainTrainingEntry(date: Date(), snapshot: context.isPreview ? placeholder(in: context).snapshot : BrainTrainingWidgetStore.snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BrainTrainingEntry>) -> Void) {
        let entry = BrainTrainingEntry(date: Date(), snapshot: BrainTrainingWidgetStore.snapshot)
        let tomorrow = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400))
        completion(Timeline(entries: [entry], policy: .after(tomorrow)))
    }
}

struct BrainTrainingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeBrainTraining", provider: BrainTrainingProvider()) { entry in
            BrainTrainingWidgetView(snapshot: entry.snapshot)
                .containerBackground(for: .widget) {
                    ZStack {
                        deep
                        LinearGradient(colors: [blue.opacity(0.26), .clear],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    }
                }
        }
        .configurationDisplayName("Brain training")
        .description("Your Daily drill status, streak and best training scores.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct BrainTrainingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var snapshot: BrainTrainingWidgetSnapshot

    var body: some View {
        Group {
            if family == .systemSmall {
                smallLayout
            } else {
                mediumLayout
            }
        }
        .foregroundStyle(.white)
        .widgetURL(URL(string: "dayforge://brain-training"))
    }

    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 5) {
            header
            Spacer(minLength: 2)
            Text(snapshot.dailyStatus)
                .font(.system(size: 23, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(snapshot.playedDailyToday ? .white : Color.white.opacity(0.82))
                .minimumScaleFactor(0.65)
                .lineLimit(1)
            Text(snapshot.playedDailyToday ? "today's score" : "15 mixed problems")
                .font(.system(size: 11, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.60))
            Spacer(minLength: 3)
            Text("\(snapshot.rounds) rounds")
                .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(Color.white.opacity(0.72))
        }
    }

    private var mediumLayout: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                header
                Spacer(minLength: 3)
                Text(snapshot.dailyStatus)
                    .font(.system(size: 29, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(snapshot.playedDailyToday ? .white : Color.white.opacity(0.82))
                    .minimumScaleFactor(0.65)
                    .lineLimit(1)
                Text(snapshot.playedDailyToday ? "today's score" : "15 mixed problems")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.60))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 7) {
                metric(value: snapshot.bestSprint.map(String.init) ?? "—", label: "sprint best")
                metric(value: snapshot.bestMarathon.map(String.init) ?? "—", label: "marathon best")
                Text("\(snapshot.rounds) rounds")
                    .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(Color.white.opacity(0.65))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 5) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(yellow)
            Text("BRAIN TRAINING")
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(Color.white.opacity(0.78))
            Spacer(minLength: 0)
            if snapshot.currentDailyStreak > 0 {
                Label("\(snapshot.currentDailyStreak)", systemImage: "flame.fill")
                    .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(yellow)
            }
        }
    }

    private func metric(value: String, label: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(value)
                .font(.system(size: 17, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 9, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.58))
        }
    }
}

// MARK: Focus Live Activity

struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusAttributes.self) { context in
            let state = context.state
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Label("Focus", systemImage: state.phase == "finished" ? "checkmark.seal.fill" : "timer")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                    Spacer()
                    Text(state.phase == "finished" ? "Complete" : state.status)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                }
                Text(focusTime(state.remainingSeconds))
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                ProgressView(value: focusProgress(state)).tint(state.phase == "finished" ? moss : blue)
            }
            .foregroundStyle(.white)
            .padding(16)
            .activityBackgroundTint(deep)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: state.phase == "finished" ? "checkmark.seal.fill" : "timer")
                        .foregroundStyle(state.phase == "finished" ? moss : blue)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.phase == "finished" ? "Done" : state.status)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(focusTime(state.remainingSeconds))
                        .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(value: focusProgress(state)).tint(state.phase == "finished" ? moss : blue)
                }
            } compactLeading: {
                Image(systemName: state.phase == "finished" ? "checkmark" : "timer")
                    .foregroundStyle(state.phase == "finished" ? moss : blue)
            } compactTrailing: {
                Text(focusTime(state.remainingSeconds))
                    .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
            } minimal: {
                Image(systemName: state.phase == "finished" ? "checkmark" : "timer")
                    .foregroundStyle(state.phase == "finished" ? moss : blue)
            }
        }
    }
}

private func focusTime(_ seconds: Int) -> String {
    let safe = max(0, seconds)
    return String(format: "%02d:%02d", safe / 60, safe % 60)
}

private func focusProgress(_ state: FocusAttributes.ContentState) -> Double {
    guard state.totalSeconds > 0 else { return 0 }
    return min(1, max(0, Double(state.totalSeconds - state.remainingSeconds) / Double(state.totalSeconds)))
}
