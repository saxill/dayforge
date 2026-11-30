import Foundation

/// On-device fallback for the AI brief: reads public RSS/Atom feeds directly when the sync service's
/// `/news` route is not deployed or unreachable. Summaries here come from the feed, not from an AI model.
enum NewsFeed {
    private static let feeds: [(name: String, url: String)] = [
        ("The Verge", "https://www.theverge.com/rss/ai-artificial-intelligence/index.xml"),
        ("TechCrunch", "https://techcrunch.com/category/artificial-intelligence/feed/"),
        ("Hacker News", "https://hnrss.org/newest?q=LLM+OR+%22AI%22&points=100")
    ]

    struct Item {
        var source: String
        var title = ""
        var link = ""
        var body = ""
        var date = Date.distantPast
    }

    static func fetchLive() async -> [AIArticle] {
        let items = await withTaskGroup(of: [Item].self) { group -> [Item] in
            for feed in feeds {
                group.addTask { await load(feed.name, feed.url) }
            }
            var all: [Item] = []
            for await part in group { all += part }
            return all
        }
        var seen = Set<String>()
        let top = items
            .sorted { $0.date > $1.date }
            .filter { item in
                let key = item.title.lowercased().filter { $0.isLetter || $0.isNumber }
                return !key.isEmpty && seen.insert(key).inserted
            }
            .prefix(8)

        let accents: [Accent] = [.moss, .clay, .blue, .yellow]
        let icons = ["sparkles", "cpu", "newspaper.fill", "brain.head.profile", "bolt.fill", "globe"]
        return top.enumerated().map { index, item in
            let sentences = item.body.split(whereSeparator: { ".!?".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count > 20 }
            let summary = sentences.first.map { $0 + "." } ?? String(item.body.prefix(160))
            let rest = sentences.dropFirst().prefix(3).joined(separator: ". ")
            let words = max(60, item.body.split(separator: " ").count)
            return AIArticle(id: "live-\(abs(item.title.hashValue))", tag: item.source, title: item.title,
                             summary: summary.isEmpty ? item.title : summary,
                             paragraphs: rest.isEmpty ? [] : [rest + "."],
                             minutes: max(1, words / 180), accent: accents[index % accents.count],
                             icon: icons[index % icons.count], url: item.link, isLive: true)
        }
    }

    private static func load(_ name: String, _ urlString: String) async -> [Item] {
        guard let url = URL(string: urlString) else { return [] }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("Dayforge/1.0", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
        let parser = FeedParser(source: name)
        let xml = XMLParser(data: data)
        xml.delegate = parser
        xml.parse()
        return parser.items.filter { !$0.title.isEmpty && $0.link.hasPrefix("https://") }
    }
}

private final class FeedParser: NSObject, XMLParserDelegate {
    var items: [NewsFeed.Item] = []
    private let source: String
    private var current: NewsFeed.Item?
    private var text = ""

    init(source: String) { self.source = source }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
        text = ""
        if name == "item" || name == "entry" { current = NewsFeed.Item(source: source) }
        if name == "link", current != nil, let href = attributes["href"], current?.link.isEmpty == true { current?.link = href }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) { text += String(decoding: CDATABlock, as: UTF8.self) }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        guard current != nil else { return }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch name {
        case "title": current?.title = Self.plain(value)
        case "link": if !value.isEmpty { current?.link = value }
        case "description", "summary", "content:encoded", "content":
            if (current?.body.isEmpty ?? true) { current?.body = String(Self.plain(value).prefix(900)) }
        case "pubDate", "published", "updated": current?.date = Self.date(value) ?? .distantPast
        case "item", "entry":
            if let finished = current { items.append(finished) }
            current = nil
        default: break
        }
    }

    private static func plain(_ html: String) -> String {
        var out = html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        for (entity, char) in [("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&nbsp;", " ")] {
            out = out.replacingOccurrences(of: entity, with: char)
        }
        return out.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func date(_ value: String) -> Date? {
        let rfc = DateFormatter()
        rfc.locale = Locale(identifier: "en_US_POSIX")
        for format in ["EEE, dd MMM yyyy HH:mm:ss Z", "EEE, dd MMM yyyy HH:mm:ss zzz"] {
            rfc.dateFormat = format
            if let d = rfc.date(from: value) { return d }
        }
        return ISO8601DateFormatter().date(from: value)
    }
}
