import SwiftUI

struct DiscoverView: View {
    @EnvironmentObject private var app: AppState

    private enum Segment: String, CaseIterable, Identifiable {
        case ai = "AI Brief"
        case manga = "Manga Shelf"
        var id: String { rawValue }
    }

    @State private var segment: Segment = .ai
    @State private var selectedArticle: AIArticle?
    @State private var selectedManga: Manga?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DISCOVER")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(Theme.inkSoft)
                    Text("Read something good")
                        .font(Theme.title(30))
                        .foregroundStyle(Theme.ink)
                }
                .padding(.top, 8)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

                ThemeSegmented(selection: $segment, options: Segment.allCases.map { ($0, $0.rawValue) })
                    .accessibilityLabel("Discover section")

                switch segment {
                case .ai: aiBrief
                case .manga:
                    MangaShelfView(openManga: { selectedManga = $0 })
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
            .animation(.snappy, value: segment)
        }
        .scrollIndicators(.hidden)
        .refreshable {
            // The system spinner stays until this finishes, so it always matches the real fetch.
            await app.refreshNews(force: true)
            if app.newsState == .failed {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            } else {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
        .statusBarScrim()
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $selectedArticle) { article in
            ArticleDetailSheet(article: article)
                .presentationDragIndicator(.visible)
                .themedSheet()
        }
        .sheet(item: $selectedManga) { manga in
            MangaDetailSheet(manga: manga)
                .presentationDragIndicator(.visible)
                .themedSheet()
        }
    }

    // MARK: AI Brief

    @ViewBuilder
    private var aiBrief: some View {
        if app.articles.isEmpty {
            VStack(spacing: 12) {
                EmptyStateView(icon: "newspaper", title: "No stories yet", message: "Check back later for the next AI brief.")
                Button {
                    Task { await app.refreshNews() }
                } label: {
                    Label("Refresh AI news", systemImage: "arrow.clockwise")
                }
                .buttonStyle(SoftButtonStyle(tint: Theme.moss))
            }
            .dayCard()
        } else {
            VStack(spacing: 14) {
                if app.newsState == .loading {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small).tint(Theme.ink)
                        Text("Refreshing the news…")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                    }
                    .transition(.opacity)
                } else if app.newsState == .failed {
                    Label("Couldn't refresh the news. Showing the last brief.\(app.newsError.map { " (\($0))" } ?? "")", systemImage: "wifi.slash")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                } else if app.articles.first?.isLive != true {
                    Label("Sample stories. Live news hasn't loaded yet.", systemImage: "arrow.triangle.2.circlepath")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                } else if let updated = app.newsUpdatedAt, CloudClient.lastNewsProblem == nil {
                    Label(app.newsNewCount > 0
                          ? "\(app.newsNewCount) new \(app.newsNewCount == 1 ? "story" : "stories"). Checked \(updated.formatted(date: .omitted, time: .shortened))."
                          : "No new stories. Checked \(updated.formatted(date: .omitted, time: .shortened)).",
                          systemImage: app.newsNewCount > 0 ? "sparkles" : "checkmark.circle")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                } else if let problem = CloudClient.lastNewsProblem {
                    Label("Live from the feeds (service: \(problem)).", systemImage: "dot.radiowaves.left.and.right")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                }
                ForEach(app.articles) { article in
                    Button {
                        selectedArticle = article
                    } label: {
                        ArticleRow(article: article)
                            // SwiftPieces "Skeleton Loader": the sample rows turn into bones while the first live fetch runs.
                            .skeleton(isLoading: app.newsState == .loading && app.articles.first?.isLive != true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(article.title). \(article.tag). \(article.minutes) minute read.")
                    .accessibilityHint(article.hasInAppBrief ? "Opens the in-app brief" : "Opens the article and can generate an in-app brief")
                }
            }

        }
    }
}

struct ArticleRow: View {
    var article: AIArticle

    /// Long publisher names wrapped onto three lines in the card, so the list uses shorter ones.
    private var shortTag: String {
        switch article.tag {
        case "MIT Technology Review": return "MIT Review"
        case "Hacker News": return "HN"
        default: return article.tag
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            IconBadge(systemName: article.icon, accent: article.accent, size: 52)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    TagPill(text: shortTag, accent: article.accent)
                        .layoutPriority(1)
                    if article.summarisedByAI {
                        HStack(spacing: 3) {
                            Image(systemName: "sparkles").font(.system(size: 9, weight: .bold))
                            Text("AI").font(.system(size: 10, weight: .heavy, design: .rounded))
                        }
                        .foregroundStyle(Theme.readable(on: Theme.moss))
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Theme.moss, in: Capsule())
                        .fixedSize()
                        .accessibilityLabel("AI summary")
                    }
                    Text(article.published.map { $0.formatted(.relative(presentation: .numeric, unitsStyle: .narrow)) } ?? "\(article.minutes) min")
                        .lineLimit(1)
                        .fixedSize()
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                }
                Text(article.title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if article.hasInAppBrief {
                    Text(article.summary)
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.inkSoft)
        }
        .dayCard(padding: 14)
    }
}
