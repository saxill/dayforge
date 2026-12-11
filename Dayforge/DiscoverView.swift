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
    /// The story rows show as bones while the news loads, then hand off to the real rows, like a Suspense fallback.
    @State private var bones = false
    @State private var pulled = false
    /// How far the page is pulled down past the top. The heading, tabs and status line hold still against it,
    /// so the pull opens a gap above the stories, where the spinner shows.
    @State private var pull: CGFloat = 0
    private var pinned: CGFloat { segment == .ai ? -pull : 0 }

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
                .offset(y: pinned)

                ThemeSegmented(selection: $segment, options: Segment.allCases.map { ($0, $0.rawValue) })
                    .accessibilityLabel("Discover section")
                    .offset(y: pinned)

                switch segment {
                case .ai: aiBrief
                case .manga:
                    MangaShelfView(openManga: { selectedManga = $0 })
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
            .animation(.snappy, value: segment)
            .animation(.snappy, value: app.newsState == .loading)
        }
        .scrollIndicators(.hidden)
        .pullToRefresh(pull: $pull) {
            pulled = true
            bones = true
            await app.refreshNews(force: true)
            UINotificationFeedbackGenerator().notificationOccurred(app.newsState == .failed ? .error : .success)
        }
        .statusBarScrim()
        .background(Theme.background.ignoresSafeArea())
        .onAppear { bones = app.newsState == .loading && app.articles.first?.isLive != true }
        .onChange(of: app.newsState) { _, state in
            if state == .loading {
                // A pull, or the first live fetch while sample stories show.
                if pulled || app.articles.first?.isLive != true { bones = true }
            } else {
                // The new rows were built as bones in this same update; clearing it now lifts them top to bottom.
                bones = false
                pulled = false
            }
        }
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
                Group {
                if app.newsState == .failed {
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
                // The loader sits under the status line, above the stories, which move down to make room.
                if app.newsState == .loading {
                    ProgressView()
                        .tint(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .transition(.opacity.combined(with: .scale(scale: 0.6)))
                        .accessibilityLabel("Refreshing the news")
                }
                }
                .offset(y: pinned)
                VStack(spacing: 14) {
                ForEach(Array(app.articles.enumerated()), id: \.element.id) { index, article in
                    Button {
                        selectedArticle = article
                    } label: {
                        ArticleRow(article: article)
                            // SwiftPieces "Skeleton Loader": the rows turn into bones while the news loads, then the
                            // bones lift and the real rows surface one after another.
                            .skeleton(isLoading: bones, staggerIndex: index)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(article.title). \(article.tag). \(article.minutes) minute read.")
                    .accessibilityHint(article.hasInAppBrief ? "Opens the in-app brief" : "Opens the article and can generate an in-app brief")
                }
                }
                // The spinner opens up in the gap the pull makes between the status line and the stories.
                .overlay(alignment: .top) {
                    if segment == .ai, app.newsState != .loading, pull > 8 {
                        ProgressView()
                            .tint(Theme.ink)
                            .offset(y: -pull / 2 - 10)
                            .opacity(min(1, pull / 50))
                    }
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

/// Pull down past the top to refresh, without the system spinner above the page: the progress shows in the page
/// itself ("Refreshing the news…" under the tabs). The system's `refreshable` always draws its spinner, so this
/// watches the pull itself. Before iOS 18 that can't be read, so it falls back to `refreshable`.
private struct PullToRefresh: ViewModifier {
    @Binding var pull: CGFloat
    let action: () async -> Void
    @State private var pulledFarEnough = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    max(0, -(geometry.contentOffset.y + geometry.contentInsets.top)).rounded()
                } action: { _, distance in
                    pull = distance
                }
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentOffset.y + geometry.contentInsets.top < -80
                } action: { _, farEnough in
                    if farEnough && !pulledFarEnough { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                    pulledFarEnough = farEnough
                }
                .onScrollPhaseChange { old, new in
                    // Letting go while past the line starts the refresh.
                    if old == .interacting, new != .interacting, pulledFarEnough {
                        pulledFarEnough = false
                        Task { await action() }
                    }
                }
        } else {
            content.refreshable { await action() }
        }
    }
}

private extension View {
    func pullToRefresh(pull: Binding<CGFloat>, _ action: @escaping () async -> Void) -> some View {
        modifier(PullToRefresh(pull: pull, action: action))
    }
}
