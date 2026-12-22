import SwiftUI

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() {
        print("FAIL:", message)
        exit(1)
    }
}
func after(_ delay: Double, _ action: @escaping () -> Void) {
    DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: action)
}

extension AppDelegate {
    func snapshot(_ view: NSView, _ name: String, opaque: Bool = true) {
        view.layoutSubtreeIfNeeded()
        let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        if opaque {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
            NSColor(white: 0.12, alpha: 1).setFill()
            NSRect(x: 0, y: 0, width: bitmap.pixelsWide, height: bitmap.pixelsHigh).fill()
            NSGraphicsContext.restoreGraphicsState()
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let data = bitmap.representation(using: .png, properties: [:])!
        try! data.write(to: URL(fileURLWithPath: ".build/\(name).png"))
        print(name, view.bounds)
    }

    func mouse(_ view: NSView, _ x: CGFloat, _ y: CGFloat, dx: CGFloat = 0, dy: CGFloat = 0) {
        let window = view.window!
        // A transient loss of focus can consume the first click on an editor control.
        if window === editor && !window.isKeyWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        }
        let start = NSPoint(x: x, y: view.isFlipped ? y : view.bounds.height - y)
        let moves = dx == 0 && dy == 0 ? 0 : 6
        for i in 0...(moves + 1) {
            let type: NSEvent.EventType = i == 0 ? .leftMouseDown : i > moves ? .leftMouseUp : .leftMouseDragged
            let factor = CGFloat(min(i, moves)) / CGFloat(max(1, moves))
            let local = NSPoint(x: start.x + dx * factor, y: start.y + dy * factor * (view.isFlipped ? 1 : -1))
            let event = NSEvent.mouseEvent(
                with: type, location: view.convert(local, to: nil), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime + Double(i) * 0.02,
                windowNumber: window.windowNumber, context: nil, eventNumber: i,
                clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1)!
            NSApp.postEvent(event, atStart: false)
        }
    }

    func testPreview() {
        check(!sessionLocked, "Run the tests while unlocked")
        setbuf(stdout, nil)
        if CommandLine.arguments.contains("--providers") {
            testProviders()
            return
        }
        popover.behavior = .applicationDefined
        checkLayout()
        Task { @MainActor in
            do {
                try await self.verifyManager()
            } catch {
                check(false, "Menu and editor integration failed — \(error)")
            }
        }
    }

    @MainActor func verifyManager() async throws {
        try await Task.sleep(for: .milliseconds(250))
        check(popover.contentViewController == nil, "defer menu creation while unlocked")
        for _ in 0..<3 {
            statusItem.button?.performClick(nil)
            try await Task.sleep(for: .milliseconds(190))
            check(popover.isShown, "recreate menu")
            popover.close()
            try await Task.sleep(for: .milliseconds(100))
            check(popover.contentViewController == nil, "release hidden menu")
        }
        statusItem.button?.performClick(nil)
        try await Task.sleep(for: .milliseconds(350))
        guard let view = popover.contentViewController?.view, popover.isShown else {
            throw WidgetError("Menu did not open")
        }
        let icon = statusItem.button?.image
        check(icon?.isTemplate == true && icon?.size == NSSize(width: 20, height: 20), "Wink Stack menu icon")
        check(icon?.accessibilityDescription == "Witty", "menu icon accessibility label")
        snapshot(view, "Manager")
        // The menu can be almost monochrome when the system uses graphite or the app is inactive.
        let art = Wallpaper.load(URL(fileURLWithPath: "docs/images/witty.png"))
        check(art.image != nil && art.color != Wallpaper().color, "thumbnail and extracted accent")
        mouse(view, 284, view.bounds.height - 32)
        try await Task.sleep(for: .milliseconds(220))
        check(
            promptBoard.string(forType: .string) == AgentPrompt.text, "Agent copies prompt to isolated pasteboard")
        snapshot(view, "AgentPulse")
        promptBoard.clearContents()
        mouse(view, 284, view.bounds.height - 32)
        try await Task.sleep(for: .milliseconds(480))
        check(
            promptBoard.string(forType: .string) == AgentPrompt.text
                && AgentPrompt.text.contains("View Catalogue"),
            "Agent copies again while the hint is visible")
        snapshot(view, "AgentCopied")
        try await verifyCatalogueNavigation(view)
    }

    @MainActor func verifyCatalogueNavigation(_ view: NSView) async throws {
        func navigate(toCatalogue: Bool) async throws {
            let initial = view.bounds.size
            guard let top = view.window?.frame.maxY else { throw WidgetError("Menu closed during navigation") }
            var heights = [initial.height]
            mouse(view, toCatalogue ? 240 : 60, toCatalogue ? 28 : initial.height - 32)
            for _ in 0..<25 {
                try await Task.sleep(for: .milliseconds(16))
                check(view.bounds.width == initial.width && view.window?.frame.maxY == top, "menu anchor")
                heights.append(view.bounds.height)
            }
            check(settings.catalog == toCatalogue && view.bounds.size == view.fittingSize, "page settled")
            let animated = settings.motion && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            let steps = Set(heights).count
            check(animated ? steps > 2 : steps == 2, "menu resize respects motion")
            check(heights == heights.sorted(by: toCatalogue ? (<) : (>)), "menu moves in one direction")
        }

        try await navigate(toCatalogue: true)
        snapshot(view, "Catalog")
        mouse(view, 305, 365)
        try await Task.sleep(for: .milliseconds(300))
        check(settings.design.tile(.day) != nil, "pin Day from catalogue")
        try await navigate(toCatalogue: false)
        check(settings.design.tile(.day) != nil, "Back keeps the new pin")
        snapshot(view, "BackToPins")
        settings.motion = false
        try await navigate(toCatalogue: true)
        try await navigate(toCatalogue: false)
        settings.motion = true
        print("Catalogue navigation passed with and without animation")
        mouse(view, 295, 79)
        try await verifyEditor(from: view)
    }

    // Start each delay after posting the preceding input. Snapshot encoding can take
    // longer than a fixed deadline, especially on a busy display.
    @MainActor func verifyEditor(from menu: NSView) async throws {
        try await Task.sleep(for: .milliseconds(300))
        check(!settings.design.tiles[0].shown, "switch")
        settings.toggle(.battery)
        mouse(menu, 118, menu.bounds.height - 32)
        try await Task.sleep(for: .milliseconds(650))
        guard let view = editor?.contentView else { throw WidgetError("Editor did not open") }
        check(settings.selected == nil, "Edit Layout opens layout settings")
        settings.pin(.day)
        try await Task.sleep(for: .milliseconds(350))
        snapshot(view, "Editor")
        mouse(view, 232, 331, dx: -80, dy: 95)
        try await Task.sleep(for: .milliseconds(500))
        let t = settings.design.tiles[0]
        snapshot(view, "Moved")
        check(t.x == 9 && t.y == 43, "Drag")
        mouse(view, 207, 448, dx: 43, dy: 24)
        try await Task.sleep(for: .milliseconds(500))
        snapshot(view, "Resized")
        check(settings.design.tiles[0].width > 15, "resize")
        mouse(view, 1166, 392)
        try await Task.sleep(for: .milliseconds(350))
        check(settings.design.tiles[0].stacked, "stacked")
        snapshot(view, "Stacked")
        mouse(view, 1179, 513)
        try await Task.sleep(for: .milliseconds(350))
        check(settings.design.tile(.battery) == nil, "inspector remove")
        settings.undo()
        check(settings.design.tile(.battery) != nil, "undo remove")
        try await Task.sleep(for: .milliseconds(300))
        snapshot(view, "Settings")
        mouse(view, 1187, 176)
        try await Task.sleep(for: .milliseconds(200))
        check(!settings.fadeOnUnlock && settings.motion && settings.clicks, "independent fade switch")
        mouse(view, 1187, 176)
        try await Task.sleep(for: .milliseconds(200))
        check(settings.fadeOnUnlock, "re-enable fade")
        mouse(view, 1148, 521)
        try await Task.sleep(for: .milliseconds(350))
        check(settings.design.theme == .glow, "aurora theme")
        mouse(view, 1005, 703)
        try await Task.sleep(for: .milliseconds(350))
        check(settings.design.tint == .wallpaper, "wallpaper tint")
        check(Design.load(UserDefaults(suiteName: testSuite)!) == settings.design, "editor persistence")
        snapshot(view, "Styled")
        mouse(view, 1187, 119)
        mouse(view, 1187, 146)
        try await Task.sleep(for: .milliseconds(850))
        check(settings.showWallpaper && !settings.motion, "wallpaper on and animation off")
        guard let screen = NSScreen.screens.first else { throw WidgetError("Display disappeared") }
        let desktop = NSWorkspace.shared.desktopImageURL(for: screen)
        check(feed.lastArt == desktop && !feed.loadingWallpaper, "toggle loaded current wallpaper")
        if let desktop, let image = Wallpaper.load(desktop).image {
            check(feed.wallpaper.image?.size == image.size, "automatic image size")
        }
        snapshot(view, "Automatic")
        mouse(view, 1187, 119)
        mouse(view, 1187, 146)
        mouse(view, 1204, 272)  // Bottom right padding of Manage Widgets
        try await Task.sleep(for: .milliseconds(750))
        check(!settings.showWallpaper && settings.motion, "wallpaper off and animation on")
        snapshot(view, "Management")
        try await verifyManagement(view)
    }

    @MainActor func verifyManagement(_ view: NSView) async throws {
        func click(_ x: CGFloat, _ y: CGFloat, in target: NSView) async throws {
            mouse(target, x, y)
            try await Task.sleep(for: .milliseconds(400))
        }
        func openCatalog(_ x: CGFloat, _ y: CGFloat) async throws -> NSView {
            try await click(x, y, in: view)
            guard let sheet = editor?.attachedSheet?.contentView else {
                throw WidgetError("Add Widgets did not open the catalog")
            }
            return sheet
        }

        // Wait relative to each click. Rendering a full-size screenshot can outlast a scheduled check.
        try await click(1155, 332, in: view)
        check(settings.design.tile(.battery)?.shown == false, "hide from Manage Widgets")
        try await click(1012, 332, in: view)
        check(settings.selected == .battery, "inspect a hidden pin")
        try await click(1010, 85, in: view)
        check(settings.selected == nil, "back to layout settings")
        try await click(1188, 332, in: view)
        check(settings.design.tile(.battery) == nil, "remove hidden widget")
        settings.undo()
        settings.undo()
        check(settings.design.tile(.battery)?.shown == true, "undo hide and remove")

        let original = settings.design
        try await click(961, 28, in: view)
        check(settings.design.tiles == Grid.arranged(original.tiles), "Reset Layout restores wide rows")
        try await click(792, 28, in: view)
        check(settings.design == original, "undo Reset Layout")
        // Collapse from the left padding, reopen from the space between title and count.
        try await click(963, 241, in: view)
        try await click(1119, 257, in: view)
        let sheet = try await openCatalog(1175, 297)
        snapshot(sheet, "EditorCatalog")
        try await click(sheet.bounds.width - 48, 32, in: sheet)
        check(editor?.attachedSheet == nil, "dismiss widget catalog")

        settings.edit { $0.tiles = [] }
        try await Task.sleep(for: .milliseconds(250))
        snapshot(view, "EmptyEditor")
        let empty = try await openCatalog(1111, 257)
        try await click(empty.bounds.width - 46, 118, in: empty)
        check(settings.design.shown.map(\.kind) == [.battery], "pin first widget via sidebar catalog")
        try await click(empty.bounds.width - 48, 32, in: empty)
        check(editor?.attachedSheet == nil && settings.selected == .battery, "edit newly added widget")
        settings.undo()
        settings.undo()
        check(settings.design == original, "restore pins")
        print("Reset Layout, undo, full-row management and empty catalog access passed")
        try await click(1088, 28, in: view)
        try await click(698, 331, in: view)
        snapshot(view, "Trying")
        editor?.close()
        check(editor == nil, "release the closed editor")
        check(feed.wallpaper.image == nil, "drop the closed editor's full wallpaper")
        togglePreview()
        after(0.8) { self.verifyPanel() }
    }

    func verifyPanel() {
        check(panels.count == settings.design.shown.count, "window count")
        for (kind, panel) in panels {
            check(
                panel.occlusionState.contains(.visible) && space?.contains(panel) == true, "onscreen " + kind.title
            )
            check(
                !panel.canBecomeKey && !panel.canBecomeMain && !panel.ignoresMouseEvents,
                "clickable nonactivating panel")
            check(panel.frame.width < 400 && panel.frame.height < 300, "per-widget input bounds")
            check(!panels.values.contains { $0.kind != kind && panel.frame.intersects($0.frame) }, "separation")
        }
        let year = panels[.year]!
        let view = year.contentView!
        snapshot(view, "Year", opaque: false)
        mouse(view, view.frame.midX, view.frame.midY)
        after(0.45) { [self] in
            check(year.touch.flipped, "year click")
            snapshot(view, "Details", opaque: false)
            check(
                try! Data(contentsOf: URL(fileURLWithPath: ".build/Year.png"))
                    != Data(contentsOf: URL(fileURLWithPath: ".build/Details.png")), "alternate pixels")
            mouse(view, view.frame.midX, view.frame.midY)
            after(0.25) { [self] in
                check(!year.touch.flipped, "back")
                year.touch.pressed = true
                year.touch.hovered = true
                year.touch.flipped = true
                settings.clicks = false
                check(!year.touch.pressed && !year.touch.hovered && !year.touch.flipped, "reset touch state")
                check(panels.values.allSatisfy(\.ignoresMouseEvents), "disabled clicks")
                settings.clicks = true
                settings.toggle(.year)
                check(panels[.year] == nil && !year.isVisible && year.contentView == nil, "retire hidden panel")
                settings.toggle(.year)
                check(panels[.year] !== year && panels[.year] != nil, "recreate shown panel")
                didLock()
                check(!settings.previewing && previewEnd == nil, "locking cancels active preview")
                didLock()
                check(
                    panels.count == 5 && panels.values.allSatisfy { space?.contains($0) == true }, "lock callback")
                let outgoing = Array(panels.values)
                didUnlock()
                didUnlock()
                check(panels.isEmpty, "idempotent unlock callback")
                Task { @MainActor in
                    do {
                        try await self.verifyExit(outgoing)
                        try await verifyFeedUpdates()
                        try await self.verifyWebPanel()
                        try await self.verifyWidgetMotion()
                    } catch {
                        check(false, "Web panel test failed — \(error)")
                    }
                    UserDefaults.standard.removePersistentDomain(forName: self.testSuite)
                    exit(0)
                }
            }
        }
    }

    @MainActor func verifyFade(_ outgoing: [TilePanel]) async throws {
        check(
            !outgoing.isEmpty && outgoing.allSatisfy(\.ignoresMouseEvents), "retiring panels pass clicks through")
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            // Sample the compositor on either side of a main-thread stall.
            check(
                outgoing.allSatisfy {
                    $0.contentView?.layer?.animation(forKey: "witty.exit")?.duration == PanelExit.duration
                }, "fade attached to each panel")
            try await Task.sleep(for: .milliseconds(48))
            let first = outgoing.compactMap { $0.contentView?.layer?.presentation()?.opacity }
            usleep(70_000)
            // The app's presentation-layer cache refreshes on the next run loop pass.
            try await Task.sleep(for: .milliseconds(24))
            let second = outgoing.compactMap { $0.contentView?.layer?.presentation()?.opacity }
            print("Composited opacity", first, second)
            check(
                first.count == outgoing.count && second.count == first.count
                    && zip(first, second).allSatisfy { a, b in a < 1 && a > b && b > 0 }, "progressive unlock fade"
            )
            try await Task.sleep(for: .milliseconds(300))
        }
        check(outgoing.allSatisfy { !$0.isVisible && $0.contentView == nil }, "release faded panels")
    }

    @MainActor func verifyExit(_ outgoing: [TilePanel]) async throws {
        try await verifyFade(outgoing)
        reportError()
        check(settings.unavailable, "report attachment failure")
        togglePreview()
        check(!settings.unavailable && panels.count == 5, "recover from attachment failure on preview")
        let previous = Array(panels.values)
        endPreview()
        didLock()
        check(previous.allSatisfy { !$0.isVisible }, "relock cancels previous fade")
        try await Task.sleep(for: .milliseconds(550))
        check(
            panels.count == 5 && panels.values.allSatisfy { $0.alphaValue == 1 && $0.isVisible },
            "fresh panels survive")
        settings.fadeOnUnlock = false
        let direct = Array(panels.values)
        let hosts = direct.compactMap(\.contentView)
        didUnlock()
        check(settings.motion && panels.isEmpty && !direct.isEmpty, "instant exit with animations still on")
        check(
            direct.allSatisfy { !$0.isVisible && $0.ignoresMouseEvents && $0.contentView == nil },
            "every panel gone before unlock returns")
        check(hosts.allSatisfy { $0.layer?.animation(forKey: "witty.exit") == nil }, "no delayed fade")
        didLock()
        displaySlept()
        let sleeping = Array(panels.values)
        syncSession()
        check(
            !sleeping.isEmpty && !locked && settings.displayAwake && panels.isEmpty
                && sleeping.allSatisfy { !$0.isVisible && $0.contentView == nil }, "instant unlock on display wake"
        )
        settings.fadeOnUnlock = true
        didLock()
        settings.motion = false
        let instant = Array(panels.values)
        didUnlock()
        check(instant.allSatisfy { !$0.isVisible && $0.contentView == nil }, "no motion dismisses immediately")
        settings.motion = true
        settings.edit { $0.tiles = [] }
        didLock()
        check(panels.isEmpty, "empty lock")
        didUnlock()
        print("Preview, lock callbacks, unlock fade, click-through, rapid relock and motion settings passed")
    }
}
