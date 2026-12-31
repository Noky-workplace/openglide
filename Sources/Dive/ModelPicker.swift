import AppKit
import DiveCore
import Security
import SwiftUI

/// API keys live in the login keychain, one per server.
enum KeyStore {
    private static func query(_ server: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "OpenGlide AI key", kSecAttrAccount as String: server]
    }
    static func read(_ server: String?) -> String? {
        guard let server else { return nil }
        var q = query(server), out: CFTypeRef?
        q[kSecReturnData as String] = true
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    /// Reads a key only where macOS allows it without asking, so a test never leaves a question on the screen. False: macOS wants to ask.
    static func quietly(_ server: String) -> (key: String?, allowed: Bool) {
        SecKeychainSetUserInteractionAllowed(false)
        defer { SecKeychainSetUserInteractionAllowed(true) }
        var q = query(server), out: CFTypeRef?
        q[kSecReturnData as String] = true
        let status = SecItemCopyMatching(q as CFDictionary, &out)
        return ((out as? Data).flatMap { String(data: $0, encoding: .utf8) }, status == errSecSuccess || status == errSecItemNotFound)
    }
    static func remove(_ server: String) { SecItemDelete(query(server) as CFDictionary) }
    static func save(_ key: String, for server: String) throws {
        let data = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(query(server) as CFDictionary, data as CFDictionary)
        if status == errSecItemNotFound { status = SecItemAdd(query(server).merging(data) { a, _ in a } as CFDictionary, nil) }
        guard status == errSecSuccess else { throw DiveError("The key could not be saved in the keychain.") }
    }
}

extension ModelChoice {
    static var saved: ModelChoice {
        get {
            var choice = UserDefaults.standard.data(forKey: "ai").flatMap { try? JSONDecoder().decode(ModelChoice.self, from: $0) } ?? ModelChoice(.claude)
            // Once, with 0.1.8: Opus 5.6 is quicker than 5.5 and saw more in the same test. 5.5 stays in the list.
            if !testing, !UserDefaults.standard.bool(forKey: "opus56") {
                UserDefaults.standard.set(true, forKey: "opus56")
                if choice.kind == .claude, choice.model == "claude-opus-5-5" { choice.model = ClaudeSession.strongModel; UserDefaults.standard.set(try? JSONEncoder().encode(choice), forKey: "ai") }
            }
            return choice
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "ai") }
    }
}

/// What the owner is filling in on the AI Model page, kept while other pages show.
@MainActor final class PickerForm: ObservableObject {
    @Published var draft: ModelChoice
    @Published var key = ""
    @Published var found = ModelList()
    @Published var message = ""
    @Published var conn: Connections?
    /// The last key test, and whether one is running.
    @Published var check: KeyCheck?
    @Published var checking = false
    /// The last speed test of each AI, by name, and whether one is running.
    @Published var speeds: [String: SpeedTest] = [:]
    @Published var timing = false
    @Published var speedNote = ""
    /// "Copied" shows on the setup prompt button for a moment.
    @Published var copied = false
    let live: Bool
    init(draft: ModelChoice, connections: Connections? = nil) { self.draft = draft; conn = connections; live = connections == nil
        if live { speeds = UserDefaults.standard.data(forKey: "speeds").flatMap { try? JSONDecoder().decode([String: SpeedTest].self, from: $0) } ?? [:] }
    }
}

struct ModelPicker<M: DiveModel>: View {
    @ObservedObject var engine: M
    /// Owned by the window, so an unsaved address, model or key survives a switch to another page.
    @ObservedObject var form: PickerForm
    private var draft: ModelChoice { get { form.draft } nonmutating set { form.draft = newValue } }
    private var key: String { get { form.key } nonmutating set { form.key = newValue } }
    private var found: ModelList { get { form.found } nonmutating set { form.found = newValue } }
    private var message: String { get { form.message } nonmutating set { form.message = newValue } }
    private var conn: Connections? { get { form.conn } nonmutating set { form.conn = newValue } }
    /// False in --render-ui pictures: show the given connections and check nothing.
    private var live: Bool { form.live }

    private var serves: Bool { (draft.kind == .local || draft.kind == .api) && !draft.isClaudeKey && !draft.isGemini }

    /// What the owner picks. A Claude API key is an API server underneath, in Anthropic's own format.
    private enum Lane: Hashable { case gemini, claude, claudeKey, chatgpt, local, api }
    private var lane: Binding<Lane> {
        Binding(get: {
            if draft.isClaudeKey { return .claudeKey }
            if draft.isGemini { return .gemini }
            switch draft.kind { case .claude: return .claude; case .chatgpt: return .chatgpt; case .local: return .local; case .api: return .api }
        }, set: pick)
    }

    /// A new choice starts from what is in use, when it is the same kind, else from the first preset.
    private func pick(_ lane: Lane) {
        message = ""; found = ModelList(); key = ""; form.check = nil
        let now = engine.ai
        switch lane {
        case .claudeKey: draft = now.isClaudeKey ? now : .claudeKey()
        case .gemini: draft = now.isGemini ? now : .gemini()
        case .api: draft = now.kind == .api && !now.isClaudeKey && !now.isGemini ? now : ModelChoice(.api, address: ModelChoice.presets.first { $0.kind == .api }?.address ?? "")
        case .claude, .chatgpt, .local:
            let kind: ModelChoice.Kind = lane == .claude ? .claude : lane == .chatgpt ? .chatgpt : .local
            draft = now.kind == kind ? now : ModelChoice(kind, address: ModelChoice.presets.first { $0.kind == kind }?.address ?? "")
        }
    }

    /// The saved name stays in the list even when it is not one of the usual ones.
    private func claudeModels(_ names: [(String, String)], _ current: String) -> [(String, String)] {
        names.contains { $0.0 == current } || current.isEmpty ? names : names + [(current, current)]
    }
    private var presets: [(name: String, kind: ModelChoice.Kind, address: String, model: String)] { ModelChoice.presets.filter { $0.kind == draft.kind } }

    /// `kind` is the connection whose state shows on the row; the Claude API key and Gemini rows show none.
    private struct Provider { let lane: Lane, kind: ModelChoice.Kind?, title: String, detail: String, symbol: String, tint: Color, badge: String? }
    private let providers = [
        Provider(lane: .gemini, kind: nil, title: "Google Gemini", detail: "Free key from Google, no card needed. Daily limits.", symbol: "gift.fill", tint: Color(red: 0.26, green: 0.52, blue: 0.96), badge: "Free"),
        Provider(lane: .claude, kind: .claude, title: "Claude plan", detail: "Uses your Claude Code login", symbol: "sparkle", tint: Color(red: 0.85, green: 0.47, blue: 0.34), badge: nil),
        Provider(lane: .claudeKey, kind: nil, title: "Claude API key (fast)", detail: "Anthropic directly, billed per token", symbol: "bolt.fill", tint: Color(red: 0.85, green: 0.47, blue: 0.34), badge: nil),
        Provider(lane: .chatgpt, kind: .chatgpt, title: "ChatGPT plan", detail: "Uses your Codex login", symbol: "bubble.left.fill", tint: Color(red: 0.06, green: 0.64, blue: 0.5), badge: "Beta"),
        Provider(lane: .local, kind: .local, title: "Local model", detail: "Private: Ollama or LM Studio on this Mac. Less exact.", symbol: "desktopcomputer", tint: .gray, badge: "Free"),
        Provider(lane: .api, kind: .api, title: "API key", detail: "DeepSeek, Qwen, Kimi, GLM, Doubao, MiniMax, OpenAI, OpenRouter or another server", symbol: "key.fill", tint: .purple, badge: "Beta"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            SettingsSection("Provider") {
                ForEach(Array(providers.enumerated()), id: \.element.lane) { n, p in
                    if n > 0 { RowDivider() }
                    providerRow(p)
                }
            }
            if let problem = engine.aiProblem, draft == engine.ai {
                Notice(text: problem)
            }
            if let note = setupNote {
                Notice(text: note, button: Connections.setupScript(draft.kind) == nil ? nil : "Set Up") {
                    if let script = Connections.setupScript(draft.kind) { setUp(script) }
                }
            }
            SettingsSection {
                SettingRow("Set up another AI", symbol: "doc.on.clipboard", tint: .blue, detail: "Copy a prompt for Claude Code, Codex or any AI. It walks you through.") {
                    Button(form.copied ? "Copied" : "Copy Setup Prompt") { copyPrompt() }.controlSize(.small)
                        .accessibilityHint("Copies a setup prompt to paste into your own AI")
                }
            }
            if draft.kind == .chatgpt {
                SettingsSection("Model") {
                    field("Model") { TextField("Model", text: $form.draft.model, prompt: Text("Codex default")); models }
                    if !found.main.isEmpty {
                        RowDivider()
                        field("Recommended") { chips(found.main) }
                    }
                    if !found.other.isEmpty {
                        RowDivider()
                        field("Other models") {
                            VStack(alignment: .leading, spacing: 6) {
                                chips(found.other)
                                Text("They work, but may be slower.").font(.rowDetail).foregroundStyle(.secondary)
                            }
                        }
                    }
                    RowDivider()
                    field("Hard requests") { TextField("Stronger model", text: $form.draft.strong, prompt: Text("Optional stronger model")) }
                }
                if let slow = found.note(for: draft.model) ?? found.note(for: draft.strong) {
                    Label(slow, systemImage: "tortoise.fill").font(.rowDetail).foregroundStyle(.orange).padding(.leading, Space.xs)
                }
            }
            if draft.kind == .claude {
                SettingsSection("Model", footer: "Sonnet starts at once. For complicated orders Opus thinks about the whole order at the same time and guides the rest. Opus for every step understands the most. It thinks shortly before each step and uses your plan faster.") {
                    field("Model") {
                        Picker("Model", selection: $form.draft.model) {
                            ForEach(claudeModels([("", "Sonnet acts, Opus plans (quickest)"), ("claude-opus-5-6", "Opus 5.6 for every step (smartest)"), ("claude-opus-5-5", "Opus 5.5 for every step (slower)"), ("claude-haiku-5-5", "Haiku 5.5 (less exact)")], draft.model), id: \.0) { Text($0.1).tag($0.0) }
                        }
                        .labelsHidden()
                    }
                }
            }
            if draft.isClaudeKey {
                SettingsSection("Model", footer: "Talks to Anthropic directly and is billed per token to your Anthropic account, not your Claude plan. Keeps a cache warm: one small cache write when OpenGlide starts or you switch to it. After that only your requests cost. The key is kept in your login keychain.") {
                    field("Model") {
                        Picker("Model", selection: $form.draft.model) {
                            ForEach(claudeModels([("claude-sonnet-5-5", "Sonnet 5.5"), ("claude-opus-5-5", "Opus 5.5 (smartest, slower)"), ("claude-haiku-5-5", "Haiku 5.5 (less exact)")], draft.model), id: \.0) { Text($0.1).tag($0.0) }
                        }
                        .labelsHidden()
                    }
                    RowDivider()
                    field("Hard requests") {
                        Picker("Hard requests", selection: $form.draft.strong) {
                            ForEach(claudeModels([("claude-opus-5-5", "Opus 5.5"), ("claude-sonnet-5-5", "Sonnet 5.5")], draft.strong), id: \.0) { Text($0.1).tag($0.0) }
                        }
                        .labelsHidden()
                    }
                    RowDivider()
                    field("API key") {
                        SecureField("Anthropic API key", text: $form.key, prompt: Text("Empty keeps the saved key"))
                        Button("Paste") { paste() }.fixedSize().accessibilityHint("Fills the key from the clipboard")
                        Button("Test") { test() }.fixedSize().disabled(form.checking).accessibilityHint("Checks the key with a free call")
                    }
                    keyStatus
                }
            }
            if draft.isGemini {
                SettingsSection("Free key", footer: "The key is kept in your login keychain. On Google's free plan, Google may use what OpenGlide sends to improve its products, and people may read it. That includes your voice, your request, and the names and text it reads on screen. You can turn off AI listening under Listening. For private work, pick a local model.") {
                    field("API key") {
                        SecureField("Gemini API key", text: $form.key, prompt: Text("Empty keeps the saved key"))
                        Button("Paste") { paste() }.fixedSize().accessibilityHint("Fills the key from the clipboard")
                        Button("Test") { test() }.fixedSize().disabled(form.checking).accessibilityHint("Checks the key with a free call")
                    }
                    keyStatus
                }
                SettingsSection("Model") {
                    field("Model") { TextField("Model", text: $form.draft.model, prompt: Text(GeminiSession.quickModel)); models }
                    RowDivider()
                    field("Hard requests") { TextField("Stronger model", text: $form.draft.strong, prompt: Text("Optional stronger model")) }
                }
            }
            if serves {
                SettingsSection("Server", footer: draft.kind == .api ? "The key is kept in your login keychain, saved for this server only." : nil) {
                    field("Address") {
                        TextField("Server address", text: $form.draft.address, prompt: Text("https://…"))
                        Menu { ForEach(presets, id: \.name) { p in Button(p.name) { choose(p.address, p.model) } } } label: { Text("Presets") }
                            .fixedSize().accessibilityLabel("Server presets")
                    }
                    RowDivider()
                    field("Model") { TextField("Model", text: $form.draft.model, prompt: Text("Model name")); models }
                    RowDivider()
                    field("Hard requests") { TextField("Stronger model", text: $form.draft.strong, prompt: Text("Optional stronger model")) }
                    if draft.kind == .api {
                        RowDivider()
                        field("API key") {
                            SecureField("API key", text: $form.key, prompt: Text("Empty keeps the saved key"))
                            Button("Paste") { paste() }.fixedSize().accessibilityHint("Fills the key from the clipboard")
                            Button("Test") { test() }.fixedSize().disabled(form.checking).accessibilityHint("Checks the key with a free call")
                        }
                        keyStatus
                    }
                }
            }
            speed
            HStack(spacing: Space.m) {
                if !message.isEmpty {
                    Text(message).font(.rowDetail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if draft != engine.ai || !key.isEmpty {
                    Button("Use This AI") { use() }.buttonStyle(.borderedProminent).tint(.dive).controlSize(.large)
                } else {
                    Label("In use", systemImage: "checkmark.circle.fill").font(.rowTitle).foregroundStyle(.green)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textFieldStyle(.roundedBorder)
        // A key typed for one server must not go to another.
        .onChange(of: draft.address) { _ in key = ""; found = ModelList(); form.check = nil }
        .onChange(of: form.key) { _ in form.check = nil }
        // A new provider is chosen through pick(). HomeWindow copies engine.ai into the form when it changes.
        // Checks what is set up on this Mac. While the chosen AI is not ready, it checks again every 3 seconds for up to 10 minutes.
        .task(id: draft.kind) {
            guard live else { return }
            var before = conn?.state(draft.kind)
            for _ in 0..<200 {
                let c = await Connections.detect()
                if Task.isCancelled { return }
                conn = c
                let now = c.state(draft.kind)
                if now == nil || now == .ready { return arrive(c, setUpNow: before != nil && before != .ready) }
                before = now
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }

    /// Times the AI in use, and keeps the results of the others to compare.
    private var speed: some View {
        SettingsSection("Speed", footer: "Sends 5 short requests about a made-up screen. They count toward your plan or daily limit.") {
            SettingRow("Speed test", symbol: "stopwatch.fill", tint: .orange, detail: form.speedNote.isEmpty ? "How fast and how right the AI in use is, from this Mac." : form.speedNote) {
                Button(form.timing ? "Testing" : "Test Speed") { timeAI() }.controlSize(.small).disabled(form.timing || draft != engine.ai)
            }
            ForEach(form.speeds.sorted { $0.value.first < $1.value.first }, id: \.key) { name, s in
                RowDivider()
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.rowTitle)
                    Text(s.line).font(.rowDetail).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Space.m).padding(.vertical, 9)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func timeAI() {
        let ai = engine.ai
        let title = ai.isGemini ? "Gemini" : ai.isClaudeKey ? "Claude API key" : ai.kind == .claude ? "Claude plan" : ai.kind == .chatgpt ? "ChatGPT plan" : ai.kind == .local ? "Local" : "API"
        let name = ai.model.isEmpty ? title : "\(title), \(ai.model)"
        form.timing = true; form.speedNote = ""
        Task {
            do {
                form.speeds[name] = try await engine.speedTest()
                if live { UserDefaults.standard.set(try? JSONEncoder().encode(form.speeds), forKey: "speeds") }
            } catch { form.speedNote = error.localizedDescription }
            form.timing = false
        }
    }

    private func providerRow(_ p: Provider) -> some View {
        let chosen = lane.wrappedValue == p.lane
        return Button { if !chosen { pick(p.lane) } } label: {
            SettingRow(p.title, symbol: p.symbol, tint: p.tint, detail: p.detail, badge: p.badge) {
                HStack(spacing: Space.s) {
                    if let k = p.kind, let s = conn?.state(k) { StateLabel(state: s, local: k == .local) }
                    Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16)).foregroundStyle(chosen ? Color.dive : Color.secondary.opacity(0.5))
                }
            }
            .contentShape(Rectangle())
            .background(chosen ? Color.dive.opacity(0.07) : .clear)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
    }

    /// A labelled line inside a group, with the field and its menu.
    private func field<Content: View>(_ label: String, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: Space.m) {
            Text(label).font(.rowTitle).frame(width: 104, alignment: .leading)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.m).padding(.vertical, 9)
    }

    /// Ready, not signed in, or not set up, as a small coloured line.
    private struct StateLabel: View {
        let state: Connections.State, local: Bool
        var body: some View {
            let (text, color): (String, Color) = switch state {
            case .ready: ("Ready", .green)
            case .signedOut: ("Not signed in", .orange)
            case .missing: (local ? "None running" : "Not set up", .secondary)
            }
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(text).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            }
        }
    }

    private var setupNote: String? {
        switch (draft.kind, conn?.state(draft.kind)) {
        case (.claude, .missing?): "Claude Code is not on this Mac. Set up installs it and signs you in."
        case (.claude, .signedOut?): "Claude Code is not signed in. Set up signs you in."
        case (.chatgpt, .missing?): "Codex is not on this Mac. Set up installs it and signs you in with ChatGPT."
        case (.chatgpt, .signedOut?): "Codex is not signed in with ChatGPT. Set up signs you in."
        case (.local, .missing?): "No local AI is running on this Mac. Set up installs Ollama and downloads \(LocalSetup.model(memory: ProcessInfo.processInfo.physicalMemory)), several GB. If you already have Ollama or LM Studio, just start it."
        default: nil
        }
    }

    /// A preset fills in the server, and its model when it has one. The address change clears a key typed for another server.
    private func choose(_ address: String, _ model: String) { draft.address = address; draft.model = model }

    /// Opens the setup in Terminal, so the owner sees every command and signs in there.
    private func setUp(_ script: String) {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("OpenGlide setup \(draft.kind.rawValue).command")
        do {
            try Chinese.script(script).write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
            NSWorkspace.shared.open(file)
            message = "Finish the steps in Terminal. OpenGlide switches over when it is ready."
        } catch { message = "Setup could not start: \(error.localizedDescription)" }
    }

    /// The chosen AI is ready. Fill in what is known, and switch to it when the owner just set it up.
    private func arrive(_ c: Connections, setUpNow: Bool) {
        if draft.kind == .local, let found = c.local, draft.model.isEmpty { draft.address = found.address; draft.model = found.model }
        if draft.kind == .chatgpt, found.isEmpty { load() }
        if setUpNow, draft != engine.ai { use(); if message.isEmpty { message = "Connected. OpenGlide now uses this AI." } }
    }

    /// The models the chosen plan or server offers. Pick one for normal requests, or set it as the stronger one.
    private var models: some View {
        Menu {
            if found.isEmpty { Button("Load list") { load() } }
            if found.other.isEmpty {
                ForEach(found.main, id: \.self) { item($0) }
            } else {
                Section("Recommended") { ForEach(found.main, id: \.self) { item($0) } }
                Section("Other models, may be slower") { ForEach(found.other, id: \.self) { item($0) } }
            }
        } label: { Text("Models") }.fixedSize().accessibilityLabel("Load or pick a model")
    }

    private func item(_ m: String) -> some View {
        Menu(m) {
            Button("Use for requests") { draft.model = m }
            Button("Use for hard requests") { draft.strong = m }
        }
    }

    /// Each model as a button. A click picks it for requests; the right-click menu sets it for hard requests.
    private func chips(_ names: [String]) -> some View {
        Flow(spacing: 6) {
            ForEach(names, id: \.self) { m in
                let chosen = draft.model == m
                Button { draft.model = m } label: {
                    Text(m).font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .foregroundStyle(chosen ? Color.white : Color.primary)
                        .background(chosen ? AnyShapeStyle(Color.dive) : AnyShapeStyle(Color.primary.opacity(0.08)), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .contextMenu { Button("Use for hard requests") { draft.strong = m } }
                .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Under the key: the test result on the left, and the provider's key page on the right.
    private var keyStatus: some View {
        HStack(spacing: Space.s) {
            if form.checking {
                ProgressView().controlSize(.small)
                Text("Testing the key").font(.rowDetail).foregroundStyle(.secondary)
            } else if let c = form.check {
                Image(systemName: c.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill").foregroundStyle(c.ok ? Color.green : Color.orange)
                Text(c.line).font(.rowDetail).foregroundStyle(c.ok ? Color.primary : Color.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Copy your key, then press Paste and Test.").font(.rowDetail).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let p = KeyHelp.provider(for: try? draft.server()) {
                Button("Get a Key") { NSWorkspace.shared.open(p.page) }.controlSize(.small)
                    .help("Opens the \(p.name) page where you make a key")
            }
        }
        .padding(.leading, 104 + Space.m * 2).padding(.trailing, Space.m).padding(.bottom, 10)
        .accessibilityElement(children: .contain)
    }

    /// Fills the key from the clipboard when it looks like a key for this server. The clipboard text is never shown.
    private func paste() {
        let server = try? draft.server()
        if let k = KeyHelp.key(in: NSPasteboard.general.string(forType: .string) ?? "", for: server) {
            key = k
            form.check = KeyCheck(ok: true, line: "Key pasted. Press Test to check it.")
        } else {
            let name = KeyHelp.provider(for: server)?.name ?? "API"
            let article = "AEIOU".contains(name.prefix(1)) ? "an" : "a"
            form.check = KeyCheck(ok: false, line: "The clipboard has no \(article) \(name) key. Copy it, then press Paste.")
        }
    }

    /// Checks the typed key, or the saved one, without spending anything.
    private func test() {
        guard let server = try? draft.server() else { form.check = KeyCheck(ok: false, line: "Fix the address first."); return }
        let k = key.trimmed.isEmpty ? (live ? KeyStore.read(draft.keyName) : nil) : key.trimmed
        form.checking = true; form.check = nil
        Task {
            let result = await ServerSession.check(server, key: k, model: draft.model)
            form.check = result; form.checking = false
        }
    }

    private func copyPrompt() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(SetupPrompt.text(in: .current), forType: .string)
        form.copied = true
        Task { try? await Task.sleep(nanoseconds: 2_000_000_000); form.copied = false }
    }

    /// A typed key is saved for the typed server only.
    private func keep() throws {
        guard draft.kind == .api, !key.isEmpty else { return }
        _ = try draft.server()
        guard let name = draft.keyName else { return }
        try KeyStore.save(key.trimmed, for: name); key = ""
    }

    private func load() {
        if draft.kind == .chatgpt {
            message = "Loading models"
            Task {
                do { found = try await CodexSession.allModels(); message = found.isEmpty ? "No models found." : "\(found.count) models on your ChatGPT plan." }
                catch { message = error.localizedDescription }
            }
            return
        }
        do {
            try keep()
            let server = try draft.server(), key = draft.kind == .api ? KeyStore.read(draft.keyName) : nil
            message = "Loading models"
            Task {
                do { found = ModelList(main: try await ServerSession.models(server, key: key)); message = found.isEmpty ? "No models found." : "\(found.count) models. Open the menu again." }
                catch { message = error.localizedDescription }
            }
        } catch { message = error.localizedDescription }
    }

    private func use() {
        do { try keep(); try engine.use(draft); message = "" } catch { message = error.localizedDescription }
    }
}
