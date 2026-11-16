import Foundation

struct DayforgeNewsBrief: Codable, Equatable {
    let summary: String
    let keyPoints: [String]

    init(summary: String, keyPoints: [String]) {
        self.summary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        self.keyPoints = keyPoints.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    var isUsable: Bool {
        !summary.isEmpty && summary.count <= 2_000 &&
            keyPoints.count <= 5 && keyPoints.allSatisfy { !$0.isEmpty && $0.count <= 400 }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let summary = try container.decode(String.self, forKey: .summary)
        let keyPoints = try container.decode([String].self, forKey: .keyPoints)
        self.init(summary: summary, keyPoints: keyPoints)
        guard isUsable else {
            throw DecodingError.dataCorruptedError(forKey: .summary,
                                                    in: container,
                                                    debugDescription: "The brief did not contain usable summary or key points.")
        }
    }

    private enum CodingKeys: String, CodingKey {
        case summary
        case keyPoints
    }
}

/// The complete news payload shared by the app and the widget through the App Group.
/// The widget only renders the first item, but keeping the full articles here means both
/// processes use the same saved feed and the app does not need a second widget-only model.
struct DayforgeNewsArticle: Codable, Equatable, Identifiable {
    var id: String
    var tag: String
    var title: String
    var brief: DayforgeNewsBrief?
    var paragraphs: [String]
    var minutes: Int
    var accent: String
    var icon: String
    var sourceURL: String?
    var sourceName: String?

    init(id: String,
         tag: String,
         title: String,
         brief: DayforgeNewsBrief? = nil,
         paragraphs: [String],
         minutes: Int,
         accent: String,
         icon: String,
         sourceURL: String?,
         sourceName: String?) {
        self.id = id
        self.tag = tag
        self.title = title
        self.brief = brief?.isUsable == true ? brief : nil
        self.paragraphs = paragraphs
        self.minutes = minutes
        self.accent = accent
        self.icon = icon
        self.sourceURL = sourceURL
        self.sourceName = sourceName
    }

    /// The display value is empty unless it came from the worker's NIM response. RSS
    /// descriptions and publisher extraction are never substituted here.
    var summary: String { brief?.summary ?? "" }
    var keyPoints: [String] { brief?.keyPoints ?? [] }

    var hasInAppBrief: Bool {
        brief?.isUsable == true
    }

    var extractedContent: String {
        paragraphs.joined(separator: "\n\n")
    }

    var widgetSnapshot: AIBriefWidgetSnapshot {
        AIBriefWidgetSnapshot(tag: tag, title: title, summary: summary, minutes: minutes, icon: icon, articleID: id)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case tag
        case title
        case brief
        case legacySummary = "summary"
        case paragraphs
        case minutes
        case accent
        case icon
        case sourceURL
        case sourceName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        tag = try container.decode(String.self, forKey: .tag)
        title = try container.decode(String.self, forKey: .title)
        brief = try container.decodeIfPresent(DayforgeNewsBrief.self, forKey: .brief)
        // Older builds stored RSS/publisher text in `summary`. It was not produced by NIM,
        // so it is intentionally ignored during migration while the extracted paragraphs
        // and source metadata remain available offline.
        _ = try container.decodeIfPresent(String.self, forKey: .legacySummary)
        paragraphs = try container.decodeIfPresent([String].self, forKey: .paragraphs) ?? []
        minutes = try container.decodeIfPresent(Int.self, forKey: .minutes) ?? 1
        accent = try container.decodeIfPresent(String.self, forKey: .accent) ?? "blue"
        icon = try container.decodeIfPresent(String.self, forKey: .icon) ?? "newspaper.fill"
        let storedSourceURL = try container.decodeIfPresent(String.self, forKey: .sourceURL)
        sourceURL = storedSourceURL.flatMap { DayforgeNewsURL.publisherURL(from: $0)?.absoluteString }
        sourceName = try container.decodeIfPresent(String.self, forKey: .sourceName)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(tag, forKey: .tag)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(brief, forKey: .brief)
        try container.encode(paragraphs, forKey: .paragraphs)
        try container.encode(minutes, forKey: .minutes)
        try container.encode(accent, forKey: .accent)
        try container.encode(icon, forKey: .icon)
        try container.encodeIfPresent(sourceURL, forKey: .sourceURL)
        try container.encodeIfPresent(sourceName, forKey: .sourceName)
    }
}

struct DayforgeNewsSnapshot: Codable, Equatable {
    var articles: [DayforgeNewsArticle]
    var updatedAt: Date?

    static let empty = DayforgeNewsSnapshot(articles: [], updatedAt: nil)

    var widgetSnapshot: AIBriefWidgetSnapshot {
        articles.first?.widgetSnapshot ?? .empty
    }
}

/// App Group persistence for the news feed. The app is the only process that refreshes the
/// network feed; widgets read this snapshot and never perform network work themselves.
enum DayforgeNewsStore {
    private static let key = "dayforgeNewsSnapshot"
    private static let legacyWidgetKey = "aiBriefWidgetSnapshot"
    private static let defaults = UserDefaults(suiteName: "group.com.omnirush.dayforge") ?? .standard

    static var snapshot: DayforgeNewsSnapshot {
        get {
            if let data = defaults.data(forKey: key),
               let snapshot = try? JSONDecoder().decode(DayforgeNewsSnapshot.self, from: data) {
                return snapshot
            }

            // Preserve an older feed item until the app has had a chance to publish the new
            // full snapshot, including when the device is offline. Its old summary is not
            // promoted to a NIM brief.
            if let data = defaults.data(forKey: legacyWidgetKey),
               let article = try? JSONDecoder().decode(AIBriefWidgetSnapshot.self, from: data) {
                return DayforgeNewsSnapshot(
                    articles: [DayforgeNewsArticle(
                        id: "legacy-widget-brief",
                        tag: article.tag,
                        title: article.title,
                        brief: nil,
                        paragraphs: [],
                        minutes: article.minutes,
                        accent: "blue",
                        icon: article.icon,
                        sourceURL: nil,
                        sourceName: nil
                    )],
                    updatedAt: nil
                )
            }

            return .empty
        }
        set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            defaults.set(data, forKey: key)
        }
    }
}

enum DayforgeNewsError: LocalizedError, Equatable {
    case invalidResponse
    case noStories

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The AI news feed returned an invalid response."
        case .noStories: return "The AI news feed did not contain any stories."
        }
    }
}

/// Public Bing News RSS search. It provides a publisher URL and a short excerpt, so the app can
/// fetch the full article text in-app before requesting the NIM briefing.
enum DayforgeNewsClient {
    static let feedURL = URL(string: "https://www.bing.com/news/search?q=AI&format=rss")!

    static func fetch(session: URLSession = .shared) async throws -> DayforgeNewsSnapshot {
        var request = URLRequest(url: feedURL)
        request.setValue("application/rss+xml, application/xml, text/xml", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 20

        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, 200..<300 ~= response.statusCode else {
            throw DayforgeNewsError.invalidResponse
        }
        let snapshot = try DayforgeNewsFeedParser.parse(data: data)
        return await DayforgeNewsEnricher.enrich(snapshot, session: session)
    }
}

enum DayforgeNewsFeedParser {
    private struct RawItem {
        var title = ""
        var link = ""
        var source = ""
    }

    private final class Delegate: NSObject, XMLParserDelegate {
        var items: [RawItem] = []
        private var item: RawItem?
        private var currentField: String?
        private var currentText = ""

        func parser(_ parser: XMLParser,
                    didStartElement elementName: String,
                    namespaceURI: String?,
                    qualifiedName qName: String?,
                    attributes attributeDict: [String: String] = [:]) {
            if elementName == "item" {
                item = RawItem()
                return
            }
            guard item != nil, ["title", "link", "source"].contains(elementName) else { return }
            currentField = elementName
            currentText = ""
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            guard currentField != nil else { return }
            currentText += string
        }

        func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
            guard currentField != nil, let text = String(data: CDATABlock, encoding: .utf8) else { return }
            currentText += text
        }

        func parser(_ parser: XMLParser,
                    didEndElement elementName: String,
                    namespaceURI: String?,
                    qualifiedName qName: String?) {
            if elementName == "item" {
                if let item { items.append(item) }
                self.item = nil
                currentField = nil
                currentText = ""
                return
            }

            guard currentField == elementName, var item else { return }
            switch elementName {
            case "title": item.title = currentText
            case "link": item.link = currentText
            case "source": item.source = currentText
            default: break
            }
            self.item = item
            currentField = nil
            currentText = ""
        }
    }

    static func parse(data: Data) throws -> DayforgeNewsSnapshot {
        let delegate = Delegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else { throw DayforgeNewsError.invalidResponse }

        let articles = delegate.items.enumerated().compactMap { index, item -> DayforgeNewsArticle? in
            let rawTitle = clean(item.title)
            let sourceName = clean(item.source)
            let title = headline(from: rawTitle, sourceName: sourceName)
            guard !title.isEmpty else { return nil }

            let link = clean(item.link)
            let wordCount = max(1, title.split { $0.isWhitespace }.count)
            let minutes = max(1, min(8, (wordCount + 179) / 180))
            let accents = ["moss", "clay", "blue", "yellow"]

            return DayforgeNewsArticle(
                id: link.isEmpty ? "rss-\(index)-\(title)" : link,
                tag: "AI news",
                title: title,
                brief: nil,
                paragraphs: [],
                minutes: minutes,
                accent: accents[index % accents.count],
                icon: "newspaper.fill",
                 sourceURL: sourceURL(from: link),
                 sourceName: sourceName.isEmpty ? "Bing News" : sourceName
            )
        }

        guard !articles.isEmpty else { throw DayforgeNewsError.noStories }
        return DayforgeNewsSnapshot(articles: articles, updatedAt: Date())
    }

    private static func headline(from title: String, sourceName: String) -> String {
        guard !sourceName.isEmpty else { return title }
        let suffix = " - \(sourceName)"
        return title.hasSuffix(suffix) ? String(title.dropLast(suffix.count)) : title
    }

    private static func sourceURL(from link: String) -> String? {
        DayforgeNewsURL.publisherURL(from: link)?.absoluteString
    }

    static func clean(_ value: String) -> String {
        DayforgeNewsText.clean(value)
    }
}

private enum DayforgeNewsText {
    static func clean(_ value: String) -> String {
        var cleaned = value.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        let namedEntities = [
            "&nbsp;": " ", "&amp;": "&", "&quot;": "\"", "&#39;": "'",
            "&apos;": "'", "&lt;": "<", "&gt;": ">", "&ndash;": "–",
            "&mdash;": "—", "&lsquo;": "‘", "&rsquo;": "’", "&ldquo;": "“",
            "&rdquo;": "”", "&hellip;": "…", "&copy;": "©"
        ]
        for (entity, replacement) in namedEntities {
            cleaned = cleaned.replacingOccurrences(of: entity, with: replacement)
        }

        let decimalPattern = #"&#(\d+);"#
        if let regex = try? NSRegularExpression(pattern: decimalPattern) {
            let range = NSRange(cleaned.startIndex..., in: cleaned)
            for match in regex.matches(in: cleaned, range: range).reversed() {
                guard let fullRange = Range(match.range, in: cleaned),
                      let numberRange = Range(match.range(at: 1), in: cleaned),
                      let scalar = UInt32(cleaned[numberRange]),
                      let character = UnicodeScalar(scalar) else { continue }
                cleaned.replaceSubrange(fullRange, with: String(character))
            }
        }

        let hexPattern = #"&#x([0-9a-fA-F]+);"#
        if let regex = try? NSRegularExpression(pattern: hexPattern) {
            let range = NSRange(cleaned.startIndex..., in: cleaned)
            for match in regex.matches(in: cleaned, range: range).reversed() {
                guard let fullRange = Range(match.range, in: cleaned),
                      let numberRange = Range(match.range(at: 1), in: cleaned),
                      let scalar = UInt32(cleaned[numberRange], radix: 16),
                      let character = UnicodeScalar(scalar) else { continue }
                cleaned.replaceSubrange(fullRange, with: String(character))
            }
        }

        return cleaned.split { $0.isWhitespace }.joined(separator: " ")
    }
}

/// The Bing News RSS feed often contains only a headline and publisher name in its
/// description. Enrich stories from the publisher page so the app can show the full
/// extracted article below the NIM brief. This type never creates or replaces a brief.
enum DayforgeNewsEnricher {
    static func enrich(_ snapshot: DayforgeNewsSnapshot, session: URLSession = .shared) async -> DayforgeNewsSnapshot {
        let candidates = snapshot.articles
            .filter { !$0.hasInAppBrief && $0.sourceURL != nil }
            .prefix(8)

        guard !candidates.isEmpty else { return snapshot }

        var contentByID: [String: [String]] = [:]
        await withTaskGroup(of: (String, [String]?).self) { group in
            for article in candidates {
                group.addTask {
                    (article.id, await fetchContent(for: article, session: session))
                }
            }

            for await (id, content) in group {
                if let content { contentByID[id] = content }
            }
        }

        var articles = snapshot.articles
        for index in articles.indices {
            guard let content = contentByID[articles[index].id] else { continue }
            articles[index].paragraphs = content
            let wordCount = max(1, content.joined(separator: " ")
                .split { $0.isWhitespace }.count)
            articles[index].minutes = max(1, min(8, (wordCount + 179) / 180))
        }

        return DayforgeNewsSnapshot(articles: articles, updatedAt: snapshot.updatedAt)
    }

    /// Fetches publisher text on demand for an article opened from the app. RSS only discovers
    /// stories; this method is also used for stories outside the first refresh batch.
    static func fetchContent(for article: DayforgeNewsArticle, session: URLSession = .shared) async -> [String]? {
        guard let value = article.sourceURL,
              let url = DayforgeNewsURL.publisherURL(from: value) else { return nil }

        var request = URLRequest(url: url)
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        request.setValue("Mozilla/5.0 (Dayforge; in-app brief)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 8

        guard let (data, response) = try? await session.data(for: request),
              let response = response as? HTTPURLResponse,
              200..<400 ~= response.statusCode,
              let html = String(data: data, encoding: .utf8) else { return nil }

        let paragraphs = DayforgeNewsHTMLParser.parse(html)
        guard !paragraphs.isEmpty else { return nil }
        return paragraphs
    }
}

/// Bing RSS item links are click-through URLs rather than publisher URLs. Resolve the nested
/// `url` query item before the app requests article HTML. This also handles snapshots written by
/// an earlier build that persisted the Bing wrapper as `sourceURL`.
private enum DayforgeNewsURL {
    static func publisherURL(from value: String) -> URL? {
        guard let linkComponents = URLComponents(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
              linkComponents.host != nil else { return nil }

        if isBingClickThrough(linkComponents),
           let destination = linkComponents.queryItems?.first(where: {
               $0.name.caseInsensitiveCompare("url") == .orderedSame
           })?.value,
           let publisherURL = normalizedURL(from: destination) {
            return publisherURL
        }

        return normalizedURL(from: value)
    }

    private static func isBingClickThrough(_ components: URLComponents) -> Bool {
        let host = components.host?.lowercased() ?? ""
        return (host == "bing.com" || host.hasSuffix(".bing.com")) &&
            components.path.lowercased() == "/news/apiclick.aspx"
    }

    private static func normalizedURL(from value: String) -> URL? {
        guard var components = URLComponents(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.host != nil,
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else { return nil }

        // Publisher URLs and Bing click-through URLs can be emitted as HTTP. Normalize before
        // iOS ATS evaluates the request and before the source link is handed to SwiftUI.
        if scheme == "http" { components.scheme = "https" }
        return components.url
    }
}

enum DayforgeNewsHTMLParser {
    static func parse(_ html: String) -> [String] {
        let content = mainContent(of: html)
        return cleanParagraphs(paragraphs(in: content).map(clean))
    }

    /// Keeps story text and drops site furniture: menus, sign-in prompts, share bars,
    /// browser warnings and one-line labels. Also used on articles saved by older builds.
    static func cleanParagraphs(_ paragraphs: [String]) -> [String] {
        paragraphs
            .filter { !$0.isEmpty && !isChrome($0) && looksLikeStoryText($0) }
            .reduce(into: [String]()) { result, paragraph in
                guard !result.contains(where: { normalize($0) == normalize(paragraph) }) else { return }
                result.append(paragraph)
            }
    }

    private static func paragraphs(in html: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: #"(?is)<p\b[^>]*>(.*?)</p>"#) else { return [] }
        let range = NSRange(html.startIndex..., in: html)
        return regex.matches(in: html, range: range).compactMap { match in
            Range(match.range(at: 1), in: html).map { String(html[$0]) }
        }
    }

    /// The page without scripts, menus, headers and footers; narrowed to its `<article>`
    /// element when that holds the story's paragraphs.
    private static func mainContent(of html: String) -> String {
        var page = html
        for tag in ["script", "style", "noscript", "nav", "header", "footer", "aside", "form", "button", "svg"] {
            page = page.replacingOccurrences(of: "(?is)<\(tag)\\b[^>]*>.*?</\(tag)>", with: " ", options: .regularExpression)
        }
        guard let regex = try? NSRegularExpression(pattern: #"(?is)<article\b[^>]*>(.*?)</article>"#) else { return page }
        let range = NSRange(page.startIndex..., in: page)
        let articles = regex.matches(in: page, range: range).compactMap { match in
            Range(match.range(at: 1), in: page).map { String(page[$0]) }
        }
        let best = articles.max { paragraphs(in: $0).count < paragraphs(in: $1).count }
        if let best, paragraphs(in: best).count >= 2 { return best }
        return page
    }

    private static func looksLikeStoryText(_ value: String) -> Bool {
        value.count >= 35 && value.split(whereSeparator: \.isWhitespace).count >= 6
    }

    private static func clean(_ value: String) -> String {
        DayforgeNewsText.clean(value)
    }

    private static func normalize(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    private static let chromePhrases = [
        "cookie", "subscribe", "sign in", "sign up", "log in", "outdated browser", "upgrade your browser",
        "enable javascript", "all rights reserved", "follow us", "download the app", "privacy policy",
        "terms of use", "terms and conditions", "click here", "our newsletter", "also read", "read more:",
        "recommended for you", "share this article", "advertisement"
    ]

    private static func isChrome(_ value: String) -> Bool {
        let lowercased = value.lowercased()
        return chromePhrases.contains { lowercased.contains($0) }
    }
}
