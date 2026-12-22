import SwiftUI

struct Editor: View {
    @ObservedObject var settings: WidgetSettings
    @ObservedObject var feed: Feed
    let screen: CGSize
    let done: () -> Void
    @State private var showGrid = true
    @State private var catalog = false
    @State private var testingClicks = false
    @State private var manage = false

    private var toolbar: some View {
        HStack(spacing: 12) {
            Text("Lock screen").font(.system(size: 17, weight: .semibold))
            Spacer()
            Button {
                settings.undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }.disabled(settings.history.isEmpty).help("Undo last change").accessibilityLabel("Undo")
            Toggle(isOn: $showGrid) { Label("Grid", systemImage: "grid") }
                .toggleStyle(.button).disabled(testingClicks)
            Button("Reset Layout") { settings.arrange() }
                .disabled(settings.design.tiles.isEmpty)
                .help("Restore all pinned widgets to the default wide size in centered rows")
            Divider().frame(height: 18)
            Toggle(isOn: $testingClicks) { Label("Try clicks", systemImage: "hand.tap") }
                .toggleStyle(.button).disabled(!settings.clicks || settings.design.shown.isEmpty)
                .onChange(of: settings.clicks) { _, on in if !on { testingClicks = false } }
                .onChange(of: settings.design.shown.isEmpty) { _, empty in if empty { testingClicks = false } }
            Button("Done", action: done).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
        }.padding(.horizontal, 20).frame(height: 56)
    }

    private var stage: some View {
        VStack(spacing: 12) {
            GeometryReader { proxy in
                let scale = min(proxy.size.width / screen.width, proxy.size.height / screen.height)
                LayoutCanvas(
                    settings: settings, feed: feed, grid: showGrid && !testingClicks, trying: testingClicks
                )
                .frame(width: screen.width * scale, height: screen.height * scale)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
            HStack {
                if settings.design.tiles.isEmpty {
                    Text("Click Add Widgets in the sidebar to get started.")
                } else if settings.design.shown.isEmpty {
                    Text("Open Manage Widgets to show a hidden widget.")
                } else if testingClicks {
                    Label("Click a widget to try its action.", systemImage: "hand.tap")
                } else {
                    Label(
                        "Drag to move. Use the corner handle to resize.",
                        systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                }
                Spacer()
                Label("Saved automatically", systemImage: "checkmark.circle")
            }.foregroundStyle(.secondary).font(.callout).frame(height: 20)
        }.padding(20).background(Color(hex: 0x141519))
    }

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let kind = settings.selected, let tile = settings.design.tile(kind) {
                    Button {
                        settings.selected = nil
                    } label: {
                        Label("Layout settings", systemImage: "chevron.left").font(.body.weight(.medium))
                    }.buttonStyle(.link)
                    Divider()
                    TileInspector(settings: settings, feed: feed, tile: tile)
                } else {
                    Controls(settings: settings, feed: feed)
                    WidgetManagement(settings: settings, expanded: $manage) { catalog = true }
                        .padding(.vertical, 4)
                    Appearance(settings: settings, feed: feed)
                }
            }.padding(20)
        }.id(settings.selected).frame(width: 292).background(Color(hex: 0x222327))
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            HStack(spacing: 0) {
                stage
                Divider()
                sidebar
            }
        }
        .background(Color(hex: 0x1d1e22))
        .environment(\.colorScheme, .dark)
        .onChange(of: settings.showWallpaper) { _, show in
            if show { feed.refreshWallpaper(force: true) }
        }
        .onChange(of: settings.design.tint) { _, tint in
            if tint == .wallpaper { feed.refreshWallpaper() }
        }
        .sheet(isPresented: $catalog) {
            VStack(spacing: 14) {
                HStack {
                    Text("Widget Catalogue").font(.title2.bold())
                    Spacer()
                    Text("\(settings.design.tiles.count) of 10 pinned").foregroundStyle(.secondary)
                    Button("Done") { catalog = false }.keyboardShortcut(.defaultAction)
                }
                Catalog(settings: settings)
            }.padding(20).frame(width: 414, height: 540)
        }
    }
}

private let sampleBackdrop = LinearGradient(
    colors: [Color(hex: 0x434750), Color(hex: 0x15191f)], startPoint: .topLeading, endPoint: .bottomTrailing)

struct TileInspector: View {
    @ObservedObject var settings: WidgetSettings
    @ObservedObject var feed: Feed
    let tile: Tile
    private func binding<T>(_ key: WritableKeyPath<Tile, T>) -> Binding<T> {
        Binding(
            get: { tile[keyPath: key] },
            set: { new in
                var t = settings.design.tile(tile.id) ?? tile
                t[keyPath: key] = new
                settings.update(t)
            })
    }
    private func cityPicker(_ key: WritableKeyPath<Design, City>) -> some View {
        Picker("City", selection: settings.bind(key)) {
            ForEach(City.allCases.sorted { $0.rawValue < $1.rawValue }) { Text($0.rawValue).tag($0) }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                AppGlyph(kind: tile.kind)
                Text(tile.kind.title).font(.system(size: 15, weight: .semibold))
                Spacer()
                Toggle("Visible", isOn: binding(\.shown)).labelsHidden().toggleStyle(.switch).controlSize(.small)
                    .help("Show on the lock screen")
            }
            TimelineView(.everyMinute) { tick in
                WidgetFace(
                    tile: tile, design: settings.design,
                    reading: Reading.read(tile.kind, at: tick.date, design: settings.design, data: feed.values),
                    date: tick.date, wallpaper: feed.wallpaper.color, webMotion: settings.editorMotion
                )
                .frame(width: 192, height: tile.stacked ? 162 : 82)
                .frame(maxWidth: .infinity).frame(height: 194)
                .background(sampleBackdrop, in: RoundedRectangle(cornerRadius: 12))
            }
            HStack {
                Text("Layout")
                Spacer()
                Picker("Layout", selection: binding(\.stacked)) {
                    Text("Wide").tag(false)
                    Text("Stacked").tag(true)
                }.pickerStyle(.segmented).labelsHidden()
            }
            HStack {
                Text("Size")
                Slider(
                    value: Binding(get: { Double(tile.width) }, set: { binding(\.width).wrappedValue = Int($0) }),
                    in: 11...26, step: 1
                ).accessibilityLabel("Widget size")
                Text("\(tile.width)").monospacedDigit().frame(width: 20)
            }
            if tile.kind.webWidget == nil {
                HStack {
                    Text("Style")
                    Spacer()
                    Picker("Style", selection: binding(\.theme)) {
                        Text("Layout theme (\(settings.design.theme.title))").tag(nil as Theme?)
                        ForEach(Theme.allCases) { Text($0.title).tag(Optional($0)) }
                    }.labelsHidden()
                }
            }
            switch tile.kind {
            case .custom(let id):
                if let web = tile.kind.webWidget {
                    Text("Custom interface").font(.headline)
                    ForEach(web.sources ?? [], id: \.name) { source in
                        Label(URL(string: source.url)?.host ?? source.name, systemImage: "network")
                            .font(.callout).lineLimit(1).help(source.url)
                    }
                }
                Text(
                    tile.kind.available
                        ? "Custom widget · " + id
                        : "Restore " + id + ".json in the widgets folder to show this pin again."
                )
                .font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
            case .clock: cityPicker(\.zone)
            case .weather:
                cityPicker(\.city)
                Link("Weather data by Open-Meteo", destination: URL(string: "https://open-meteo.com/")!).font(
                    .caption)
            case .note:
                TextField("Public memo", text: settings.bind(\.note)).textFieldStyle(.roundedBorder)
                Text("Anyone can read this while locked.").font(.caption).foregroundStyle(.secondary)
            case .countdown:
                TextField("Event name", text: settings.bind(\.event)).textFieldStyle(.roundedBorder)
                DatePicker("Date", selection: settings.bind(\.target), displayedComponents: .date)
            case .focus:
                TimelineView(.everyMinute) { tick in
                    let running = (settings.design.focusEnd ?? .distantPast) > tick.date
                    Button(running ? "Stop timer" : "Start 25 minutes") {
                        settings.toggleFocus()
                    }
                }
            case .music:
                Text("Shows the song title after the next playback change.").font(.caption).foregroundStyle(
                    .secondary)
            default:
                if tile.kind.section == .github {
                    Text("Uses the signed-in GitHub CLI. Counts only.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Divider()
            HStack {
                if let app = tile.kind.applicationURL {
                    Button(tile.kind == .music ? "Open Spotify" : "Open app") {
                        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
                    }
                } else if let url = tile.kind.githubPage {
                    Link("Open GitHub", destination: url)
                }
                Spacer()
                Button(role: .destructive) {
                    settings.remove(tile.id)
                } label: {
                    Label("Remove", systemImage: "minus.circle")
                }.buttonStyle(.plain).foregroundStyle(.red).help("Remove from pinned widgets")
            }
        }
    }
}

struct Appearance: View {
    @ObservedObject var settings: WidgetSettings
    @ObservedObject var feed: Feed
    var body: some View {
        let d = settings.design
        VStack(alignment: .leading, spacing: 8) {
            Text("Theme").font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(Theme.allCases) { theme in
                    Button {
                        settings.edit { $0.theme = theme }
                    } label: {
                        VStack(spacing: 5) {
                            WidgetFace(
                                tile: Tile(kind: .battery, theme: theme), design: d,
                                reading: Reading("80%", "On battery", 0.8),
                                date: Date(), wallpaper: feed.wallpaper.color
                            )
                            .frame(width: 100, height: 44)
                            .frame(maxWidth: .infinity).frame(height: 56)
                            .background(sampleBackdrop)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10).strokeBorder(
                                    d.theme == theme ? Color.accentColor : Color.white.opacity(0.10),
                                    lineWidth: d.theme == theme ? 2 : 1))
                            Text(theme.title).font(.subheadline.weight(.medium))
                                .foregroundStyle(d.theme == theme ? .primary : .secondary)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(theme.title).accessibilityAddTraits(
                        d.theme == theme ? .isSelected : [])
                }
            }
            Divider()
            HStack {
                Text("Accent").font(.headline)
                Spacer()
                Text(d.tint.rawValue).foregroundStyle(.secondary).font(.callout)
            }
            HStack(spacing: 0) {
                ForEach(Tint.allCases) { tint in
                    Button {
                        settings.edit { $0.tint = tint }
                    } label: {
                        ZStack {
                            if tint == .original {
                                Circle().fill(
                                    AngularGradient(
                                        colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                                        center: .center))
                            } else {
                                Circle().fill(tint.color(.white, feed.wallpaper.color))
                            }
                            if tint == .wallpaper || tint == .system {
                                Image(systemName: tint == .wallpaper ? "photo" : "apple.logo").font(
                                    .system(size: 10)
                                ).foregroundStyle(.black)
                            }
                        }
                        .frame(width: 20, height: 20).padding(3)
                        .overlay(Circle().strokeBorder(.white.opacity(d.tint == tint ? 1 : 0), lineWidth: 1.5))
                        .frame(maxWidth: .infinity).contentShape(Rectangle())
                    }.buttonStyle(.plain).help(tint.rawValue).accessibilityLabel(tint.rawValue)
                        .accessibilityAddTraits(d.tint == tint ? .isSelected : [])
                }
            }
            if d.tiles.contains(where: { $0.theme != nil }) {
                Button("Use theme for every widget") {
                    settings.edit { state in
                        for i in state.tiles.indices { state.tiles[i].theme = nil }
                    }
                }
            }
        }
    }
}

struct Controls: View {
    @ObservedObject var settings: WidgetSettings
    @ObservedObject var feed: Feed

    private func row(_ label: String, icon: String, state: Binding<Bool>, loading: Bool = false) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon).foregroundStyle(.secondary).frame(width: 18).accessibilityHidden(true)
            Text(label).accessibilityHidden(true)
            Spacer()
            if loading {
                ProgressView().controlSize(.small).accessibilityLabel("Loading wallpaper")
            }
            Toggle(label, isOn: state).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }.frame(height: 24)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Layout settings").font(.system(size: 15, weight: .semibold)).padding(.bottom, 3)
            row(
                "Current wallpaper", icon: "photo", state: $settings.showWallpaper,
                loading: settings.showWallpaper && feed.loadingWallpaper
            )
            .help("Preview your primary display’s wallpaper")
            if settings.showWallpaper && !feed.loadingWallpaper && feed.wallpaper.image == nil {
                HStack {
                    Text("Wallpaper unavailable").foregroundStyle(.secondary)
                    Spacer()
                    Button("Retry") { feed.refreshWallpaper(force: true) }
                }.font(.callout)
            }
            row("Animations", icon: "sparkles", state: $settings.motion)
            row("Fade on unlock", icon: "circle.lefthalf.filled", state: $settings.fadeOnUnlock)
                .help("Fade widgets out when unlocking or ending a preview. Turn off to hide them immediately.")
            row("Lock screen clicks", icon: "hand.tap", state: $settings.clicks)
                .help("Anyone at the lock screen can click for details or start and stop the focus timer.")
        }
    }
}

private struct ManagementButtonStyle: ButtonStyle {
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .background(
                .primary.opacity(configuration.isPressed ? 0.13 : hovered ? 0.07 : 0),
                in: RoundedRectangle(cornerRadius: 9)
            )
            .onHover { hovered = $0 }
    }
}

private struct WidgetManagement: View {
    @ObservedObject var settings: WidgetSettings
    @Binding var expanded: Bool
    let add: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var empty: Bool { settings.design.tiles.isEmpty }

    private var addButton: some View {
        Button(action: add) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill").foregroundStyle(Color.accentColor).frame(width: 18)
                Text("Add Widgets").fontWeight(.medium)
                Spacer()
            }
            .padding(.horizontal, 12).frame(height: empty ? 44 : 36)
        }
        .buttonStyle(ManagementButtonStyle())
        .help("Browse the widget catalogue")
    }

    var body: some View {
        VStack(spacing: 0) {
            if empty {
                addButton
            } else {
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                        expanded.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "square.grid.2x2").frame(width: 18)
                        Text("Manage Widgets").font(.headline)
                        Spacer(minLength: 0)
                        Text("\(settings.design.shown.count) visible")
                            .font(.callout).monospacedDigit().foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                            .rotationEffect(.degrees(expanded ? 90 : 0))
                    }
                    .padding(.horizontal, 12).frame(height: 44)
                }
                .buttonStyle(ManagementButtonStyle())
                .accessibilityLabel("Manage Widgets")
                .accessibilityValue(
                    "\(settings.design.shown.count) visible, \(expanded ? "expanded" : "collapsed")"
                )
                .help("Add, edit, show, hide or remove widgets")
                if expanded {
                    addButton
                    PinnedList(settings: settings).padding(.horizontal, 6).padding(.bottom, 6)
                }
            }
        }
        .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
    }
}

private struct PinnedList: View {
    @ObservedObject var settings: WidgetSettings
    var body: some View {
        VStack(spacing: 0) {
            ForEach(settings.design.tiles) { tile in
                HStack(spacing: 2) {
                    Button {
                        settings.selected = tile.id
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: tile.kind.symbol).foregroundStyle(tile.kind.accent).frame(width: 18)
                            Text(tile.kind.title).lineLimit(1)
                            Spacer(minLength: 0)
                        }.padding(.horizontal, 6).frame(height: 34)
                    }.buttonStyle(ManagementButtonStyle()).help("Edit " + tile.kind.title)
                    Button {
                        settings.toggle(tile.id)
                    } label: {
                        Image(systemName: tile.shown ? "eye" : "eye.slash")
                            .foregroundStyle(tile.shown ? .primary : .secondary)
                            .frame(width: 32, height: 34)
                    }.buttonStyle(ManagementButtonStyle())
                        .help((tile.shown ? "Hide " : "Show ") + tile.kind.title)
                        .accessibilityLabel((tile.shown ? "Hide " : "Show ") + tile.kind.title)
                    Button(role: .destructive) {
                        settings.remove(tile.id)
                    } label: {
                        Image(systemName: "minus.circle").foregroundStyle(.red)
                            .frame(width: 32, height: 34)
                    }.buttonStyle(ManagementButtonStyle()).help("Remove " + tile.kind.title)
                        .accessibilityLabel("Remove " + tile.kind.title)
                }
            }
        }
    }
}
