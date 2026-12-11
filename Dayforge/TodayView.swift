import SwiftUI

struct TodayView: View {
    /// Stops the page scrolling while a habit row is being swiped sideways.
    @ObservedObject private var swipeLock = SwipeScrollLock.shared
    @EnvironmentObject private var app: AppState
    var goToFocus: () -> Void
    var goToProfile: () -> Void = {}
    @Binding var showBrainTraining: Bool

    @State private var showExpense = false
    @State private var showPairing = false
    @State private var showCustomize = false
    @State private var selectedArticle: AIArticle?

    init(goToFocus: @escaping () -> Void,
         goToProfile: @escaping () -> Void = {},
         showBrainTraining: Binding<Bool> = .constant(false)) {
        self.goToFocus = goToFocus
        self.goToProfile = goToProfile
        self._showBrainTraining = showBrainTraining
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 18) {
                    TodayHeader(greeting: greeting, dateText: dateText, openProfile: goToProfile, customize: { showCustomize = true })
                        .padding(.top, 8)

                    ForEach(app.profile.orderedSections.filter { app.profile.shows($0) }) { section in
                        card(for: section, proxy: proxy).id(section)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .refreshable {
                app.drainPending()
                await app.refreshNews(force: true)
                UINotificationFeedbackGenerator().notificationOccurred(app.newsState == .failed ? .error : .success)
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(swipeLock.active)
            .onAppear { scrollToTapped(proxy) }
            .onChange(of: app.scrollToSection) { _, _ in scrollToTapped(proxy) }
        }
        .statusBarScrim()
        .background(Theme.background.ignoresSafeArea())
        .onChange(of: app.requestAddExpense) { _, wanted in
            if wanted { showExpense = true; app.requestAddExpense = false }
        }
        .onAppear {
            if app.requestAddExpense { showExpense = true; app.requestAddExpense = false }
            openTappedArticle()
        }
        .onChange(of: app.openArticleID) { _, _ in openTappedArticle() }
        .onChange(of: app.articles) { _, _ in openTappedArticle() }
        .sheet(isPresented: $showExpense) {
            AddExpenseSheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .themedSheet()
        }
        .sheet(isPresented: $showBrainTraining) {
            BrainTrainingSheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .themedSheet()
        }
        .sheet(isPresented: $showPairing) {
            PairingSheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .themedSheet()
        }
        .sheet(isPresented: $showCustomize) {
            CustomizeTodaySheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $selectedArticle) { article in
            ArticleDetailSheet(article: article)
                .presentationDragIndicator(.visible)
                .themedSheet()
        }
    }

    /// A widget asked for one card: scroll to it once the cards are laid out.
    private func scrollToTapped(_ proxy: ScrollViewProxy) {
        guard let target = app.scrollToSection else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            withAnimation { proxy.scrollTo(target, anchor: .top) }
            app.scrollToSection = nil
        }
    }

    /// The AI brief widget was tapped: open its article (the featured one if that id is gone).
    private func openTappedArticle() {
        guard let id = app.openArticleID else { return }
        guard let article = app.articles.first(where: { $0.id == id }) ?? app.articles.first else { return }
        selectedArticle = article
        app.openArticleID = nil
    }

    @ViewBuilder
    private func card(for section: TodaySection, proxy: ScrollViewProxy) -> some View {
        switch section {
        case .pulse:
            PulseCard(onFocus: goToFocus)
        case .partner:
            PartnerStatusCard { showPairing = true }
        case .shortcuts:
            ShortcutGrid(
                onFocus: goToFocus,
                onHabits: { withAnimation { proxy.scrollTo(TodaySection.habits, anchor: .top) } },
                onExpense: { showExpense = true },
                onAlarm: { withAnimation { proxy.scrollTo(TodaySection.alarm, anchor: .top) } }
            )
        case .habits:
            HabitsCard()
        case .alarm:
            AlarmCard()
        case .spending:
            SpendingCard(onAdd: { showExpense = true })
        case .brain:
            BrainTrainingCard(action: { showBrainTraining = true })
        case .news:
            if let featured = app.articles.first {
                VStack(spacing: 18) {
                    SectionHeader(title: "AI news", trailing: "Curated")
                    NewsCard(article: featured) { selectedArticle = featured }
                }
            }
        case .streak:
            StreakCard()
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let base: String
        switch hour {
        case 5..<12: base = "Good morning"
        case 12..<17: base = "Good afternoon"
        case 17..<22: base = "Good evening"
        default: return "Still up?"
        }
        let name = app.profile.name.split(separator: " ").first.map(String.init) ?? ""
        return name.isEmpty ? base : "\(base), \(name)"
    }

    private var dateText: String {
        Date().formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }
}
