import SwiftUI

enum AppTab: Hashable {
    case today, focus, discover, profile
}

struct ContentView: View {
    @StateObject private var app = AppState()
    @State private var tab: AppTab = .today
    @State private var showBrainTraining = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSplash = true

    private var splash: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 16) {
                Text("D")
                    .font(.system(size: 76, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.onInk)
                    .frame(width: 130, height: 130)
                    .background(Theme.ink, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                Text("Dayforge").font(Theme.title(30)).foregroundStyle(Theme.ink)
            }
        }
        .transition(.opacity)
        .accessibilityHidden(true)
    }

    var body: some View {
        TabView(selection: $tab) {
            TodayView(goToFocus: { tab = .focus }, goToProfile: { tab = .profile }, showBrainTraining: $showBrainTraining)
                .tabItem { Label("Today", systemImage: "sun.max.fill") }
                .tag(AppTab.today)

            FocusView(timer: app.focus)
                .tabItem { Label("Focus", systemImage: "timer") }
                .tag(AppTab.focus)

            DiscoverView()
                .tabItem { Label("Discover", systemImage: "sparkles") }
                .tag(AppTab.discover)

            ProfileView()
                .tabItem {
                    // Your photo when you've added one; the generic person otherwise.
                    if let avatar = TabBarAvatar.image(from: app.profile.avatarData, selected: tab == .profile, ring: Theme.moss) {
                        Label { Text("Profile") } icon: { Image(uiImage: avatar) }
                    } else {
                        Label("Profile", systemImage: "person.crop.circle.fill")
                    }
                }
                .tag(AppTab.profile)
        }
        .id(app.profile.theme)
        .preferredColorScheme(app.profile.theme.isDark ? .dark : .light)
        .environmentObject(app)
        .tint(Theme.moss)
        .overlay { if showSplash { splash } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                app.refreshAlarmRinging()
                app.refreshForToday()
                app.recheckAlarmIfBlocked()
                app.drainPending()
                if app.requestAddExpense { tab = .today }
                if app.account != nil {
                    Task {
                        await app.refreshPair()
                        await app.publishMotivation()
                    }
                }
            }
        }
        // Midnight while the app is open: clear yesterday's ticks and start today's totals.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            app.refreshForToday()
        }
        .fullScreenCover(isPresented: $app.alarmIsRinging) {
            AlarmRingingView()
                .environmentObject(app)
        }
        .onReceive(NotificationCenter.default.publisher(for: NotificationRouter.openRoute)) { _ in
            openPendingRoute()
        }
        .onOpenURL { url in route(url) }
        .task {
            openPendingRoute()
            try? await Task.sleep(nanoseconds: 900_000_000)
            withAnimation(.easeOut(duration: 0.35)) { showSplash = false }
        }
    }

    /// Opens what a tapped widget points to.
    private func route(_ url: URL) {
        guard url.scheme == "dayforge" else { return }
        switch url.host {
        case "brain-training":
            tab = .today
            showBrainTraining = true
        case "focus":
            tab = .focus
        case "habits":
            tab = .today
            app.scrollToSection = .habits
        case "alarm":
            tab = .today
            app.scrollToSection = .alarm
        case "spending":
            tab = .today
            app.scrollToSection = .spending
        case "news":
            tab = .today
            let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "id" })?.value
            app.openArticleID = id ?? ""
        default:
            break
        }
    }

    /// Opens what a tapped notification points to.
    private func openPendingRoute() {
        switch NotificationRouter.shared.takePendingRoute() {
        case "brain-training":
            tab = .today
            showBrainTraining = true
        case "alarm":
            app.refreshAlarmRinging()
        default:
            break
        }
    }
}

#Preview {
    ContentView()
}
