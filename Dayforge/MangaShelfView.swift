import SwiftUI
import UniformTypeIdentifiers

/// Discover > Manga Shelf: a library, an updates feed and a browse grid, with a reader behind them.
struct MangaShelfView: View {
    @EnvironmentObject private var app: AppState
    var openManga: (Manga) -> Void

    private enum ShelfTab: String, CaseIterable, Identifiable {
        case library = "Library"
        case updates = "Updates"
        case sources = "Sources"
        var id: String { rawValue }
    }

    @State private var tab: ShelfTab = .library
    @Namespace private var tabNamespace
    @State private var filter: LibraryStatus?
    @State private var showImporter = false
    @State private var showFilePicker = false
    @State private var searchText = ""
    @State private var browser: BrowserTarget?
    @State private var parsedBackup: ParsedBackup?
    @State private var importError: String?
    #if DEBUG
    @State private var didDebugImport = false
    #endif

    private let threeColumns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    private let twoColumns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            shelfTabs
            switch tab {
            case .library: library
            case .updates: updates
            case .sources: sources
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 1), value: tab)
        .animation(.spring(response: 0.35, dampingFraction: 1), value: filter)
        #if DEBUG
        .onAppear {
            // Test hook: launch with `-debugImportPath /path/to/backup.json` to open the import preview directly.
            guard !didDebugImport, let path = UserDefaults.standard.string(forKey: "debugImportPath") else { return }
            didDebugImport = true
            let url = URL(fileURLWithPath: path)
            if let data = try? Data(contentsOf: url) {
                do { parsedBackup = try BackupParser.parse(data, fileName: url.lastPathComponent) } catch { importError = error.localizedDescription }
            }
        }
        #endif
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            handleImport(result)
        }
        .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [.pdf, .cbz], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first, let made = app.addLocalFile(from: url, to: nil) {
                openManga(made)
            }
        }
        .fullScreenCover(item: $browser) { target in
            WebBrowserView(start: target.url, seriesID: target.seriesID)
        }
        .sheet(item: $parsedBackup) { backup in
            ImportBackupSheet(backup: backup)
                .presentationDragIndicator(.visible)
                .themedSheet()
        }
        .alert("Couldn't import", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure:
            importError = BackupError.unreadable.localizedDescription
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                importError = BackupError.unreadable.localizedDescription
                return
            }
            do {
                parsedBackup = try BackupParser.parse(data, fileName: url.lastPathComponent)
            } catch {
                importError = error.localizedDescription
            }
        }
    }

    /// Pages come from the source site or your own files, so "read" opens the series' details.
    private func read(_ manga: Manga, chapter: Double) {
        if let target = app.sourceLink(for: manga.id) ?? manga.pageURL.flatMap(URL.init(string:)) {
            browser = BrowserTarget(url: target, seriesID: manga.id)
        } else {
            openManga(manga)
        }
    }

    // MARK: Tabs

    private var shelfTabs: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(ShelfTab.allCases) { item in
                    let selected = tab == item
                    Button {
                        guard !selected else { return }
                        UISelectionFeedbackGenerator().selectionChanged()
                        withAnimation(.spring(response: 0.32, dampingFraction: 1)) { tab = item }
                    } label: {
                        HStack(spacing: 5) {
                            Text(item.rawValue)
                            if item == .updates, !app.updates.isEmpty {
                                Text("\(app.updates.count)")
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Theme.readable(on: Theme.clay))
                                    .padding(.horizontal, 6).padding(.vertical, 1.5)
                                    .background(Theme.clay, in: Capsule())
                            }
                        }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(selected ? Theme.onInk : Theme.inkSoft)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background {
                            if selected { Capsule().fill(Theme.ink).matchedGeometryEffect(id: "shelfPill", in: tabNamespace) }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item == .updates && !app.updates.isEmpty ? "Updates, \(app.updates.count) new" : item.rawValue)
                    .accessibilityAddTraits(selected ? [.isSelected] : [])
                }
            }
            .padding(4)
            .background(Theme.ink.opacity(0.07), in: Capsule())

            Menu {
                Button { showFilePicker = true } label: { Label("Add a PDF or CBZ", systemImage: "doc.badge.plus") }
                Button { showImporter = true } label: { Label("Import MangaPin backup", systemImage: "square.and.arrow.down") }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.onInk)
                    .frame(width: 44, height: 44)
                    .background(Theme.ink, in: Circle())
            }
            .accessibilityLabel("Add to shelf")
            .accessibilityHint("Add your own file or import a MangaPin backup")
        }
    }

    // MARK: Library

    @ViewBuilder
    private var library: some View {
        if app.libraryManga.isEmpty {
            VStack(spacing: 14) {
                EmptyStateView(icon: "books.vertical", title: "Your library is empty",
                               message: "Import a MangaPin backup or add your own PDF or CBZ and it shows up here with its progress.")
                Button("Import MangaPin backup") { showImporter = true }
                    .buttonStyle(FilledButtonStyle(tint: Theme.clay))
                Button("Add my own file") { showFilePicker = true }
                    .buttonStyle(SoftButtonStyle(tint: Theme.moss))
            }
            .dayCard()
        } else {
            VStack(alignment: .leading, spacing: 22) {
                if !app.continueReading.isEmpty {
                    continueRow
                }
                filterChips
                libraryGrid
            }
        }
    }

    private var continueRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Continue reading", trailing: "\(app.continueReading.count) in progress")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(app.continueReading) { manga in
                        ContinueCard(manga: manga,
                                     chapter: app.nextChapter(manga),
                                     progress: app.readProgress(manga),
                                     resume: { read(manga, chapter: app.nextChapter(manga)) })
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "All", count: app.libraryManga.count, selected: filter == nil) { filter = nil }
                ForEach(LibraryStatus.allCases) { status in
                    FilterChip(title: status.title, count: app.libraryManga(filter: status).count,
                               selected: filter == status) { filter = status }
                }
            }
        }
    }

    @ViewBuilder
    private var libraryGrid: some View {
        let items = app.libraryManga(filter: filter)
        if items.isEmpty {
            EmptyStateView(icon: filter?.icon ?? "tray", title: "Nothing in \(filter?.title ?? "your library")",
                           message: "Change a series' status from its details to move it here.")
                .dayCard()
        } else {
            LazyVGrid(columns: threeColumns, spacing: 16) {
                ForEach(items) { manga in
                    LibraryTile(manga: manga, status: app.status(of: manga), unread: app.unread(manga),
                                open: { read(manga, chapter: app.nextChapter(manga)) })
                        .contextMenu {
                            Button { openManga(manga) } label: {
                                Label("Details and progress", systemImage: "slider.horizontal.3")
                            }
                            Button { read(manga, chapter: app.nextChapter(manga)) } label: {
                                Label("Continue reading", systemImage: "book.fill")
                            }
                            ForEach(LibraryStatus.allCases) { status in
                                Button { app.setStatus(manga, status) } label: {
                                    Label(status.title, systemImage: status.icon)
                                }
                            }
                            Button(role: .destructive) { withAnimation { app.setStatus(manga, nil) } } label: {
                                Label("Remove from library", systemImage: "trash")
                            }
                        }
                }
            }
        }
    }

    // MARK: Updates

    @ViewBuilder
    private var updates: some View {
        let items = app.updates
        if items.isEmpty {
            EmptyStateView(icon: "checkmark.circle", title: "You're all caught up",
                           message: "New chapters from the series in your library will appear here.")
                .dayCard()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionHeader(title: "New chapters", trailing: "\(items.count)")
                }
                ForEach(items) { update in
                    if let manga = app.mangaByID(update.mangaID) {
                        UpdateRow(manga: manga, update: update,
                                  read: { withAnimation(.spring(response: 0.35, dampingFraction: 1)) { app.markRead(manga, chapter: update.chapter) } },
                                  open: { openManga(manga) })
                    }
                }
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 1)) { app.markAllUpdatesRead() }
                } label: {
                    Label("Mark all as read", systemImage: "checkmark.circle")
                }
                .buttonStyle(SoftButtonStyle(tint: Theme.moss))
                .accessibilityHint("Clears every update")
            }
        }
    }

    // MARK: Browse

    private var sources: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Where to read", trailing: "opens in the app")
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.inkSoft)
                TextField("Search a title or paste any site", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { if let url = browserURL(from: searchText) { browser = BrowserTarget(url: url) } }
                    .accessibilityLabel("Search a title or enter any site")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.card, in: Capsule())
            .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))

            ForEach(MangaSource.all) { source in
                Button { browser = BrowserTarget(url: source.searchURL(searchText)) } label: {
                    HStack(spacing: 12) {
                        IconBadge(systemName: source.icon, accent: source.accent, size: 46)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(source.name)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.ink)
                            Text(source.tagline)
                                .font(.system(size: 12, design: .rounded))
                                .foregroundStyle(Theme.inkSoft)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.inkSoft)
                    }
                    .dayCard(padding: 14)
                }
                .accessibilityLabel(searchText.isEmpty ? "Open \(source.name)" : "Search \(source.name) for \(searchText)")
                .buttonStyle(PressScaleStyle())
                .accessibilityHint("Opens inside Dayforge")
            }

            Button { showFilePicker = true } label: { Label("Read my own PDF or CBZ", systemImage: "doc.badge.plus") }
                .buttonStyle(FilledButtonStyle(tint: Theme.moss))
                .accessibilityHint("Pick a file from the Files app")
        }
    }
}

// MARK: Pieces

struct FilterChip: View {
    var title: String
    var count: Int
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button {
            if !selected { UISelectionFeedbackGenerator().selectionChanged() }
            action()
        } label: {
            HStack(spacing: 6) {
                Text(title)
                Text("\(count)").opacity(0.6).monospacedDigit()
            }
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(selected ? Theme.onInk : Theme.inkSoft)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(selected ? Theme.ink : Theme.ink.opacity(0.07), in: Capsule())
            .animation(.spring(response: 0.3, dampingFraction: 1), value: selected)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel("\(title), \(count) series")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

struct LibraryTile: View {
    var manga: Manga
    var status: LibraryStatus?
    var unread: Int
    var open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    MangaCover(manga: manga, titleSize: 12)
                        .aspectRatio(0.68, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 4)
                    if unread > 0 {
                        Text("\(unread)")
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.readable(on: Theme.clay))
                            .frame(minWidth: 24, minHeight: 24)
                            .background(Theme.clay, in: Capsule())
                            .padding(6)
                    }
                }
                if let status {
                    Label(status.title, systemImage: status.icon)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(status.accent.color)
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel("\(manga.title), \(status?.title ?? "saved"), \(unread) unread chapters")
        .accessibilityHint("Opens where you left off, or the details if it's new. Long press for more options.")
    }
}

struct ContinueCard: View {
    var manga: Manga
    var chapter: Double
    var progress: Double
    var resume: () -> Void

    var body: some View {
        Button(action: resume) {
            HStack(spacing: 12) {
                MangaCover(manga: manga, titleSize: 10)
                    .frame(width: 68, height: 98)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 3)
                VStack(alignment: .leading, spacing: 6) {
                    Text(manga.title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text("Next: chapter \(chapterText(chapter))")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                    ProgressBar(progress: progress, tint: Theme.clay, height: 6)
                        .frame(width: 120)
                    Label("Resume", systemImage: "play.fill")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.clay)
                }
            }
            .frame(width: 250, alignment: .leading)
            .dayCard(padding: 12)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel("Continue \(manga.title), chapter \(chapterText(chapter))")
        .accessibilityValue("\(Int(progress * 100)) percent read")
    }
}

struct UpdateRow: View {
    var manga: Manga
    var update: ChapterUpdate
    var read: () -> Void
    var open: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                MangaCover(manga: manga, titleSize: 9)
                    .frame(width: 54, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Open \(manga.title)")

            VStack(alignment: .leading, spacing: 3) {
                Text(manga.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Text("Ch. \(chapterText(update.chapter)) · \(update.title)")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
                Text(updatedText)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.clay)
            }
            Spacer(minLength: 0)
            Button(manga.isImported ? "Mark read" : "Read", action: read)
                .buttonStyle(SoftButtonStyle(tint: Theme.clay))
                .accessibilityLabel("\(manga.isImported ? "Mark" : "Read") chapter \(chapterText(update.chapter)) of \(manga.title)\(manga.isImported ? " as read" : "")")
        }
        .dayCard(padding: 12)
    }
}

extension UpdateRow {
    /// "3d ago" from the real update time when the backup has one, else the hours figure.
    var updatedText: String {
        if let date = update.date {
            return RelativeDateTimeFormatter().localizedString(for: date, relativeTo: Date())
        }
        return "\(update.hoursAgo)h ago"
    }
}
