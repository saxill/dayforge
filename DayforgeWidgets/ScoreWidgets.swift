import SwiftUI
import WidgetKit

struct ScoreEntry: TimelineEntry {
    var date: Date
    var score: ScoreSnapshot
}

struct ScoreProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScoreEntry { ScoreEntry(date: Date(), score: ScoreSnapshot(pulse: 72, habitsDone: 3, habitsTotal: 4, focusMinutes: 50, brainBest: 12, brainRounds: 5)) }
    func getSnapshot(in context: Context, completion: @escaping (ScoreEntry) -> Void) { completion(ScoreEntry(date: Date(), score: ScoreStore.snapshot)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ScoreEntry>) -> Void) {
        completion(Timeline(entries: [ScoreEntry(date: Date(), score: ScoreStore.snapshot)], policy: .never))
    }
}

private let widgetBackground = Color(red: 0.105, green: 0.105, blue: 0.115)

// MARK: Pulse: ring + dotted number

struct PulseScoreWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgePulse", provider: ScoreProvider()) { entry in
            PulseScoreView(score: entry.score)
                .containerBackground(for: .widget) { widgetBackground }
        }
        .configurationDisplayName("Dayforge pulse")
        .description("Your 0 to 100 day score as a ring with a dotted number.")
        .supportedFamilies([.systemSmall])
    }
}

struct PulseScoreView: View {
    var score: ScoreSnapshot

    var body: some View {
        let accent = WidgetPaletteStore.palette.highlightColor
        let progress = min(1, max(0, Double(score.pulse) / 100))
        ZStack {
            Circle().stroke(accent, lineWidth: 3.5)
            Circle().trim(from: 0, to: progress)
                .stroke(.white, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 5) {
                Canvas { context, size in
                    DotFont.draw("\(score.pulse)", in: CGRect(origin: .zero, size: size), color: .white, maxPitch: 6, context: context)
                }
                .frame(width: 54, height: 44)
                Text("\(score.habitsDone)/\(score.habitsTotal) habits")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .padding(6)
    }
}

// MARK: Brain training: just the number

struct BrainScoreWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeBrain", provider: ScoreProvider()) { entry in
            BrainScoreView(score: entry.score)
                .containerBackground(for: .widget) { widgetBackground }
        }
        .configurationDisplayName("Brain training")
        .description("Your best drill score as one big dotted number.")
        .supportedFamilies([.systemSmall])
    }
}

struct BrainScoreView: View {
    var score: ScoreSnapshot

    var body: some View {
        VStack(spacing: 8) {
            Canvas { context, size in
                DotFont.draw("\(score.brainBest)", in: CGRect(origin: .zero, size: size), color: .white, maxPitch: 12, context: context)
            }
            Text("BEST SCORE")
                .font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(1.2)
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.vertical, 4)
    }
}
