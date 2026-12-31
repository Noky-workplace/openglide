import AVFoundation
import AppKit
import Combine
import Speech
import DiveCore
import SwiftUI

/// The floating overlay, fed by the Engine.
struct Pill: View {
    @ObservedObject var engine: Engine
    var body: some View {
        Overlay(state: HUDState(engine), meter: engine.voice.meter, reply: engine.reply)
    }
}

extension HUDState {
    @MainActor init(_ engine: Engine) {
        // Quiet: only what the owner needs, so no steps and no "listening" while the microphone stays on.
        if engine.quietBar, engine.question == nil, !engine.listening {
            self.init(status: engine.notice ?? "", talkKey: engine.talkKey.shortcut.short, whole: true)
            return
        }
        self.init(status: engine.status, question: engine.question, listening: engine.listening, handsFree: engine.handsFree,
                  running: engine.running, rows: engine.rows.map { HUDState.Line(id: $0.id, text: $0.text) }, talkKey: engine.talkKey.shortcut.short)
    }
}

/// Shows or hides the Dock icon for "Menu bar only". Test runs never have one.
@MainActor func showDockIcon(windowOpen: Bool) {
    let wanted: NSApplication.ActivationPolicy = !testing && MenuBarOnly.dockIcon(on: MenuBarOnly.isOn(), windowOpen: windowOpen) ? .regular : .accessory
    if NSApp.activationPolicy() != wanted { NSApp.setActivationPolicy(wanted) }
}

@MainActor func openAccessibilitySettings() {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private var engine: Engine!
    private var panel: NSPanel!
    private var item: NSStatusItem!
    private var menu: NSMenu!
    private let modes = [NSMenuItem(title: "", action: #selector(setMode), keyEquivalent: ""), NSMenuItem(title: "", action: #selector(setMode), keyEquivalent: "")]
    private var watch: [Any] = []
    private var bag = Set<AnyCancellable>()
    private let hands = NSMenuItem(title: "", action: #selector(toggleHands), keyEquivalent: "")
    private let name = NSMenuItem(title: "", action: #selector(toggleName), keyEquivalent: "")
    private var home: NSWindow!

    func applicationDidFinishLaunching(_: Notification) {
        engine = Engine()
        PrivacyMode.shared.engine = engine
        PhoneLink.shared.start(engine)
        let host = NSHostingController(rootView: Pill(engine: engine))
        host.sizingOptions = .preferredContentSize
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentViewController = host
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        engine.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in self?.place() }.store(in: &bag)

        home = makeHomeWindow(HomeWindow(engine: engine))
        if !home.setFrameUsingName("OpenGlide") { home.center() }
        home.setFrameAutosaveName("OpenGlide")
        // Menu bar only: the Dock icon leaves with the window. A minimized window is not closed and keeps it.
        NotificationCenter.default.publisher(for: NSWindow.willCloseNotification, object: home)
            .sink { _ in MainActor.assumeIsolated { showDockIcon(windowOpen: false) } }.store(in: &bag)
        let bar = NSMenu(), appItem = NSMenuItem(), appMenu = NSMenu()
        func put(_ menu: NSMenu, _ english: String, _ action: Selector, _ key: String, target: AnyObject? = nil) {
            let item = NSMenuItem(title: "", action: action, keyEquivalent: key)
            item.target = target; menu.addItem(item); MenuWords.name(item, english)
        }
        put(appMenu, "Settings…", #selector(showHome), ",", target: self)
        appMenu.addItem(.separator())
        put(appMenu, "Close Window", #selector(NSWindow.performClose(_:)), "w")
        put(appMenu, "Quit OpenGlide", #selector(NSApplication.terminate(_:)), "q")
        appItem.submenu = appMenu
        bar.addItem(appItem)
        // Without this menu, paste does not work in the key and address fields.
        let editItem = NSMenuItem(), edit = NSMenu()
        MenuWords.add { edit.title = tr("Edit") }
        for (name, action, key) in [("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")] {
            put(edit, name, action, key)
        }
        editItem.submenu = edit
        bar.addItem(editItem)
        NSApp.mainMenu = bar

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        refreshIcon()
        let menu = NSMenu()
        let hold = Self.header("", symbol: "option"); menu.addItem(hold)
        MenuWords.add { [engine] in if let engine { hold.title = tr("Hold \(engine.talkKey.shortcut.name) and speak") } }
        engine.talkKey.$shortcut.sink { [weak self] s in
            hold.title = tr("Hold \(s.name) and speak")
            hold.image = NSImage(systemSymbolName: s == .standard ? "option" : "keyboard", accessibilityDescription: nil)
            // The window and the overlay name the shortcut too.
            DispatchQueue.main.async { self?.engine.objectWillChange.send() }
        }.store(in: &bag)
        menu.addItem(Self.header("Any click or key press stops it", symbol: "stop.circle"))
        menu.addItem(.separator())
        hands.target = self; hands.image = NSImage(systemSymbolName: "mic", accessibilityDescription: nil); menu.addItem(hands); MenuWords.name(hands, "Keep listening")
        name.target = self; name.image = NSImage(systemSymbolName: "text.bubble", accessibilityDescription: nil); menu.addItem(name); MenuWords.name(name, "Only listen after \"OpenGlide\"")
        engine.$nameOnly.sink { [name] on in name.state = on ? .on : .off }.store(in: &bag)
        engine.$handsFree.sink { [weak self] on in
            self?.hands.state = on ? .on : .off
            DispatchQueue.main.async { self?.refreshIcon() }
        }.store(in: &bag)
        menu.addItem(.separator())
        if #available(macOS 14, *) { let risky = NSMenuItem.sectionHeader(title: ""); menu.addItem(risky); MenuWords.name(risky, "Risky steps") }
        for (n, m) in modes.enumerated() { m.target = self; m.tag = n; menu.addItem(m); MenuWords.name(m, n == 0 ? "Never ask" : "Ask before risky steps") }
        engine.$asks.sink { [modes] on in modes[0].state = on ? .off : .on; modes[1].state = on ? .on : .off }.store(in: &bag)
        menu.addItem(.separator())
        let show = NSMenuItem(title: "", action: #selector(showHome), keyEquivalent: ",")
        show.target = self; show.image = NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil); menu.addItem(show); MenuWords.name(show, "Show OpenGlide")
        let access = NSMenuItem(title: "", action: #selector(settings), keyEquivalent: "")
        access.target = self; access.image = NSImage(systemSymbolName: "accessibility", accessibilityDescription: nil); menu.addItem(access); MenuWords.name(access, "Accessibility Settings…")
        menu.addItem(.separator())
        put(menu, "Quit OpenGlide", #selector(NSApplication.terminate(_:)), "q")
        self.menu = menu
        // One click starts or stops listening. A right-click, or a click with Control, opens the menu.
        item.button?.target = self; item.button?.action = #selector(clickedIcon)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        MenuWords.add { [weak self] in
            self?.item.button?.toolTip = tr("Click to start or stop listening. Right-click for the menu.")
            self?.refreshIcon(); self?.engine.objectWillChange.send()
        }
        if !testing { Updater.shared.attach(menu); Updater.shared.start() }

        StalePermissions.clear(pictures: engine.pictures)
        // Shows Apple's own prompt. Only the owner can turn the switch on.
        let trusted = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        monitor()
        engine.talkKey.start { [weak self] in self?.talk($0) }
        if !trusted { waitForTrust() }
        if !testing, MenuBarOnly.windowAtStart(on: MenuBarOnly.isOn(), trusted: trusted && (!(engine.pictures || engine.liveScreen) || Look.allowed)) { showHome() }
        if CommandLine.arguments.contains(where: { $0.hasPrefix("--inspect") }) { Task { await Inspect.run() } }
        if CommandLine.arguments.contains(where: { $0.hasPrefix("--bench") }) { Task { await Bench.run(engine) } }
    }

    private func waitForTrust() {
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard AXIsProcessTrusted() else { return }
            timer.invalidate()
            MainActor.assumeIsolated { self?.monitor() }
        }
    }

    private func monitor() {
        watch.forEach(NSEvent.removeMonitor)
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let handler: (NSEvent) -> Void = { [weak self] e in MainActor.assumeIsolated { self?.saw(e) } }
        watch = [NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handler) as Any,
                 NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { e in handler(e); return e } as Any]
    }

    private func saw(_ e: NSEvent) {
        if Input.isOurs(e) { return }
        if engine.talkKey.saw(e) { return }
        // The owner touched the Mac: they are in charge.
        if testing {
            // Which kind of event and which program sent it. Never which key.
            let from = e.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) ?? -1
            engine.touchedBy.append("type \(e.type.rawValue) from \(from == 0 ? "hardware" : NSRunningApplication(processIdentifier: pid_t(from))?.bundleIdentifier ?? "pid \(from)"), front \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none")")
        }
        // Keys typed by another program, such as dictation, are not the owner taking over.
        if e.cgEvent.map({ $0.getIntegerValueField(.eventSourceUnixProcessID) != 0 }) == true { return }
        if engine.eyes, e.type == .leftMouseDown, let place = e.cgEvent?.location { engine.gaze.clicked(place) }
        engine.touched(escape: e.type == .keyDown && e.keyCode == 53)
    }

    private func talk(_ a: TalkPress.Action) {
        switch a {
        case .start: engine.keyDown()
        case .stop: engine.keyUp()
        case .toggleHandsFree: toggleHands()
        case .none: break
        }
    }

    /// A line in the menu that explains and does nothing.
    private static func header(_ title: String, symbol: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        item.isEnabled = false
        if !title.isEmpty { MenuWords.name(item, title) }
        return item
    }

    /// The menu bar mark, the app icon's bars and dot: bars light up while you hold the key, the dot opens to a ring
    /// in hands-free, and three dots show while it works.
    private func refreshIcon() {
        let (lit, dot, label): (Bool, Mark.Dot, String) = engine.listening ? (true, .solid, "OpenGlide, listening") : engine.running ? (false, .three, "OpenGlide, working")
            : engine.handsFree ? (true, .ring, "OpenGlide, hands-free") : (false, .solid, "OpenGlide")
        guard item.button?.image?.accessibilityDescription != tr(label) else { return }
        item.button?.image = Mark.menuBar(bars: lit, dot: dot, label: tr(label))
    }

    private var asked: String?

    private func place() {
        refreshIcon()
        // VoiceOver reads a new question out loud, since the overlay never takes focus.
        if let q = engine.question, q != asked {
            NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: tr("OpenGlide asks: \(q)"), .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
        asked = engine.question
        panel.ignoresMouseEvents = engine.question == nil
        guard engine.quietBar ? engine.question != nil || engine.listening || engine.notice != nil : engine.visible else { return panel.orderOut(nil) }
        panel.layoutIfNeeded()
        let area = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        panel.setFrameOrigin(NSPoint(x: area.midX - panel.frame.width / 2, y: area.minY + 28))
        panel.orderFrontRegardless()
    }

    @objc private func clickedIcon() {
        let e = NSApp.currentEvent
        if e?.type != .rightMouseUp, e?.modifierFlags.contains(.control) != true {
            // Nothing can hear yet: show what is missing.
            if !engine.handsFree, !engine.canListen || engine.needsAI || !AXIsProcessTrusted() { showHome() }
            return toggleHands()
        }
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func toggleHands() {
        // A connected voice model takes the double tap. Hands-free in the window stays OpenGlide's own speech.
        if VoiceChoice.saved.provider != .local, !engine.handsFree { return VoiceLink.shared.toggle(engine) }
        engine.setHandsFree(!engine.handsFree)
    }
    @objc private func toggleName() { engine.nameOnly.toggle() }
    @objc private func setMode(_ m: NSMenuItem) { engine.asks = m.tag == 1 }
    @objc private func settings() { openAccessibilitySettings() }
    @objc private func showHome() { showDockIcon(windowOpen: true); bringForward(); home.makeKeyAndOrderFront(nil) }
    /// The Dock icon, Spotlight or Launchpad, while Dive is already open.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool { showHome(); return false }
    func applicationWillTerminate(_: Notification) { VoiceLink.shared.stop(nil); engine.shutdown(); }
}

/// Reads Brave's control list and clicks nothing. Saves roles and timings, and
/// names only for text fields, so tab and page titles stay out of the file.
/// --inspect-find also saves the names that hold the words asked for, cut to 40 characters, in a file only this user can read.
@MainActor enum Inspect {
    static func run() async {
        let target = CommandLine.arguments.contains("--inspect-spotify") ? "com.spotify.client" : "com.brave.Browser"
        var out: [String: Any] = ["trusted": AXIsProcessTrusted()]
        // --inspect-find=words: is a named control in the list the AI gets? Never switches flags or apps, never clicks.
        if let words = CommandLine.arguments.first(where: { $0.hasPrefix("--inspect-find=") })?.dropFirst(15) {
            // Short words match almost every name, and the file would hold most of the window.
            guard words.trimmingCharacters(in: .whitespaces).count >= 3 else {
                FileHandle.standardError.write(Data("--inspect-find needs at least 3 characters.\n".utf8))
                return NSApp.terminate(nil)
            }
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: target).first {
                out["find"] = await Screen().find(String(words), Front(pid: app.processIdentifier, name: "App", bundle: target))
            } else { out["app"] = "not running" }
            let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/OpenGlide/inspect-find.json")
            do {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                let data = try JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys])
                // Made private before any name is in it.
                if !FileManager.default.fileExists(atPath: file.path) { FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600]) }
                try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
                try data.write(to: file)
                print("Wrote \(file.path)")
            } catch {
                FileHandle.standardError.write(Data("Could not write \(file.path): \(error.localizedDescription)\n".utf8))
            }
            return NSApp.terminate(nil)
        }
        if let app = NSRunningApplication.runningApplications(withBundleIdentifier: target).first {
            let screen = Screen(), front = Front(pid: app.processIdentifier, name: "App", bundle: target)
            let back = NSWorkspace.shared.frontmostApplication
            let pid = app.processIdentifier
            func shape(_ name: String) async {
                guard let shot = await screen.scan(front) else { out[name] = "no window"; return }
                out[name] = ["items": shot.items.count, "ms": Int(shot.ms), "fields": shot.targets.filter(\.isField).map { "\($0.role): \($0.label)" }]
            }
            _ = await screen.probe(pid, flag: "AXEnhancedUserInterface", on: false)
            if let url = app.bundleURL { _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: .init()) }
            try? await sleepMS(2000)
            out["0_before"] = await screen.probe(pid, flag: nil); await shape("0_scan")
            out["1_enhanced"] = await screen.probe(pid, flag: "AXEnhancedUserInterface")
            if target == "com.spotify.client" { out["1_manual"] = await screen.probe(pid, flag: "AXManualAccessibility") }
            for n in 1...6 { try? await sleepMS(400); await shape("2_after_\(n * 400)ms") }
            out["3_later"] = await screen.probe(pid, flag: nil)
            for (name, ms) in [("app_300ms", 300), ("again_300ms", 300), ("long_5s", 5000)] {
                guard let shot = await screen.scan(front, budget: .milliseconds(ms)) else { out[name] = "no window"; continue }
                var roles: [String: Int] = [:]
                shot.targets.forEach { roles[$0.role, default: 0] += 1 }
                out[name] = ["ms": Int(shot.ms), "complete": shot.complete, "items": shot.items.count, "roles": roles,
                             "fields": shot.targets.enumerated().filter { $0.element.isField }.map { "\($0.offset + 1) \($0.element.role): \($0.element.label)" }]
            }
            if let url = back?.bundleURL { _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: .init()) }
        } else { out["app"] = "not running" }
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/OpenGlide/inspect.json")
        try? JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]).write(to: file)
        NSApp.terminate(nil)
    }
}

/// A fixed check on Calculator. It takes no outside input, so no other
/// program can use it to drive the Mac.
@MainActor enum Bench {
    /// Seconds since a real key, click or mouse move. Dive's own events do not count.
    private static func idle() -> Double {
        [CGEventType.keyDown, .leftMouseDown, .mouseMoved].map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min() ?? 0
    }

    static func run(_ engine: Engine) async {
        // Drawing the window needs no Accessibility, so it does not wait for it.
        if !CommandLine.arguments.contains(where: { ["--bench-window", "--bench-voice", "--bench-reflex", "--bench-listen", "--bench-here"].contains($0) }) { for _ in 0..<600 where !AXIsProcessTrusted() { try? await sleepMS(500) } }
        if CommandLine.arguments.contains("--bench-window") {
            // Draws the window to a file without showing it.
            let v = NSHostingView(rootView: HomeWindow(engine: engine, page: .ai))
            v.frame.size = NSSize(width: 780, height: 620); v.layoutSubtreeIfNeeded()
            // Give the AI check a moment, so the picture shows what it found.
            try? await sleepMS(3000); v.layoutSubtreeIfNeeded()
            if let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) { v.cacheDisplay(in: v.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "/tmp/openglide-window.png")) }
            return save([["mode": "window"]])
        }
        if CommandLine.arguments.contains("--bench-reflex") { return save(await reflex(engine)) }
        if CommandLine.arguments.contains("--bench-ears") { return save(await ears(engine)) }
        if CommandLine.arguments.contains("--bench-here") { return save(await here()) }
        if CommandLine.arguments.contains("--bench-listen") { return save(await listen()) }
        if CommandLine.arguments.contains("--bench-voice") { return save(await voice(engine.speaker)) }
        try? await sleepMS(5000)
        // Wait for a quiet moment, so the test does not fight the owner.
        for _ in 0..<1000 where idle() < 20 { try? await sleepMS(500) }
        guard idle() >= 20 else { NSApp.terminate(nil); return }
        var rows: [[String: Any]] = []
        if CommandLine.arguments.contains("--bench-hands") { rows = await hands(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-orders") { rows = await orders(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-phone") { rows = await phone(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-apps") { rows = await others(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-dial") { return save(await dial()) }
        if CommandLine.arguments.contains("--bench-typed") { rows = await typed(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-sight") { rows = await sight(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-hold") { rows = await hold(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-live") { rows = await live(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-outline") {
            engine.fence = ["com.apple.findmy"]; engine.asks = false
            let screen = Screen()
            engine.handle("open Find My", from: .now)
            for _ in 0..<400 where engine.running { try? await sleepMS(25) }
            guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.findmy").first?.processIdentifier else { return save(rows) }
            let find = Front(pid: pid, name: "Find My", bundle: "com.apple.findmy")
            for _ in 0..<12 {
                rows.append(["mode": "front \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none")", "words": await screen.words(pid).count, "controls": await screen.scan(find)?.items.count ?? -1, "touches": engine.touches, "idle": Int(idle())])
                try? await sleepMS(400)
            }
            rows.append(["mode": "first", "tree": await screen.outline(pid)])
            if Front.current()?.pid == pid {
                engine.handle("click Devices", from: .now)
                for _ in 0..<800 where engine.running { try? await sleepMS(25) }
                try? await sleepMS(2500)
                rows.append(["mode": "devices", "lane": engine.lastTiming["lane"] ?? "", "words": await screen.words(pid).count, "tree": await screen.outline(pid)])
            }
            return save(rows)
        }
        if CommandLine.arguments.contains("--bench-scroll") {
            // Notification Center first: only its structure is saved, and nothing in it goes to the AI.
            let nc = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui").first?.processIdentifier ?? 0, screen = Screen()
            let nf = Front(pid: nc, name: "Notification Center", bundle: "com.apple.notificationcenterui")
            for round in 1...2 {
                let before = await screen.parts(nc)
                engine.handle("open my notifications", from: .now)
                for _ in 0..<300 where engine.running { try? await sleepMS(25) }
                var roles: [String: Int] = [:]
                await screen.scan(nf)?.targets.forEach { roles[$0.role, default: 0] += 1 }
                rows.append(["mode": "notifications \(round)", "parts_before": before, "parts": await screen.parts(nc), "status": engine.status, "ms": engine.lastTiming["total_ms"] ?? -1, "lines": await screen.words(nc).count, "roles": roles])
            }
            _ = await screen.pressClock(); try? await sleepMS(900)
            rows.append(["mode": "closed again", "parts": await screen.parts(nc)])
            if CommandLine.arguments.contains("--notes-only") { return save(rows) }
            for text in ["open the Wikipedia article about Saturn", "scroll to the bottom", "scroll to the top", "keep scrolling", "scroll through this article until you find out who discovered Titan, and tell me"] {
                guard await calm() else { rows.append(["mode": "gave up, Mac in use"]); break }
                let base = engine.touches, from = ContinuousClock.now
                var places: [Int?] = []
                func place() async { if let f = Front.current() { places.append(await screen.layout(f.pid)) } }
                await place()
                engine.handle(text, from: .now)
                if text == "keep scrolling" { for _ in 0..<4 { try? await sleepMS(1000); await place() }; engine.touched(escape: true) }
                for _ in 0..<2400 where engine.running { try? await sleepMS(25) }
                await place()
                rows.append(["mode": text, "status": engine.status, "plan": engine.planned, "rounds": engine.lastTiming["rounds"] ?? 0, "steps": engine.lastTiming["steps"] ?? 0, "failed": engine.lastTiming["failed"] ?? false,
                             "seconds": from.duration(to: .now).ms / 1000, "different_places": "\(Set(places).count) of \(places.count)", "page": await engine.testPageTitle(), "owner_touched": engine.touches - base])
                try? await sleepMS(800)
            }
            return save(rows)
        }
        if CommandLine.arguments.contains("--bench-find") { rows = await find(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-together") { rows = await together(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-places") { rows = await places(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-keys") { rows = await tabKeys(engine); return save(rows) }
        if CommandLine.arguments.contains("--bench-modes") { rows = await modes(engine); return save(rows) }
        let web = CommandLine.arguments.contains("--bench-web"), music = CommandLine.arguments.contains("--bench-spotify")
        let script = music ? ["search Coldplay on Spotify", "open Spotify and search for Daft Punk", "open Calculator", "open Spotify, search for Radiohead and open the artist page", "open Calculator", "open Spotify and show me my Liked Songs", "in Spotify type Coldplay in the search box"]
                   : web ? ["open Brave Browser", "search Wikipedia for Saturn", "scroll down", "look for the planet Jupiter over on Wikipedia", "open Brave Browser", "open the talk page for this article"]
                   : ["open Calculator", "click 7", "click 8", "click 9", "scroll down", "press escape",
                      "clear it then work out 12 times 3", "clear it then work out 45 plus 6", "clear it then work out 100 divided by 4"]
        for phrase in script {
            let spoken = engine.speaker.began.count
            engine.handle(phrase, from: .now)
            // No one answers in a bench. A question left open would hold up every phrase after it, so it gets a no after 2 seconds.
            var open = 0, declined: String?
            for _ in 0..<600 where engine.running {
                open = engine.question == nil ? 0 : open + 1
                if open >= 80 { declined = engine.question; open = 0; engine.reply(false) }
                try? await sleepMS(25)
            }
            if let q = engine.question { declined = q; engine.reply(false); for _ in 0..<200 where engine.running { try? await sleepMS(25) } }
            var row = engine.lastTiming
            row["spoken"] = Array(engine.speaker.began.dropFirst(spoken))
            row["declined"] = declined
            row["title"] = web ? await engine.testPageTitle() : nil
            row["front"] = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none"
            row["owner_idle_s"] = Int(idle())
            row["unread"] = engine.unread
            row["microphone_allowed"] = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
            row["plan"] = engine.planned
            // What got the click. A click on a row goes to the link or button in it that opens the thing.
            row["clicked"] = engine.clicked
            row["phrase"] = phrase; row["status"] = engine.status
            // "Done" is only what the engine says. These two requests are judged by the page that is there at the end.
            // The page may still be loading, so it gets 5 seconds, which total_ms does not count.
            if music, let name = phrase.contains("artist page") ? "Radiohead" : phrase.contains("Liked Songs") ? "Liked Songs" : nil {
                let done = ContinuousClock.now
                var there = false
                while !there, done.duration(to: .now) < .seconds(5) {
                    if let front = Front.current(), front.bundle == "com.spotify.client", let shot = await Screen().scan(front) { there = Proof.opened(name, in: shot.targets) }
                    if !there { try? await sleepMS(100) }
                }
                row["reached"] = there
                row["reached_ms_after_done"] = there ? Int(done.duration(to: .now).ms) : nil
                if !there { row["failed"] = true; row["why"] = "the \(name) page did not open" }
            }
            try? await sleepMS(250)
            row["display"] = await engine.calculatorDisplay()
            if music, let front = Front.current(), front.bundle == "com.spotify.client", let shot = await Screen().scan(front) {
                var roles: [String: Int] = [:]
                shot.targets.forEach { roles[$0.role, default: 0] += 1 }
                row["roles"] = roles; row["items"] = shot.items.count; row["complete"] = shot.complete
                row["hits"] = shot.targets.enumerated().filter { $0.element.label.range(of: "coldplay|daft punk|radiohead|liked songs", options: [.regularExpression, .caseInsensitive]) != nil }.prefix(12).map { "\($0.offset + 1) \($0.element.role) \($0.element.label.prefix(60))" }
                row["window"] = await Screen().title(front.pid)
            }
            rows.append(row)
            try? await sleepMS(700)
        }
        save(rows)
    }

    private static let giveUp = ContinuousClock.now + .seconds(560)
    /// Waits until the owner has left the Mac alone for 20 seconds.
    private static func calm() async -> Bool {
        while idle() < 20 { if ContinuousClock.now > giveUp { return false }; try? await sleepMS(250) }
        return true
    }

    private static func speak(_ text: String, to file: URL?) async {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        p.arguments = (file.map { ["-o", $0.path, "--data-format=LEF32@16000"] } ?? []) + [text]
        await withCheckedContinuation { done in p.terminationHandler = { _ in done.resume() }; do { try p.run() } catch { p.terminationHandler = nil; done.resume() } }
    }

    /// AI listening with the Mac's own voices: what was said, what Gemini heard, and how long after the last word.
    /// The sound is made in files and is never played. No microphone, no screen, no names of the owner's own apps.
    /// It stops at the first refusal, so it never uses up the owner's free limit by trying again.
    private static func listen() async -> [[String: Any]] {
        var rows: [[String: Any]] = [], sounds: [[Float]] = []
        let fake = CommandLine.arguments.contains("--stand-in"), list = await voices()
        for o in EarTest.orders {
            guard let name = EarTest.voice(o.voice, in: list) else { sounds.append([]); continue }
            let s = await LiveEyeTest.voice(o.say, by: name)
            sounds.append(Array(s.prefix(EarTest.spoken(s))))
        }
        let ear = LiveEar(), mine = UserDefaults.standard.string(forKey: "alsoSpeaks") ?? SpeechLanguage.likely(Locale.preferredLanguages)
        var problem = ""
        ear.onProblem = { problem = $0 }
        ear.names = { EarTest.names }
        ear.language = SpeechLanguage.current.id; ear.also = mine
        let first: [String: Any] = ["mode": "setup", "language": ear.language, "also": mine, "orders": EarTest.orders.count, "with_sound": sounds.filter { $0.count > 1600 }.count,
                                    "voices": ["en", "zh_HK", "zh_CN"].map { "\($0): \(EarTest.voice($0, in: list) ?? "none")" }]
        if fake { LiveEar.server = URL(string: "ws://127.0.0.1:8765")!; ear.key = "test" } else {
            let k = KeyStore.quietly(LiveWords.host)
            guard let key = k.key, !key.isEmpty else { return [first, ["mode": "stopped", "why": k.allowed ? "no Gemini key is saved" : "macOS wants to ask before this copy may read the key"]] }
            ear.key = key
        }
        rows.append(first)
        var asked = 0
        for (i, o) in EarTest.orders.enumerated() where sounds[i].count > 1600 {
            ear.also = o.also ?? mine
            ear.clear(); ear.wake()
            try? await sleepMS(700)
            // The app reads for the last time after a quarter second of quiet.
            let voice = sounds[i], whole = voice + [Float](repeating: 0, count: 4000), from = ContinuousClock.now
            var changes: [(ms: Int, text: String)] = []
            func look() { if ear.said != changes.last?.text ?? "" { changes.append((Int(from.duration(to: .now).ms), ear.said)) } }
            ear.onLate = { _ in look() }
            // At the speed of a real voice, by the clock.
            while true {
                let n = min(whole.count, Int(from.duration(to: .now).ms * 16))
                if n >= whole.count { break }
                if n > 1600 { _ = await ear.hear(Array(whole.prefix(n)), last: false) }
                look(); try? await sleepMS(50)
            }
            asked += 1
            let text = await ear.hear(whole, last: true), done = Int(from.duration(to: .now).ms), spoken = voice.count / 16
            look()
            let count = EarTest.wrong(o, heard: text ?? "")
            rows.append(["mode": "order", "voice": o.voice, "also": ear.also, "said": o.say, "heard": text ?? "", "wrong": count.wrong, "words": count.of, "sound_ms": spoken,
                         "first_words_ms": changes.first.map { $0.ms } ?? -1, "stood_still_ms": changes.last.map { $0.ms - spoken } ?? -1, "final_ms": done - spoken,
                         "ending": ear.ending, "lag_ms": ear.lag, "trouble": ear.trouble, "changes": changes.map { "\($0.ms - spoken) \($0.text)" }])
            keep(rows)
            if !problem.isEmpty { break }
        }
        if fake { rows += await stuck(ear) }
        ear.stop()
        return rows + [["mode": "end", "orders_sent": asked, "connections": ear.opened, "problem": problem]]
    }

    /// The speech model on this Mac, with the Mac's own voices, through the hands-free microphone code. Nothing leaves the Mac.
    /// `-speechLanguage yue-Hant-HK` picks the language for this run only. Run it from the repository, or from the app.
    private static func here() async -> [[String: Any]] {
        let support = URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/Support")
        let own = Dictionary(uniqueKeysWithValues: ["parakeet", "sensevoice"].map { ($0, support.appendingPathComponent($0 + ".py").path) }).filter { FileManager.default.fileExists(atPath: $0.value) }
        let began = ContinuousClock.now, ear = Parakeet(scripts: own.isEmpty ? nil : own), list = await voices()
        for _ in 0..<600 where !ear.ready { try? await sleepMS(50) }
        var rows: [[String: Any]] = [["mode": "setup", "language": SpeechLanguage.current.id, "model": ear.name, "ready": ear.ready, "ready_ms": Int(began.duration(to: .now).ms),
                                      "voices": ["en", "zh_HK", "zh_CN"].map { "\($0): \(EarTest.voice($0, in: list) ?? "none")" }]]
        guard ear.ready else { return rows }
        let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
        for o in EarTest.orders where o.also == nil {
            guard let name = EarTest.voice(o.voice, in: list) else { continue }
            let said = await LiveEyeTest.voice(o.say, by: name), voice = Array(said.prefix(EarTest.spoken(said)))
            guard voice.count > 1600 else { continue }
            let mic = OpenMic { ear }
            var text = "", took = -1, missed = false
            let from = ContinuousClock.now, end = 500 + voice.count / 16
            mic.onWords = { t, _ in text += (text.isEmpty ? "" : " | ") + t; took = Int(from.duration(to: .now).ms) - end }
            mic.onMissed = { missed = true }
            for n in 0..<(end + 2500) / 20 {
                guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 320), let to = b.floatChannelData?[0] else { break }
                b.frameLength = 320
                for i in 0..<320 { let at = n * 320 + i - 8000; to[i] = voice.indices.contains(at) ? voice[at] : Float.random(in: -0.0004...0.0004) }
                if let block = SpeechBlock(b, time: ProcessInfo.processInfo.systemUptime) { mic.feed(block) }
                while from.duration(to: .now) < .milliseconds((n + 1) * 20) { try? await sleepMS(4) }
            }
            let count = EarTest.wrong(o, heard: text)
            rows.append(["mode": "order", "voice": o.voice, "said": o.say, "heard": text, "order": Han.order(text) ?? "", "wrong": count.wrong, "words": count.of, "sound_ms": voice.count / 16, "after_ms": took, "missed": missed, "reads": mic.reads])
        }
        return rows
    }

    /// A short order whose first turn brings no words, through the real hands-free microphone code: how long after the voice the words are taken.
    private static func stuck(_ ear: LiveEar) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        FileManager.default.createFile(atPath: "/tmp/stuck", contents: nil)
        defer { try? FileManager.default.removeItem(atPath: "/tmp/stuck") }
        let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
        for patient in [true, false, true, false] {
            let mic = OpenMic { ear }
            var took: Double?, text = "", missed = false
            mic.patient = patient
            mic.onWords = { t, q in text = t; took = q }; mic.onMissed = { missed = true }
            ear.clear(); ear.wake(); try? await sleepMS(700)
            // Half a second of a quiet room, 0.8 seconds of voice, then quiet. 20 ms at a time, by the clock.
            let from = ContinuousClock.now
            for n in 0..<350 where took == nil && !missed {
                guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 320), let to = b.floatChannelData?[0] else { break }
                b.frameLength = 320
                for i in 0..<320 { to[i] = n >= 25 && n < 65 ? 0.2 * sin(Float(n * 320 + i) * 0.08) : 0.0003 }
                if let block = SpeechBlock(b, time: ProcessInfo.processInfo.systemUptime) { mic.feed(block) }
                while from.duration(to: .now) < .milliseconds((n + 1) * 20) { try? await sleepMS(4) }
            }
            rows.append(["mode": "short order without words at first", "way": patient ? "before" : "now", "quiet_ms": took.map { Int($0 * 1000) } ?? -1, "heard": text, "missed": missed, "reads": mic.reads])
        }
        return rows
    }

    private static func voices() async -> String {
        await Task.detached {
            let p = Process(), out = Pipe()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/say"); p.arguments = ["-v", "?"]; p.standardOutput = out
            guard (try? p.run()) != nil else { return "" }
            let data = out.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            return String(decoding: data, as: UTF8.self)
        }.value
    }

    /// Plays spoken replies out loud and times them. It needs no screen and no microphone, and saves no setting.
    /// A test server at localhost gives three addresses: /v1 plays, /slow/v1 is silent for 8 seconds and /cut/v1 ends in the middle.
    private static func voice(_ speaker: Speaker) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        func run(_ name: String, _ voice: SpokenVoice, _ body: () async -> Void) async {
            speaker.settings = SpokenReplies(when: .always, voice: voice)
            let from = ContinuousClock.now, before = speaker.began.count
            var first: Int?, end = 0
            let watch = Task { @MainActor in
                while !Task.isCancelled { if first == nil, speaker.isAudible { first = Int(from.duration(to: .now).ms) }; try? await sleepMS(5) }
            }
            await body()
            for _ in 0..<2400 where speaker.isSpeaking { try? await sleepMS(5) }
            end = Int(from.duration(to: .now).ms); watch.cancel()
            rows.append(["mode": name, "first_sound_ms": first ?? -1, "end_ms": end, "began": Array(speaker.began.dropFirst(before)), "problem": speaker.problem ?? "", "still_speaking": speaker.isSpeaking])
            try? await sleepMS(400)
        }
        let auto = SpokenVoice.system(nil), answer = "Done. The calculator shows eighty four."
        func server(_ path: String) -> SpokenVoice { .server(address: "http://127.0.0.1:8765\(path)/v1", model: "kokoro", voice: "af_heart") }
        await run("Mac voice, one answer", auto) { speaker.say(answer, language: "en-US") }
        await run("two answers, one after the other", auto) { speaker.say(answer, language: "en-US"); speaker.say("Spotify is open.", language: "en-US") }
        await run("progress, then the answer replaces it", auto) { speaker.sayProgress("Still working on it.", language: "en-US"); try? await sleepMS(300); speaker.say(answer, language: "en-US") }
        await run("stop after half a second", auto) { speaker.say(answer, language: "en-US"); try? await sleepMS(500); speaker.stop() }
        await run("server voice", server("")) { speaker.say(answer, language: "en-US") }
        await run("server voice, stop after a second", server("")) { speaker.say(answer, language: "en-US"); try? await sleepMS(1000); speaker.stop() }
        await run("server cut in the middle", server("/cut")) { speaker.say(answer, language: "en-US") }
        await run("server silent, Mac voice instead", server("/slow")) { speaker.say(answer, language: "en-US") }
        await run("server gone, Mac voice instead", .server(address: "http://127.0.0.1:8766/v1", model: "kokoro", voice: "af_heart")) { speaker.say(answer, language: "en-US") }
        return rows
    }

    /// Opens the real microphone while this Mac speaks, to see if it hears itself.
    private static func ears(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        for _ in 0..<200 where !engine.speechReady { try? await sleepMS(100) }
        for echo in [false, true] {
            let mic = OpenMic { engine.parakeet }
            var missed = 0, heard = false, count = 0, problem = ""
            mic.onWords = { t, _ in count += 1; if t.lowercased().contains("elephant") { heard = true } }
            mic.onMissed = { missed += 1 }
            do { try await mic.start(cancelEcho: echo) } catch { problem = error.localizedDescription }
            try? await sleepMS(2000)
            await speak("The purple elephant is dancing.", to: nil)
            try? await sleepMS(1800)
            rows.append(["mode": "real microphone, echo cancelling \(echo)", "format": mic.format, "echo_on": mic.echoCancelled, "blocks": mic.blocks, "peak": Double(mic.peak), "floor": Double(mic.floor), "begun": mic.begun, "reads": mic.reads, "missed": missed,
                         "heard_this_mac_speak": heard, "phrases": count, "problem": problem, "owner_idle_s": Int(idle())])
            mic.stop(); try? await sleepMS(800)
        }
        return rows
    }

    /// Fixed spoken phrases go through the same path as the microphone. Then the real microphone is
    /// opened while this Mac speaks, to see if it hears itself. Only yes or no and counts are saved.
    private static func hands(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("dive-say.wav")
        engine.fence = ["com.apple.calculator"]
        var left = false, first = true, base = 0
        func play(_ text: String, gap: Double) async {
            // The owner is back, or another app is in front: do nothing more.
            if !first, engine.touches > base || Front.current()?.bundle != "com.apple.calculator" { left = true }
            first = false
            if left { return }
            await speak(text, to: file)
            guard let audio = try? AVAudioFile(forReading: file) else { return }
            var quiet = gap
            while true {
                guard let b = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 512) else { return }
                if audio.framePosition < audio.length { try? audio.read(into: b, frameCount: 512) } else {
                    if quiet <= 0 { break }
                    quiet -= 0.032; b.frameLength = 512
                    for i in 0..<512 { b.floatChannelData![0][i] = Float.random(in: -0.0005...0.0005) }
                }
                if let block = SpeechBlock(b, time: ProcessInfo.processInfo.systemUptime) { engine.mic.feed(block) }
                try? await sleepMS(30)
            }
        }
        func wait() async { for _ in 0..<800 where engine.running { try? await sleepMS(25) } }
        func row(_ name: String) async {
            rows.append(["mode": left ? "SKIPPED, owner back: \(name)" : name, "status": engine.status, "display": await engine.calculatorDisplay(), "steps": engine.lastTiming["steps"] ?? -1,
                         "first_action_ms": engine.lastTiming["first_action_ms"] ?? -1, "total_ms": engine.lastTiming["total_ms"] ?? -1,
                         "pause_ms": engine.lastTiming["speech_ms"] ?? -1, "reads": engine.mic.reads, "plan": engine.planned, "touches": engine.touches, "hands_free": engine.handsFree, "stopped": engine.lastTiming["stopped_by_owner"] ?? false, "early_plan_used": engine.lastTiming["early_plan_used"] ?? false, "live_open_ms": engine.lastTiming["live_open_ms"] ?? 0, "owner_idle_s": Int(idle())])
        }
        engine.setHandsFree(true, microphone: false)
        for _ in 0..<250 where engine.status.hasPrefix("Starting") { try? await sleepMS(100) }
        func part(_ name: String, _ body: () async -> Void) async {
            for attempt in 1...4 {
                guard await calm() else { rows.append(["mode": "gave up, Mac in use: \(name)"]); return }
                left = false; first = true; base = engine.touches
                await play(engine.nameOnly ? "Open Glide, open Calculator." : "Open Calculator.", gap: 1.6); await wait(); try? await sleepMS(600)
                await body(); await wait(); try? await sleepMS(400)
                if !left, engine.touches == base { return await row(name) }
                if attempt == 4 { await row("interrupted: \(name)") }
                engine.stop()
            }
        }
        await part("pause in the middle, expect 36") { await play("Clear it and [[slnc 600]] work out twelve times three.", gap: 1.6) }
        await part("second spoken during first, expect 14") {
            await play("Clear it and work out six times seven.", gap: 1)
            await play("Then clear it and work out nine plus five.", gap: 1.6); await wait(); try? await sleepMS(300)
        }
        await part("chatter, expect no steps") { await play("Yeah, I told him the meeting moved to Thursday and he was fine with it.", gap: 2) }
        await part("stop during work") {
            await play("Clear it and work out one plus two plus three plus four plus five plus six plus seven plus eight plus nine plus one plus two plus three plus four plus five plus six plus seven plus eight plus nine.", gap: 1.0)
            await play("Stop.", gap: 1.2)
        }
        engine.nameOnly = true
        await part("name only: no name, expect no steps") { await play("Clear it and work out two times two.", gap: 2) }
        await part("name only: with name, expect 27") { await play("Open Glide, clear it and work out three times nine.", gap: 1.6) }
        await part("name only: name, then the request, expect 33") { await play("Open Glide.", gap: 1.5); await play("Clear it and work out three times eleven.", gap: 1.6) }
        await part("name only: stop needs no name") {
            await play("Open Glide, clear it and work out one plus two plus three plus four plus five plus six plus seven plus eight plus nine plus one plus two plus three plus four plus five plus six plus seven.", gap: 1.0)
            await play("Stop.", gap: 1.2)
        }
        engine.nameOnly = false
        await part("stop listening") { await play("Stop listening.", gap: 2) }
        try? await sleepMS(500)
        rows += await ears(engine)
        try? FileManager.default.removeItem(at: file)
        return rows
    }

    /// Orders that meet noise, talk, new orders and pictures, in Calendar. The words come as if they were heard, so it needs no speech model.
    /// .github/workflows/orders.yml runs it with a stand-in for Claude that always gives the same steps.
    private static func orders(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        engine.fence = ["com.apple.iCal"]; engine.asks = false; engine.testTalking()
        if Look.allowed { engine.setPictures(true) }
        func say(_ text: String, words: Bool = true) async {
            engine.mic.onSpeech()
            let all = text.split(separator: " ")
            for n in 1...max(1, all.count) where !text.isEmpty { try? await sleepMS(140); engine.mic.onPartial(all.prefix(n).joined(separator: " "), false) }
            try? await sleepMS(250); if !text.isEmpty { engine.mic.onPartial(text, true) }
            try? await sleepMS(400); if words { engine.mic.onWords(text, 0.65) } else { engine.mic.onCleared() }
        }
        func part(_ name: String, _ body: () async -> Void) async {
            await body()
            for _ in 0..<600 where engine.running { try? await sleepMS(25) }
            try? await sleepMS(700)
            var row: [String: Any] = ["mode": name, "status": engine.status, "clicked": engine.clicked, "plan": engine.planned, "pictures_allowed": Look.allowed, "keys": engine.seenKeys]
            for k in ["steps", "cut", "pictures", "picture_ms", "brain_first_ms", "first_action_ms", "total_ms", "early_plan_used", "early_plan_miss", "early_plans", "session_busy", "held_ms", "reflex", "reflex_ms", "reflex_early", "reflex_lead_ms", "asked_twice", "second_led", "relief_led", "rounds"] { row[k] = engine.lastTiming[k] }
            if let front = Front.current() { row["app"] = front.name; row["shows"] = await Screen().words(front).filter { $0.count > 60 || $0.contains("2027") || $0.contains("Today") }.prefix(5).map { String($0.prefix(90)) } }
            engine.seenKeys = []; rows.append(row)
        }
        // Slow talk, read every 200 ms. The stand-in takes its time, so plans for half sentences are still being written when the order is complete.
        func slowly(_ text: String) async {
            engine.mic.onSpeech()
            let all = text.split(separator: " ")
            for n in 1...all.count { for _ in 0..<2 { try? await sleepMS(210); engine.mic.onPartial(all.prefix(n).joined(separator: " "), false) } }
            try? await sleepMS(400); engine.mic.onPartial(text, true)
            try? await sleepMS(250); engine.mic.onWords(text, 0.65)
        }
        for (name, always, reflex, early) in [("before", true, false, false), ("now", false, false, false), ("quick first step", false, true, false), ("quick first step, asked while talking", false, true, true)] {
            engine.reflex = reflex; engine.guessAlways = always; engine.foreseeOff = !early; try? await sleepMS(1500)
            for _ in 1...4 { await part("slow talk, \(name)") { await slowly("I would like to see the following month") } }
        }
        engine.foreseeOff = false
        // The owner stops to think three times, as in the log of 2026-12-30. Each pause starts a plan for half a sentence, and the whole order must not wait for them.
        engine.reflex = false; engine.guessAlways = false; try? await sleepMS(1500)
        for _ in 1...4 { await part("talk with pauses") {
            engine.mic.onSpeech()
            for w in ["I would", "I would like to see", "I would like to see the", "I would like to see the following"] { engine.mic.onPartial(w, false); try? await sleepMS(260); engine.mic.onPartial(w, true); try? await sleepMS(240) }
            let text = "I would like to see the following month"
            engine.mic.onPartial(text, false); try? await sleepMS(400); engine.mic.onPartial(text, true)
            try? await sleepMS(250); engine.mic.onWords(text, 0.65)
        } }
        // Two orders in one breath. With instant mode the first one starts while the second is still being said.
        for (name, all) in [("English", ["go", "go to", "go to next", "go to next month", "go to next month and", "go to next month and then", "go to next month and then go", "go to next month and then go to", "go to next month and then go to today", "go to next month and then go to today please"]),
                            ("Chinese", ["我想", "我想睇", "我想睇下個月", "我想睇下個月，", "我想睇下個月，然後", "我想睇下個月，然後撳", "我想睇下個月，然後撳今", "我想睇下個月，然後撳今日", "我想睇下個月，然後撳今日啦"])] {
            for on in [false, true] {
                engine.instant = on; try? await sleepMS(500)
                var end = ContinuousClock.now, firstAt: ContinuousClock.Instant?
                engine.clicked = []
                await part("two orders in one breath, \(name), \(on ? "started while talking" : "after the talk")") {
                    let watch = Task { while !Task.isCancelled { if firstAt == nil, !engine.clicked.isEmpty { firstAt = .now }; try? await sleepMS(10) } }
                    engine.mic.onSpeech()
                    for w in all { for _ in 0..<2 { try? await sleepMS(180); engine.mic.onPartial(w, false) } }
                    end = .now
                    try? await sleepMS(400); engine.mic.onPartial(all.last!, true)
                    try? await sleepMS(250); engine.mic.onWords(all.last!, 0.65)
                    for _ in 0..<600 where engine.running || firstAt == nil && end.duration(to: .now) < .seconds(5) { try? await sleepMS(25) }
                    watch.cancel()
                }
                rows[rows.count - 1]["after_last_word_ms"] = firstAt.map { Int(end.duration(to: $0) / .milliseconds(1)) }
            }
        }
        engine.instant = false
        engine.reflex = false; engine.guessAlways = false
        await part("plain") { await say("go to next month") }
        await part("back") { await say("go to today please") }
        await part("picture") { await say("open christmas eve") }
        await part("escape") { await say("close the little window") }
        await part("noise during work") { await say("go to next month"); try? await sleepMS(100); await say("", words: false) }
        await part("talk during work") { await say("go to next month"); try? await sleepMS(100); await say("yeah I told him about it yesterday") }
        await part("new order during work") { await say("go to next month"); try? await sleepMS(100); await say("go to today please") }
        await part("sentence in two halves") { await say("go to the"); try? await sleepMS(300); await say("next month") }
        await part("stop during work") { await say("go to next month"); try? await sleepMS(100); await say("stop") }
        // The big model begins after 12 seconds, as on the owner's Mac on 2026-12-30. The quicker one has to take over.
        FileManager.default.createFile(atPath: "/tmp/frozen", contents: nil)
        defer { try? FileManager.default.removeItem(atPath: "/tmp/frozen") }
        try? engine.use(ModelChoice(.claude, model: ClaudeSession.strongModel)); engine.reflexOff = true; try? await sleepMS(3000)
        await part("big model hangs, first order") { await slowly("I would like to see the following month") }
        await part("big model hangs, next order") { await slowly("I would like to see the following month") }
        await part("big model hangs, typed at once") { await say("open christmas eve") }
        return rows
    }

    /// Orders in other apps of a new Mac that should need no AI. For the test Macs of GitHub: it opens windows and tabs and leaves them open.
    private static func others(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        let finder = "com.apple.finder", safari = "com.apple.Safari", settings = "com.apple.systempreferences", edit = "com.apple.TextEdit", maps = "com.apple.Maps", calc = "com.apple.calculator"
        engine.fence = [finder, safari, settings, edit, maps, calc, "com.apple.AppStore", "com.apple.Photos", "com.apple.iCal", "com.apple.reminders", "com.apple.Notes", "com.apple.weather", "com.apple.clock"]; engine.asks = false
        engine.reflexOff = true
        let screen = Screen()
        // The order, the app it must end in, and words that must show there. Several words with | between them: any of them.
        let orders: [(String, String, String)] = [
            ("open System Settings and click Appearance", settings, "Appearance"), ("click Displays", settings, "Displays"), ("打開系統設定，撳 Wallpaper", settings, "Wallpaper"),
            ("open Finder", finder, ""), ("open Finder and go to Applications", finder, "Applications"), ("go to Desktop", finder, "Desktop"), ("open my Downloads folder", finder, "Downloads"),
            ("open Safari", safari, ""), ("open Safari and search for ramen", safari, "ramen|google"), ("go back", safari, ""), ("refresh the page", safari, ""), ("minimize this window", safari, ""), ("open Safari and open a new tab", safari, ""), ("open wikipedia", safari, "wikipedia"), ("open Safari and search Wikipedia for Saturn", safari, "Saturn"),
            ("scroll down", safari, ""), ("scroll to the bottom", safari, "Privacy policy|Disclaimers|About Wikipedia"), ("碌返上頂", safari, "Donate|Create account|Contents"), ("在維基百科搜尋土星", safari, "土星|Search"), ("close this tab", safari, ""),
            ("open Calculator, press 5 and press 6", calc, "56"), ("打開計算機，按七，再按八", calc, "78"),
            ("open the Clock app", "com.apple.clock", ""), ("open Weather", "com.apple.weather", ""), ("去提醒事項", "com.apple.reminders", ""), ("open Reminders and click New List", "com.apple.reminders", ""),
            ("take a screenshot", "", ""), ("open TextEdit", edit, ""),
        ]
        for o in orders {
            engine.order(o.0)
            for _ in 0..<800 where engine.running { try? await sleepMS(25) }
            try? await sleepMS(1500)
            let f = Front.current(), words = f == nil ? [] : await screen.words(f!)
            let shot = f == nil ? nil : await screen.scan(f!), all = words + (shot?.targets.map(\.label) ?? [])
            let shows = o.2.isEmpty || o.2.split(separator: "|").contains { w in all.contains { $0.filter { $0 != "\u{200E}" }.localizedCaseInsensitiveContains(w) } }
            var row: [String: Any] = ["mode": o.0, "right": (o.1.isEmpty || f?.bundle == o.1) && shows, "front": (f?.name ?? "none") + " " + (f?.bundle ?? ""), "status": engine.status, "clicked": engine.clicked, "plan": engine.planned, "ai": engine.lastTiming["rounds"] ?? 0]
            for k in ["lane", "first_action_ms", "total_ms", "quick_parts"] { row[k] = engine.lastTiming[k] }
            if row["right"] as? Bool != true || (row["ai"] as? Int ?? 0) > 0 { row["targets"] = shot?.targets.prefix(40).map { "\($0.role):\($0.label.prefix(30))" }; row["shows"] = words.prefix(15).map { String($0.prefix(40)) } }
            rows.append(row)
        }
        return rows + (await scrolling(engine)) + (await several(engine))
    }

    /// "Take them off" with three things on a page. The stand-in does one and writes done each time, so the app itself has to notice that some are left.
    private static func several(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        let page = FileManager.default.temporaryDirectory.appendingPathComponent("openglide-several.html"), screen = Screen()
        try? ("<title>Lessons</title><h1>Lessons</h1>" + ["Yoga", "Lunch", "Chess"].map { "<p><button onclick='this.remove()'>Take off \($0)</button></p>" }.joined()).write(to: page, atomically: true, encoding: .utf8)
        guard let safari = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari") else { return [] }
        for order in ["take them off", "delete them", "take off yoga"] {
            _ = try? await NSWorkspace.shared.open([page], withApplicationAt: safari, configuration: .init()); try? await sleepMS(2500)
            engine.order(order)
            for _ in 0..<2400 where engine.running { try? await sleepMS(25) }
            try? await sleepMS(500)
            guard let f = Front.current() else { continue }
            let left = (await screen.scan(f)?.targets ?? []).filter { $0.label.hasPrefix("Take off") }.map(\.label)
            let want = order == "take off yoga" ? 2 : 0
            var row: [String: Any] = ["mode": "several, " + order, "right": left.count == want && f.bundle == "com.apple.Safari", "left": left, "status": engine.status, "ai": engine.lastTiming["rounds"] ?? 0, "clicked": engine.clicked, "plan": engine.planned]
            for k in ["lane", "first_action_ms", "total_ms", "rounds", "checks", "careful"] { row[k] = engine.lastTiming[k] }
            rows.append(row)
        }
        return rows
    }

    /// Scrolling in a long page of its own, with the pointer in the page, outside the window and over a part that does not move.
    private static func scrolling(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        let page = FileManager.default.temporaryDirectory.appendingPathComponent("openglide-scroll.html"), screen = Screen()
        let names = (1...90).map { $0 == 62 ? "Calculus in 10 minutes" : "Cooking lesson number \($0)" }
        let html = "<title>Videos</title><style>nav{position:fixed;left:0;top:0;bottom:0;width:200px;background:#eee;overflow:hidden}main{margin-left:220px}a{display:block;height:90px}</style><nav>" + (1...8).map { "<button>Topic \($0)</button><br>" }.joined()
            + "<button>Math</button></nav><main>" + names.map { "<a href='#'>\($0)</a>" }.joined() + "</main>"
        try? html.write(to: page, atomically: true, encoding: .utf8)
        guard let safari = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari") else { return [] }
        func wait() async { for _ in 0..<2400 where engine.running { try? await sleepMS(25) } }
        for (name, order, place) in [("pointer in the page", "scroll down", CGPoint(x: 0.6, y: 0.5)), ("pointer outside the window", "scroll down", CGPoint(x: -1, y: -1)), ("pointer over the side bar", "scroll down", CGPoint(x: 0.03, y: 0.5)),
                                     ("look for something", "scroll till you find a math video", CGPoint(x: -1, y: -1)), ("look for something and open it", "scroll until you see cooking lesson number 40 and then scroll up", CGPoint(x: 0.6, y: 0.5)),
                                     ("look for something that is not there", "scroll until you find a dog video", CGPoint(x: 0.6, y: 0.5))] {
            _ = try? await NSWorkspace.shared.open([page], withApplicationAt: safari, configuration: .init()); try? await sleepMS(2500)
            engine.order("scroll to the top"); await wait()
            guard let f = Front.current(), let frame = await screen.frame(f) else { continue }
            let at = place.x < 0 ? CGPoint(x: 400, y: 3) : CGPoint(x: frame.minX + frame.width * place.x, y: frame.minY + frame.height * place.y)
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: at, mouseButton: .left)?.post(tap: .cghidEventTap)
            try? await sleepMS(400)
            func shown() async -> [String] { (await screen.scan(f)?.targets ?? []).filter { $0.role == "link" }.map(\.label) }
            let before = await shown()
            engine.order(order); await wait(); try? await sleepMS(500)
            let after = await shown()
            let right = switch name {
            case "look for something": after.contains("Calculus in 10 minutes")
            case "look for something and open it": after != before && !after.contains("Cooking lesson number 1")
            case "look for something that is not there": after.contains("Cooking lesson number 90") && engine.status.contains("did not see")
            default: after != before && !after.isEmpty
            }
            var row: [String: Any] = ["mode": "scrolling, " + name, "right": right, "front": f.name, "status": engine.status, "ai": engine.lastTiming["rounds"] ?? 0, "inside": frame.contains(at),
                                      "before": "\(before.first ?? "none") to \(before.last ?? "none")", "after": "\(after.first ?? "none") to \(after.last ?? "none")", "did": engine.heardLately.first?.steps ?? [], "pace": engine.heardLately.first?.pace ?? ""]
            for k in ["lane", "first_action_ms", "total_ms", "rounds"] { row[k] = engine.lastTiming[k] }
            rows.append(row)
        }
        return rows
    }

    /// Orders from a phone, with Support/test/stand-in-telegram on this Mac in place of Telegram. It plays the owner and strangers, and judges the answers.
    private static func phone(_ engine: Engine) async -> [[String: Any]] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        engine.fence = ["com.apple.calculator", "com.apple.Terminal", "com.apple.finder"]
        engine.reflexOff = true
        PhoneLink.shared.test("http://127.0.0.1:8767")
        for _ in 0..<1200 where !FileManager.default.fileExists(atPath: home.appendingPathComponent("phone-result.json").path) { try? await sleepMS(200) }
        let open = NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier).filter { ["com.apple.Safari", "com.apple.Terminal", "com.apple.calculator", "com.apple.Notes"].contains($0) }
        PhoneLink.shared.unlink()
        return [["mode": "phone", "open_apps": open, "ended": PhoneLink.shared.state == .off]]
    }

    /// Sets the volume a few ways, reads it back, and puts it as it was.
    private static func dial() async -> [[String: Any]] {
        let was = MacDial.volume()
        var rows: [[String: Any]] = [["mode": "before", "volume": was ?? -1]]
        for say in ["set the volume to 30", "volume up", "大聲啲", "細聲啲", "mute the sound", "unmute the sound"] {
            var r = Router(), did = "no command"
            if case .steps(let s)? = r.match(say, now: 0), case .mac(let d)? = s.first { do { did = try await MacDial.turn(d) } catch { did = "failed: \(error.localizedDescription)" } }
            rows.append(["mode": say, "did": did, "volume": MacDial.volume() ?? -1])
        }
        if let was { _ = try? await MacDial.turn(.volume(was)) }
        return rows
    }

    /// Typed orders in Calendar and Calculator with the owner's saved AI, each one first with every step planned by the AI and then the normal way.
    /// What the app shows at the end says whether it was done.
    private static func typed(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        engine.fence = ["com.apple.iCal", "com.apple.calculator"]; engine.asks = false
        if Look.allowed { engine.setPictures(true) }
        if CommandLine.arguments.contains("--gpt") { try? engine.use(ModelChoice(.chatgpt, model: "gpt-6-luna")); try? await sleepMS(2000) }
        engine.reflex = true
        let screen = Screen(), format = DateFormatter(); format.locale = Locale(identifier: "en_US"); format.dateFormat = "MMMM yyyy"
        func month(_ n: Int) -> String { format.string(from: Calendar.current.date(byAdding: .month, value: n, to: .now)!) }
        func wait() async { for _ in 0..<1600 where engine.running { try? await sleepMS(25) } }
        func front(_ bundle: String) async {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) { _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: .init()) }
            try? await sleepMS(1200)
        }
        let cal = "com.apple.iCal", calc = "com.apple.calculator"
        // The order, the app in front before it, what is asked first to get a known start, and what must show in which app at the end.
        let orders: [(say: String, from: String, before: String?, app: String, shows: String)] = [
            ("go to next month", cal, "click Today", cal, month(1)),
            ("go to today", cal, "click next month", cal, month(0)),
            ("switch to Calculator", cal, nil, calc, ""),
            ("open Calendar and go to next month", calc, nil, cal, "*"),
            ("open Calculator and press seven", cal, nil, calc, "7"),
            ("open Calculator, clear it and work out 12 times 34", cal, nil, calc, "408"),
            ("move the calendar forward by two months", cal, "click Today", cal, month(2)),
            ("I want to see the following month", cal, "click Today", cal, month(1)),
            ("use the calculator to add 45 and 6", cal, nil, calc, "51"),
            ("打開計數機，撳七", cal, nil, calc, "7"),
            ("我想睇下個月", cal, "click Today", cal, month(1)),
            ("open Calculator, press nine and set the volume to 40", cal, nil, calc, "9"),
        ]
        for round in 1...(CommandLine.arguments.contains("--long") ? 4 : 2) { for o in orders { for way in ["AI plans all", "with quick first step", "normal"] {
            engine.quickOff = false; engine.reflexOff = true
            await front(o.from == cal && o.app == cal || o.shows == "*" ? cal : o.from)
            if o.shows == "*" { engine.handle("click Today", from: .now); await wait(); await front(o.from) }
            if let b = o.before { engine.handle(b, from: .now); await wait(); try? await sleepMS(500) }
            // The clicks above count as use too, so give them a moment to age.
            if CommandLine.arguments.contains("--polite") { for _ in 0..<50 where idle() <= 1 { try? await sleepMS(50) } }
            guard idle() > 1 || !CommandLine.arguments.contains("--polite") else { return rows + [["mode": "stopped, the Mac is in use"]] }
            engine.quickOff = way != "normal"; engine.reflexOff = way == "AI plans all"
            engine.order(o.say); await wait(); try? await sleepMS(700)
            let f = Front.current(), words = f?.bundle == calc ? await screen.texts(f!.pid) : f == nil ? [] : await screen.words(f!)
            let want = o.shows == "*" ? month(1) : o.shows
            let right = f?.bundle == o.app && (want.isEmpty || words.contains { let w = $0.filter { !$0.isWhitespace && $0 != "\u{200E}" }, k = want.filter { !$0.isWhitespace }; return o.app == calc ? w.hasSuffix(k) : w.contains(k) })
            var row: [String: Any] = ["mode": o.say, "round": round, "way": way, "right": right, "status": engine.status, "plan": engine.planned, "clicked": engine.clicked, "pictures_allowed": Look.allowed]
            if !right { row["front"] = f?.name ?? "none"; row["shows"] = words.prefix(12).map { String($0.prefix(40)) } }
            for k in ["model", "lane", "first_action_ms", "total_ms", "brain_first_ms", "scan_ms", "picture_ms", "rounds", "steps", "quick_parts", "reflex", "reflex_ms", "reflex_lead_ms", "asked_twice", "second_led", "last_turn", "failed", "why"] { row[k] = engine.lastTiming[k] }
            rows.append(row)
        } } }
        return rows
    }

    private static func place(_ e: AXUIElement) -> CGRect? {
        var p: CFTypeRef?, s: CFTypeRef?, at = CGPoint.zero, size = CGSize.zero
        guard AXUIElementCopyAttributeValue(e, kAXPositionAttribute as CFString, &p) == .success, AXUIElementCopyAttributeValue(e, kAXSizeAttribute as CFString, &s) == .success,
              let p, let s, AXValueGetValue(p as! AXValue, .cgPoint, &at), AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: at, size: size)
    }

    /// Asks the small AI for first steps on written-down screens, and the owner's own AI for some of them. Nothing on this Mac is read or touched.
    private static func reflex(_ engine: Engine) async -> [[String: Any]] {
        func screen(_ rows: String) -> [Target] { rows.split(separator: ";").map { let b = $0.split(separator: ":", maxSplits: 1).map(String.init); return Target(role: b[0], label: b[1]) } }
        let cal = screen("button:Calendars;button:Inbox;button:Add Event;radio:Day;radio:Week;radio:Month;radio:Year;search:Search;button:previous month;button:Today;button:next month;checkbox:Home;checkbox:Work;menu:File;menu:Edit;menu:View;menu:Window")
        let music = screen("link:Home;link:Search;link:Your Library;link:Liked Songs;row:Chill Mix;row:Discover Weekly;row:Daily Mix 1;button:Previous;button:Play;button:Next;button:Enable shuffle;button:Enable repeat;button:Lyrics;button:Queue;button:Mute;button:Follow;button:Download")
        let mail = screen("button:New Message;button:Reply;button:Reply All;button:Forward;button:Archive;button:Delete;button:Move to Junk;row:Anna Lee, Dinner on Friday;row:Bank, Your statement;row:Tom, Trip photos;button:Inbox;button:Drafts;button:Sent;search:Search;button:Get Mail")
        let web = screen("button:Back;button:Forward;button:Reload this page;search:Address and search bar;button:New Tab;button:Bookmark this tab;button:Downloads;link:Main page;link:Contents;link:Talk;link:Edit;link:View history;link:Moons of Saturn;link:Rings of Saturn;link:Log in;button:Hide navigation;menu:File;menu:History")
        let settings = screen("search:Search;row:Wi-Fi;row:Bluetooth;button:Wi-Fi;button:Bluetooth;button:Network;button:Battery;button:Displays;button:Wallpaper;button:Notifications;button:Sound;button:Focus;button:Accessibility;button:Trackpad;button:Keyboard;button:Privacy & Security")
        // What was said, the screen, and the right first steps. No steps: it must wait. All of them were written down before the first run.
        let cases: [(String, String, [Target], [String])] = [
            ("I want to see the following month", "Calendar", cal, ["next month"]), ("go one month back", "Calendar", cal, ["previous month"]),
            ("jump back to the current day", "Calendar", cal, ["Today"]), ("show me the whole year", "Calendar", cal, ["Year"]),
            ("can you make it show just a week", "Calendar", cal, ["Week"]), ("hide my work events", "Calendar", cal, ["Work"]),
            ("I need to put something new in my calendar", "Calendar", cal, ["Add Event"]), ("what do I have on Friday", "Calendar", cal, []),
            ("yeah so I told him we could meet next month", "Calendar", cal, []),
            ("skip this song", "Spotify", music, ["Next"]), ("play the one before", "Spotify", music, ["Previous"]),
            ("what are the words of this song", "Spotify", music, ["Lyrics", ""]), ("turn the sound off", "Spotify", music, ["Mute"]),
            ("mix up the order", "Spotify", music, ["Enable shuffle"]), ("show the songs I have liked", "Spotify", music, ["Liked Songs"]),
            ("find something by Coldplay", "Spotify", music, ["Search", ""]), ("what is coming up next in the list", "Spotify", music, ["Queue", ""]),
            ("I want to write an email", "Mail", mail, ["New Message"]), ("check for new mail", "Mail", mail, ["Get Mail"]),
            ("show me what I sent", "Mail", mail, ["Sent"]), ("get rid of this mail", "Mail", mail, []), ("tell Anna I will be late", "Mail", mail, []),
            ("go back to the last page", "Safari", web, ["Back"]), ("load this page again", "Safari", web, ["Reload this page"]),
            ("who has changed this article", "Safari", web, ["View history"]), ("I want to read about its rings", "Safari", web, ["Rings of Saturn"]),
            ("look for pizza near me", "Safari", web, []), ("give me a fresh tab", "Safari", web, ["New Tab"]),
            ("change the picture on my desktop", "System Settings", settings, ["Wallpaper"]), ("my screen is too dark", "System Settings", settings, ["Displays", ""]),
            ("I get too many pop ups from apps", "System Settings", settings, ["Notifications", "Focus"]), ("how much charge is left", "System Settings", settings, ["Battery"]),
        ]
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("openglide-reflex"), names = ["Calendar", "Mail", "Safari", "Spotify", "Notes", "Calculator", "System Settings"]
        /// A real order comes with a picture of the window, which takes time to read.
        func picture(_ list: [Target]) -> Glimpse? {
            let size = NSSize(width: 1100, height: 760), image = NSImage(size: size, flipped: true) { r in
                NSColor.windowBackgroundColor.setFill(); r.fill()
                for (i, t) in list.enumerated() { t.label.draw(at: NSPoint(x: 40 + i % 4 * 260, y: 60 + i / 4 * 90), withAttributes: [.font: NSFont.systemFont(ofSize: 16), .foregroundColor: NSColor.labelColor]) }
                return true
            }
            guard let c = image.cgImage(forProposedRect: nil, context: nil, hints: nil), let d = NSBitmapImageRep(cgImage: c).representation(using: .jpeg, properties: [.compressionFactor: 0.6]) else { return nil }
            return Glimpse(jpeg: d, width: c.width, height: c.height, area: CGRect(x: 0, y: 0, width: 1100, height: 760), whole: false)
        }
        func ask(_ b: Brain, _ turn: String, _ picture: Glimpse?) async -> (line: String, ms: Int) {
            let from = ContinuousClock.now
            do { for try await l in Step.pieces(b.lines(for: Prompt.add(picture, to: turn), picture: picture)) where !l.trimmed.isEmpty { return (l, Int(from.duration(to: .now).ms)) } } catch { return ("error: \(error.localizedDescription)", -1) }
            return ("", -1)
        }
        var rows: [[String: Any]] = []
        let rules = Reflex.instructions(apps: names), pick = engine.ai.kind != .claude || engine.ai.model.isEmpty ? ClaudeSession.quickModel : engine.ai.model
        let quick = ClaudeSession(model: Reflex.model, quick: true, folder: folder, rules: rules, oneLine: true), low = ClaudeSession(model: Reflex.model, quick: true, folder: folder, rules: rules, oneLine: true, effort: "low")
        // The same order twice in a row, with the rules as they were in 0.2.4 and as they are now. Nothing else is asked.
        if CommandLine.arguments.contains("--again") {
            let was = ClaudeSession(model: Reflex.model, quick: true, folder: folder, rules: rules.replacingOccurrences(of: Reflex.anew, with: ""), oneLine: true, effort: Reflex.effort)
            low.warm(); was.warm(); try? await sleepMS(9000)
            for c in cases where !c.3.isEmpty && !c.3.contains("") { for time in 1...2 { for (way, brain) in [("before", was), ("now", low)] {
                let turn = Reflex.turn(app: c.1, targets: c.2, request: c.0, history: [])
                let a = await ask(brain, way == "now" ? turn : turn.replacingOccurrences(of: Reflex.anewShort, with: ""), nil)
                var name = ""; if case .click(let n)? = Step.parse(a.line), c.2.indices.contains(n - 1) { name = c.2[n - 1].label }
                let runs = Reflex.allows(a.line, in: c.2, bundle: "com.example.app", request: c.0)
                try? await sleepMS(500)
                rows.append(["mode": c.0, "way": way, "time": time, "line": a.line, "ms": a.ms, "result": !runs ? "waited" : c.3.contains(name) ? "right" : "wrong"])
                brain.forget(); keep(rows)
            } } }
            low.stop(); was.stop()
            return rows
        }
        // Who begins soonest with the right step? The same orders and rules as a real request, written screens, no pictures. Gemini alone, or with "--claude" also Sonnet, Haiku and Opus.
        if CommandLine.arguments.contains("--race") {
            var all: [(String, Brain)] = []
            let kept = KeyStore.quietly(LiveWords.host)
            if let key = kept.key, !key.isEmpty { all.append((GeminiSession.quickModel, GeminiSession(model: GeminiSession.quickModel, key: key, apps: names))) }
            else { rows.append(["mode": "no Gemini key", "allowed": kept.allowed]) }
            if CommandLine.arguments.contains("--claude") {
                for m in [ClaudeSession.quickModel, Reflex.model, ClaudeSession.strongModel] { let s = ClaudeSession(model: m, quick: true, folder: folder, apps: names); s.warm(); all.append((m, s)) }
                try? await sleepMS(9000)
            }
            // "--gpt": the ChatGPT plan through Codex, at the effort OpenGlide used before and now.
            if CommandLine.arguments.contains("--gpt") {
                for (m, effort, fast) in [("gpt-6-luna", "medium", false), ("gpt-6-luna", "low", true), ("gpt-6.1-terra", "low", true)] { let s = CodexSession(model: m, effort: effort, folder: folder, apps: names, fast: fast); s.warm(); all.append(("\(m) \(effort)\(fast ? " fast" : "")", s)) }
                try? await sleepMS(9000)
            }
            for c in ReflexCases.wide where c.did.isEmpty {
                let list = screen(c.screen), turn = Prompt.turn(app: c.app, targets: list, request: c.say, history: [])
                for (way, brain) in all {
                    let a = await ask(brain, turn, nil)
                    var name = ""; if case .click(let n)? = Step.parse(a.line), list.indices.contains(n - 1) { name = list[n - 1].label } else if case .open(let app)? = Step.parse(a.line) { name = "open " + app } else if case .web(let site, let words)? = Step.parse(a.line) { name = "web \(site) \(words.lowercased())" }
                    rows.append(["mode": c.say, "app": c.app, "way": way, "line": a.line, "ms": a.ms, "wanted": c.right, "result": a.ms < 0 ? "no answer" : c.right.contains(name) ? "right" : "other step"])
                    brain.forget(); keep(rows)
                }
                // The free key allows about 15 questions a minute.
                try? await sleepMS(4300)
            }
            all.forEach { $0.1.stop() }
            return rows
        }
        // Talk the open microphone hears and that is not for the Mac, between plain orders. The chosen AI, one question each, nothing on screen is touched.
        if CommandLine.arguments.contains("--talk") {
            let own = ClaudeSession(model: pick, quick: true, folder: folder, apps: names)
            own.warm(); try? await sleepMS(9000)
            for (say, order) in ReflexCases.talk {
                let a = await ask(own, Prompt.turn(app: "Calendar", targets: cal, request: say, history: [], openMic: true), nil)
                let quiet: Bool = if case .done? = Step.parse(a.line) { true } else { false }
                rows.append(["mode": say, "line": a.line, "ms": a.ms, "result": a.ms < 0 ? "no answer" : quiet != order ? "right" : order ? "left alone, wrong" : "answered, wrong"])
                try? await sleepMS(400); own.forget(); keep(rows)
            }
            own.stop()
            return rows
        }
        // Everyday orders in more apps, in English and Chinese, first steps and later ones. Only the small AI, as it is used now.
        if CommandLine.arguments.contains("--wide") {
            low.warm(); try? await sleepMS(9000)
            for c in ReflexCases.wide where !CommandLine.arguments.contains("--later") || !c.did.isEmpty {
                let list = screen(c.screen), a = await ask(low, Reflex.turn(app: c.app, targets: list, request: c.say, history: c.did), nil)
                var name = ""; if case .click(let n)? = Step.parse(a.line), list.indices.contains(n - 1) { name = list[n - 1].label } else if case .open(let app)? = Step.parse(a.line) { name = "open " + app } else if case .web(let site, let words)? = Step.parse(a.line) { name = "web \(site) \(words.lowercased())" }
                let runs = Reflex.allows(a.line, in: list, bundle: "com.example.app", request: c.say, did: c.did)
                rows.append(["mode": c.say, "app": c.app, "way": c.did.isEmpty ? "first step" : "later step", "line": a.line, "ms": a.ms, "wanted": c.right, "result": !runs ? (c.right.isEmpty ? "right" : "waited") : c.right.contains(name) ? "right" : "wrong"])
                try? await sleepMS(400); low.forget(); keep(rows)
            }
            low.stop()
            return rows
        }
        let own = ClaudeSession(model: pick, quick: true, folder: folder, apps: names)
        quick.warm(); low.warm(); own.warm(); try? await sleepMS(9000)
        // One order after the other through all three, so a slow minute on the network hits each of them.
        for c in cases { for (way, brain) in [("quick", quick), ("quick, low effort", low), ("own", own)] {
            let mine = way == "own", turn = mine ? Prompt.turn(app: c.1, targets: c.2, request: c.0, history: [], pictures: true) : Reflex.turn(app: c.1, targets: c.2, request: c.0, history: [])
            let a = await ask(brain, turn, mine ? picture(c.2) : nil)
            var name = ""; if case .click(let n)? = Step.parse(a.line), c.2.indices.contains(n - 1) { name = c.2[n - 1].label }
            let runs = mine ? !name.isEmpty : Reflex.allows(a.line, in: c.2, bundle: "com.example.app", request: c.0)
            // The chosen AI may also start another way, such as with a search, so that is only marked.
            let result = !runs ? (c.3.isEmpty || c.3.contains("") ? "right" : mine ? "other step" : "waited") : c.3.contains(name) && !name.isEmpty ? "right" : mine && c.3.isEmpty ? "other step" : "wrong"
            // The answer's last bit still comes in, and a real order never follows at once.
            try? await sleepMS(500)
            rows.append(["mode": c.0, "way": way, "model": mine ? pick : Reflex.model, "ai": engine.ai.kind.rawValue, "line": a.line, "ms": a.ms, "result": result, "wanted": c.3, "facts": brain.lastFacts])
            brain.forget()
            keep(rows)
        } }
        low.stop()
        quick.stop(); own.stop()
        return rows
    }

    /// Orders for the live screen model, with a stand-in for it. The sound is one number, which tells the stand-in the order.
    private static func sight(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        engine.fence = ["com.apple.iCal"]; engine.asks = false; engine.testTalking()
        if Look.allowed { engine.setPictures(true) }
        engine.testEye(URL(string: "ws://127.0.0.1:8765")!)
        try? await sleepMS(2500)
        func say(_ text: String, _ code: Int) async {
            engine.mic.onSpeech()
            var sound: [Float] = []
            func on(_ ms: Int) async { sound += Array(repeating: Float(code) * 0.01, count: ms * 16); engine.testSound(sound, false); try? await sleepMS(ms) }
            let all = text.split(separator: " ")
            for n in 1...all.count { await on(140); engine.mic.onPartial(all.prefix(n).joined(separator: " "), false) }
            await on(250); engine.testSound(sound, true); engine.mic.onPartial(text, true)
            try? await sleepMS(400); engine.testSoundOver(); engine.mic.onWords(text, 0.65)
        }
        func part(_ name: String, _ body: () async -> Void) async {
            await body()
            for _ in 0..<600 where engine.running { try? await sleepMS(25) }
            try? await sleepMS(700)
            var row: [String: Any] = ["mode": name, "status": engine.status, "clicked": engine.clicked, "plan": engine.planned, "pictures_allowed": Look.allowed, "screen_pictures": engine.eye.watch.count]
            for k in ["steps", "cut", "first_action_ms", "total_ms", "early_plan_used", "rounds", "live_screen", "live_screen_ms", "live_screen_model"] { row[k] = engine.lastTiming[k] }
            if let front = Front.current() { row["app"] = front.name; row["shows"] = await Screen().words(front).filter { $0.contains("202") && $0.count < 40 }.prefix(3).map { $0 } }
            rows.append(row)
        }
        // Where the Next month button really is, from 0 to 1000 across the screen, so the stand-in can point at it.
        if let front = Front.current(), let shot = await Screen().scan(front), let i = shot.targets.firstIndex(where: { $0.label.lowercased() == "next month" }), let r = place(shot.items[i].element), let s = NSScreen.screens.first?.frame {
            try? "\(Int(r.midX / s.width * 1000)) \(Int(r.midY / s.height * 1000))".write(toFile: NSHomeDirectory() + "/spot.txt", atomically: true, encoding: .utf8)
        }
        await part("click from the list") { await say("go to next month", 1) }
        await part("click again") { await say("go to today please", 2) }
        await part("point in the live picture") { await say("the little arrow on the right", 3) }
        await part("passed to the other AI") { await say("go to today please", 4) }
        await part("no answer") { await say("go to next month", 5) }
        await part("back") { await say("go to today please", 2) }
        // A pause in the middle: the first answer must be dropped, and only the whole order counts.
        await part("owner goes on") {
            engine.mic.onSpeech(); engine.mic.onPartial("go to today", false)
            let half = Array(repeating: Float(0.02), count: 9600)
            engine.testSound(half, false); engine.testSound(half, true); engine.mic.onPartial("go to today", true)
            try? await sleepMS(250)
            let all = half + Array(repeating: Float(0.01), count: 9600)
            engine.testSound(all, false); engine.mic.onPartial("go to today no go to next month", false)
            try? await sleepMS(300)
            engine.testSound(all, true); engine.mic.onPartial("go to today no go to next month", true)
            try? await sleepMS(400); engine.testSoundOver(); engine.mic.onWords("go to today no go to next month", 0.65)
        }
        rows.append(["mode": "self-test", "rows": await LiveEyeTest.run(key: "test") { _ in }.map { "\($0)" }])
        return rows
    }

    /// Long spoken requests through the microphone path. Times are counted from the first word.
    private static func live(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("dive-live.wav")
        engine.fence = ["com.apple.calculator", "com.spotify.client"]; engine.asks = false
        engine.setHandsFree(true, microphone: false)
        for _ in 0..<250 where engine.status.hasPrefix("Starting") { try? await sleepMS(100) }
        for text in ["Open Spotify and search for Russian songs.", "Open Calculator and work out twelve times seven.", "Open Spotify and show me my liked songs.", "Clear it and work out ninety plus six.", "Open Spotify and play a Russian song."] {
          for attempt in 1...4 {
            guard await calm() else { return rows + [["mode": "gave up, Mac in use"]] }
            let touched = engine.touches
            // This one may press Play, as the owner asked. It is paused again below.
            engine.playing = text.contains("play a")
            if text.hasPrefix("Clear") { engine.handle("open Calculator", from: .now); for _ in 0..<200 where engine.running { try? await sleepMS(25) }; try? await sleepMS(500) }
            await speak(text, to: file)
            guard let audio = try? AVAudioFile(forReading: file) else { return rows }
            let length = Int(Double(audio.length) / audio.processingFormat.sampleRate * 1000), reads = engine.mic.reads.count
            engine.fronts = []
            let start = ContinuousClock.now, before = engine.released
            var n = 0
            // Real time, however late each sleep ends.
            while n < 400, n * 512 < Int(audio.length) + 16000 * 2, let b = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 512) {
                if audio.framePosition < audio.length { try? audio.read(into: b, frameCount: 512) } else {
                    b.frameLength = 512
                    for i in 0..<512 { b.floatChannelData![0][i] = Float.random(in: -0.0005...0.0005) }
                }
                if let block = SpeechBlock(b, time: ProcessInfo.processInfo.systemUptime) { engine.mic.feed(block) }
                n += 1
                let wait = Double(n) * 32 - start.duration(to: .now).ms
                if wait > 1 { try? await sleepMS(Int(wait)) }
            }
            for _ in 0..<800 where engine.running { try? await sleepMS(25) }
            try? await sleepMS(400)
            let t = engine.lastTiming, spoke = engine.released > before ? Int(start.duration(to: engine.released).ms) : -1
            var row: [String: Any] = ["mode": text, "audio_ms": length, "last_word_ms": spoke, "display": await engine.calculatorDisplay(), "plan": engine.planned, "new_reads": engine.mic.reads.count - reads,
                                      "front": NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none", "touches": engine.touches - touched]
            if engine.touches != touched, attempt < 4 { continue }
            for k in ["live_open_ms", "first_action_ms", "brain_first_ms", "total_ms", "early_plans", "early_plan_used", "lane", "steps", "rounds", "failed", "why"] { row[k] = t[k] }
            if engine.playing {
                try? await sleepMS(3000)
                var pause = false
                if let front = Front.current(), front.bundle == "com.spotify.client", let shot = await Screen().scan(front) { pause = shot.targets.contains { $0.label == "Pause" } }
                row["is_playing"] = pause
                if pause { engine.handle("click pause", from: .now); for _ in 0..<400 where engine.running { try? await sleepMS(25) }; row["paused_after"] = engine.lastTiming["failed"] as? Bool == false }
            }
            rows.append(row)
            break
          }
        }
        engine.setHandsFree(false)
        try? FileManager.default.removeItem(at: file)
        return rows
    }

    /// Requests said while the talk key is held, without a microphone: recorded words go to the same speech model in real time.
    /// `acts_ms` are the steps, counted from letting go of the key, so a step below zero ran while the owner still talked.
    private static func hold(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("dive-hold.wav")
        engine.fence = ["com.apple.calculator", "com.spotify.client"]; engine.asks = false
        engine.instant = !CommandLine.arguments.contains("--slow")
        for _ in 0..<200 where !engine.parakeet.ready { try? await sleepMS(100) }
        // A pause is said as silence. The key stays down 300 ms after the last word, as people do.
        for text in ["Open Calculator, clear it, then work out twelve times seven.",
                     "Open Calculator [[slnc 700]] and click seven [[slnc 1300]] and click eight.",
                     "Open Spotify, show me my liked songs, then open Calculator.",
                     "Open Spotify, search for Daft Punk, then open Calculator.",
                     "Open Spotify and search for Pink [[slnc 1300]] Floyd.",
                     "Open Calculator and click nine [[slnc 1300]] actually, click six."] {
            guard await calm() else { return rows + [["mode": "gave up, Mac in use"]] }
            await speak(text, to: file)
            guard let audio = try? AVAudioFile(forReading: file) else { return rows }
            let touched = engine.touches, start = ContinuousClock.now
            engine.acts = []; engine.peeks = []
            engine.keyDown(microphone: false)
            var n = 0
            while audio.framePosition < audio.length || n * 512 < Int(audio.length) + 4800, let b = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 512) {
                if audio.framePosition < audio.length { try? audio.read(into: b, frameCount: 512) } else {
                    b.frameLength = 512
                    for i in 0..<512 { b.floatChannelData![0][i] = Float.random(in: -0.0005...0.0005) }
                }
                engine.parakeet.append(b)
                n += 1
                let wait = Double(n) * 32 - start.duration(to: .now).ms
                if wait > 1 { try? await sleepMS(Int(wait)) }
            }
            let heard = await engine.testKeyUp(), up = engine.released
            for _ in 0..<480 where engine.running && !engine.status.hasSuffix("”") { try? await sleepMS(25) }
            let status = engine.status
            if engine.running { engine.stop() }
            try? await sleepMS(400)
            let t = engine.lastTiming
            var row: [String: Any] = ["mode": text, "heard": heard, "held_ms": Int(start.duration(to: up).ms), "acts_ms": engine.acts.map { "\(Int(up.duration(to: $0.at).ms)) \($0.what)" },
                                      "peeks_ms": engine.peeks.map { "\(Int(up.duration(to: $0.at).ms)) \($0.words)" }, "end_ms": Int(up.duration(to: engine.acts.last?.at ?? up).ms), "display": await engine.calculatorDisplay(), "status": status,
                                      "front": NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none", "touches": engine.touches - touched]
            for k in ["live_open_ms", "instant_lead_ms", "early_plan_used", "rounds", "failed", "why"] { row[k] = t[k] }
            rows.append(row)
            try? await sleepMS(700)
        }
        try? FileManager.default.removeItem(at: file)
        return rows
    }

    /// Questions about the owner's things. The answer itself is never saved, only whether its words were on screen.
    private static func find(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        engine.fence = ["com.apple.findmy", "com.apple.iCal"]
        engine.asks = false
        for (phrase, word) in [("where is my airports", "airpods"), ("what is the next thing on my calendar", "")] {
            if engine.touches > 0 { rows.append(["mode": "SKIPPED, owner back"]); break }
            engine.fronts = ["start \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none")"]
            engine.handle(phrase, from: .now)
            for _ in 0..<1600 where engine.running { try? await sleepMS(25) }
            let seen = engine.seenText.joined(separator: " ").searchKey, said = engine.status.searchKey.split(separator: " ").filter { $0.count > 3 }
            rows.append(["mode": phrase, "verbs": engine.planned.map { $0.hasPrefix("open") ? $0 : String($0.split(separator: " ").first ?? "") }, "failed": engine.lastTiming["failed"] ?? true, "why": engine.lastTiming["why"] ?? "",
                         "steps": engine.lastTiming["steps"] ?? -1, "total_ms": engine.lastTiming["total_ms"] ?? -1, "rounds": engine.lastTiming["rounds"] ?? -1, "lines_read": engine.seenText.count,
                         "answer_words": said.count, "answer_words_on_screen": said.filter { seen.contains($0) }.count, "reclaimed": engine.reclaimed, "fronts": engine.fronts, "names_it": engine.status.lowercased().contains(word), "touches": engine.touches])
            try? await sleepMS(500)
        }
        return rows
    }

    /// Tab and window commands with one request and with two. It closes only Finder windows it opened itself.
    /// It follows the exact window that had the focus, so other windows that were opened cannot change the answer.
    private static func tabKeys(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        let finder = "com.apple.finder", screen = Screen()
        engine.fence = [finder, "com.apple.calculator"]; engine.asks = false
        func pid() -> pid_t { NSRunningApplication.runningApplications(withBundleIdentifier: finder).first?.processIdentifier ?? 0 }
        func wait() async { for _ in 0..<800 where engine.running { try? await sleepMS(25) } }
        func say(_ t: String) async { engine.handle(t, from: .now); await wait(); try? await sleepMS(900) }
        func has(_ list: [Win], _ w: Win) -> Bool { list.contains { $0 == w } }
        let before = await screen.windows(pid())
        for together in [false, true] {
            let start = await screen.windows(pid())
            await say("new window in Finder")
            let now = await screen.windows(pid()), mine = await screen.focused(pid())
            // More than one means that opening Finder made a window before the key did.
            var row: [String: Any] = ["mode": together ? "two requests, close the tab in Finder" : "one request, Command-W", "opened": now.filter { !has(start, $0) }.count]
            guard let mine, has(now, mine), !has(start, mine), Front.current()?.bundle == finder else {
                row["skipped"] = "The front window is not one this test opened."; rows.append(row); continue
            }
            var most = 0
            if together { engine.handle("open Calculator, clear it and work out 45 plus 6", from: .now) }
            engine.handle(together ? "close the tab in Finder" : "Command-W", from: .now)
            for _ in 0..<800 where engine.running { most = max(most, engine.rows.count); try? await sleepMS(25) }
            row["status"] = engine.status; row["failed"] = engine.lastTiming["failed"]; row["total_ms"] = engine.lastTiming["total_ms"]
            var left = await screen.windows(pid())
            for _ in 0..<60 where has(left, mine) { try? await sleepMS(25); left = await screen.windows(pid()) }
            row["closed_the_window_in_front"] = !has(left, mine)
            row["others_kept"] = now.allSatisfy { $0 == mine || has(left, $0) }
            if together { row["most_at_once"] = most; await say("open Calculator"); row["display"] = await engine.calculatorDisplay() }
            rows.append(row)
        }
        for w in await screen.windows(pid()) where !has(before, w) { await screen.close(w) }
        return rows
    }

    /// Calculator only. "Press return" counts as risky, so it asks in one mode and runs in the other.
    private static func modes(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        func wait() async { for _ in 0..<800 where engine.running { try? await sleepMS(25) } }
        func say(_ t: String) async { engine.handle(t, from: .now); await wait(); try? await sleepMS(400) }
        for name in ["never ask", "ask, touch, click Yes", "ask, Escape", "never ask, several steps"] {
            engine.asks = name.hasPrefix("ask")
            await say("open Calculator"); await say("press escape")
            if name.hasSuffix("steps") { await say("clear it, work out 6 times 7, then press return, then clear it and work out 9 plus 5") }
            else {
                for key in ["click 8", "click Add", "click 4"] { await say(key) }
                engine.handle("press return", from: .now)
                for _ in 0..<40 where engine.question == nil && engine.running { try? await sleepMS(25) }
            }
            var row: [String: Any] = ["mode": name, "question": engine.question ?? "none"]
            if engine.question != nil {
                engine.touched(escape: false)
                row["open_after_touch"] = engine.question != nil
                if name.hasSuffix("Escape") { engine.touched(escape: true) } else if let f = NSApp.windows.first(where: { $0 is NSPanel && $0.isVisible })?.frame {
                    try? await sleepMS(300)
                    try? Input.click(CGPoint(x: f.maxX - 40, y: (NSScreen.screens.first?.frame.maxY ?? 0) - f.midY))
                    try? await sleepMS(200)
                    engine.touched(escape: false)
                    row["open_after_yes"] = engine.question != nil
                    if engine.question != nil { engine.reply(false) }
                }
            }
            await wait(); try? await sleepMS(400)
            row["status"] = engine.status; row["display"] = await engine.calculatorDisplay(); row["plan"] = engine.planned
            row["failed"] = engine.lastTiming["failed"]; row["steps"] = engine.lastTiming["steps"]; row["owner_idle_s"] = Int(idle())
            rows.append(row)
        }
        return rows
    }

    /// Two harmless apps, one above the other: go to a window by its place, look at one picture when that is allowed, then close by place.
    private static func places(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        let screen = Screen(), low = "com.apple.calculator", high = "com.apple.Dictionary"
        engine.fence = [low, high]; engine.asks = false
        func pid(_ b: String) -> pid_t? { NSRunningApplication.runningApplications(withBundleIdentifier: b).first?.processIdentifier }
        func say(_ t: String) async {
            engine.handle(t, from: .now)
            for _ in 0..<1600 where engine.running { try? await sleepMS(25) }
            try? await sleepMS(700)
            rows.append(["mode": t, "front": NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "", "plan": engine.planned, "status": engine.status, "dictionary_open": pid(high) != nil, "last": engine.lastTiming, "owner_idle_s": Int(idle())])
        }
        await say("open Dictionary"); await say("open Calculator")
        guard let a = pid(low), let b = pid(high), let lower = await screen.focused(a), let upper = await screen.focused(b) else { return rows }
        await screen.move(upper, to: CGPoint(x: 60, y: 40)); try? await sleepMS(200)
        let end = await screen.place(upper)?.maxY ?? 500
        await screen.move(lower, to: CGPoint(x: 60, y: min(end + 10, CGDisplayBounds(CGMainDisplayID()).maxY - 420))); try? await sleepMS(400)
        rows.append(["mode": "windows", "list": Look.windows().filter { $0.pid == a || $0.pid == b }.map { "\($0.app) \(Int($0.rect.minX)) \(Int($0.rect.minY)) \(Int($0.rect.width))x\(Int($0.rect.height))" }, "pictures_allowed": Look.allowed])
        await say("go to the window above Calculator"); await say("go to the window below Dictionary")
        await say("what colour is the equals button")
        if Look.allowed { engine.setPictures(true); await say("what colour is the equals button, look at it") }
        await say("close the app above Calculator")
        return rows
    }

    /// Three requests in three harmless apps, first one after another, then all at once, then a follow-up.
    private static func together(_ engine: Engine) async -> [[String: Any]] {
        var rows: [[String: Any]] = []
        engine.fence = ["com.apple.calculator", "com.apple.Dictionary", "com.apple.FontBook"]
        engine.asks = false
        try? await sleepMS(6000)
        let calculator = ["open Calculator, clear it and work out 12 times 3", "open Calculator, clear it and work out 45 plus 6"]
        let words = ["serendipity", "gratitude", "harmony"].map { "open Dictionary and look up \($0)" }, fonts = ["Helvetica", "Georgia", "Courier"].map { "open Font Book and search for \($0)" }
        func fields(_ bundle: String) async -> [String] {
            guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first?.processIdentifier else { return [] }
            let screen = Screen()
            return bundle.hasSuffix("calculator") ? await screen.texts(pid) : Array(await screen.words(pid).prefix(4)) + ["fields:"] + (await screen.typed(pid))
        }
        func run(_ name: String, _ texts: [String], gap: Int?) async {
            guard await calm() else { rows.append(["mode": "gave up, Mac in use"]); return }
            let from = ContinuousClock.now, base = engine.touches
            var most = 0, ends: [String] = []
            for t in texts {
                engine.handle(t, from: .now)
                if let gap { try? await sleepMS(gap) } else { for _ in 0..<2400 where engine.running { try? await sleepMS(25) }; ends.append(engine.status) }
            }
            for _ in 0..<3600 where engine.running { most = max(most, engine.rows.count); try? await sleepMS(25) }
            var row: [String: Any] = ["mode": name, "seconds": from.duration(to: .now).ms / 1000, "most_at_once": most, "ends": ends + [engine.status], "touches": engine.touches - base, "last": engine.lastTiming, "keys": engine.seenKeys, "front": NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""]
            engine.seenKeys = []
            for b in engine.fence { row[b] = await fields(b) }
            rows.append(row)
            try? await sleepMS(800)
        }
        await run("one by one", [calculator[0], words[0], fonts[0]], gap: nil)
        await run("one by one again", [words[1], fonts[1]], gap: nil)
        await run("together", [calculator[1], words[2], fonts[2]], gap: 700)
        await run("go back", ["Go back to the word I looked up and tell me which word it is", "What was the result of the sum you did before?"], gap: nil)
        await run("interrupt with no, expect 72", ["open Calculator, clear it and work out 6 times 7", "no, work out 8 times 9 instead"], gap: 1500)
        await run("change it, expect patience", ["open Dictionary and look up courage", "make it patience"], gap: 1200)
        await run("separate wish, expect 40 and Menlo", ["open Calculator, clear it and work out 8 times 5", "open Font Book and search for Menlo"], gap: 1200)
        await run("stop, then say what was wrong, expect 30", ["open Calculator, clear it and work out 5 times 5", "stop", "I meant 5 times 6"], gap: 1500)
        await run("same app and follow-up", ["open Calculator, clear it and work out 6 times 7", "then clear it and work out 9 plus 5"], gap: 400)
        return rows
    }

    private static func save(_ rows: [[String: Any]]) { keep(rows); NSApp.terminate(nil) }
    /// What there is so far, so a stopped test loses nothing.
    private static func keep(_ rows: [[String: Any]]) {
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/OpenGlide/bench.json")
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys]).write(to: file)
    }
}

let testing = CommandLine.arguments.contains { $0.hasPrefix("--bench") || $0.hasPrefix("--inspect") }
let app = NSApplication.shared
if CommandLine.arguments.contains(where: { $0.hasPrefix("--render-ui") }) {
    app.setActivationPolicy(.prohibited)
    DispatchQueue.main.async { MainActor.assumeIsolated { UIRender.run() } }
    app.run()
}
#if DEBUG
if CommandLine.arguments.contains("--check-voice") {
    app.setActivationPolicy(.prohibited)
    Task { @MainActor in exit(await VoiceCheck.run() ? 0 : 1) }
    app.run()
}
#endif
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
MainActor.assumeIsolated { showDockIcon(windowOpen: false) }
app.run()
