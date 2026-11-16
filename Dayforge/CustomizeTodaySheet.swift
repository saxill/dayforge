import SwiftUI

/// Choose which cards Today shows and in what order. Drag a card by its handle; it lifts, the others
/// slide out of the way, and it settles where you let go. Hidden cards wait below, one tap from coming back.
struct CustomizeTodaySheet: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    private let rowHeight: CGFloat = 76
    private let gap: CGFloat = 10
    private var step: CGFloat { rowHeight + gap }

    /// The order while a drag is in progress; nil otherwise.
    @State private var working: [TodaySection]?
    @State private var dragging: TodaySection?
    @State private var startIndex = 0
    @State private var translation: CGFloat = 0

    private var shown: [TodaySection] { working ?? app.profile.orderedSections.filter { app.profile.shows($0) } }
    private var hidden: [TodaySection] { app.profile.orderedSections.filter { !app.profile.shows($0) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    sectionLabel("On Today", count: shown.count)
                    reorderableList
                    Text("Hold the handle and drag to reorder. Your greeting always stays on top.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                    if !hidden.isEmpty {
                        sectionLabel("Hidden", count: hidden.count)
                        VStack(spacing: gap) {
                            ForEach(hidden) { section in
                                card(section, showing: false)
                                    .frame(height: rowHeight)
                            }
                        }
                    }
                    Button {
                        withAnimation(.snappy) {
                            app.profile.hiddenSections = []
                            app.profile.sectionOrder = TodaySection.allCases
                        }
                    } label: {
                        Label("Reset to default", systemImage: "arrow.counterclockwise")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SoftButtonStyle(tint: Theme.clay))
                    .padding(.top, 6)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .animation(.snappy, value: app.profile.hiddenSections)
            }
            .scrollDisabled(dragging != nil)
            .background(Theme.background.ignoresSafeArea())
            .sensoryFeedback(.selection, trigger: working)
            .sensoryFeedback(.impact(weight: .light), trigger: app.profile.hiddenSections)
            .sensoryFeedback(.impact(weight: .medium), trigger: dragging)
            .navigationTitle("Customize Today")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
    }

    // MARK: Reorderable list

    private var reorderableList: some View {
        let items = shown
        return VStack(spacing: gap) {
            if items.isEmpty {
                Text("Nothing here yet. Add a card from below.")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: rowHeight)
                    .background(Theme.card.opacity(0.6), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            ForEach(items) { section in
                let lifted = dragging == section
                card(section, showing: true)
                    .frame(height: rowHeight)
                    .scaleEffect(lifted ? 1.03 : 1)
                    .shadow(color: Theme.shadow.opacity(lifted ? 0.28 : 0), radius: lifted ? 18 : 0, y: lifted ? 10 : 0)
                    .offset(y: lifted ? translation - CGFloat((items.firstIndex(of: section) ?? 0) - startIndex) * step : 0)
                    .zIndex(lifted ? 1 : 0)
                    .animation(lifted ? nil : .snappy(duration: 0.22), value: items)
                    .overlay(alignment: .trailing) {
                        handle(for: section)
                    }
            }
        }
    }

    private func handle(for section: TodaySection) -> some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Theme.inkSoft)
            .frame(width: 56, height: rowHeight)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { value in
                        if dragging == nil {
                            let current = app.profile.orderedSections.filter { app.profile.shows($0) }
                            working = current
                            startIndex = current.firstIndex(of: section) ?? 0
                            dragging = section
                        }
                        guard dragging == section, var order = working else { return }
                        translation = value.translation.height
                        let from = order.firstIndex(of: section) ?? startIndex
                        let target = min(max(startIndex + Int((translation / step).rounded()), 0), order.count - 1)
                        if target != from {
                            order.move(fromOffsets: IndexSet(integer: from), toOffset: target > from ? target + 1 : target)
                            working = order
                        }
                    }
                    .onEnded { _ in
                        if let order = working { app.profile.sectionOrder = order + hidden }
                        withAnimation(.snappy(duration: 0.22)) {
                            dragging = nil
                            translation = 0
                        }
                        working = nil
                    }
            )
            .accessibilityLabel("Reorder \(section.title)")
            .accessibilityAdjustableAction { direction in
                var order = shown
                guard let i = order.firstIndex(of: section) else { return }
                let j = direction == .increment ? i - 1 : i + 1
                guard order.indices.contains(j) else { return }
                order.swapAt(i, j)
                app.profile.sectionOrder = order + hidden
            }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Theme.moss.opacity(0.14)).frame(width: 48, height: 48)
                Image(systemName: "rectangle.3.group.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.moss)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Make Today yours")
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                Text("\(shown.count) of \(TodaySection.allCases.count) cards showing")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer()
        }
    }

    private func sectionLabel(_ title: String, count: Int) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(count)")
        }
        .font(.system(size: 13, weight: .bold, design: .rounded))
        .foregroundStyle(Theme.inkSoft)
    }

    private func card(_ section: TodaySection, showing: Bool) -> some View {
        HStack(spacing: 12) {
            IconBadge(systemName: section.icon, accent: showing ? .moss : .blue, size: 40)
                .opacity(showing ? 1 : 0.6)
            VStack(alignment: .leading, spacing: 3) {
                Text(section.title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(showing ? Theme.ink : Theme.inkSoft)
                Text(section.blurb)
                    .font(.system(size: 12, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button {
                withAnimation(.snappy) { set(section, shown: !showing) }
            } label: {
                Image(systemName: showing ? "minus.circle.fill" : "plus.circle.fill")
                    .font(.system(size: 26))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(showing ? Theme.clay : Theme.moss)
            }
            .buttonStyle(.plain)
            .padding(.trailing, showing ? 44 : 0)
            .accessibilityLabel(showing ? "Hide \(section.title)" : "Show \(section.title)")
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .frame(height: rowHeight)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
    }

    /// A card you bring back goes to the end of the visible list.
    private func set(_ section: TodaySection, shown on: Bool) {
        let visible = app.profile.orderedSections.filter { app.profile.shows($0) }
        let hiddenNow = app.profile.orderedSections.filter { !app.profile.shows($0) }
        if on {
            app.profile.hiddenSections.remove(section)
            app.profile.sectionOrder = visible + [section] + hiddenNow.filter { $0 != section }
        } else {
            app.profile.hiddenSections.insert(section)
            app.profile.sectionOrder = visible.filter { $0 != section } + hiddenNow + [section]
        }
    }
}
