import XCTest
import Foundation
@testable import Dayforge

private final class BriefURLProtocol: URLProtocol {
    static var handler: ((URLRequest) -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler, let requestURL = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        let (response, data) = handler(request)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
        _ = requestURL
    }

    override func stopLoading() {}
}

final class DayforgeNewsTests: XCTestCase {
    func testRSSFeedParserBuildsTheSharedAppAndWidgetArticle() throws {
        let data = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0">
          <channel>
            <item>
              <title>AI &amp; practical tools</title>
              <description><![CDATA[<p>A short summary with <b>useful</b> context.</p>]]></description>
              <link>https://example.com/ai-story</link>
              <source url="https://example.com">Example source</source>
            </item>
          </channel>
        </rss>
        """.utf8)

        let snapshot = try DayforgeNewsFeedParser.parse(data: data)
        let article = try XCTUnwrap(snapshot.articles.first)

        XCTAssertEqual(article.title, "AI & practical tools")
        XCTAssertTrue(article.summary.isEmpty)
        XCTAssertFalse(article.hasInAppBrief)
        XCTAssertEqual(article.sourceURL, "https://example.com/ai-story")
        XCTAssertEqual(article.sourceName, "Example source")
        XCTAssertEqual(snapshot.widgetSnapshot.title, article.title)
        XCTAssertEqual(snapshot.widgetSnapshot.summary, article.summary)
        XCTAssertTrue(article.paragraphs.isEmpty)
    }

    func testRSSFeedParserRejectsAFeedWithoutStories() {
        let data = Data("<rss><channel></channel></rss>".utf8)

        XCTAssertThrowsError(try DayforgeNewsFeedParser.parse(data: data)) { error in
            XCTAssertEqual(error as? DayforgeNewsError, .noStories)
        }
    }

    func testRSSFeedParserDoesNotPresentHeadlineAndPublisherAsTheBrief() throws {
        let data = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0">
          <channel>
            <item>
              <title>World Bank says small AI could transform developing countries - The Guardian</title>
              <description><![CDATA[<a href="https://example.com/story">World Bank says small AI could transform developing countries</a>&nbsp;&nbsp;<font color="#6f6f6f">The Guardian</font>]]></description>
              <link>https://news.google.com/story</link>
              <source url="https://theguardian.com">The Guardian</source>
            </item>
          </channel>
        </rss>
        """.utf8)

        let article = try XCTUnwrap(DayforgeNewsFeedParser.parse(data: data).articles.first)

        XCTAssertEqual(article.title, "World Bank says small AI could transform developing countries")
        XCTAssertTrue(article.summary.isEmpty)
        XCTAssertTrue(article.paragraphs.isEmpty)
        XCTAssertFalse(article.title.contains("The Guardian"))
    }

    func testBingRSSClickThroughLoadsPublisherHTMLInLocalSmokeTest() async throws {
        let data = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0">
          <channel>
            <item>
              <title>A Bing publisher story - Example source</title>
              <link>http://www.bing.com/news/apiclick.aspx?ref=FexRss&amp;url=https%3A%2F%2Fpublisher.example%2Fstory%3Fsource%3Dbing&amp;tid=local-smoke</link>
              <source>Example source</source>
            </item>
          </channel>
        </rss>
        """.utf8)

        let article = try XCTUnwrap(DayforgeNewsFeedParser.parse(data: data).articles.first)
        XCTAssertEqual(article.sourceURL, "https://publisher.example/story?source=bing")

        BriefURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if request.url?.host == "www.bing.com" {
                // This is the click-through shell. The old implementation requested this URL
                // and then returned nil because it contained no publisher paragraphs.
                return (response, Data("<html><body>click-through shell</body></html>".utf8))
            }
            return (response, Data("""
            <html><body>
              <p>The publisher article is available through the URL nested in the Bing RSS link.</p>
              <p>This second paragraph proves the local smoke test received publisher HTML.</p>
            </body></html>
            """.utf8))
        }
        defer { BriefURLProtocol.handler = nil }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [BriefURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let paragraphs = await DayforgeNewsEnricher.fetchContent(for: article, session: session)

        XCTAssertEqual(paragraphs, [
            "The publisher article is available through the URL nested in the Bing RSS link.",
            "This second paragraph proves the local smoke test received publisher HTML."
        ])
    }

    func testPublisherTextDecodesNumericAndNamedHTMLEntities() {
        let paragraphs = DayforgeNewsHTMLParser.parse("""
        <p>The model&#8221;s update uses &#x2019;less&#x2019; compute&nbsp;and &amp; costs.</p>
        """)

        XCTAssertEqual(paragraphs, ["The model”s update uses ’less’ compute and & costs."])
    }

    func testPublisherParserKeepsFullArticleParagraphsWithoutCreatingABrief() {
        let paragraphs = [
            "A first publisher paragraph contains enough context to be treated as article text and should remain visible below the generated brief.",
            "A second publisher paragraph contains enough context to be treated as article text and should remain visible below the generated brief.",
            "A third publisher paragraph contains enough context to be treated as article text and should remain visible below the generated brief.",
            "A fourth publisher paragraph contains enough context to be treated as article text and should remain visible below the generated brief."
        ]
        let html = """
        <html>
          <head><meta name="description" content="Publisher metadata must not become the brief."></head>
          <body>
            <p>\(paragraphs[0])</p>
            <p>\(paragraphs[1])</p>
            <p>\(paragraphs[2])</p>
            <p>\(paragraphs[3])</p>
          </body>
        </html>
        """

        let parsedParagraphs = DayforgeNewsHTMLParser.parse(html)

        XCTAssertEqual(parsedParagraphs.count, 4)
        XCTAssertFalse(parsedParagraphs.joined(separator: " ").contains("Publisher metadata must not become the brief"))
    }

    func testPublisherParserDropsSiteFurnitureAndPrefersTheArticle() {
        let story = "The vulnerability affects servers running older versions of the language and was patched this week."
        let html = """
        <html><body>
          <header><p>Top stories, markets, opinion and everything else on the front page today.</p></header>
          <p>You are using an outdated browser. Please upgrade your browser to improve your experience and security.</p>
          <p>My Account</p>
          <p>Follow us on:</p>
          <article>
            <p>\(story)</p>
            <p>Security teams are being told to update as soon as possible to avoid attacks on their sites.</p>
          </article>
          <footer><p>Copyright notice and every link to the publisher's other sites and services.</p></footer>
          <script>var p = "<p>Script text that looks like a paragraph but is not part of the story.</p>";</script>
        </body></html>
        """

        let paragraphs = DayforgeNewsHTMLParser.parse(html)

        XCTAssertEqual(paragraphs.first, story)
        XCTAssertEqual(paragraphs.count, 2)
    }

    func testSavedArticlesAreCleanedOfOneLineLabels() {
        let cleaned = DayforgeNewsHTMLParser.cleanParagraphs([
            "Powered By",
            "You are using an outdated browser. Please upgrade your browser to improve your experience.",
            "A real paragraph about the story carries enough words to be kept for reading and briefing."
        ])
        XCTAssertEqual(cleaned, ["A real paragraph about the story carries enough words to be kept for reading and briefing."])
    }

    func testLegacyPublisherSummaryIsNotRestoredAsAnAIBrief() throws {
        let data = Data("""
        {
          "id": "story",
          "tag": "AI news",
          "title": "A story",
          "summary": "Publisher metadata from an older build",
          "paragraphs": ["The full publisher paragraph remains available offline."],
          "minutes": 1,
          "accent": "blue",
          "icon": "newspaper.fill",
          "sourceURL": "https://example.com/story",
          "sourceName": "Example"
        }
        """.utf8)

        let article = try JSONDecoder().decode(DayforgeNewsArticle.self, from: data)

        XCTAssertFalse(article.hasInAppBrief)
        XCTAssertTrue(article.summary.isEmpty)
        XCTAssertEqual(article.paragraphs.count, 1)
    }

    func testBriefDecodingPreservesSummaryAndKeyPoints() throws {
        let data = Data("""
        {"summary":"NIM summary","keyPoints":["First point","Second point"]}
        """.utf8)

        let brief = try JSONDecoder().decode(DayforgeNewsBrief.self, from: data)

        XCTAssertTrue(brief.isUsable)
        XCTAssertEqual(brief.summary, "NIM summary")
        XCTAssertEqual(brief.keyPoints, ["First point", "Second point"])
    }

    func testUnusableBriefCannotBecomeAnArticleBrief() {
        let article = DayforgeNewsArticle(
            id: "story",
            tag: "AI news",
            title: "A story",
            brief: DayforgeNewsBrief(summary: "", keyPoints: []),
            paragraphs: ["Publisher text remains separate from the unavailable brief."],
            minutes: 1,
            accent: "blue",
            icon: "newspaper.fill",
            sourceURL: "https://example.com/story",
            sourceName: "Example"
        )

        XCTAssertFalse(article.hasInAppBrief)
        XCTAssertTrue(article.summary.isEmpty)
        XCTAssertEqual(article.paragraphs.count, 1)
    }

    func testBriefClientUsesTheExistingWorkerSessionAndRequestContract() async throws {
        var capturedRequest: URLRequest?
        BriefURLProtocol.handler = { request in
            capturedRequest = request
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            let body = Data("""
            {"brief":{"summary":"NIM summary","keyPoints":["First point"]}}
            """.utf8)
            return (response, body)
        }
        defer { BriefURLProtocol.handler = nil }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [BriefURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let brief = try await CloudClient.brief(content: "Full publisher text", title: "A story", token: "existing-session-token", session: session)

        let request = try XCTUnwrap(capturedRequest)
        let body = try XCTUnwrap(bodyData(for: request))
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: String])
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/brief")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer existing-session-token")
        XCTAssertEqual(payload["content"], "Full publisher text")
        XCTAssertEqual(payload["title"], "A story")
        XCTAssertEqual(brief.summary, "NIM summary")
        XCTAssertEqual(brief.keyPoints, ["First point"])
    }

    private func bodyData(for request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }

        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 1_024)
        defer { buffer.deallocate() }
        var data = Data()
        while stream.hasBytesAvailable {
            let count = stream.read(buffer, maxLength: 1_024)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
