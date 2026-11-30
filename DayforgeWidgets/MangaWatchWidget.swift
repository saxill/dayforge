import SwiftUI
import WidgetKit
import AppIntents

struct MangaEntry: TimelineEntry {
    var date: Date
    var snapshot: MangaWidgetSnapshot
}

struct MangaProvider: TimelineProvider {
    func placeholder(in context: Context) -> MangaEntry {
        MangaEntry(date: Date(), snapshot: MangaWidgetSnapshot(items: [
            MangaWidgetItem(id: "a", title: "One piece", read: 1157, latest: 1158, latestAt: Date(), cover: nil),
            MangaWidgetItem(id: "b", title: "Dragon ball", read: 190, latest: 191, latestAt: Date(), cover: nil),
        ]))
    }
    func getSnapshot(in context: Context, completion: @escaping (MangaEntry) -> Void) { completion(MangaEntry(date: Date(), snapshot: MangaWidgetStore.snapshot)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<MangaEntry>) -> Void) {
        completion(Timeline(entries: [MangaEntry(date: Date(), snapshot: MangaWidgetStore.snapshot)], policy: .never))
    }
}

struct OpenDayforgeIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Dayforge"
    static var isDiscoverable = false
    static var openAppWhenRun = true
    init() {}
    func perform() async throws -> some IntentResult { .result() }
}

struct MangaWatchListWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayforgeMangaWatch", provider: MangaProvider()) { entry in
            MangaWatchView(snapshot: entry.snapshot)
                .containerBackground(for: .widget) { Color(red: 0.105, green: 0.105, blue: 0.115) }
        }
        .configurationDisplayName("Manga watch list")
        .description("The series you imported, with the latest chapter of each.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct MangaWatchView: View {
    @Environment(\.widgetFamily) private var family
    var snapshot: MangaWidgetSnapshot

    var body: some View {
        let limit = family == .systemLarge ? 5 : 2
        VStack(spacing: 8) {
            HStack {
                Canvas { context, size in
                    DotFont.draw("WATCH LIST", in: CGRect(origin: .zero, size: size), color: .white, maxPitch: 3.2, context: context)
                }
                .frame(width: 120, height: 24, alignment: .leading)
                Spacer()
                Button(intent: OpenDayforgeIntent()) {
                    Image(systemName: "plus").font(.system(size: 14, weight: .bold)).foregroundStyle(.black)
                        .frame(width: 30, height: 30).background(.white, in: Circle())
                }
                .buttonStyle(.plain)
            }
            if snapshot.items.isEmpty {
                Spacer()
                Text("Import your manga in Dayforge to see it here.")
                    .font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                Spacer()
            } else {
                ForEach(snapshot.items.prefix(limit)) { item in row(item) }
                Spacer(minLength: 0)
            }
        }
    }

    private func row(_ item: MangaWidgetItem) -> some View {
        HStack(spacing: 10) {
            Group {
                if let data = item.cover, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Color.white.opacity(0.12).overlay(Image(systemName: "book.closed.fill").foregroundStyle(.white.opacity(0.5)))
                }
            }
            .frame(width: 34, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(.white).lineLimit(1)
                Text(detail(item)).font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(.white.opacity(0.35))
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func detail(_ item: MangaWidgetItem) -> String {
        let latest = item.latest.rounded() == item.latest ? String(Int(item.latest)) : String(item.latest)
        var text = "CH \(latest)"
        if let date = item.latestAt { text += " \u{00B7} " + date.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits)) }
        let unread = Int(max(0, item.latest - item.read))
        if unread > 0 { text += " \u{00B7} \(unread) new" }
        return text
    }
}
