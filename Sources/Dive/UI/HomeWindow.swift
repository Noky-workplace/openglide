import AppKit
import DiveCore
import SwiftUI

/// The pages of the OpenGlide window, in sidebar order.
enum Page: String, CaseIterable, Identifiable {
    case home, listening, phone, ai, actions, general
    var id: String { rawValue }
    var title: String {
        switch self {
        case .home: "Home"
        case .listening: "Listening"
        case .phone: "Phone"
        case .ai: "AI Model"
        case .actions: "Actions & Safety"
        case .general: "General"
        }
    }
    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .listening: "waveform"
        case .phone: "iphone"
        case .ai: "sparkles"
        case .actions: "hand.raised.fill"
        case .general: "gearshape.fill"
        }
    }
    var tint: Color {
        switch self {
        case .home: .dive
        case .listening: .red
        case .phone: .green
        case .ai: .purple
        case .actions: .orange
        case .general: .gray
        }
    }
}

/// The OpenGlide window: a sidebar of pages, with setup on Home until everything is ready.
struct HomeWindow<M: DiveModel>: View {
    @ObservedObject var engine: M
    @State private var page: Page
    @State private var permissions: Permissions
    /// Pictures made by --render-ui keep the given permissions and connections.
    private let frozen: Bool
    private let phone: PhoneLink
    @StateObject private var form: PickerForm
    /// Another language draws every text again and stays on the page.
    @AppStorage(Interface.key) private var tongue = ""

    /// `form` is only given by --render-ui pictures, to show a filled-in AI Model page.
    init(engine: M, page: Page = .home, permissions: Permissions? = nil, connections: Connections? = nil, form: PickerForm? = nil, phone: PhoneLink? = nil) {
        self.engine = engine
        self.phone = phone ?? .shared
        _page = State(initialValue: page)
        _permissions = State(initialValue: permissions ?? .now())
        frozen = permissions != nil
        _form = StateObject(wrappedValue: form ?? PickerForm(draft: connections == nil ? .saved : engine.ai, connections: connections))
    }

    /// The AI should get pictures of the screen, and macOS gives none.
    private var blind: Bool { (engine.pictures || engine.liveScreen) && !permissions.sees }
    /// Steps left before OpenGlide can work.
    private var missing: Int {
        (blind ? 1 : 0) + (engine.needsAI ? 1 : 0) + (permissions.trusted ? 0 : 1) + (permissions.hears == nil ? 0 : 1) + (engine.canListen ? 0 : 1)
    }

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(page: $page, missing: missing)
            Divider().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    content
                }
                .padding(.horizontal, Space.xxl).padding(.top, 36).padding(.bottom, Space.xxl)
                .frame(maxWidth: 620, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .id(tongue)
        // The title bar is see-through: the sidebar's own top space clears the window buttons.
        .ignoresSafeArea(.container, edges: .top)
        .frame(minWidth: 720, idealWidth: 780, minHeight: 540, idealHeight: 620)
        // First run can switch the AI by itself. Show what is in use.
        .onChange(of: engine.ai) { now in form.draft = now }
        // Reads the macOS switches once a second while the window shows, and stops when it closes.
        .task {
            guard !frozen else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                permissions = .now(lookingAtPictures: engine.pictures || engine.liveScreen, before: permissions)
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch page {
        case .home: HomePage(engine: engine, permissions: permissions, blind: blind, open: { page = $0 }, openFreeAI: { form.draft = .gemini(); page = .ai })
        case .listening: ListeningPage(engine: engine)
        case .phone: PhonePage(phone: phone, asks: engine.asks)
        case .ai: AIPage(engine: engine, form: form)
        case .actions: ActionsPage(engine: engine, permissions: permissions)
        case .general: GeneralPage(trusted: permissions.trusted)
        }
    }
}

/// The page list on the left, with the app's state at the bottom.
private struct Sidebar: View {
    @Binding var page: Page
    let missing: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Space.s + 2) {
                AppMark(size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text("OpenGlide").font(.system(size: 14, weight: .semibold))
                    Text("Voice control for your Mac").font(.system(size: 10.5)).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Space.s).padding(.top, 38).padding(.bottom, Space.l)
            .accessibilityElement(children: .combine)
            ForEach(Page.allCases) { p in
                Button { page = p } label: {
                    HStack(spacing: Space.s + 2) {
                        IconTile(symbol: p.symbol, tint: p.tint, size: 22)
                        Text(p.title).font(.system(size: 13, weight: page == p ? .semibold : .regular))
                        Spacer(minLength: 0)
                        if p == .home, missing > 0 {
                            Text("\(missing)").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                                .frame(minWidth: 18, minHeight: 18).background(Color.orange, in: Capsule())
                                .accessibilityLabel("\(missing) setup \(missing == 1 ? "step" : "steps") left")
                        }
                    }
                    .padding(.horizontal, Space.s).padding(.vertical, 6)
                    .contentShape(Rectangle())
                    .background(page == p ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(page == p ? [.isButton, .isSelected] : .isButton)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle().fill(missing == 0 ? Color.green : .orange).frame(width: 7, height: 7)
                Text(missing == 0 ? "Ready" : "Setup needed").font(.system(size: 11.5, weight: .medium)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, Space.s).padding(.bottom, Space.l)
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, Space.s)
        .frame(width: 208)
        .frame(maxHeight: .infinity)
        .background(.thinMaterial)
    }
}

/// A page title with one short line under it.
private struct PageHeader: View {
    let title: String, line: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.pageTitle).accessibilityAddTraits(.isHeader)
            Text(line).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Home

private struct HomePage<M: DiveModel>: View {
    @ObservedObject var engine: M
    let permissions: Permissions
    /// Pictures are on, but Screen Recording is off.
    let blind: Bool
    let open: (Page) -> Void
    /// The AI Model page with the free choice filled in.
    let openFreeAI: () -> Void
    @State var copied = false
    private let tips: [(symbol: String, label: String, say: String)] = [
        ("app.badge", "Open", "“open Notes”"), ("magnifyingglass", "Search", "“search Wikipedia for Saturn”"),
        ("cursorarrow.click.2", "Click", "“click Save”"), ("arrow.up.and.down", "Move", "“scroll down”, “next tab”"),
    ]

    private var aiName: String {
        let ai = engine.ai
        let name = switch ai.kind { case .claude: "Claude plan"; case .chatgpt: "ChatGPT plan"; case .local: "Local model"; case .api: ai.isGemini ? "Google Gemini" : "API key" }
        let model = ai.model.trimmingCharacters(in: .whitespaces)
        return model.isEmpty ? name : "\(name), \(model)"
    }
    private var shortcut: TalkShortcut { engine.talkKey.shortcut }
    private var needsSpeech: Bool { !engine.canListen }
    /// What hears the owner now, and the better choice when there is one.
    private var hearing: String {
        if engine.aiHears { return "AI listening, by Google Gemini" }
        return (engine.speechInstalled ? "\(engine.language.model?.title ?? "Speech"), on this Mac" : "Apple speech, the weakest one") + ". AI listening is off."
    }
    private var ready: Bool { !blind && permissions.trusted && permissions.hears == nil && !needsSpeech && !engine.needsAI }

    var body: some View {
        UpdateBanner()
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.s) {
                    Text("Hold")
                    // The cap grows by a quarter without taking more room, so a long name needs more space around it.
                    Keycap(shortcut.short, wide: true).scaleEffect(1.25).padding(.horizontal, shortcut.short.count > 7 ? CGFloat(shortcut.short.count) + 2 : 6)
                    Text("and speak")
                }
                .font(.system(size: 26, weight: .semibold))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Hold \(shortcut.name) and speak")
                Text("Let go to send. Click anything or press a key to stop.").font(.system(size: 13)).foregroundStyle(.secondary)
            }
            HStack(spacing: Space.m) {
                Button { engine.switchHandsFree(!engine.handsFree) } label: {
                    Label(engine.handsFree ? "Stop Listening" : "Start Listening", systemImage: engine.handsFree ? "stop.fill" : "mic.fill").padding(.horizontal, 4)
                }
                .buttonStyle(.borderedProminent).tint(engine.handsFree ? .red : .dive).controlSize(.large)
                .disabled(!engine.canListen && !engine.handsFree)
                Text(engine.canListen ? "Click once and just talk. It keeps listening until you stop it. The menu bar icon does the same." : "Set up AI listening or speech on this Mac below to use this.")
                    .font(.rowDetail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        OrderField(engine: engine).disabled(engine.needsAI || !permissions.trusted)
        if permissions.misplaced {
            Notice(text: "OpenGlide is running from the disk image. Quit it, drag it into Applications, and open it from there. Then switch on its permissions.", button: "Open Applications") {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
            }
        }
        if !ready {
            SettingsSection("Finish setup") {
                if blind {
                    SettingRow("OpenGlide can't see your screen", symbol: "eye.slash.fill", tint: .orange,
                               detail: "Screen Recording is off, so your AI works without pictures and makes more mistakes. Press Turn On, switch on OpenGlide in the list, then press Reopen.") {
                        Button("Turn On") { StalePermissions.askForScreen() }.buttonStyle(.borderedProminent).tint(.dive)
                        Button("Reopen") { StalePermissions.reopen() }
                    }
                    RowDivider()
                }
                if engine.needsAI {
                    SettingRow("Pick an AI", symbol: "sparkles", tint: .purple, detail: "Google Gemini and local models are free. Claude and ChatGPT plans work too.") {
                        Button("Set Up Free AI") { openFreeAI() }.buttonStyle(.borderedProminent).tint(.dive)
                    }
                    RowDivider()
                }
                SettingRow("Accessibility", symbol: "accessibility", tint: .blue,
                           detail: permissions.trusted ? "On" : "Lets OpenGlide click, type and scroll for you. Press Turn On, then switch on OpenGlide in the list.") {
                    if permissions.trusted { Done() } else {
                        Button("Turn On") { StalePermissions.askAgain() }.buttonStyle(.borderedProminent).tint(.dive)
                    }
                }
                if let hears = permissions.hears {
                    RowDivider()
                    SettingRow("Microphone", symbol: "mic.fill", tint: .red, detail: hears.note) {
                        Button("Open Settings") { openPrivacy(hears.pane) }
                    }
                }
                if !engine.canListen {
                    RowDivider()
                    HearingRow(engine: engine)
                }
                if SpeechSetup.supported, !engine.speechInstalled || engine.speechSetup.state == .done {
                    RowDivider()
                    SpeechRow(engine: engine, setup: engine.speechSetup)
                }
            }
        }
        if let warning = engine.planWarning {
            SettingsSection("Claude") {
                SettingRow("Your plan is nearly used up", symbol: "gauge.with.needle.fill", tint: .orange, detail: warning + " Orders that need no AI keep working. OpenGlide asks Claude fewer questions ahead of time until then.") { EmptyView() }
            }
        }
        if !engine.heardLately.isEmpty {
            SettingsSection("What it heard", footer: "Wrong words here mean that it misheard you: add the difficult ones under Listening. This list is gone when you quit OpenGlide, unless you record it.") {
                ForEach(engine.heardLately.prefix(Heard.shown)) { h in
                    HeardRow(heard: h) { engine.order(h.words) }
                    RowDivider()
                }
                SettingRow("Report", symbol: "doc.on.clipboard", tint: .gray, detail: "Your last \(engine.heardLately.count) orders: your words, each step and how long it took. Names from your screen can be in it, so read it before you share it.") {
                    Button(copied ? "Copied" : "Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(Heard.report(engine.heardLately, version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""), forType: .string)
                        copied = true
                        Task { try? await sleepMS(1800); copied = false }
                    }
                }
                RowDivider()
                ToggleRow(title: "Record my orders", symbol: "record.circle", tint: .red, detail: "Writes the same to a file on this Mac, also after you quit. No sound is kept. Switching it off deletes the file.",
                          isOn: Binding(get: { engine.keepsWords }, set: { engine.keepsWords = $0 }))
            }
        }
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Try saying").font(.sectionTitle).foregroundStyle(.secondary).padding(.leading, Space.xs).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: Space.s), GridItem(.flexible(), spacing: Space.s)], spacing: Space.s) {
                ForEach(tips, id: \.label) { tip in
                    HStack(spacing: Space.s + 2) {
                        Image(systemName: tip.symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.dive).frame(width: 20).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(tip.label).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                            Text(tip.say).font(.system(size: 13)).lineLimit(1).minimumScaleFactor(0.85)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, Space.m).padding(.vertical, 10)
                    .background(Color.groupFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.groupStroke))
                    .accessibilityElement(children: .combine)
                }
            }
            HStack(spacing: 6) {
                Image(systemName: engine.takesOver ? "hand.raised.fill" : "square.stack.3d.up.fill").foregroundStyle(Color.dive).accessibilityHidden(true)
                Text(engine.takesOver ? "Talk at any time: it stops what it is doing and follows you." : "Keep talking: up to three requests run at once.")
            }
            .font(.rowDetail).foregroundStyle(.secondary).padding(.leading, Space.xs).padding(.top, 2)
        }
        SettingsSection("Status") {
            SettingRow("AI model", symbol: "sparkles", tint: .purple, detail: engine.needsAI ? "Not set up yet" : aiName) {
                Button("Change") { open(.ai) }
            }
            RowDivider()
            SettingRow("Voice recognition", symbol: "ear.fill", tint: .purple, detail: hearing) {
                if engine.hasEarKey, !engine.aiHears { Button("Turn On AI") { engine.setAIHears(true) }.buttonStyle(.borderedProminent).tint(.dive) }
                Button("Change") { open(.listening) }
            }
            RowDivider()
            ToggleRow(title: "Keep listening", symbol: "mic.fill", tint: .red,
                      detail: engine.canListen ? engine.doubleTapHint : "Needs AI listening or speech on this Mac first.",
                      isOn: Binding(get: { engine.handsFree }, set: { engine.switchHandsFree($0) }))
                .disabled(!engine.canListen && !engine.handsFree)
            RowDivider()
            SettingRow("Risky steps", symbol: "hand.raised.fill", tint: .orange, detail: engine.asks ? "Asks you first" : "Never asks") {
                Button("Change") { open(.actions) }
            }
        }
    }
}

/// One order as it was heard, and what came of it. One that was left alone can still be done.
private struct HeardRow: View {
    let heard: Heard
    let again: () -> Void
    private var look: (symbol: String, tint: Color) {
        switch heard.end {
        case .done: ("checkmark", .green)
        case .answered: ("text.bubble.fill", .blue)
        case .left: ("ear", .gray)
        case .stopped: ("stop.fill", .gray)
        case .failed: ("exclamationmark.triangle.fill", .orange)
        }
    }
    private var pace: String { let p = tr(heard.pace); return p.prefix(1).uppercased() + p.dropFirst() }
    var body: some View {
        SettingRow("“\(heard.words)”", own: false, symbol: look.symbol, tint: look.tint, detail: tr(heard.line) + (heard.pace.isEmpty ? "" : "\n" + pace)) {
            if heard.end == .left || heard.end == .failed { Button(heard.end == .left ? "Do It" : "Try Again", action: again) }
        }
    }
}

/// Orders without a voice. The window behind this one is the one they are about.
private struct OrderField<M: DiveModel>: View {
    @ObservedObject var engine: M
    @State private var text = ""
    var body: some View {
        HStack(spacing: Space.s) {
            TextField("Type an order", text: $text, prompt: Text("Or type an order, such as: open Calendar and go to next month"))
                .textFieldStyle(.roundedBorder).controlSize(.large).onSubmit(send)
            Button("Do It", action: send).controlSize(.large).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
    private func send() { let order = text; text = ""; engine.order(order) }
}

/// A green tick for a finished step.
private struct Done: View {
    var body: some View {
        Image(systemName: "checkmark.circle.fill").font(.system(size: 17)).foregroundStyle(.green).accessibilityLabel("Done")
    }
}

/// Parakeet or SenseVoice speech: offer, progress, failure and done. Apple's speech recognition keeps working meanwhile.
struct SpeechRow<M: DiveModel>: View {
    @ObservedObject var engine: M
    @ObservedObject var setup: SpeechSetup
    var body: some View {
        let model = engine.language.model ?? .v2
        let hears = model == .sense ? "Understands Cantonese, Mandarin and English, also mixed," : "Understands you far better than Apple speech,"
        if !SpeechSetup.supported {
            SettingRow("Apple speech", symbol: "waveform", tint: .gray, detail: SpeechSetup.intel)
        } else {
            switch setup.state {
            case .running(let step):
                SettingRow("Installing \(model.title) speech", symbol: "arrow.down", tint: .blue, detail: "\(step). Keep OpenGlide open; holding \(engine.talkKey.shortcut.short) still works meanwhile.") {
                    ProgressView().controlSize(.small)
                }
            case .failed(let why):
                SettingRow("Speech setup failed", symbol: "exclamationmark.triangle.fill", tint: .orange, detail: why) {
                    Button("Try Again") { engine.setUpSpeech() }
                }
            case .idle where !engine.speechInstalled:
                SettingRow("\(model.title) speech", symbol: "waveform", tint: .blue, detail: "\(hears) and stays on this Mac. \(model.size).") {
                    Button("Set Up") { engine.setUpSpeech() }.buttonStyle(.borderedProminent).tint(.dive)
                }
            case .idle, .done:
                SettingRow("\(model.title) speech", symbol: "waveform", tint: .green,
                           detail: engine.speechReady || setup.state != .done ? "\(hears) and runs on this Mac." : "Installed. If it does not start, reopen OpenGlide.") {
                    Done()
                }
            }
        }
    }
}

// MARK: - Listening

/// Saved when the owner presses Return or leaves the page, so a half typed name is never used.
private struct NamesRow<M: DiveModel>: View {
    @ObservedObject var engine: M
    @State private var draft = ""
    var body: some View {
        SettingRow("Names to know", symbol: "character.book.closed.fill", tint: .orange, detail: "With commas between them.") {
            TextField("Names to know", text: $draft, prompt: Text("Chappell Roan, Sham Shui Po"))
                .textFieldStyle(.roundedBorder).labelsHidden().frame(width: 260)
                .onSubmit { engine.names = draft }
        }
        .onAppear { draft = engine.names }
        .onDisappear { engine.names = draft }
    }
}

/// Speech, hands-free, Instant mode, the Voice connector (Gemini Live, ElevenLabs, OpenAI Realtime), spoken replies and eye tracking.
private struct ListeningPage<M: DiveModel>: View {
    @ObservedObject var engine: M
    var body: some View {
        PageHeader(title: "Listening", line: "How OpenGlide hears you.")
        SettingsSection("Language") { LanguageRow(engine: engine) }
        TalkShortcutSection(talk: engine.talkKey)
        SettingsSection("Speech", footer: "With AI listening, the sound goes to Google while you talk. On Google's free plan, Google may use it to improve its products, and people may hear it. \(engine.language.model?.title ?? "Parakeet") keeps the sound on this Mac.") {
            HearingRow(engine: engine)
            RowDivider()
            SpeechRow(engine: engine, setup: engine.speechSetup)
        }
        SettingsSection("Difficult words", footer: "Add names it gets wrong: people, chats, songs, places. With AI listening they go to Google, and the AI you chose gets them with each request.") {
            NamesRow(engine: engine)
            RowDivider()
            SettingRow("I also speak", symbol: "globe", tint: .teal, detail: engine.aiHears ? "For words of a second language in between." : "Needs AI listening.") {
                Picker("I also speak", selection: $engine.alsoSpeaks) {
                    Text("Nothing else").tag("")
                    ForEach(SpeechLanguage.second.filter { $0.id != engine.language.id }) { Text($0.name).tag($0.id) }
                }
                .labelsHidden().fixedSize().disabled(!engine.aiHears)
            }
        }
        SettingsSection("Keep listening", footer: engine.doubleTapHint) {
            ToggleRow(title: "Keep listening", symbol: "mic.fill", tint: .red,
                      detail: engine.canListen ? "Just talk, no key to hold. Say “stop listening” to end." : "Needs AI listening or speech on this Mac first.",
                      isOn: Binding(get: { engine.handsFree }, set: { engine.switchHandsFree($0) }))
                .disabled(!engine.canListen && !engine.handsFree)
            RowDivider()
            ToggleRow(title: "Only listen after “OpenGlide”", symbol: "text.bubble.fill", tint: .indigo,
                      detail: "Ignores talk that does not start with its name. “Stop” always works.", isOn: $engine.nameOnly)
            RowDivider()
            ToggleRow(title: "Ignore music and videos", symbol: "speaker.slash.fill", tint: .teal,
                      detail: "Filters out what this Mac plays. It can make your voice less clear, so turn it on only when you need it.", isOn: $engine.filterSound)
        }
        SettingsSection("While you talk", footer: "Works when you hold right ⌥ and in hands-free.") {
            ToggleRow(title: "Talking takes over", symbol: "person.wave.2.fill", tint: .green,
                      detail: "It stops what it is doing as soon as you talk. Off: up to three requests run at once.", isOn: $engine.takesOver)
            RowDivider()
            ToggleRow(title: "Instant mode", symbol: "bolt.fill", tint: .yellow,
                      detail: "It acts while you still talk. Sending, deleting and paying wait until you finish.",
                      badge: "Beta", isOn: $engine.instant)
            RowDivider()
            ToggleRow(title: "Quick first step", symbol: "hare.fill", tint: .orange,
                      detail: "While the main AI thinks, a small and quick one makes the first click: Haiku with a Claude plan, GPT-6 Luna with a ChatGPT plan. The main AI checks it.",
                      badge: "Beta", isOn: $engine.reflex)
        }
        SettingsSection("Live screen", footer: "While you talk, your voice and pictures of your whole screen go to Google. On Google's free plan, Google may use them to improve its products, and people may see them. Turn it off for private work. Password apps are left out, and nothing is saved on this Mac.") {
            ToggleRow(title: "Live screen", symbol: "eye.fill", tint: .purple,
                      detail: engine.aiHears ? "Gemini hears you and watches the screen, about one picture a second, and starts the first step. Your AI does the rest." : "Needs AI listening, with your Gemini key.",
                      badge: "Beta", isOn: Binding(get: { engine.liveScreen }, set: { engine.setLiveScreen($0) }))
                .disabled(!engine.aiHears && !engine.liveScreen)
            if engine.liveScreen {
                RowDivider()
                SettingRow("Test", symbol: "checkmark.circle.fill", tint: .green, detail: engine.liveScreenState.isEmpty ? "Three spoken test orders on a drawn picture. Nothing of yours is in it." : engine.liveScreenState) {
                    if engine.liveScreenBusy { ProgressView().controlSize(.small) } else { Button("Test Again") { engine.testLiveScreen() }.disabled(!engine.aiHears) }
                }
            }
        }
        if engine.liveScreen, !Look.allowed {
            Notice(text: "Allow OpenGlide under Screen & System Audio Recording, then reopen it.", button: "Open Settings") { openPrivacy("Privacy_ScreenCapture") }
        }
        SettingsSection("Bar on screen") {
            ToggleRow(title: "Only when I need it", symbol: "text.bubble.fill", tint: .blue,
                      detail: "Shows answers, problems and questions, then goes away. Off: it also shows every step.", isOn: $engine.quietBar)
        }
        VoiceSettings(engine: engine)
        SpokenRepliesSettings(engine: engine)
        SettingsSection("Eye tracking") {
            SettingRow("Eye tracking", symbol: "eye.fill", tint: .teal, detail: "Say “open this” and look at it. Uses the camera while OpenGlide listens. Camera pictures stay on this Mac.", badge: "Experimental") {
                Toggle("Eye tracking", isOn: Binding(get: { engine.eyes }, set: { engine.setEyes($0) })).toggleStyle(.switch).labelsHidden().controlSize(.small)
            }
            if engine.eyes {
                RowDivider()
                ToggleRow(title: "Show where I look", symbol: "scope", tint: .teal, detail: "A soft ring follows your eyes.", isOn: $engine.showEyes)
                RowDivider()
                SettingRow("Calibration", symbol: "target", tint: .teal, detail: "About 40 seconds of dots. Escape ends it.") {
                    Button("Set Up Again") { engine.calibrate() }
                }
            }
        }
    }
}

// MARK: - AI

/// Open slot: the fast API model choice goes in a `SettingsSection` under the picker.
private struct AIPage<M: DiveModel>: View {
    @ObservedObject var engine: M
    let form: PickerForm
    var body: some View {
        PageHeader(title: "AI Model", line: "The AI that plans what to click and type. Names and text on screen go to it.")
        if engine.ai.kind == .claude {
            SettingsSection("When Claude is used up") {
                ToggleRow(title: "Let GPT take over", symbol: "arrow.triangle.branch", tint: .green,
                          detail: "When your Claude plan has reached its limit, GPT-6 Luna plans the order with your ChatGPT plan, through the Codex app signed in on this Mac. OpenAI then gets the names and pictures of the window in front.",
                          isOn: Binding(get: { engine.usesGPT }, set: { engine.usesGPT = $0 }))
                ToggleRow(title: "Let Gemini take over", symbol: "arrow.triangle.branch", tint: .blue,
                          detail: engine.hasEarKey ? "When your Claude plan has reached its limit, Google Gemini plans the order with the key you saved for listening. It then gets the names and pictures of the window in front, and Google may use what free keys send." : "Save a free Gemini key under Listening first.",
                          isOn: Binding(get: { engine.usesBackup }, set: { engine.usesBackup = $0 }))
                    .disabled(!engine.hasEarKey && !engine.usesBackup)
            }
        }
        ModelPicker(engine: engine, form: form)
    }
}

// MARK: - Actions

private struct ActionsPage<M: DiveModel>: View {
    @ObservedObject var engine: M
    let permissions: Permissions
    private let newEnough: Bool = { if #available(macOS 14, *) { true } else { false } }()
    var body: some View {
        PageHeader(title: "Actions & Safety", line: "What OpenGlide may do on its own.")
        SettingsSection("Risky steps", footer: "Password fields and dangerous commands are refused either way.") {
            SettingRow("Before risky steps", symbol: "hand.raised.fill", tint: .orange,
                       detail: engine.asks ? "Asks before sending, deleting, paying and similar steps." : "Runs them without asking.") {
                Picker("Before risky steps", selection: $engine.asks) {
                    Text("Ask first").tag(true)
                    Text("Never ask").tag(false)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
            }
        }
        SettingsSection("Screen") {
            ToggleRow(title: "Look at pictures", symbol: "photo.fill", tint: .indigo,
                      detail: newEnough ? "With every request, your AI gets a picture of the window in front, with everything it shows. It is sent to the AI you chose, never saved, and not taken of password apps. A local AI gets none by itself." : "Needs macOS 14 or later.",
                      isOn: Binding(get: { engine.pictures }, set: { engine.setPictures($0) }))
                .disabled(!newEnough && !engine.pictures)
        }
        if engine.pictures, !permissions.sees {
            Notice(text: "Allow OpenGlide under Screen & System Audio Recording, then reopen it.", button: "Open Settings") { openPrivacy("Privacy_ScreenCapture") }
        }
        SettingsSection("Requests") {
            SettingRow("Stop any time", symbol: "stop.fill", tint: .red, detail: "Click anything or press any key. Escape also answers No.") {
                Keycap("esc")
            }
            RowDivider()
            ToggleRow(title: "Simultaneous tasks", symbol: "square.stack.3d.up.fill", tint: .dive,
                      detail: "Tasks joined by “also”, “at the same time” or “meanwhile” run at once, up to three.",
                      isOn: $engine.simultaneous)
        }
    }
}

// MARK: - General

private struct GeneralPage: View {
    let trusted: Bool
    @AppStorage(MenuBarOnly.key) private var menuBarOnly = false
    var body: some View {
        PageHeader(title: "General", line: "Language, menu bar, updates, privacy and permissions.")
        SettingsSection("Language") { InterfaceRow() }
        SettingsSection("Menu bar") {
            ToggleRow(title: MenuBarOnly.title, symbol: "menubar.rectangle", tint: .dive, detail: MenuBarOnly.note, isOn: $menuBarOnly)
        }
        SettingsSection("Updates") { UpdateToggle() }
        SettingsSection("Privacy") { PrivacyToggle() }
        SettingsSection("Permissions") {
            SettingRow("Accessibility", symbol: "accessibility", tint: .blue, detail: trusted ? "On. OpenGlide can click and type." : "Off. OpenGlide cannot click or type yet.") {
                Button("Open Settings") { StalePermissions.askAgain() }
            }
        }
        HStack {
            Text("OpenGlide \(Updater.current.map { "version \($0)" } ?? "development build")").font(.rowDetail).foregroundStyle(.secondary)
            Spacer()
            Button("Quit OpenGlide") { NSApp.terminate(nil) }
        }
    }
}

/// The OpenGlide window: content under a see-through title bar, free to resize.
@MainActor func makeHomeWindow<V: View>(_ root: V) -> NSWindow {
    let controller = NSHostingController(rootView: root)
    // SwiftUI sets the smallest size only.
    controller.sizingOptions = [.minSize]
    let window = NSWindow(contentViewController: controller)
    window.title = "OpenGlide"
    window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
    window.titlebarAppearsTransparent = true
    window.titleVisibility = .hidden
    window.isReleasedWhenClosed = false
    window.setContentSize(NSSize(width: 780, height: 620))
    return window
}

@MainActor func openPrivacy(_ pane: String) {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
}
