import SwiftUI
import PhotosUI

/// Profile tab: the blob avatar, account and cloud sync, and every setting that changes how the app looks.
struct ProfileView: View {
    @EnvironmentObject private var app: AppState
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var showAuth = false
    @State private var showCustomizeToday = false
    @State private var showPairing = false
    @State private var confirmDelete = false
    @State private var deleteError: String?
    @State private var deletePassword = ""
    @State private var testReminderSent = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                pageTitle
                header
                accountCard
                if app.account != nil { teamCard }
                customizeTheme
                customizeToday
                customizeBrainTraining
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .statusBarScrim()
        .background(Theme.background.ignoresSafeArea())
        .sheet(isPresented: $showAuth) {
            AuthSheet()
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
        .onChange(of: pickedPhoto) { _, item in
            guard let item else { return }
            Task {
                if let raw = try? await item.loadTransferable(type: Data.self), let small = AvatarImage.prepare(raw) {
                    app.profile.avatarData = small
                }
                pickedPhoto = nil
            }
        }
        .alert("Delete your account?", isPresented: $confirmDelete) {
            SecureField("Password", text: $deletePassword)
            Button("Delete", role: .destructive) {
                let password = deletePassword
                deletePassword = ""
                Task {
                    do { try await app.deleteAccount(password: password) } catch { deleteError = error.localizedDescription }
                }
            }
            Button("Cancel", role: .cancel) { deletePassword = "" }
        } message: {
            Text("Enter your password to remove your account and the synced copy of your data from the server. Data on this phone stays.")
        }
        .alert("Couldn't delete", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteError ?? "")
        }
    }

    private var teamCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Team", trailing: teamStatus)
            Text("A private motivation partner can see your Pulse, daily ritual totals, focus momentum and shared aggregate history. Habit definitions, names and IDs, plus expenses, alarms, manga and notes stay private.")
                .font(.system(size: 14, design: .rounded))
                .foregroundStyle(Theme.inkSoft)
            Button {
                showPairing = true
            } label: {
                Label(teamActionTitle, systemImage: "person.2.fill")
            }
            .buttonStyle(FilledButtonStyle(tint: Theme.moss))
            .accessibilityLabel(teamActionTitle)
            .accessibilityHint("Opens your private motivation partner settings")
        }
        .dayCard()
    }

    private var teamStatus: String {
        guard let pair = app.pair else { return "not set up" }
        return pair.status == "waiting" ? "code ready" : "connected"
    }

    private var teamActionTitle: String {
        guard let pair = app.pair else { return "Set up a motivation partner" }
        return pair.status == "waiting" ? "Open team code" : "Open motivation team"
    }

    // MARK: Header

    private var pageTitle: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("PROFILE")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(Theme.inkSoft)
            Text("Make it yours")
                .font(Theme.title(30))
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// Photo, name and a few running totals on the theme's gradient, like the Pulse card on Today.
    private var header: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 16) {
                PhotosPicker(selection: $pickedPhoto, matching: .images) {
                    AvatarView(data: app.profile.avatarData, name: app.profile.name, size: 84)
                        .overlay(Circle().stroke(.white.opacity(0.85), lineWidth: 3))
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Theme.deep)
                                .frame(width: 28, height: 28)
                                .background(.white, in: Circle())
                                .offset(x: 2, y: 2)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(app.profile.avatarData == nil ? "Add a profile photo" : "Change profile photo")
                .contextMenu {
                    if app.profile.avatarData != nil {
                        Button(role: .destructive) {
                            withAnimation { app.profile.avatarData = nil }
                        } label: {
                            Label("Remove photo", systemImage: "trash")
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    TextField("Your name",
                              text: Binding(get: { app.profile.name }, set: { app.profile.name = $0 }),
                              prompt: Text("Add your name").foregroundStyle(.white.opacity(0.65)))
                        .font(Theme.title(26))
                        .foregroundStyle(.white)
                        .tint(.white)
                        .textContentType(.name)
                        .submitLabel(.done)
                        .accessibilityLabel("Your name")
                    Label(app.account?.email ?? "Saved on this phone",
                          systemImage: app.account == nil ? "iphone" : "checkmark.icloud.fill")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
            }

            HStack(spacing: 10) {
                ProfileStat(value: app.habits.map(\.streak).max() ?? 0, label: "habit streak", icon: "flame.fill")
                ProfileStat(value: app.focusStreakDays, label: "focus streak", icon: "timer")
                ProfileStat(value: app.drillRounds, label: "drill rounds", icon: "brain.head.profile")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Theme.moss, Theme.deep], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .shadow(color: Theme.deep.opacity(0.25), radius: 16, x: 0, y: 10)
    }

    // MARK: Account

    @ViewBuilder
    private var accountCard: some View {
        if let account = app.account {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Signed in").font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                        Text(account.email).font(.system(size: 13, design: .rounded)).foregroundStyle(Theme.inkSoft)
                    }
                    Spacer()
                    syncBadge
                }
                HStack(spacing: 10) {
                    Button { Task { await app.pullAndMerge(preferRemote: true) } } label: {
                        Label("Fetch from cloud", systemImage: "icloud.and.arrow.down")
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                    .buttonStyle(SoftButtonStyle(tint: Theme.moss))
                    .frame(maxWidth: .infinity)
                    Button { Task { await app.push(app.makeCloudData()) } } label: {
                        Label("Back up now", systemImage: "icloud.and.arrow.up")
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                    .buttonStyle(SoftButtonStyle(tint: Theme.blue))
                    .frame(maxWidth: .infinity)
                }
                if let last = app.lastSynced {
                    Text("Last synced \(last.formatted(.relative(presentation: .named)))")
                        .font(.system(size: 12, design: .rounded)).foregroundStyle(Theme.inkSoft)
                }
                if case .failed(let message) = app.syncState {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.clay)
                }
                Divider().overlay(Theme.hairline)
                HStack {
                    Button { Task { await app.signOut() } } label: {
                        Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                    .foregroundStyle(Theme.ink)
                    Spacer()
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Text("Delete account")
                    }
                    .foregroundStyle(Theme.clay)
                }
                .font(.system(size: 14, weight: .semibold, design: .rounded))
            }
            .dayCard()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    IconBadge(systemName: "icloud.fill", accent: .blue, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Keep your data safe")
                            .font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                        Text("Back up and sync across phones")
                            .font(.system(size: 13, design: .rounded)).foregroundStyle(Theme.inkSoft)
                    }
                }
                Text("Sign in and Dayforge backs up your habits, spending, drill scores, library and settings, then brings them back on any phone you install it on.")
                    .font(.system(size: 14, design: .rounded)).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Button { showAuth = true } label: { Label("Sign in or create account", systemImage: "person.crop.circle.badge.plus") }
                    .buttonStyle(FilledButtonStyle(tint: Theme.moss))
            }
            .dayCard()
        }
    }

    @ViewBuilder
    private var syncBadge: some View {
        switch app.syncState {
        case .syncing:
            ProgressView()
        case .idle:
            Label("Synced", systemImage: "checkmark.icloud.fill")
                .font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(Theme.moss)
        case .failed:
            Label("Retry", systemImage: "exclamationmark.icloud.fill")
                .font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(Theme.clay)
        case .signedOut:
            EmptyView()
        }
    }

    // MARK: Customise

    private var customizeTheme: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Colours", trailing: "whole app")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(ThemePreset.allCases) { preset in
                    Button {
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        app.profile.theme = preset
                    } label: {
                        ThemeTile(preset: preset, selected: app.profile.theme == preset)
                    }
                    .buttonStyle(PressScaleStyle())
                    .accessibilityLabel("\(preset.title) colours")
                    .accessibilityAddTraits(app.profile.theme == preset ? [.isSelected] : [])
                }
            }
        }
        .dayCard()
    }

    private var customizeToday: some View {
        Button { showCustomizeToday = true } label: {
            HStack(spacing: 12) {
                IconBadge(systemName: "slider.horizontal.3", accent: .moss, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today screen")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text("\(TodaySection.allCases.count - app.profile.hiddenSections.count) of \(TodaySection.allCases.count) cards shown · reorder")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
            }
        }
        .buttonStyle(.plain)
        .dayCard()
        .sheet(isPresented: $showCustomizeToday) {
            CustomizeTodaySheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private var customizeBrainTraining: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Brain training", trailing: "optional")
            Text("Notifications stay off until you turn one on. Dayforge schedules them locally and you can change or stop them here at any time.")
                .font(.system(size: 13, design: .rounded))
                .foregroundStyle(Theme.inkSoft)

            Toggle(isOn: Binding(
                get: { app.dailyTrainingReminderEnabled },
                set: { app.setDailyTrainingReminderEnabled($0) }
            )) {
                Label("Daily reminder", systemImage: "calendar.badge.clock")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.blue)

            if app.dailyTrainingReminderEnabled {
                DatePicker("Reminder time", selection: Binding(
                    get: { app.dailyTrainingReminderTime },
                    set: { app.updateDailyTrainingReminderTime($0) }
                ), displayedComponents: .hourAndMinute)
                .font(.system(size: 14, design: .rounded))
                .tint(Theme.blue)
                .padding(.leading, 28)

                HStack(spacing: 10) {
                    Button {
                        Task {
                            do {
                                try await BrainTrainingNotificationScheduler.sendTest()
                                testReminderSent = true
                            } catch {
                                testReminderSent = false
                            }
                        }
                    } label: {
                        Label("Send a test reminder", systemImage: "bell.badge")
                    }
                    .buttonStyle(SoftButtonStyle(tint: Theme.blue))
                    if testReminderSent {
                        Text("Arrives in 5 s")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.inkSoft)
                            .transition(.opacity)
                    }
                }
                .padding(.leading, 28)
            }

            Toggle(isOn: Binding(
                get: { app.brainTrainingNudgesEnabled },
                set: { app.setBrainTrainingNudgesEnabled($0) }
            )) {
                Label("Random brain-training nudges", systemImage: "sparkles")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.moss)

            Text("Nudges are limited to one per day and arrive at a random daytime time over the next week.")
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(Theme.inkSoft)

            if let error = app.brainTrainingNotificationError {
                Label(error, systemImage: "bell.slash.fill")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.clay)
            }
        }
        .dayCard()
    }

    // MARK: Footer

    private var footer: some View {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return Text("Dayforge \(version) (\(build))")
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }
}

/// One running total on the profile card.
private struct ProfileStat: View {
    var value: Int
    var label: String
    var icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white.opacity(0.85))
            Text("\(value)")
                .font(Theme.number(24))
                .foregroundStyle(.white)
                .contentTransition(.numericText())
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)")
    }
}

/// Email and password sign in / sign up against the Dayforge sync service.
struct AuthSheet: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var creating = false
    @State private var email = ""
    @State private var password = ""
    @State private var name = ""
    @State private var busy = false
    @State private var error: String?

    private var valid: Bool {
        email.contains("@") && email.contains(".") && password.count >= (creating ? 8 : 1)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(creating ? "Create your account" : "Welcome back")
                        .font(Theme.title(28)).foregroundStyle(Theme.ink)
                    ThemeSegmented(selection: $creating, options: [(false, "Sign in"), (true, "Create account")])

                    if creating {
                        field("Name", text: $name, content: .name)
                    }
                    field("Email", text: $email, content: .emailAddress, keyboard: .emailAddress)
                    VStack(alignment: .leading, spacing: 6) {
                        SecureField(creating ? "Password (8+ characters)" : "Password", text: $password)
                            .textContentType(creating ? .newPassword : .password)
                            .font(.system(size: 16, design: .rounded))
                            .padding(.horizontal, 14).padding(.vertical, 14)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
                    }
                    if let error {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(Theme.clay)
                    }
                    Button { submit() } label: {
                        if busy { ProgressView().tint(.white) } else { Text(creating ? "Create account" : "Sign in") }
                    }
                    .buttonStyle(FilledButtonStyle(tint: Theme.moss))
                    .disabled(!valid || busy)
                    .opacity(valid ? 1 : 0.5)
                    Text("Sign in with Apple and Google need extra setup, so they aren't here yet.")
                        .font(.system(size: 12, design: .rounded)).foregroundStyle(Theme.inkSoft)
                }
                .padding(20)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }

    private func field(_ title: String, text: Binding<String>, content: UITextContentType, keyboard: UIKeyboardType = .default) -> some View {
        TextField(title, text: text)
            .textContentType(content)
            .keyboardType(keyboard)
            .textInputAutocapitalization(content == .name ? .words : .never)
            .autocorrectionDisabled()
            .font(.system(size: 16, design: .rounded))
            .padding(.horizontal, 14).padding(.vertical, 14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
    }

    private func submit() {
        busy = true
        error = nil
        Task {
            do {
                if creating {
                    try await app.register(email: email, password: password, name: name)
                } else {
                    try await app.signIn(email: email, password: password)
                }
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
            busy = false
        }
    }
}

/// Scales down the instant a finger lands (feedback on touch-down, not on release) and springs back.
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 1), value: configuration.isPressed)
    }
}

/// A miniature of the theme: its background, a card, text lines, the brand colour and the highlight.
struct ThemeTile: View {
    var preset: ThemePreset
    var selected: Bool

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(preset.paper)
                VStack(alignment: .leading, spacing: 5) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(preset.text).frame(width: 30, height: 5)
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(LinearGradient(colors: [preset.brand, preset.deep], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(height: 22)
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous).fill(preset.surface).frame(height: 14)
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(preset.text.opacity(0.12), lineWidth: 0.5))
                        Circle().fill(preset.highlight).frame(width: 14, height: 14)
                    }
                }
                .padding(9)
            }
            .frame(height: 78)
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(selected ? Theme.ink : Theme.hairline, lineWidth: selected ? 2.5 : 1))
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Theme.onInk, Theme.ink)
                        .padding(6)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            Text(preset.title)
                .font(.system(size: 12, weight: selected ? .bold : .semibold, design: .rounded))
                .foregroundStyle(selected ? Theme.ink : Theme.inkSoft)
        }
        .animation(.spring(response: 0.3, dampingFraction: 1), value: selected)
    }
}
