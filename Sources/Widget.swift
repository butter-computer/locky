import SwiftUI

struct WidgetFace: View {
    let tile: Tile
    let design: Design
    let reading: Reading
    let date: Date
    let wallpaper: Color
    var detail = false
    var shimmer = false
    var moving = false
    var webMotion = false
    var theme: Theme { tile.theme ?? design.theme }
    var kind: WidgetKind { tile.kind }

    private var ink: Color { theme == .paper ? Color(hex: 0x20201d) : .white }
    private var accent: Color {
        let native = kind == .battery && (reading.progress ?? 1) < 0.2 ? Color.orange : kind.accent
        let tint = design.tint.color(native, wallpaper)
        switch theme {
        case .terminal: return Color(hex: 0x9ffa79)
        case .paper: return Color(nsColor: NSColor(tint).blended(withFraction: 0.56, of: .black) ?? .black)
        case .minimal: return .white
        default: return tint
        }
    }

    var body: some View {
        if let web = tile.kind.webWidget, tile.kind.available {
            WebTile(widget: web, tile: tile, motion: webMotion).allowsHitTesting(false).clipped()
        } else {
            nativeFace
        }
    }

    private var nativeFace: some View {
        GeometryReader { proxy in
            let w: CGFloat = 192
            let h: CGFloat = tile.stacked ? 162 : 82
            let scale = min(proxy.size.width / w, proxy.size.height / h)
            ZStack {
                if tile.stacked {
                    VStack(spacing: 9) {
                        icon.frame(width: 62, height: 62)
                        text.frame(width: 162)
                    }
                } else if kind == .week && theme != .minimal && !detail {
                    week
                } else {
                    HStack(spacing: theme == .minimal ? 8 : 13) {
                        icon.frame(width: theme == .minimal ? 28 : 46, height: 46)
                        text.frame(width: theme == .minimal ? 122 : 96, alignment: .leading)
                    }
                }
            }
            .frame(width: w, height: h)
            .foregroundStyle(ink)
            .shadow(color: (theme == .clear || theme == .minimal) ? .black.opacity(0.8) : .clear, radius: 3, y: 1)
            .modifier(Highlight(active: shimmer, height: h))
            .modifier(WidgetSurface(theme: theme, stacked: tile.stacked, accent: accent))
            .scaleEffect(scale)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }

    private var text: some View {
        let compact = theme == .minimal
        let long = reading.long
        return VStack(alignment: tile.stacked ? .center : .leading, spacing: theme == .terminal ? 4 : 1) {
            Text(reading.value)
                .contentTransition(.numericText())
                .font(
                    .system(
                        size: long ? 16 : compact ? 23 : 28, weight: compact ? .medium : .semibold,
                        design: theme == .terminal ? .monospaced : theme == .paper ? .serif : .rounded)
                )
                .monospacedDigit().lineLimit(long ? 2 : 1).minimumScaleFactor(long ? 0.76 : 0.48)
                .multilineTextAlignment(tile.stacked ? .center : .leading)
                .foregroundStyle(theme == .terminal ? accent : ink)
            Text(theme == .terminal ? reading.caption.uppercased() : reading.caption)
                .font(
                    .system(
                        size: theme == .terminal ? 11 : 13, weight: .medium,
                        design: theme == .terminal ? .monospaced : .default)
                )
                .lineLimit(1).minimumScaleFactor(0.66).opacity(0.84)
        }
    }

    private var week: some View {
        let cal = Calendar.current
        let today = cal.component(.weekday, from: date)
        let start = cal.date(byAdding: .day, value: -((today + 5) % 7), to: date) ?? date
        return VStack(spacing: 6) {
            Text(date.formatted(.dateTime.month(.wide).day())).font(.system(size: 14, weight: .semibold))
            HStack(spacing: 1) {
                ForEach(0..<7, id: \.self) { index in
                    let day = cal.date(byAdding: .day, value: index, to: start) ?? start
                    let active = cal.isDate(date, inSameDayAs: day)
                    VStack(spacing: 2) {
                        Text(day.formatted(.dateTime.weekday(.narrow))).font(.system(size: 9, weight: .medium))
                            .opacity(0.75)
                        Text(day.formatted(.dateTime.day())).font(.system(size: 11, weight: .semibold))
                            .frame(width: 20, height: 20)
                            .foregroundStyle(active ? (theme == .paper ? Color.white : .black) : ink)
                            .background { if active { Circle().fill(accent) } }
                    }
                }
            }
        }
    }

    @ViewBuilder private var icon: some View {
        let symbol = reading.icon ?? kind.symbol
        if theme == .minimal {
            Image(systemName: symbol).font(.system(size: 21, weight: .medium))
        } else if let appIcon = kind.appIcon, theme != .terminal && theme != .paper {
            Image(nsImage: appIcon).resizable().scaledToFit()
        } else if !detail && (kind == .year || (kind == .contributions && !reading.dots.isEmpty)) {
            Canvas { context, size in
                let year = kind == .year
                let step = size.width / (year ? 8 : 9)
                for i in 0..<(year ? 52 : reading.dots.count) {
                    let x = year ? i % 8 + (i >= 48 ? 2 : 0) : i / 7
                    let y = year ? i / 8 : i % 7
                    let rect = CGRect(
                        x: CGFloat(x) * step, y: (size.height - 7 * step) / 2 + CGFloat(y) * step,
                        width: step * 0.76, height: step * 0.76)
                    let amount =
                        year
                        ? (i < Int((reading.progress ?? 0) * 52) ? 1.0 : 0.2)
                        : (reading.dots[i] == 0 ? 0.16 : min(1, 0.4 + Double(reading.dots[i]) / 15))
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: year ? step / 2 : 1),
                        with: .color(accent.opacity(amount)))
                }
            }
        } else if [.clock, .local, .ny, .sf, .tokyo].contains(kind) {
            let minutes = (reading.progress ?? 0) * 1440
            ZStack {
                Circle().fill(accent.opacity(0.14))
                ForEach(0..<12, id: \.self) { i in
                    Capsule().opacity(i % 3 == 0 ? 1 : 0.55).frame(width: 2, height: i % 3 == 0 ? 5 : 2)
                        .offset(y: -19).rotationEffect(.degrees(30 * Double(i)))
                }
                Capsule().frame(width: 3, height: 12).offset(y: -6).rotationEffect(.degrees(minutes / 2))
                Capsule().fill(accent).frame(width: 2.5, height: 17).offset(y: -8.5).rotationEffect(
                    .degrees(minutes * 6))
                if moving {
                    Capsule().fill(ink.opacity(0.8)).frame(width: 1, height: 19)
                        .offset(y: -8).rotationEffect(
                            .degrees(Double(Calendar.current.component(.second, from: date)) * 6)
                        )
                        .transaction { $0.animation = nil }
                }
                Circle().fill(accent).frame(width: 5, height: 5)
            }.frame(width: 46, height: 46).scaleEffect(tile.stacked ? 1.3 : 1)
        } else if let progress = reading.progress {
            ZStack {
                Circle().stroke(accent.opacity(0.2), lineWidth: 4)
                Meter(progress: progress, accent: accent, moving: moving)
                Image(systemName: symbol).font(.system(size: tile.stacked ? 25 : 18, weight: .medium))
            }
        } else if kind == .contributions && detail && !reading.dots.isEmpty {
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(reading.dots.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(accent.opacity(reading.dots[i] == 0 ? 0.25 : 1))
                        .frame(
                            height: 4 + 36 * CGFloat(reading.dots[i]) / CGFloat(max(1, reading.dots.max() ?? 1)))
                }
            }
        } else if kind == .weather {
            Image(systemName: symbol).symbolRenderingMode(.palette)
                .foregroundStyle(
                    symbol.contains("cloud") ? (theme == .paper ? Color.gray : .white) : accent, accent
                )
                .font(.system(size: tile.stacked ? 46 : 32, weight: .medium))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(accent.opacity(0.15))
                Image(systemName: symbol).font(.system(size: tile.stacked ? 29 : 21, weight: .medium))
                    .foregroundStyle(accent)
            }
        }
    }
}

private struct WidgetSurface: ViewModifier {
    let theme: Theme
    let stacked: Bool
    let accent: Color

    @ViewBuilder func body(content: Content) -> some View {
        if theme == .glass {
            let shape = RoundedRectangle(cornerRadius: stacked ? 31 : 41, style: .continuous)
            #if compiler(>=6.2)
                if #available(macOS 26.0, *) {
                    content.glassEffect(.regular, in: shape)
                } else {
                    content.background(.ultraThinMaterial, in: shape)
                }
            #else
                content.background(.ultraThinMaterial, in: shape)
            #endif
        } else {
            content.background { surface }
        }
    }

    @ViewBuilder private var surface: some View {
        let shape = RoundedRectangle(
            cornerRadius: stacked ? 31 : theme == .terminal ? 10 : 23,
            style: .continuous)
        switch theme {
        case .clear, .minimal, .glass: EmptyView()
        case .ink:
            shape.fill(Color(hex: 0x111319)).overlay(shape.strokeBorder(.white.opacity(0.11)))
        case .paper:
            shape.fill(Color(hex: 0xf8f5ed)).overlay(shape.strokeBorder(.black.opacity(0.09)))
        case .glow:
            shape.fill(Color(hex: 0x10111b))
                .overlay(
                    shape.fill(
                        .radialGradient(
                            colors: [accent.opacity(0.51), accent.opacity(0.10), .clear], center: .topLeading,
                            startRadius: 0, endRadius: 165))
                )
                .overlay(shape.strokeBorder(accent.opacity(0.52)))
                .shadow(color: accent.opacity(0.22), radius: 8)
        case .terminal:
            shape.fill(Color(hex: 0x08140e)).overlay(shape.strokeBorder(accent.opacity(0.46)))
        case .frost:
            shape.fill(
                .linearGradient(
                    colors: [Color(hex: 0x22232d).opacity(0.81), Color(hex: 0x131316).opacity(0.64)],
                    startPoint: .top, endPoint: .bottom)
            )
            .overlay(shape.fill(accent.opacity(0.15))).overlay(shape.strokeBorder(.white.opacity(0.32)))
        }
    }
}

private struct Glint: ViewModifier {
    @State private var swept = false
    func body(content: Content) -> some View {
        content.offset(x: swept ? 158 : -158)
            .onAppear { withAnimation(.easeInOut(duration: 0.88)) { swept = true } }
    }
}

private struct Highlight: ViewModifier {
    let active: Bool
    let height: CGFloat
    func body(content: Content) -> some View {
        content.overlay {
            if active {
                LinearGradient(
                    colors: [.clear, .white.opacity(0.68), .clear], startPoint: .leading, endPoint: .trailing
                )
                .frame(width: 62, height: height * 2).rotationEffect(.degrees(15))
                .modifier(Glint())
                .frame(width: 192, height: height)
                .mask(content)
            }
        }
    }
}

private struct Meter: View {
    let progress: Double
    let accent: Color
    let moving: Bool
    @State private var ready = false
    var body: some View {
        Circle().trim(from: 0, to: !moving || ready ? min(1, max(0, progress)) : 0)
            .stroke(accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .onAppear { withAnimation(moving ? .easeOut(duration: 0.26) : nil) { ready = true } }
    }
}
