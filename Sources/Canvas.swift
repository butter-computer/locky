import SwiftUI

struct LayoutCanvas: View {
    @ObservedObject var settings: WidgetSettings
    @ObservedObject var feed: Feed
    var grid: Bool
    var trying = false
    @State private var pending: Tile?
    @State private var start: Tile?

    private func drag(_ tile: Tile, unit: CGFloat, resize: Bool) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("stage"))
            .onChanged { value in
                if start == nil {
                    start = tile
                    settings.selected = tile.id
                }
                guard var t = start, t.id == tile.id,
                    let dx = Grid.dragCells(value.translation.width, unit: unit),
                    let dy = Grid.dragCells(value.translation.height, unit: unit)
                else { return }
                if resize {
                    t.width = max(11, min(26, t.width + (abs(dx) >= abs(dy) ? dx : dy)))
                } else {
                    t.x += dx
                    t.y += dy
                }
                pending = Grid.place(t, among: settings.design.tiles)
            }
            .onEnded { _ in
                if let pending { settings.update(pending) }
                start = nil
                pending = nil
            }
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let unit = Grid.unit(size)
            let d = settings.design
            ZStack {
                if settings.showWallpaper, let image = feed.wallpaper.image {
                    Image(nsImage: image).resizable().scaledToFill().frame(width: size.width, height: size.height)
                        .clipped().accessibilityHidden(true)
                } else {
                    Color(hex: 0x0c1018)
                        .overlay(
                            RadialGradient(
                                colors: [feed.wallpaper.color.opacity(0.7), .clear], center: .topTrailing,
                                startRadius: 0, endRadius: size.width * 0.86)
                        )
                        .overlay(
                            RadialGradient(
                                colors: [Color(hex: 0x52697f).opacity(0.64), .clear], center: .bottomLeading,
                                startRadius: 0, endRadius: size.width * 0.7))
                }
                Color.black.opacity(0.16)
                if grid {
                    Canvas { ctx, bounds in
                        let offsetX = (bounds.width - 120 * unit) / 2
                        let offsetY = (bounds.height - 80 * unit) / 2
                        for x in stride(from: 2, through: 118, by: 2) {
                            for y in stride(from: 4, through: 78, by: 2) {
                                let p = CGPoint(x: CGFloat(x), y: CGFloat(y))
                                if Grid.login.contains(p) || Grid.clock.contains(p) { continue }
                                let rect = CGRect(
                                    x: offsetX + p.x * unit - 0.8, y: offsetY + p.y * unit - 0.8, width: 1.6,
                                    height: 1.6)
                                ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.16)))
                            }
                        }
                    }.allowsHitTesting(false)
                }
                TimelineView(.everyMinute) { tick in
                    ZStack(alignment: .topLeading) {
                        VStack(spacing: 0) {
                            Text(tick.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                                .font(.system(size: 2.2 * unit, weight: .medium))
                            Text(tick.date.formatted(date: .omitted, time: .shortened))
                                .font(.system(size: 7 * unit, weight: .semibold, design: .rounded))
                        }.foregroundStyle(.white.opacity(0.85)).shadow(radius: 5)
                            .position(x: size.width / 2, y: size.height / 2 - unit * 26)
                        Image(systemName: "lock.fill").font(.system(size: unit * 2))
                            .frame(width: unit * 5, height: unit * 5).background(
                                .black.opacity(0.38), in: Circle()
                            )
                            .position(x: size.width / 2, y: size.height / 2 + unit * 30)
                        Color.clear.contentShape(Rectangle()).onTapGesture { settings.selected = nil }
                        ForEach(d.shown) { tile in
                            let t = pending?.kind == tile.kind ? pending! : tile
                            let selected = settings.selected == tile.kind && !trying
                            if trying {
                                DemoFace(tile: tile, settings: settings, feed: feed)
                                    .frame(width: CGFloat(t.width) * unit, height: CGFloat(t.height) * unit)
                                    .position(Grid.point(t, in: size))
                            } else {
                                WidgetFace(
                                    tile: t, design: d,
                                    reading: Reading.read(t.kind, at: tick.date, design: d, data: feed.values),
                                    date: tick.date, wallpaper: feed.wallpaper.color,
                                    webMotion: settings.editorMotion
                                )
                                .frame(width: CGFloat(t.width) * unit, height: CGFloat(t.height) * unit)
                                .contentShape(Rectangle())
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("Edit " + tile.kind.title)
                                .accessibilityAddTraits(.isButton)
                                .accessibilityAction { settings.selected = tile.kind }
                                .accessibilityAdjustableAction { direction in
                                    var resized = tile
                                    resized.width += direction == .increment ? 1 : -1
                                    settings.update(resized)
                                }
                                .onTapGesture { settings.selected = tile.kind }
                                .gesture(drag(tile, unit: unit, resize: false))
                                .overlay {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 10).stroke(
                                            .white.opacity(0.95), lineWidth: 1.6
                                        )
                                        .padding(-2).allowsHitTesting(false)
                                    }
                                }
                                .overlay(alignment: .bottomTrailing) {
                                    if selected {
                                        Image(systemName: "arrow.up.left.and.arrow.down.right").font(
                                            .system(size: 9, weight: .bold)
                                        )
                                        .foregroundStyle(.black).frame(width: 18, height: 18).background(
                                            .white, in: Circle()
                                        )
                                        .shadow(radius: 2).padding(4).contentShape(Rectangle()).offset(
                                            x: 13, y: 13
                                        )
                                        .gesture(drag(tile, unit: unit, resize: true)).help("Drag to resize")
                                    }
                                }
                                .overlay(alignment: .topLeading) {
                                    if selected {
                                        Button {
                                            settings.remove(tile.id)
                                        } label: {
                                            Image(systemName: "minus.circle.fill").symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, Color.red).font(.system(size: 17))
                                        }.buttonStyle(.plain).help("Remove " + tile.kind.title)
                                            .accessibilityLabel("Remove " + tile.kind.title).offset(x: -9, y: -9)
                                    }
                                }
                                .position(Grid.point(t, in: size))
                                .zIndex(selected ? 3 : 1)
                            }
                        }
                    }.frame(width: size.width, height: size.height)
                }
            }.frame(width: size.width, height: size.height)
                .coordinateSpace(name: "stage").clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.14)))
        }
    }
}

struct DemoFace: View {
    let tile: Tile
    @ObservedObject var settings: WidgetSettings
    @ObservedObject var feed: Feed
    @StateObject private var touch = TouchState()
    var body: some View {
        LiveFace(tile: tile, settings: settings, feed: feed, touch: touch, inEditor: true)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
            .accessibilityLabel(tile.kind.title)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { touch.click(tile, settings: settings) }
            .onHover { touch.hovered = $0 }
            .overlay {
                GeometryReader { geo in
                    Color.clear.contentShape(Rectangle()).gesture(
                        DragGesture(minimumDistance: 0).onChanged { _ in touch.pressed = true }
                            .onEnded { value in
                                touch.pressed = false
                                if abs(value.translation.width) < 8 && abs(value.translation.height) < 8 {
                                    let point = CGPoint(
                                        x: value.location.x / max(1, geo.size.width),
                                        y: value.location.y / max(1, geo.size.height))
                                    touch.click(tile, settings: settings, point: point)
                                }
                            })
                }
            }
    }
}
