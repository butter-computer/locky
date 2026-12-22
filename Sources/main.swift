import IOKit.ps
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    var panels = [WidgetKind: TilePanel]()
    let feed = Feed()
    var editor: NSWindow?
    var refreshTimer: Timer?
    var editorWasOpen = false
    lazy var space = LockSpace()
    var statusItem: NSStatusItem!
    private let startup = Startup(defaults: .standard)
    private var recovering = false
    let popover = NSPopover()
    @MainActor private lazy var updater = AppUpdater()

    @objc private func checkForUpdates() {
        Task { @MainActor in
            guard !sessionLocked else { return }
            popover.close()
            updater.show()
        }
    }

    private var menuResize: (link: CADisplayLink, start: CFTimeInterval, from: CGFloat, target: CGSize)?
    lazy var promptBoard = testing ? NSPasteboard.withUniqueName() : .general
    var previewEnd: Timer?
    private let panelExit = PanelExit()
    private var unlockWatch: Timer?
    private var attachmentRetry: Timer?
    private var retriedAttachment = false
    private var sawLock = false
    var locked = false
    var powerSource: CFRunLoopSource?
    #if TESTS
        let testing = CommandLine.arguments.contains("--test")
    #else
        let testing = false
    #endif
    let testSuite = "com.buttercomputer.Witty.Test." + UUID().uuidString
    lazy var settings = WidgetSettings(defaults: testing ? UserDefaults(suiteName: testSuite)! : .standard)

    private var sessionState: Bool? {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return nil }
        return session["CGSSessionScreenIsLocked"] as? Bool ?? false
    }

    var sessionLocked: Bool { sessionState ?? locked }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if TESTS
            if testing && CommandLine.arguments.contains("--profile") {
                Task { @MainActor in
                    do { try await self.profileWidgets() } catch { check(false, "Profile failed — \(error)") }
                    exit(0)
                }
                return
            }
            if testing
                && (sessionLocked || NSScreen.screens.first?.frame.size != CGSize(width: 1512, height: 982)
                    || CommandLine.arguments.contains("--offscreen")
                    || CommandLine.arguments.contains("--providers"))
            {
                if CommandLine.arguments.contains("--providers") { testProviders() } else { testOffscreen() }
                return
            }
        #endif
        recovering = !testing && startup.needsRecovery()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = MenuIcon.winkStack()
        statusItem.button?.toolTip = "Witty"
        if recovering {
            let menu = NSMenu()
            let message = NSMenuItem(title: "Witty paused after repeated restarts", action: nil, keyEquivalent: "")
            menu.addItem(message)
            let retry = menu.addItem(
                withTitle: "Resume Widgets", action: #selector(resumeWidgets), keyEquivalent: "")
            retry.target = self
            menu.addItem(withTitle: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
                .target = self
            menu.addItem(
                withTitle: "Quit Witty", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            statusItem.menu = menu
            return
        }
        startWidgets()
    }

    func applicationWillTerminate(_ notification: Notification) {
        watchdog.stop()
        if !testing { startup.clear() }
    }

    @objc private func resumeWidgets() {
        guard recovering else { return }
        recovering = false
        statusItem.menu = nil
        startWidgets()
    }

    private func startWidgets() {
        if !testing, let previous = UserDefaults.standard.persistentDomain(forName: "local.nihal.LockWidgets") {
            WidgetSettings.migrate(previous, to: .standard)
        }
        if !testing {
            WidgetLibrary.user.reload()
            DistributedNotificationCenter.default().addObserver(
                self, selector: #selector(reloadWidgets), name: WidgetLibrary.changed, object: nil,
                suspensionBehavior: .coalesce)
        }
        feed.start()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.reloadWidgets()
            self.feed.refresh(self.settings.design, local: self.needsLocalReadings)
            self.checkWallpaper()
        }
        refreshTimer?.tolerance = 5
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggleManager)

        popover.delegate = self
        popover.behavior = .transient
        popover.animates = !testing
        var previousKinds = Set(settings.design.shown.map(\.kind))
        var previousCity = settings.design.city
        settings.onChange = { [weak self] in
            guard let self else { return }
            let kinds = Set(settings.design.shown.map(\.kind))
            if kinds != previousKinds || settings.design.city != previousCity {
                previousKinds = kinds
                previousCity = settings.design.city
                feed.refresh(settings.design)
            }
            if settings.design.shown.isEmpty {
                endPreview()
            } else if locked || settings.previewing {
                refresh()
            }
        }
        settings.onMenuResize = { [weak self] in
            DispatchQueue.main.async { self?.sizeMenu(animated: true) }
        }
        if space == nil { reportError() }

        let distributed = DistributedNotificationCenter.default()
        distributed.addObserver(
            self, selector: #selector(didLock), name: .init("com.apple.screenIsLocked"), object: nil,
            suspensionBehavior: .deliverImmediately)
        distributed.addObserver(
            self, selector: #selector(didUnlock), name: .init("com.apple.screenIsUnlocked"), object: nil,
            suspensionBehavior: .deliverImmediately)
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(
            self, selector: #selector(displaySlept),
            name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(
            self, selector: #selector(activeSpaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(checkWallpaper), name: NSApplication.didBecomeActiveNotification, object: nil
        )
        for name in [
            NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification,
            NSWorkspace.sessionDidBecomeActiveNotification,
        ] {
            workspace.addObserver(self, selector: #selector(syncSession), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(screenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        powerSource = IOPSNotificationCreateRunLoopSource(
            { pointer in
                guard let pointer else { return }
                Unmanaged<AppDelegate>.fromOpaque(pointer).takeUnretainedValue().powerChanged()
            }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let powerSource { CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .commonModes) }

        syncSession()
        if CommandLine.arguments.contains("--preview") { togglePreview() }
        #if TESTS
            if testing { testPreview() }
        #endif
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !recovering { openEditor() }
        return false
    }

    @objc func reloadWidgets() {
        guard !testing, WidgetLibrary.user.reload() else { return }
        feed.refresh(settings.design, local: needsLocalReadings)
        settings.objectWillChange.send()
        settings.onChange?()
        settings.onMenuResize?()
    }

    private func prepareManager() {
        guard popover.contentViewController == nil else { return }
        let manager = Manager(
            settings: settings, feed: feed, preview: { [weak self] in self?.togglePreview() },
            edit: { [weak self] in self?.openEditor() }, quit: { NSApp.terminate(nil) },
            checkUpdates: { [weak self] in self?.checkForUpdates() }, pasteboard: promptBoard)
        let controller = NSHostingController(rootView: manager)
        // Measure the destination without having AppKit jump to its preferred size.
        controller.sizingOptions = [.intrinsicContentSize]
        popover.contentViewController = controller
    }

    private var needsLocalReadings: Bool {
        settings.displayAwake
            && (locked || settings.previewing || popover.isShown
                || (settings.editorVisible && editor?.isVisible == true))
    }

    @objc func toggleManager() {
        guard let button = statusItem.button, !locked else { return }
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        if settings.previewing { endPreview() }
        reloadWidgets()
        settings.catalog = false
        prepareManager()
        feed.refresh(settings.design)
        sizeMenu()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func sizeMenu(animated: Bool = false) {
        guard let view = popover.contentViewController?.view else { return }
        view.layoutSubtreeIfNeeded()
        let target = view.fittingSize
        let animate =
            animated && popover.isShown && settings.motion
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if animate && menuResize?.target == target { return }
        stopMenuResize()
        let current = popover.contentSize
        guard animate, target.height != current.height else {
            popover.contentSize = target
            return
        }
        let link = view.displayLink(target: self, selector: #selector(resizeMenu(_:)))
        menuResize = (link, CACurrentMediaTime(), current.height, target)
        link.add(to: .main, forMode: .common)
    }

    @objc private func resizeMenu(_ link: CADisplayLink) {
        guard let resize = menuResize, resize.link === link else { return }
        let t = max(0, min(1, (link.targetTimestamp - resize.start) / Manager.navigationDuration))
        // Ease into the new size, then decelerate as the incoming page settles.
        let progress = 1 - pow(1 - t, 3) * (1 + 2 * t)
        let height = resize.from + (resize.target.height - resize.from) * progress
        let size = t == 1 ? resize.target : CGSize(width: resize.target.width, height: height.rounded())
        if size != popover.contentSize { popover.contentSize = size }
        if t == 1 { stopMenuResize() }
    }

    private func stopMenuResize() {
        menuResize?.link.invalidate()
        menuResize = nil
    }

    func popoverWillClose(_ notification: Notification) { stopMenuResize() }

    func popoverDidClose(_ notification: Notification) {
        // A queued size request can run while AppKit is dismissing the popover.
        stopMenuResize()
        if settings.catalog { settings.catalog = false }
        if !popover.isShown { popover.contentViewController = nil }
    }

    func openEditor() {
        guard !locked, let screen = NSScreen.screens.first else { return }
        reloadWidgets()
        feed.refresh(settings.design)
        endPreview()
        popover.close()
        NSApp.activate(ignoringOtherApps: true)
        if settings.showWallpaper || settings.design.tint == .wallpaper {
            feed.refreshWallpaper(force: true)
        }
        if let editor, editor.isMiniaturized { editor.deminiaturize(nil) }
        if let editor, editor.isVisible {
            editor.makeKeyAndOrderFront(nil)
            return
        }
        let content = Editor(
            settings: settings, feed: feed, screen: screen.frame.size,
            done: { [weak self] in self?.editor?.close() })
        let vc = NSHostingController(rootView: content)
        vc.sizingOptions = []
        let window = NSWindow(contentViewController: vc)
        window.title = "Witty"
        window.appearance = NSAppearance(named: .darkAqua)
        window.styleMask = [.titled, .closable, .resizable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentMinSize = NSSize(width: 950, height: 580)
        window.setContentSize(
            NSSize(
                width: min(1230, screen.visibleFrame.width - 70), height: min(740, screen.visibleFrame.height - 80)
            ))
        window.center()
        window.makeKeyAndOrderFront(nil)
        editor = window
        settings.editorVisible = true
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === editor else { return }
        // Drop the hosting controller and any web previews when the editor closes.
        editor = nil
        editorWasOpen = false
        feed.releaseWallpaperImage()
    }

    @objc func checkWallpaper() {
        guard editor?.isVisible == true, settings.editorVisible, !locked,
            settings.showWallpaper || settings.design.tint == .wallpaper
        else { return }
        feed.refreshWallpaper()
    }

    func powerChanged() {
        if needsLocalReadings && settings.design.tile(.battery)?.shown == true { feed.refreshBattery() }
    }

    @objc func displaySlept() {
        stopUnlockWatch()
        settings.displayAwake = false
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === editor else { return }
        let visible = window.occlusionState.contains(.visible)
        guard visible != settings.editorVisible else { return }
        settings.editorVisible = visible
        if visible && !locked {
            feed.refresh(settings.design)
            checkWallpaper()
        }
    }

    // A display or Space transition can reach us before the unlock notification.
    // Avoid redrawing locked panels on the desktop while waiting for the fallback timer.
    @discardableResult private func detectUnlock() -> Bool {
        guard locked, let state = sessionState else { return false }
        if state { sawLock = true }
        guard sawLock, !state else { return false }
        didUnlock()
        return true
    }

    @objc private func activeSpaceChanged() {
        if !detectUnlock() { checkWallpaper() }
    }

    @objc private func screenParametersChanged() {
        if !detectUnlock() { refresh() }
    }

    private func stopUnlockWatch() {
        unlockWatch?.invalidate()
        unlockWatch = nil
    }

    // Distributed notifications can arrive after the desktop is already visible.
    // Only arm the fallback after the session actually reports a lock.
    private func watchUnlock() {
        guard !testing, unlockWatch == nil else { return }
        sawLock = sawLock || sessionState == true
        let watch = Timer(timeInterval: 0.12, repeats: true) { [weak self] timer in
            guard let self, self.locked else {
                timer.invalidate()
                return
            }
            self.detectUnlock()
        }
        watch.tolerance = 0.02
        unlockWatch = watch
        RunLoop.main.add(watch, forMode: .common)
    }

    @objc func didLock() {
        panelExit.finish()
        reloadWidgets()
        popover.close()
        if !locked {
            retriedAttachment = false
            prepareAttachment()
            dismissPanels()
            editorWasOpen = editor?.isVisible == true
        }
        editor?.orderOut(nil)
        if editor != nil { settings.editorVisible = false }
        locked = true
        watchUnlock()
        feed.refresh(settings.design)
        endPreview()
    }

    @objc func didUnlock() {
        guard locked else { return }
        stopUnlockWatch()
        sawLock = false
        attachmentRetry?.invalidate()
        attachmentRetry = nil
        locked = false
        fadePanels()
        if editorWasOpen {
            settings.editorVisible = true
            editor?.orderFront(nil)
            checkWallpaper()
            editorWasOpen = false
        }
    }

    @objc func syncSession() {
        let current = sessionState
        // Retire panels before waking their animation loops and WebKit renderers.
        if locked && current == false { didUnlock() }
        if !settings.displayAwake { settings.displayAwake = true }
        guard let state = current else {
            feed.refresh(settings.design, local: needsLocalReadings)
            if locked { watchUnlock() }
            return
        }
        if state {
            if locked && settings.unavailable { prepareAttachment() }
            didLock()
        } else {
            feed.refresh(settings.design, local: needsLocalReadings)
            refresh()
        }
    }

    func togglePreview() {
        if previewEnd != nil {
            endPreview()
            return
        }
        guard !settings.design.shown.isEmpty, !locked else { return }
        prepareAttachment()
        guard !settings.unavailable else { return }
        feed.refresh(settings.design)
        popover.close()
        settings.previewing = true
        previewEnd = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
            self?.endPreview()
        }
        refresh()
    }

    private func fadePanels() {
        let outgoing = Array(panels.values)
        panels.removeAll()
        panelExit.begin(outgoing, animated: settings.fadeOnUnlock && settings.motion)
    }

    func endPreview() {
        let wasPreviewing = previewEnd != nil
        previewEnd?.invalidate()
        previewEnd = nil
        settings.previewing = false
        if wasPreviewing && !locked { fadePanels() } else { refresh() }
    }

    @objc func refresh() {
        guard !settings.unavailable, locked || previewEnd != nil, !settings.design.shown.isEmpty, let space else {
            dismissPanels()
            return
        }
        // A display can briefly be absent during wake. Keep the existing panels
        // until the new screen configuration or the unlock transition arrives.
        guard let screen = NSScreen.screens.first else { return }
        panelExit.finish()
        if settings.design.tint == .wallpaper { feed.refreshWallpaper(keepImage: editor != nil) }
        let active = settings.design.shown
        for kind in Array(panels.keys) where !active.contains(where: { $0.kind == kind }) {
            panels.removeValue(forKey: kind)?.dismiss()
        }
        for tile in active {
            let panel = panels[tile.kind] ?? TilePanel(tile: tile, settings: settings, feed: feed)
            panels[tile.kind] = panel
            if !settings.clicks && !panel.ignoresMouseEvents { panel.touch.clear() }
            panel.ignoresMouseEvents = !settings.clicks
            panel.position(tile, screen: screen.frame)
            if !panel.isVisible || !space.contains(panel) {
                space.attach(panel)
                panel.orderFrontRegardless()
                guard space.contains(panel) else {
                    dismissPanels()
                    reportError()
                    return
                }
            }
        }
    }

    func dismissPanels() {
        for panel in panels.values {
            panel.dismiss()
        }
        panels.removeAll()
    }

    private func prepareAttachment() {
        guard settings.unavailable else { return }
        if space == nil { space = LockSpace() }
        guard space != nil else { return }
        settings.unavailable = false
        statusItem.button?.image = MenuIcon.winkStack()
        statusItem.button?.toolTip = "Witty"
        settings.onMenuResize?()
    }

    func reportError() {
        previewEnd?.invalidate()
        previewEnd = nil
        settings.previewing = false
        settings.unavailable = true
        statusItem.button?.image = NSImage(
            systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Witty unavailable")
        statusItem.button?.toolTip = "Witty couldn’t attach to the lock screen."
        settings.onMenuResize?()
        guard locked, !retriedAttachment else { return }
        retriedAttachment = true
        attachmentRetry = Timer.scheduledTimer(withTimeInterval: 1, repeats: false) { [weak self] _ in
            guard let self, self.locked, self.sessionState == true else { return }
            self.prepareAttachment()
            self.refresh()
        }
    }
}

#if TESTS
    if CommandLine.arguments.contains("--stress") {
        runStress()
        exit(0)
    }
    if CommandLine.arguments.contains("--model") {
        checkLayout()
        exit(0)
    }
#endif

if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--upgrade-from" {
    do {
        try Upgrade.run(from: CommandLine.arguments[2])
        exit(0)
    } catch {
        FileHandle.standardError.write(Data(("Witty upgrade failed — " + error.localizedDescription + "\n").utf8))
        exit(1)
    }
}

if CommandLine.arguments.dropFirst().first == "widgets" {
    WidgetCommand.run(Array(CommandLine.arguments.dropFirst(2)))
}

let watchdog = Watchdog()
#if !TESTS
    if CommandLine.arguments.dropFirst().first == "--login-agent" {
        watchdog.start()
    } else if CommandLine.arguments.count == 1,
        Bundle.main.bundleURL.standardizedFileURL
            == FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications/Witty.app", isDirectory: true).standardizedFileURL,
        Providers.run(["/bin/launchctl"], ["kickstart", "gui/\(getuid())/com.buttercomputer.Witty"], timeout: 4)
            != nil
    {
        // Reopening the installed app after Quit should restore the managed job.
        // If the agent was unloaded, continue as a standalone app instead.
        exit(0)
    }
#endif

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
