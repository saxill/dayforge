import WidgetKit
import SwiftUI
import AppIntents

// Lock Screen (accessory) versions of the Home Screen widgets. The Lock Screen draws these in one tint, so they
// use shapes, gauges and text rather than colour.

extension WidgetFamily {
    var isAccessory: Bool {
        self == .accessoryCircular || self == .accessoryRectangular || self == .accessoryInline
    }
}

// MARK: Analogue clock

struct ClockRoot: View {
    @Environment(\.widgetFamily) private var family
    var date: Date

    var body: some View {
        if family == .accessoryCircular {
            LockClockView(date: date)
        } else {
            ClockFace(date: date)
        }
    }
}

struct LockClockView: View {
    var date: Date

    var body: some View {
        let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let second = Double(parts.second ?? 0)
        // The minute hand steps once a minute (it does not creep with the seconds), like a quartz watch.
        let minute = Double(parts.minute ?? 0)
        let hour = Double((parts.hour ?? 0) % 12) + minute / 60
        ZStack {
            AccessoryWidgetBackground()
            Canvas { context, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) / 2
                func point(_ angle: Double, _ length: CGFloat) -> CGPoint {
                    CGPoint(x: c.x + CGFloat(sin(angle)) * length, y: c.y - CGFloat(cos(angle)) * length)
                }
                for tick in 0..<12 {
                    let angle = Double(tick) / 12 * 2 * .pi
                    var mark = Path()
                    mark.move(to: point(angle, r * (tick % 3 == 0 ? 0.74 : 0.84)))
                    mark.addLine(to: point(angle, r * 0.94))
                    context.stroke(mark, with: .color(.white.opacity(tick % 3 == 0 ? 1 : 0.5)), lineWidth: tick % 3 == 0 ? 2 : 1)
                }
                func hand(_ fraction: Double, _ length: CGFloat, _ width: CGFloat) {
                    var path = Path()
                    path.move(to: c)
                    path.addLine(to: point(fraction * 2 * .pi, r * length))
                    context.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: width, lineCap: .round))
                }
                hand(hour / 12, 0.45, 2.6)
                hand(minute / 60, 0.7, 2)
                hand(second / 60, 0.78, 0.9)
                context.fill(Path(ellipseIn: CGRect(x: c.x - 2, y: c.y - 2, width: 4, height: 4)), with: .color(.white))
            }
            .padding(2)
        }
    }
}

// MARK: Word clock

enum WordPhrase {
    private static let hourNames = ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven"]

    /// "five to two", "quarter past nine", "ten o'clock".
    static func text(for date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = parts.hour ?? 0
        let minute = ((parts.minute ?? 0) / 5) * 5
        let name = hourNames[hour % 12]
        let next = hourNames[(hour + 1) % 12]
        switch minute {
        case 0: return "\(name) o'clock"
        case 5: return "five past \(name)"
        case 10: return "ten past \(name)"
        case 15: return "quarter past \(name)"
        case 20: return "twenty past \(name)"
        case 25: return "twenty-five past \(name)"
        case 30: return "half past \(name)"
        case 35: return "twenty-five to \(next)"
        case 40: return "twenty to \(next)"
        case 45: return "quarter to \(next)"
        case 50: return "ten to \(next)"
        default: return "five to \(next)"
        }
    }
}

struct WordRoot: View {
    @Environment(\.widgetFamily) private var family
    var date: Date

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("It's \(WordPhrase.text(for: date))")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("IT IS").font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                Text(WordPhrase.text(for: date).uppercased())
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.6)
                    .lineLimit(2)
                Text(date.formatted(.dateTime.hour().minute()))
                    .font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Text(date.formatted(.dateTime.hour().minute()))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6)
            }
        default:
            WordClockView(date: date)
        }
    }
}

// MARK: Water

struct WaterRoot: View {
    @Environment(\.widgetFamily) private var family
    var habit: HabitWidgetItem?

    var body: some View {
        if family.isAccessory {
            lock
        } else {
            WaterTrackingView(habit: habit)
        }
    }

    @ViewBuilder
    private var lock: some View {
        if let habit {
            let value = Double(min(habit.count, habit.target))
            switch family {
            case .accessoryInline:
                Text("Water \(habit.count)/\(habit.target)")
            case .accessoryRectangular:
                Button(intent: AddHabitCountIntent(habitID: habit.id, delta: 1)) {
                    VStack(alignment: .leading, spacing: 3) {
                        Label("Water", systemImage: "drop.fill").font(.system(size: 12, weight: .semibold, design: .rounded))
                        Gauge(value: value, in: 0...Double(max(1, habit.target))) { EmptyView() }
                            .gaugeStyle(.accessoryLinearCapacity)
                        Text("\(habit.count)/\(habit.target) \(habit.unit)  ·  tap to add")
                            .font(.system(size: 10, design: .rounded)).foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            default:
                Button(intent: AddHabitCountIntent(habitID: habit.id, delta: 1)) {
                    Gauge(value: value, in: 0...Double(max(1, habit.target))) {
                        Image(systemName: "drop.fill")
                    } currentValueLabel: {
                        Text("\(habit.count)")
                    }
                    .gaugeStyle(.accessoryCircular)
                }
                .buttonStyle(.plain)
            }
        } else {
            Text("Add a counting habit")
        }
    }
}

// MARK: Habits

struct HabitsRoot: View {
    @Environment(\.widgetFamily) private var family
    var snapshot: HabitsWidgetSnapshot

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("Habits \(snapshot.completed)/\(snapshot.total)")
        case .accessoryCircular:
            Gauge(value: Double(snapshot.completed), in: 0...Double(max(1, snapshot.total))) {
                Image(systemName: "checkmark")
            } currentValueLabel: {
                Text("\(snapshot.completed)")
            }
            .gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("Habits \(snapshot.completed)/\(snapshot.total)", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                ForEach(Array(snapshot.items.filter { !$0.isDone }.prefix(2))) { item in
                    Text(item.isCounter ? "\(item.title) \(item.count)/\(item.target)" : item.title)
                        .font(.system(size: 11, design: .rounded)).lineLimit(1)
                }
                if snapshot.completed == snapshot.total && snapshot.total > 0 {
                    Text("All done today").font(.system(size: 11, design: .rounded))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            HabitsWidgetView(snapshot: snapshot)
        }
    }
}

// MARK: Daily budget

struct LockBudgetView: View {
    var snapshot: FinanceSnapshot
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let budget = DailyBudgetView(snapshot: snapshot)
        switch family {
        case .accessoryInline:
            Text("Left today \(budget.amountText)")
        case .accessoryCircular:
            Gauge(value: snapshot.progress) {
                Image(systemName: "creditcard.fill")
            } currentValueLabel: {
                Text("\(Int((1 - snapshot.progress) * 100))%")
            }
            .gaugeStyle(.accessoryCircular)
        default:
            VStack(alignment: .leading, spacing: 1) {
                Text("TODAY'S BUDGET").font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                Text(budget.amountText).font(.system(size: 22, weight: .bold, design: .monospaced)).minimumScaleFactor(0.6)
                Text("\(budget.daysLeft) days left this month").font(.system(size: 10, design: .rounded)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
