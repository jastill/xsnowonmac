import AppKit
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var overlays: [OverlayWindow] = []
    private var views: [SnowView] = []
    private var statusItem: NSStatusItem!
    private var toggleItems: [(NSMenuItem, Settings.Key)] = []
    private var intensityItems: [NSMenuItem] = []

    private let tracker = WindowTracker()
    private let weather = Weather()
    private var timer: Timer?
    private var lastTick: CFTimeInterval = 0
    private var sinceWindowScan: Double = 1
    private var autoBlowCooldown: Double = 0
    private lazy var settingsWindow = SettingsWindowController(actions: SettingsActions(
        blowAway: { [weak self] in self?.blowAway() },
        sendSanta: { [weak self] in self?.sendSanta() },
        clearSnow: { [weak self] in self?.clearSnow() },
        quit: { NSApp.terminate(nil) }
    ))

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpMenu()
        buildOverlays()
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(spaceChanged),
                                                          name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(defaultsChanged),
                                               name: UserDefaults.didChangeNotification, object: nil)

        // The menu bar icon can end up hidden behind the notch or a crowded
        // menu bar, so the settings window is also reachable by shortcut.
        HotKeys.register(id: 1, keyCode: kVK_ANSI_S) { [weak self] in self?.showSettings() }
        HotKeys.register(id: 2, keyCode: kVK_ANSI_B) { [weak self] in self?.blowAway() }

        let firstLaunchKey = "hasShownSettings"
        if !UserDefaults.standard.bool(forKey: firstLaunchKey) {
            UserDefaults.standard.set(true, forKey: firstLaunchKey)
            showSettings()
        }

        lastTick = CACurrentMediaTime()
        let t = Timer(timeInterval: 1.0 / 30.0, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// Opening the app again while it is running brings up the settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    // MARK: - Overlays

    private var overlayLevel: NSWindow.Level {
        if Settings.shared.bool(.desktopMode) {
            // Just above the desktop icons, behind every app window.
            return NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        }
        // In front of app windows and the Dock, behind menus.
        return .statusBar
    }

    private func buildOverlays() {
        overlays.forEach { $0.orderOut(nil) }
        overlays.removeAll()
        views.removeAll()

        guard let primaryHeight = NSScreen.screens.first?.frame.height else { return }
        for screen in NSScreen.screens {
            let f = screen.frame
            // Quartz window coordinates start at the top left of the main screen.
            let cgFrame = CGRect(x: f.minX, y: primaryHeight - f.maxY, width: f.width, height: f.height)
            let window = OverlayWindow(screen: screen)
            let view = SnowView(frame: NSRect(origin: .zero, size: f.size), screenCGFrame: cgFrame)
            window.contentView = view
            window.level = overlayLevel
            window.orderFrontRegardless()
            overlays.append(window)
            views.append(view)
        }
    }

    @objc private func screensChanged() { buildOverlays() }

    @objc private func spaceChanged() {
        // Windows on the old Space are gone from view; drop their snow quietly.
        views.forEach { $0.removeLedges(letFall: false) }
    }

    // MARK: - Animation

    @objc private func tick() {
        let now = CACurrentMediaTime()
        let dt = min(0.1, now - lastTick)
        lastTick = now

        let settings = Settings.shared
        weather.enabled = settings.bool(.wind)
        weather.update(dt: dt)
        let wind = weather.isBlasting ? weather.wind : weather.wind * settings.number(.windStrength)

        sinceWindowScan += dt
        if sinceWindowScan >= 0.25 {
            sinceWindowScan = 0
            let wantWindows = settings.bool(.windowSnow) && !settings.bool(.desktopMode)
            let windows = wantWindows ? tracker.refresh() : []
            views.forEach { $0.updateWindows(windows) }
        }

        for view in views {
            view.step(dt: CGFloat(dt), wind: wind)
            view.needsDisplay = true
        }

        autoBlowCooldown -= dt
        if settings.bool(.autoBlow) && settings.bool(.groundSnow) && autoBlowCooldown <= 0
            && views.contains(where: { $0.isSnowedIn }) {
            blowAway()
        }
    }

    // MARK: - Menu

    private func setUpMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "❄︎"
        statusItem.button?.toolTip = "XSnowOnMac"

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let header = NSMenuItem(title: version.map { "XSnowOnMac \($0)" } ?? "XSnowOnMac",
                                action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        addToggle("Snowing", .snowing, to: menu, key: "s")
        let intensityMenu = NSMenu()
        for level in Intensity.allCases {
            let item = NSMenuItem(title: level.title, action: #selector(setIntensity(_:)), keyEquivalent: "")
            item.target = self
            item.tag = level.rawValue
            intensityMenu.addItem(item)
            intensityItems.append(item)
        }
        let intensityItem = NSMenuItem(title: "Amount of Snow", action: nil, keyEquivalent: "")
        intensityItem.submenu = intensityMenu
        menu.addItem(intensityItem)
        addToggle("Wind", .wind, to: menu)
        addToggle("Santa", .santa, to: menu)
        addToggle("Trees", .trees, to: menu)
        addToggle("Snow on the Ground", .groundSnow, to: menu)
        addToggle("Snow on Windows", .windowSnow, to: menu)
        addToggle("Behind Windows (Desktop Mode)", .desktopMode, to: menu)
        menu.addItem(.separator())

        let blow = NSMenuItem(title: "Blow Snow Away", action: #selector(blowAwayAction), keyEquivalent: "")
        blow.target = self
        menu.addItem(blow)
        let santaNow = NSMenuItem(title: "Send Santa Now", action: #selector(sendSanta), keyEquivalent: "")
        santaNow.target = self
        menu.addItem(santaNow)
        let clear = NSMenuItem(title: "Clear Snow", action: #selector(clearSnow), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)
        menu.addItem(.separator())
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(showSettingsAction), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        let quit = NSMenuItem(title: "Quit XSnowOnMac", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)

        statusItem.menu = menu
    }

    private func addToggle(_ title: String, _ key: Settings.Key, to menu: NSMenu, key keyEquivalent: String = "") {
        let item = NSMenuItem(title: title, action: #selector(toggleSetting(_:)), keyEquivalent: keyEquivalent)
        item.target = self
        item.representedObject = key.rawValue
        menu.addItem(item)
        toggleItems.append((item, key))
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let settings = Settings.shared
        for (item, key) in toggleItems {
            item.state = settings.bool(key) ? .on : .off
        }
        for item in intensityItems {
            item.state = item.tag == settings.intensity.rawValue ? .on : .off
        }
    }

    @objc private func toggleSetting(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let key = Settings.Key(rawValue: raw) else { return }
        Settings.shared.toggle(key)
        applySettings()
    }

    @objc private func setIntensity(_ sender: NSMenuItem) {
        Settings.shared.intensity = Intensity(rawValue: sender.tag) ?? .medium
    }

    @objc private func defaultsChanged() { applySettings() }

    @objc private func showSettingsAction() { showSettings() }

    @objc private func blowAwayAction() { blowAway() }

    private func showSettings() { settingsWindow.show() }

    private func blowAway() {
        let direction: CGFloat = Bool.random() ? 1 : -1
        weather.blast(direction: direction)
        views.forEach { $0.blowAway(direction: direction) }
        autoBlowCooldown = 10
    }

    @objc private func sendSanta() {
        views.first?.launchSanta()
    }

    @objc private func clearSnow() {
        views.forEach { $0.clearSnow() }
    }

    private func applySettings() {
        let settings = Settings.shared
        let level = overlayLevel
        overlays.forEach { $0.level = level }
        if !settings.bool(.windowSnow) || settings.bool(.desktopMode) {
            views.forEach { $0.removeLedges(letFall: true) }
        }
        if !settings.bool(.groundSnow) {
            views.forEach { $0.clearGround() }
        }
    }
}
