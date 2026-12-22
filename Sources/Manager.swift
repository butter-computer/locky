import SwiftUI

struct AppGlyph: View {
    let kind: WidgetKind
    var body: some View {
        Group {
            if let icon = kind.appIcon {
                Image(nsImage: icon).resizable().scaledToFit().frame(width: 32, height: 32)
            } else {
                Image(systemName: kind.symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(kind.accent)
                    .frame(width: 32, height: 32)
                    .background(Color(hex: 0x181a21).overlay(kind.accent.opacity(0.10)))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }
        }.accessibilityHidden(true)
    }
}

private struct WidgetLabel: View {
    let kind: WidgetKind
    let subtitle: String
    var hidden = false
    var body: some View {
        HStack(spacing: 10) {
            AppGlyph(kind: kind).saturation(hidden ? 0.15 : 1).opacity(hidden ? 0.7 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title).fontWeight(.medium)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }.lineLimit(1)
            Spacer(minLength: 0)
        }.contentShape(Rectangle())
    }
}

private struct PinnedRow: View {
    @ObservedObject var settings: WidgetSettings
    let tile: Tile
    let reading: Reading
    let edit: () -> Void
    @State private var hovered = false

    private var subtitle: String {
        if !tile.kind.available { return "Widget file unavailable" }
        if !tile.shown { return "Hidden" }
        if reading.value == "…" { return "Updating…" }
        if reading.caption == tile.kind.title { return reading.value }
        return "\(reading.value) \(reading.caption)"
    }
    var body: some View {
        HStack(spacing: 10) {
            Button {
                settings.selected = tile.kind
                edit()
            } label: {
                HStack(spacing: 4) {
                    WidgetLabel(kind: tile.kind, subtitle: subtitle, hidden: !tile.shown)
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                        .opacity(hovered ? 1 : 0).accessibilityHidden(true)
                }.frame(height: 48).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Edit " + tile.kind.title)
                .onHover { hovered = $0 }
            Toggle(tile.kind.title, isOn: Binding(get: { tile.shown }, set: { _ in settings.toggle(tile.kind) }))
                .toggleStyle(.switch).controlSize(.small).labelsHidden()
        }
        .padding(.horizontal, 12).frame(height: 50)
        .background(.primary.opacity(hovered ? 0.055 : 0))
    }
}

enum CatalogFilter: Hashable {
    case all
    case section(SectionKind)

    static let sections: [SectionKind] = [.mac, .custom, .github, .time]

    func widgets(matching search: String = "") -> [WidgetKind] {
        let library = WidgetLibrary.current
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let installed = library.widgets.keys.sorted().map(WidgetKind.custom)
        let candidates: [WidgetKind]
        switch self {
        case .all:
            candidates = WidgetKind.allCases + installed
        case .section(.custom):
            candidates = installed
        case .section(let section):
            candidates = WidgetKind.allCases.filter { $0.section == section }
        }
        guard !query.isEmpty else { return candidates }
        return candidates.filter { kind in
            "\(kind.title) \(kind.section.rawValue) \(kind.info)".localizedCaseInsensitiveContains(query)
        }
    }
}

struct Catalog: View {
    @ObservedObject var settings: WidgetSettings
    @State private var search = ""
    @State private var category: CatalogFilter

    init(settings: WidgetSettings, initialCategory: CatalogFilter = .all) {
        self.settings = settings
        _category = State(initialValue: initialCategory)
    }

    var body: some View {
        let full = settings.design.tiles.count >= 10
        let library = WidgetLibrary.current
        let results = category.widgets(matching: search)
        let total = WidgetKind.allCases.count + library.widgets.count
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField(category == .all ? "Search \(total) widgets" : "Search widgets", text: $search)
                    .textFieldStyle(.roundedBorder)
                Picker("Category", selection: $category) {
                    Text("All").tag(CatalogFilter.all)
                    ForEach(CatalogFilter.sections, id: \.self) {
                        Text($0.rawValue).tag(CatalogFilter.section($0))
                    }
                }.labelsHidden().frame(width: 94)
            }
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(results) { kind in
                        let pinned = settings.design.tile(kind) != nil
                        HStack(spacing: 10) {
                            WidgetLabel(kind: kind, subtitle: kind.info)
                            Button {
                                settings.pin(kind)
                            } label: {
                                Image(systemName: pinned ? "pin.fill" : "plus.circle")
                                    .font(.system(size: 16, weight: .medium))
                                    .frame(width: 28, height: 32).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(pinned ? Color.accentColor : Color.primary)
                            .disabled(!pinned && full)
                            .accessibilityLabel((pinned ? "Unpin " : "Pin ") + kind.title)
                            .help(pinned ? "Unpin" : full ? "Unpin a widget first" : "Pin to lock screen")
                        }.padding(.horizontal, 12).frame(height: 50)
                            .overlay(alignment: .bottom) {
                                if kind != results.last { Divider().padding(.leading, 54) }
                            }
                    }
                }
            }
            .overlay {
                if results.isEmpty {
                    VStack(spacing: 10) {
                        if category == .section(.custom) && library.widgets.isEmpty {
                            Text("No custom widgets yet").font(.headline)
                            Text("Copy the Agent prompt from Witty’s menu to create one.")
                                .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                                .padding(.horizontal)
                        } else {
                            Text("No matching widgets").font(.headline)
                        }
                        Button("Clear filters") {
                            search = ""
                            category = .all
                        }
                    }
                }
            }
            .background(.primary.opacity(0.045)).clipShape(RoundedRectangle(cornerRadius: 12))
            if let problem = library.errors.first, category == .section(.custom) {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .lineLimit(2).font(.subheadline).foregroundStyle(.orange).frame(height: 30).help(problem)
            } else {
                Text(
                    full
                        ? "All 10 slots are full. Unpin a widget to add another."
                        : "Anyone can see the widgets you show on your lock screen."
                )
                .font(.subheadline).foregroundStyle(.secondary).frame(height: 30, alignment: .topLeading)
            }
        }
    }
}

struct Manager: View {
    @ObservedObject var settings: WidgetSettings
    @ObservedObject var feed: Feed
    let preview: () -> Void
    let edit: () -> Void
    let quit: () -> Void
    let checkUpdates: () -> Void
    var pasteboard: NSPasteboard = .general

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    static let navigationDuration: TimeInterval = 0.26

    private func switchList() {
        settings.catalog.toggle()
        settings.onMenuResize?()
    }

    private func pageTransition(catalogue: Bool) -> AnyTransition {
        guard settings.motion && !reduceMotion else { return .identity }
        // Each page enters and exits on the same side, including when a click reverses the transition.
        let side: CGFloat = catalogue ? 1 : -1
        let delay = 0.035
        return .asymmetric(
            insertion: .offset(x: 26 * side).combined(with: .opacity)
                .animation(
                    .timingCurve(0.22, 0.88, 0.36, 1, duration: Self.navigationDuration - delay).delay(delay)),
            removal: .offset(x: 12 * side).combined(with: .opacity)
                .animation(.easeOut(duration: 0.135)))
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                Text(settings.catalog ? "Widget Catalogue" : "Witty")
                    .font(.system(size: 17, weight: .semibold))
                    .id(settings.catalog)
                    .transition(pageTransition(catalogue: settings.catalog))
                Spacer()
                if !settings.catalog && !settings.design.tiles.isEmpty {
                    Button("View Catalogue", action: switchList)
                        .transition(pageTransition(catalogue: false))
                }
                Menu {
                    Button(settings.unavailable ? "Retry Preview" : "Try Widgets for 10 Seconds", action: preview)
                        .disabled(settings.design.shown.isEmpty).keyboardShortcut("p")
                    Button("Refresh Data") { feed.refresh(settings.design, force: true) }
                    Divider()
                    Button("Custom Widget Guide") {
                        if let guide = WidgetCommand.guide { NSWorkspace.shared.open(guide) }
                    }.disabled(WidgetCommand.guide == nil)
                    Button("Open Widgets Folder") {
                        do {
                            try WidgetLibrary.user.ensureFolder()
                            NSWorkspace.shared.open(WidgetLibrary.user.folder)
                        } catch { NSAlert(error: error).runModal() }
                    }
                    Divider()
                    Button("Check for Updates…", action: checkUpdates)
                    Button("Quit Witty", action: quit).keyboardShortcut("q")
                } label: {
                    Image(systemName: "ellipsis.circle").font(.system(size: 17))
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel("More options").help("Preview, refresh, widget guide and more")
            }.frame(height: 24)
            // Keep the header anchored as AppKit resizes the popover beneath it.
            ZStack(alignment: .top) {
                page.id(settings.catalog).transition(pageTransition(catalogue: settings.catalog))
            }
        }
        .padding(16).frame(width: 348).fixedSize(horizontal: false, vertical: true)
        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
    }

    private var page: some View {
        let d = settings.design
        let maxHeight = max(150, (NSScreen.screens.first?.visibleFrame.height ?? 800) - 190)
        return VStack(spacing: 14) {
            if settings.catalog {
                Catalog(settings: settings).frame(height: min(476, maxHeight))
            } else if d.tiles.isEmpty {
                VStack(spacing: 10) {
                    Text(settings.recoveryNeeded ? "Saved layout couldn’t be read" : "No widgets pinned").font(
                        .headline)
                    if settings.recoveryNeeded {
                        Text("A backup was saved. Choose widgets to start again.")
                            .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    Button("View Catalogue", action: switchList)
                }.frame(maxWidth: .infinity).frame(height: 112)
            } else {
                TimelineView(.everyMinute) { tick in
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(d.tiles) { t in
                                PinnedRow(
                                    settings: settings, tile: t,
                                    reading: Reading.read(t.kind, at: tick.date, design: d, data: feed.values),
                                    edit: edit
                                )
                                .overlay(alignment: .bottom) {
                                    if t.id != d.tiles.last?.id { Divider().padding(.leading, 54) }
                                }
                            }
                        }
                    }
                    .frame(height: min(maxHeight, CGFloat(d.tiles.count) * 50))
                    .background(.primary.opacity(0.045)).clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            if settings.unavailable {
                Text("Lock screen unavailable. Retry from the … menu.").font(.callout).foregroundStyle(.secondary)
            }
            if settings.catalog {
                Button(action: switchList) {
                    Label("Back", systemImage: "chevron.left")
                        .fontWeight(.medium).frame(maxWidth: .infinity).frame(height: 24)
                        .contentShape(Rectangle())
                }
                .keyboardShortcut("[")
                .help("Return to Witty")
            } else {
                HStack(spacing: 10) {
                    Button {
                        settings.selected = nil
                        edit()
                    } label: {
                        Label("Edit Layout", systemImage: "rectangle.3.group")
                            .fontWeight(.medium).frame(maxWidth: .infinity).frame(height: 24)
                    }
                    .buttonStyle(.borderedProminent).keyboardShortcut("e")
                    AgentButton(board: pasteboard, motion: settings.motion)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
