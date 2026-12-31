import AVFoundation
import AppKit
import DiveCore

/// A step that could not be done here. A plan may recover from it.
struct Miss: LocalizedError {
    let text: String
    init(_ text: String) { self.text = text }
    var errorDescription: String? { text }
}

/// Stands in when the saved AI cannot be used, and says why.
private final class NoBrain: Brain {
    private let why: Error
    init(_ why: Error) { self.why = why }
    func lines(for _: String, picture _: Glimpse?) -> AsyncThrowingStream<String, Error> { AsyncThrowingStream { $0.finish(throwing: why) } }
    func warm() {}
    func stop() {}
}

@MainActor final class Engine: ObservableObject {
    /// One spoken request and everything that belongs to it alone. Up to three run at once.
    @MainActor final class Job {
        let id: Int, text: String
        /// The owner said "Open Glide" first, so the words are certainly for it.
        let direct: Bool
        let released: ContinuousClock.Instant
        /// What the owner sees for this request.
        var line: String
        fileprivate var mark: Mark, task: Task<Void, Never>?, brain: Brain?
        /// The app and window this request works in.
        var home: Front?
        /// The window it has for itself, and the one it waits for.
        var claim: Front?, wants: Front?
        /// Its last window in each app, so it finds its own one again.
        var windows: [pid_t: Win] = [:]
        /// Notification Center lies over the app in front, so macOS never calls it the front app.
        var panel: Front?, under: pid_t?
        /// Points per second while scrolling for reading.
        var pace: Double?
        var trail: [String] = []
        /// What web steps of this request searched for, and in which app. `retyped` is true once a repeat of it was held back.
        var searched: [(words: String, app: (String) -> Bool)] = [], retyped = false
        /// True once a last click on a row that opened nothing was sent back to the AI.
        var doubted = false
        /// The newest picture and window list the AI got. A picture is only good for the next steps.
        var picture: Glimpse?, seen: [Place] = [], places: [Place] = [], looks = 0
        /// The app this request opened. Another app may take the front while it loads.
        var opened: (url: URL, bundle: String, at: ContinuousClock.Instant, touches: Int)?
        /// Requests this one builds on.
        var after: [Job]
        /// The running request the owner changed with these words, and what it said.
        var earlier = ""
        /// Answers the small AI gave about these words while the owner still talked.
        fileprivate var foreseen: Foreseen = [:]
        /// The app in front when the owner spoke.
        var start: String?
        /// Until it is clear whether the words change a running request, the others hold still.
        var deciding: ContinuousClock.Instant?
        var ended = false, failed = false
        /// A connected voice model wrote the request. These are the owner's own words, as its provider wrote them down: only they count as said.
        var owner: String?
        /// The owner wrote it on their phone, so they need longer to answer a question.
        var phone = false
        /// What a voice request typed, shown in its questions such as "Send?".
        var typed: [String] = []
        /// Instant mode: the spoken request this is one part of, while the owner still says the rest.
        var live: Int?
        /// What the strong AI thinks of the whole order.
        fileprivate var counsel: Counsel?
        /// The whole spoken request when this is one part of it, so saying it again is caught as a repeat.
        var whole = ""
        fileprivate init(_ id: Int, _ text: String, direct: Bool, released: ContinuousClock.Instant, after: [Job]) {
            self.id = id; self.text = text; self.direct = direct; self.released = released; self.after = after
            line = text; mark = Mark(speech: 0)
        }
    }
    struct Row: Identifiable { let id: Int; let text: String }
    static let most = 3
    @TaskLocal private static var current: Job?
    private let none = Job(0, "", direct: false, released: .now, after: [])
    /// The request this code runs for.
    private var job: Job { Self.current ?? none }
    private var jobs: [Job] = []
    private var count = 0
    /// One line for each request while several run.
    @Published private(set) var rows: [Row] = []
    /// There is one mouse and one keyboard. Requests think at the same time and take turns here.
    private var hands: Int?, lastHands: Int?, wanting = 0
    /// A quick AI session for the third request. The first two use `fast` and `spare`.
    private var extra: Brain?
    /// A quicker Claude model that takes over when the chosen one hangs. On 2026-12-30 Opus began to answer after 12 and 13 seconds, twice in a row and in two sessions at once.
    private var relief: Brain?
    /// The chosen model hung a moment ago, so until then the quicker one is asked almost at once.
    private var slowUntil = ContinuousClock.now
    private var slow: Bool { relief != nil && slowUntil > .now }
    /// Gemini answers when the Claude plan is used up, with the key saved for listening. Off until the owner wants it, because Gemini then gets what is on the screen, not only the voice.
    @Published var usesBackup = !testing && UserDefaults.standard.bool(forKey: "usesBackup") { didSet { if !testing { UserDefaults.standard.set(usesBackup, forKey: "usesBackup") }; backupMade = nil } }
    /// The same with the owner's ChatGPT plan, through Codex. It goes before Gemini when both are on.
    @Published var usesGPT = !testing && UserDefaults.standard.bool(forKey: "usesGPT") { didSet { if !testing { UserDefaults.standard.set(usesGPT, forKey: "usesGPT") }; backupMade?.stop(); backupMade = nil } }
    private var backupMade: Brain?
    private var backup: Brain? {
        if usesGPT, ai.kind == .claude {
            // Starting Codex uses none of the plan.
            if backupMade == nil { backupMade = try? ModelChoice(.chatgpt, model: ModelChoice.smallGPT).brains(folder: Self.folder, apps: apps.names, key: nil).fast; backupMade?.warm() }
            return backupMade
        }
        guard usesBackup, ai.kind == .claude, let key = cloud.key, !key.isEmpty else { return nil }
        if backupMade == nil { backupMade = try? ModelChoice.gemini().brains(folder: Self.folder, apps: apps.names, key: key).fast }
        return backupMade
    }
    /// The site OpenGlide opened last. A new page has no title yet.
    private var visited: (site: String, at: ContinuousClock.Instant)?

    /// The shortcut the owner holds to talk.
    let talkKey = TalkKey()
    @Published var status = ""
    @Published var question: String?
    /// The request the open question belongs to.
    private(set) var askedBy: Int?
    @Published var listening = false
    @Published var visible = false
    /// True: risky steps ask first. False: nothing asks. Password fields and dangerous shell text stay refused in both.
    @Published var asks = UserDefaults.standard.object(forKey: "asks") as? Bool ?? true {
        didSet { if !testing { UserDefaults.standard.set(asks, forKey: "asks") } }
    }

    /// The bar shows only answers, problems and questions. Off: it also shows each step.
    @Published var quietBar = UserDefaults.standard.object(forKey: "quietBar") as? Bool ?? true { didSet { if !testing { UserDefaults.standard.set(quietBar, forKey: "quietBar") } } }
    /// What the quiet bar shows now, for a few seconds.
    @Published private(set) var notice: String?
    private var noticeEnd: Task<Void, Never>?

    /// macOS filters this Mac's own sound out of the hands-free microphone. It can make the voice less clear, so it is off until the owner
    /// wants it. While OpenGlide speaks its replies it is always on, else "stop" could not be heard over them.
    @Published var filterSound = UserDefaults.standard.bool(forKey: "filterSound") { didSet {
        if !testing { UserDefaults.standard.set(filterSound, forKey: "filterSound") }
        if handsFree, filterSound != oldValue { setHandsFree(false, "Start listening again to use the new setting.") }
    } }

    /// The last orders and what came of them, for the list on Home.
    @Published private(set) var heardLately: [Heard] = []
    /// The Claude plan is nearly used up.
    @Published private(set) var planWarning: String?
    /// The owner keeps those in a file on this Mac, to find out why orders go wrong. Off at first. Switching it off deletes the file.
    @Published var keepsWords = !testing && UserDefaults.standard.bool(forKey: "keepsWords") { didSet {
        guard !testing, keepsWords != oldValue else { return }
        UserDefaults.standard.set(keepsWords, forKey: "keepsWords")
        if !keepsWords { try? FileManager.default.removeItem(at: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/OpenGlide/words.jsonl")) }
    } }

    /// Names it should know, as the owner typed them. They help Gemini hear them and the AI spell them.
    @Published var names = UserDefaults.standard.string(forKey: "names") ?? "" { didSet {
        guard names != oldValue else { return }
        if !testing { UserDefaults.standard.set(names, forKey: "names") }
        known = SpeechLanguage.names(names); cloud.renew()
    } }
    private lazy var known = testing ? [] : SpeechLanguage.names(names)
    /// A second language the owner mixes in, only with AI listening. Empty: none. Until they choose, it is the Chinese their Mac is set up for.
    @Published var alsoSpeaks = UserDefaults.standard.string(forKey: "alsoSpeaks") ?? SpeechLanguage.likely(Locale.preferredLanguages) { didSet {
        if !testing { UserDefaults.standard.set(alsoSpeaks, forKey: "alsoSpeaks") }
        cloud.also = alsoSpeaks
    } }

    /// Gemini listens, with the owner's key. Without a choice of their own it is on when Gemini is also the AI they picked.
    @Published private(set) var aiHears = false
    let cloud = LiveEar()
    /// What hears the owner now. Parakeet also covers for Gemini when that fails.
    var ear: Ear { aiHears && cloud.ready ? cloud : parakeet }
    var hasEarKey: Bool { cloud.key != nil }
    var canListen: Bool { aiHears && hasEarKey || Parakeet.installed }

    func setAIHears(_ on: Bool) {
        if !testing { UserDefaults.standard.set(on, forKey: "aiHears") }
        tuneEar()
        if handsFree, !canListen { setHandsFree(false, "Set up AI listening or speech on this Mac first.") }
    }

    func saveEarKey(_ key: String) throws { try KeyStore.save(key, for: LiveWords.host); setAIHears(true) }

    /// Reads the choice and the key again.
    private func tuneEar() {
        guard !testing else { return }
        let stored = UserDefaults.standard.object(forKey: "aiHears") as? Bool
        cloud.key = KeyStore.read(LiveWords.host).flatMap { $0.isEmpty ? nil : $0 }
        cloud.language = language.id; cloud.also = alsoSpeaks
        aiHears = cloud.key != nil && (stored ?? ai.isGemini)
        if !aiHears { cloud.stop() }
        tuneEye()
    }

    /// Gemini Live hears the owner and watches the whole screen while they talk, and starts the first step. The AI they picked does the rest.
    /// Off until the owner wants it: on Google's free plan, people may see what it gets.
    let eye = LiveEye()
    @Published private(set) var liveScreen = !testing && UserDefaults.standard.bool(forKey: "liveScreen")
    /// What the self-test found, in one line.
    @Published private(set) var liveScreenState = UserDefaults.standard.string(forKey: "liveScreenState") ?? ""
    @Published private(set) var liveScreenBusy = false

    func setLiveScreen(_ on: Bool) {
        liveScreen = on
        if !testing { UserDefaults.standard.set(on, forKey: "liveScreen") }
        if on, !Look.allowed { CGRequestScreenCaptureAccess() }
        tuneEye()
        if on { testLiveScreen() }
    }

    private func tuneEye() {
        eye.key = liveScreen && aiHears ? cloud.key : nil
        if let m = UserDefaults.standard.string(forKey: "liveScreenModel"), let w = UserDefaults.standard.string(forKey: "liveScreenWay").flatMap(LiveSight.Way.init) { eye.best = (m, w) }
        if handsFree, eye.on { eye.watch.start() }
    }

    /// Tries Google's live models with a drawn picture and this Mac's voice, and keeps the best one.
    func testLiveScreen() {
        guard !liveScreenBusy else { return }
        guard let key = cloud.key, !key.isEmpty else { liveScreenState = "Needs your Gemini key: switch on AI listening first."; return }
        liveScreenBusy = true
        Task {
            let rows = await LiveEyeTest.run(key: key) { liveScreenState = $0 }
            liveScreenBusy = false
            if let r = LiveEyeTest.best(rows) {
                UserDefaults.standard.set(r.model, forKey: "liveScreenModel"); UserDefaults.standard.set(r.way, forKey: "liveScreenWay")
                liveScreenState = "Works with \(r.model): \(r.right) of 3 test orders right" + (r.ms.map { ", first step \(String(format: "%.1f", Double($0) / 1000)) s after the last word" } ?? "") + "."
            } else {
                liveScreenState = "No live model worked with your key. " + (rows.last { !$0.problem.isEmpty }.map { "Google said: \($0.problem.prefix(120))" } ?? "")
            }
            UserDefaults.standard.set(liveScreenState, forKey: "liveScreenState")
            // For finding problems: the fixed test only, nothing of the owner's.
            let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/OpenGlide/live-test.json")
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(rows).write(to: file)
            tuneEye()
        }
    }

    /// The sound of a talk, for the live screen model. At the end of it the model gets the list of controls and answers.
    private func sightHears(_ samples: [Float], _ last: Bool) {
        guard eye.on, question == nil, !(handsFree && nameOnly && calledUntil < .now), !(speaker.isAudible && !mic.echoCancelled),
              !Look.secret(Front.current()?.bundle ?? "") else { return }
        let before = eye.turn
        eye.hear(samples, last: last, words: !cloud.said.isEmpty)
        // The owner went on, so the answer to the first half is of no use.
        if eye.turn != before { ahead.sight = nil }
        guard last, eye.hears, ahead.sighted != eye.turn else { return }
        ahead.sighted = eye.turn
        let id = ahead.id, turn = eye.turn, opening = ahead.shot, first = early
        Task { [weak self] in
            var base: Shot? = if let opening { await opening.value } else { await first?.value }
            if base == nil { base = await self?.freshShot() }
            guard let self, self.ahead.id == id, self.eye.turn == turn, let shot = base else { return }
            let text = Prompt.turn(app: shot.app, targets: shot.targets, request: LiveSight.spoken, history: self.ahead.did, talk: self.recent, others: self.lines(self.jobs), pictures: true, names: self.known)
            guard let a = self.eye.finish(text) else { return }
            self.ahead.sight = Sight(turn: turn, shot: shot, lines: a.lines, seen: a.picture.map { Seen(picture: $0, windows: Look.windows()) }, sent: .now)
        }
    }

    /// Two AIs work on the same order: the live model, and the AI the owner picked, which was thinking all along.
    /// The first one with a step leads, so the live screen never makes an order slower.
    private func merged(_ s: Sight, _ backup: Guess?) -> Guess {
        let other = backup.flatMap { $0.shot.pid == s.shot.pid && $0.shot.targets == s.shot.targets ? $0 : nil }
        let route = Route(s.seen)
        let lines = AsyncThrowingStream<String, Error> { out in
            let work = Task {
                enum Said { case live(String), liveOver, other(String), otherOver(Error?) }
                let (said, tell) = AsyncStream<Said>.makeStream()
                let live = Task { do { for try await l in s.lines { tell.yield(.live(l)) } } catch {}; tell.yield(.liveOver) }
                let second = other.map { g in Task { do { for try await l in g.lines { tell.yield(.other(l)) }; tell.yield(.otherOver(nil)) } catch { tell.yield(.otherOver(error)) } } }
                defer { live.cancel(); second?.cancel() }
                /// Who leads, once that is known. `passed`: the live model has no first step.
                var liveLeads: Bool?, passed = false, ended = false
                @MainActor func follow(_ why: String) {
                    guard liveLeads == nil, let other else { return }
                    liveLeads = false; mark.sight = why; route.use(other.seen); route.seen = other.seen
                }
                await withTaskCancellationHandler {
                    for await next in said {
                        switch next {
                        case .live(let line):
                            if liveLeads == nil, !passed, Step.parse(line) != nil {
                                if LiveSight.acts(line) { liveLeads = true; mark.sight = "first"; mark.sightMS = s.sent.duration(to: .now).ms; second?.cancel() }
                                else { passed = true; if other == nil || ended { out.yield("look"); mark.sight = "passed"; return out.finish() } }
                            }
                            if liveLeads == true { out.yield(line) }
                        case .liveOver:
                            if liveLeads == true { return out.finish() }
                            passed = true
                            if other == nil || ended { mark.sight = eye.trouble.isEmpty ? "nothing" : eye.trouble; out.yield("look"); return out.finish() }
                        case .other(let line):
                            if Step.parse(line) != nil { follow(passed ? "passed" : "slower") }
                            if liveLeads == false { out.yield(line) }
                        case .otherOver(let error):
                            if liveLeads == true { continue }
                            if liveLeads == nil, !passed { ended = true; continue }
                            follow("passed")
                            if let error { out.finish(throwing: error) } else { out.finish() }
                            return
                        }
                    }
                    out.finish()
                } onCancel: { tell.finish() }
            }
            out.onTermination = { _ in work.cancel() }
        }
        return Guess(key: backup?.key ?? "", shot: s.shot, brain: lease(not: backup?.brain), lines: lines, places: other?.places, seen: s.seen, route: route)
    }

    /// The microphone stays on and each pause ends a request. Always off at launch.
    @Published private(set) var handsFree = false
    private var waiting: [String] = []
    private var awakeToken: NSObjectProtocol?
    private var lastUse = ContinuousClock.now
    /// Spoken replies. Replaces the line it is saying with a new one.
    let speaker = Speaker()
    private(set) lazy var mic = OpenMic { [weak self] in self?.ear ?? Parakeet(scripts: [:]) }

    let voice = Voice(), parakeet = Parakeet(), speechSetup = SpeechSetup()
    /// The language OpenGlide listens and speaks in. English until the owner picks another.
    @Published private(set) var language = SpeechLanguage.current
    private let screen = Screen(), apps = Apps()
    /// Two warm quick sessions. A plan started too early may still be busy in one, so the other answers.
    private var fast: Brain, spare: Brain, strong: Brain
    /// Which AI answers. Tests always use the Claude plan, so they never spend an API key.
    @Published private(set) var ai: ModelChoice
    /// Why the chosen model did not work, shown in AI Model until another AI is chosen.
    @Published private(set) var aiProblem: String?
    /// First run, and no AI is set up on this Mac yet. The window then offers a free one.
    @Published private(set) var needsAI = false
    private static let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/OpenGlide/brain")

    /// What already started while the owner is still talking.
    fileprivate typealias Foreseen = [String: (targets: [Target], lines: AsyncThrowingStream<String, Error>)]
    private struct Ahead {
        var id = 0, touches = 0, last = "", guesses = 0
        /// When the words last changed.
        var lastAt = ContinuousClock.now
        var did: [String] = [], names: [String] = []
        var at: ContinuousClock.Instant?
        var shot: Task<Shot?, Never>?
        var guess: Guess?
        /// Why no early plan has started yet, as one word for the timing log.
        var miss = ""
        /// Where the owner pointed when they said "this".
        var spot: Spot?
        /// Questions to the scout: how many, the words of the last one and when, and whether it opened the app.
        var asked = 0, askedFor = "", askedAt = ContinuousClock.now, scouted = false, scoutEnd = "", scoutMS = 0.0
        var counsel: Counsel?, counsels = 0
        /// Answers of the small AI for the words so far.
        var foreseen: Foreseen = [:]
        var sight: Sight?, sighted = 0
        let box = Opened()
    }
    /// The strong AI's thoughts on a complicated order. They arrive while the quick AI already works.
    @MainActor fileprivate final class Counsel {
        let words: Int, asked = ContinuousClock.now
        var text: String?, done = false, ms: Double?
        init(_ words: Int) { self.words = words }
    }
    /// Filled in when the app is open, which can be after the owner finished talking.
    private final class Opened { var app: (url: URL, bundle: String, at: ContinuousClock.Instant, touches: Int)? }
    private struct Spot { let at: CGPoint, near: CGFloat }
    /// A plan the AI started on words that may not be final. None of its steps run until the final words match.
    private struct Guess { var key: String, sent = ContinuousClock.now, shot: Shot, brain: Brain, lines: AsyncThrowingStream<String, Error>, places: [Place]?, seen: Seen?, route: Route? = nil, reflex: Reflex.Outcome? = nil }
    /// A picture of the front window, and the open windows when it was taken.
    private struct Seen { let picture: Glimpse, windows: [Place] }
    /// First steps from the live screen model, for the owner's turn with this number.
    private struct Sight { let turn: Int, shot: Shot, lines: AsyncThrowingStream<String, Error>, seen: Seen?, sent: ContinuousClock.Instant }
    /// Whose steps a request follows. Each AI saw its own picture, so a place it names counts only in that one.
    @MainActor private final class Route { var seen: Seen?, use: (Seen?) -> Void = { _ in }; init(_ seen: Seen?) { self.seen = seen } }
    /// The AI that could not take a picture, so it gets no more of them.
    private var blind: ModelChoice?
    /// Said once that macOS does not allow pictures, so the owner knows why the AI cannot see.
    private var toldBlind = false
    private var ahead = Ahead()
    /// Says which app to open while the owner still talks. Only with a Claude plan, where a small extra question costs almost nothing.
    private var scout: Brain?, scouting = false, scoutMisses = 0
    /// The small AI that takes the first step while the chosen Claude model thinks. Nil when it is off, or another AI plans.
    private var nerve: Brain?
    /// The same small AI once more, so a question about newer words never waits for the one before it.
    private var nerve2: Brain?
    /// Says whether what the owner looks for is on the screen, while the page scrolls.
    private var seeker: Brain?
    /// Quick first step: on until the owner switches it off.
    @Published var reflex = !testing && (UserDefaults.standard.object(forKey: "reflex") as? Bool ?? true) { didSet {
        if !testing { UserDefaults.standard.set(reflex, forKey: "reflex") }
        readyNerve()
    } }
    private func readyNerve() {
        nerve?.stop(); nerve2?.stop(); nerve = nil; nerve2 = nil
        // Sonnet 5.5 without thinking starts to answer as soon as Haiku does (0.8 seconds each on the owner's Mac, 2026-12-28), so there it would gain nothing.
        guard reflex, ai.hasSmall, ai.kind == .chatgpt || ai.thinksFirst || testing else { return }
        func one() -> Brain { ai.small(Reflex.model, folder: Self.folder, rules: Reflex.instructions(apps: apps.names), effort: Reflex.effort) }
        // Codex answers several questions at once.
        nerve = one(); nerve2 = ai.kind == .chatgpt ? nil : one()
        nerve?.warm(); nerve2?.warm()
    }
    /// Test mode only: ask the small AI only when the chosen one is asked, as before 0.3.0, to compare.
    var foreseeOff = false

    /// Asks the small AI about the words so far, the moment they change. When they turn out to be the whole order, its step is ready sooner.
    /// Nothing runs from this: the answer waits until the order is complete, and only one for exactly those words and that screen counts.
    private func foresee(_ raw: String, paused: Bool = false) {
        let text = OpenTalk.direct(raw) ?? raw, key = Reflex.gist(text)
        guard !foreseeOff, !reflexOff, nerve != nil, !running, question == nil, ahead.did.isEmpty, ahead.foreseen.count < (paused ? Reflex.mostEarly : Reflex.mostTalking), ahead.foreseen[key] == nil, ahead.touches == touches,
              Han.count(key) >= 2, OpenTalk.kind(text) == .request, OpenTalk.pause(after: text) < 1, !OpenTalk.points(text), !OpenTalk.corrects(text), let first = early else { return }
        var r = router
        if r.match(text, now: ProcessInfo.processInfo.systemUptime) != nil || seeks(text) { return }
        let id = ahead.id
        Task { [weak self] in
            guard let shot = await first.value, let self, self.ahead.id == id, self.ahead.did.isEmpty, self.ahead.foreseen[key] == nil, self.ahead.foreseen.count < Reflex.mostEarly,
                  shot.hasPage || self.awake.contains(shot.pid), let mind = [self.nerve, self.nerve2].compactMap({ $0 }).first(where: \.idle) else { return }
            self.ahead.foreseen[key] = (shot.targets, mind.lines(for: Reflex.turn(app: shot.app, targets: shot.targets, request: text, history: [])))
        }
    }
    /// The chosen AI's answer, with a harmless first step from the small AI in front of it when that comes sooner.
    /// Not for words that point at something, or while other requests run, which the new words may be about.
    private func reflexed(_ slow: AsyncThrowingStream<String, Error>, _ request: String, _ shot: Shot, _ history: [String]) -> (AsyncThrowingStream<String, Error>, Reflex.Outcome)? {
        guard let nerve, !reflexOff, !OpenTalk.points(request), !OpenTalk.corrects(request), panel == nil, !shot.targets.isEmpty else { return nil }
        let outcome = Reflex.Outcome(), targets = shot.targets, bundle = shot.bundle
        let quick: AsyncThrowingStream<String, Error>
        // An answer is used once. It was about these words and this screen, or it does not count.
        let key = Reflex.gist(request)
        if history.allSatisfy({ $0.hasPrefix("note:") }), let ready = job.foreseen.removeValue(forKey: key) ?? ahead.foreseen.removeValue(forKey: key), ready.targets == targets { quick = ready.lines; outcome.foreseen = true }
        else { quick = (nerve.idle ? nerve : nerve2 ?? nerve).lines(for: Reflex.turn(app: shot.app, targets: targets, request: request, history: history)) }
        return (Reflex.race(slow, quick: quick, in: targets, outcome: outcome) { Reflex.allows($0, in: targets, bundle: bundle, request: request, did: history) }, outcome)
    }
    /// Thinks about complicated orders while the quick AI acts. Only with a Claude plan whose quick model does not think first.
    private var thinker: Brain?
    /// The last hands-free request, in case the owner only paused in the middle of it, and when this talk began.
    private var half: (text: String, job: Job, at: ContinuousClock.Instant)?, talkAt = ContinuousClock.now
    private var quietUntil = ContinuousClock.now, heldSince = ContinuousClock.now, heldFor = ""
    private var router = Router()
    private var request: String { job.text }
    /// What the owner said, for the checks that ask whether they named something.
    private var ownerSaid: String { job.owner ?? job.text }
    /// The same with earlier words this request carries on from. A voice model's request counts only the owner's latest utterance.
    private var saidAll: String { job.owner ?? (job.earlier + " " + job.text) }
    /// Requests from a voice model always ask before risky steps, also in "Never ask".
    private var asking: Bool { asks || job.owner != nil }
    /// The last eight requests, what came of them and where, for "no, the other one" and "go back and check that". Memory only, never on disk.
    private var talk: [(at: ContinuousClock.Instant, home: Front?, done: Done)] = []
    private var trail: [String] { get { job.trail } set { job.trail = newValue } }
    private var recent: [String] { Done.lines(talk.map { ($0.done, Int($0.at.duration(to: .now).ms / 60_000)) }) }
    private var panel: Front? { get { job.panel } set { job.panel = newValue } }
    private var under: pid_t? { get { job.under } set { job.under = newValue } }
    private var pace: Double? { get { job.pace } set { job.pace = newValue } }
    let gaze = Gaze()
    private let ring = EyeRing()
    /// Hands-free reacts only to words that start with its name. "Stop" always works.
    @Published var nameOnly = !testing && UserDefaults.standard.bool(forKey: "nameOnly") { didSet { if !testing { UserDefaults.standard.set(nameOnly, forKey: "nameOnly") }; begin() } }
    /// Each finished command starts while the owner says the rest. On at first: see README.
    @Published var instant = !testing && (UserDefaults.standard.object(forKey: "instant") as? Bool ?? true) { didSet { if !testing { UserDefaults.standard.set(instant, forKey: "instant") } } }
    /// The owner starts to talk: what runs stops at once, and only the new words count. Off: up to three requests run side by side.
    @Published var takesOver = !testing && (UserDefaults.standard.object(forKey: "takesOver") as? Bool ?? true) { didSet { if !testing { UserDefaults.standard.set(takesOver, forKey: "takesOver") } } }
    /// This talk already ended the work before it.
    private var tookOver = false
    /// Requests that hold still while the owner talks. They end when the new words turn out to be a request, and go on when it was only noise
    /// or talk between people. Ending them at the first word lost 25 of 54 requests on the owner's Mac (2026-12-28).
    private var contested = Set<Int>()
    /// Separate tasks joined by "also", "at the same time" or "meanwhile" run as parallel requests. On at first.
    @Published var simultaneous = testing || (UserDefaults.standard.object(forKey: "simultaneous") as? Bool ?? true) { didSet { if !testing { UserDefaults.standard.set(simultaneous, forKey: "simultaneous") } } }
    /// The spoken request instant mode started parts of, while the owner still talks.
    private var said = Utterance(), parts: [(key: String, job: Job)] = []
    private var clauses = Clauses.Tracker(), lastWords = "", wordsSince = ContinuousClock.now
    /// Off until the owner switches it on. Then a request that has to see gets one picture at a time.
    @Published private(set) var pictures = !testing && UserDefaults.standard.bool(forKey: "pictures")
    func setPictures(_ on: Bool) {
        pictures = on
        if !on { jobs.forEach { $0.picture = nil } }
        if !testing { UserDefaults.standard.set(on, forKey: "pictures") }
        // Shows Apple's own question. Only the owner can allow it.
        if on, !Look.allowed { CGRequestScreenCaptureAccess() }
    }
    /// After the name alone, the next words are the request.
    private var calledUntil = ContinuousClock.now
    @Published var showEyes = UserDefaults.standard.bool(forKey: "showEyes") { didSet { UserDefaults.standard.set(showEyes, forKey: "showEyes"); watchEyes() } }
    private var following: Task<Void, Never>?
    @Published private(set) var eyes = UserDefaults.standard.bool(forKey: "eyes")
    private var lastApp: NSRunningApplication?
    private var awake: Set<pid_t> = []
    private var early: Task<Shot?, Never>?
    /// What a local AI is reading ahead of time.
    private var primed: String?
    private func unprime() { if primed != nil { primed = nil; fast.unprime() } }
    private var answer: CheckedContinuation<Bool, Never>?
    private var hide: Task<Void, Never>?
    private(set) var released = ContinuousClock.now
    private var heardAt = ContinuousClock.now
    /// The click that answers a question must not count as taking over.
    private var grace = ContinuousClock.now, touchedAt = ContinuousClock.now
    private(set) var lastTiming: [String: Any] = [:]
    /// Test mode only: the first words of a line that could not be read.
    /// Gemini gave words for the talk that is going on.
    private var earSpoke = false
    private(set) var unread = ""
    /// Test mode only: the plan lines of the last request.
    private(set) var planned: [String] = []
    /// Test mode only: the controls that got a click in the last request.
    var clicked: [String] = []
    /// Test mode only: the one app a test may touch. Anything else in front ends the run.
    var fence: Set<String> = []
    /// Test mode only: the one sentence that may press Play.
    var playing = false
    /// Test mode only: where typed text went.
    var seenKeys: [String] = []
    /// Test mode only: the text the last answer was read from.
    private(set) var seenText: [String] = []
    private var opened: (url: URL, bundle: String, at: ContinuousClock.Instant, touches: Int)? { get { job.opened } set { job.opened = newValue } }
    private(set) var reclaimed = 0
    /// Test mode only: which app came to the front, and when.
    var fronts: [String] = []
    /// Real clicks and key presses. Dive's own are not counted.
    private(set) var touches = 0
    /// Test mode only.
    var touchedBy: [String] = []
    var running: Bool { !jobs.isEmpty }

    init() {
        // A saved choice that no longer works stays chosen and says why. It never moves to another AI by itself.
        let choice = testing && !CommandLine.arguments.contains(where: { ["--bench-typed", "--bench-reflex"].contains($0) }) ? ModelChoice(.claude) : .saved
        do { (fast, spare, strong) = try choice.brains(folder: Self.folder, apps: apps.names, key: choice.kind == .api ? KeyStore.read(choice.keyName) : nil) } catch {
            let none = NoBrain(error)
            (fast, spare, strong) = (none, none, NoBrain(error))
        }
        ai = choice
        // First run: pick the first AI already set up on this Mac, Claude first. Nothing is saved until one works.
        if !testing, UserDefaults.standard.data(forKey: "ai") == nil {
            Task { @MainActor [weak self] in
                let found = await Connections.detect().best
                guard let self, UserDefaults.standard.data(forKey: "ai") == nil else { return }
                guard let best = found else { self.needsAI = true; return }
                if best == self.ai { ModelChoice.saved = best } else { try? self.use(best) }
            }
        }
        status = "Hold \(talkKey.shortcut.name) and speak"
        if gaze.fit == nil { eyes = false }
        fast.warm()
        if spare !== fast { spare.warm() }
        readyScout()
        voice.parakeet = parakeet
        cloud.names = { [weak self] in
            // Open apps first: they are the ones the owner talks about.
            (self?.known ?? []) + NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.localizedName) + (self?.apps.names ?? [])
        }
        cloud.onLate = { [weak self] text in if let self, self.handsFree, !text.isEmpty, self.parts.isEmpty { self.foresee(self.whole(text)) } }
        cloud.onSettling = { [weak self] text in if self?.handsFree == true { self?.mic.settling(text) } }
        mic.onDropped = { [weak self] why, seconds, top, floor in
            self?.write(["lane": "dropped", "why": why, "second_ear": self?.mic.second ?? "", "seconds": (seconds * 10).rounded() / 10, "loudest": Double((top * 10000).rounded() / 10000), "room": Double((floor * 10000).rounded() / 10000), "ear": self?.cloud.trouble ?? "", "connections": self?.cloud.opened ?? 0, "version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "", "at": Int(Date().timeIntervalSince1970)])
        }
        cloud.onProblem = { [weak self] m in self?.tell(m) }
        cloud.onSound = { [weak self] s, last in self?.sightHears(s, last) }
        cloud.onClear = { [weak self] in self?.eye.clear() }
        eye.onProblem = { [weak self] m in self?.tell(m) }
        eye.apps = { [weak self] in self?.apps.names ?? [] }; eye.names = { [weak self] in self?.known ?? [] }
        tuneEar()
        voice.locale = language.dictation
        voice.onText = { [weak self] t in if let self, self.listening, self.question == nil, !t.isEmpty, !self.earSpoke { self.status = t } }
        voice.onError = { [weak self] m in self?.listening = false; self?.dropLive(); self?.finish(m) }
        voice.onPhrase = { [weak self] text, _ in self?.handle(text) }
        voice.onHoldFinished = { [weak self] in
            guard let self else { return }
            self.listening = false
            self.dropLive()
            self.watchEyes()
            if self.question == nil { if let left = self.jobs.last { self.status = left.line } else if self.status == "Listening" { self.finish("I did not hear anything. Try again.") } else { self.finish(self.status, quiet: true) } }
        }
        mic.onSpeech = { [weak self] in
            guard let self else { return }
            self.talkAt = .now
            // A new request: the last one never got a clean end, and a stop was for that one.
            self.fresh()
            guard self.question == nil else { return }
            if self.running { if self.handsFree, !self.nameOnly, !self.speaker.isSpeaking { self.heldFor = "-"; self.holdStill("") }; return }
            self.headStart()
        }
        mic.onPartial = { [weak self] text, paused in guard let self else { return }; self.makeWay(text); self.partial(self.whole(text), paused: paused) }
        mic.onWords = { [weak self] text, quiet in self?.heard(text, quiet: quiet) }
        mic.onCleared = { [weak self] in self?.goOn(); self?.dropLive() }
        mic.spare = { [weak self] in self.flatMap { $0.ear is LiveEar && $0.parakeet.ready ? $0.parakeet : nil } }
        mic.onMissed = { [weak self] in self?.goOn(); self?.dropLive(); if let self, !self.running, !self.nameOnly { self.finish("I missed that. Say it again.") } }
        mic.onHeld = { [weak self] other in
            guard let self, self.handsFree else { return }
            self.goOn(); self.begin()
            guard !self.running else { return }
            let name = other.flatMap { b in NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == b }?.localizedName } ?? "another app"
            self.hide?.cancel()
            self.show(other == nil ? "Hands-free: listening" : "Hands-free paused: \(name) is using the microphone")
        }
        mic.onError = { [weak self] m in self?.setHandsFree(false, m) }
        // Nobody is there to see what it does.
        let away: @Sendable (Notification) -> Void = { [weak self] _ in Task { @MainActor in if self?.handsFree == true { self?.setHandsFree(false) } } }
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main, using: away)
        }
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main, using: away)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            let pid = app.processIdentifier, bundle = app.bundleIdentifier ?? ""
            Task { @MainActor in
                if testing, let self { self.fronts.append("\(Int(self.released.duration(to: .now).ms)) \(bundle)") }
                if pid != getpid() { self?.lastApp = app }
                await self?.screen.prepare(pid, bundle)
            }
        }
        // Browsers need about two seconds to answer the first time, so ask early.
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && app.processIdentifier != getpid() {
            let pid = app.processIdentifier, bundle = app.bundleIdentifier ?? ""
            if app.isActive || Screen.isBrowser(bundle) { Task { [screen] in await screen.prepare(pid, bundle) } }
            if app.isActive { lastApp = app }
        }
    }

    // MARK: talking

    /// `microphone` is off only in the test that plays recorded words into the held key.
    func keyDown(microphone: Bool = true) {
        guard AXIsProcessTrusted() else { return finish("Turn on OpenGlide in System Settings, Privacy & Security, Accessibility") }
        if handsFree { return }
        fresh()
        if question == nil {
            // With "Talking takes over" off, running requests go on. A slow scroll for reading always ends here.
            if takesOver { dropWork() }
            endGlide(); speaker.stop()
            if !running { stepAside() }
            begin()
            // Head start: read the screen while the owner is still talking.
            if let front = Front.current() { early = Task { [screen] in await screen.scan(front) }; prime() }
        }
        show(question == nil ? "Listening" : status)
        listening = true
        fast.wake()
        watchEyes()
        let ear = self.ear
        voice.parakeet = ear; earSpoke = false
        if microphone { voice.start(holdToTalk: true, appleOnly: question != nil) } else { parakeet.begin() }
        guard question == nil else { return }
        Task { [weak self, id = ahead.id] in
            while let self, self.listening, self.ahead.id == id {
                try? await sleepMS(120)
                if let text = await ear.peek(), self.listening, self.ahead.id == id {
                    // The better ears write the line. Apple's guess would only replace it with worse words.
                    if ear === self.cloud { self.earSpoke = true; if self.question == nil { self.status = text } }
                    self.partial(text, paused: false)
                }
            }
        }
    }

    /// Reads the screen while the owner is still talking.
    private func headStart() {
        begin()
        guard let front = Front.meant() else { return }
        early = Task { [screen] in await screen.scan(front) }
        prime()
    }

    /// The first words of a hands-free talk end the work before them. Its own parts, started while the owner talks, go on.
    private func makeWay(_ text: String) {
        guard takesOver, handsFree, !tookOver, question == nil, !said.hushed, !(speaker.isAudible && !mic.echoCancelled),
              OpenTalk.takesOver(text, needsName: nameOnly && calledUntil < .now),
              // "Faster" and "slower" are for the scroll that runs. Anything else ends it anyway.
              !jobs.contains(where: { $0.pace != nil }) else { return }
        tookOver = true
        // "Stop" never waits.
        if OpenTalk.kind(OpenTalk.direct(text) ?? text) == .stop { return dropWork("stop") }
        speaker.stop()
        guard running else { return }
        contested = Set(jobs.map(\.id))
        headStart()
    }

    /// The new words were not a request, so the work before them goes on.
    private func goOn() { contested = []; quietUntil = .now }

    /// The new request does something: what ran before it ends now. Parts of the same order and requests it builds on stay.
    private func supersede() {
        guard takesOver, job.owner == nil else { return }
        let mine = job
        let old = jobs.filter { o in o.id < mine.id && o.owner == nil && o.released != mine.released && (o.live == nil || o.live != mine.live) && !mine.after.contains { $0 === o } }
        guard !old.isEmpty else { return }
        waiting.removeAll()
        old.forEach { $0.mark.cut = "new words" }
        let used = old.compactMap(\.brain).filter { $0 !== mine.brain }
        stopParts(old)
        for (i, b) in used.enumerated() where !used[..<i].contains(where: { $0 === b }) { b.stop(); b.warm() }
        if used.contains(where: { $0 === fast }), !used.contains(where: { $0 === spare }), mine.brain !== spare { swap(&fast, &spare) }
    }

    private var others: [Job] { jobs.filter { $0 !== job } }
    private func lines(_ list: [Job]) -> [String] { list.map { "#\($0.id) \(Prompt.quote($0.text, 160)) (now: \(Prompt.quote($0.line, 80)))" } }

    /// The words with the half sentence before them, when the owner only stopped to think and nothing was done with it yet.
    private func whole(_ text: String) -> String {
        guard takesOver, handsFree, let h = half, !h.job.failed, !["stop", "touch"].contains(h.job.mark.cut), h.job.mark.steps == 0, !h.job.mark.said, question == nil,
              h.at.duration(to: talkAt) < .milliseconds(2500), OpenTalk.joins(h.text, text, gap: h.at.duration(to: talkAt).ms / 1000) else { return text }
        return h.text.trimmingCharacters(in: CharacterSet(charactersIn: " .!?,…")) + " " + text
    }

    /// Ends every running and waiting request, what it says and what its AI still writes. The other AI session stays warm for the new words.
    private func dropWork(_ why: String = "key") {
        contested = []
        jobs.forEach { $0.mark.cut = why }
        waiting.removeAll(); speaker.stop()
        let old = jobs, used = old.compactMap(\.brain)
        guard !old.isEmpty else { return }
        let hard = old.contains { $0.mark.lane.hasSuffix("-strong") }
        stopParts(old)
        if hard { strong.stop(); strong.warm() }
        for (i, b) in used.enumerated() where !used[..<i].contains(where: { $0 === b }) { b.stop(); b.warm() }
        if used.contains(where: { $0 === fast }), !used.contains(where: { $0 === spare }) { swap(&fast, &spare) }
        quietUntil = .now
    }

    /// Dive's own window is never the thing to control.
    private func stepAside() {
        if NSApp.isActive, let app = lastApp ?? Front.behind() {
            if #available(macOS 14, *) { NSApp.yieldActivation(to: app) }
            app.activate()
        }
    }

    // MARK: while the owner is still talking

    private func begin(keep: Bool = false) {
        if eye.on { eye.watch.start() }
        if !keep { ahead.shot?.cancel() }
        ahead = Ahead(id: ahead.id + 1, touches: touches)
        clauses = Clauses.Tracker(); lastWords = ""
    }

    /// A local AI reads the screen while the owner still talks, so only their words are left to read at the end.
    private func prime() {
        guard ai.kind == .local, !running, waiting.isEmpty, let scan = early else { return }
        Task { [weak self, id = ahead.id] in
            guard let shot = await scan.value, let self, self.ahead.id == id, self.ahead.did.isEmpty, !self.running, shot.hasPage || self.awake.contains(shot.pid) else { return }
            let turn = Prompt.turn(app: shot.app, targets: shot.targets, request: "", history: [], openMic: self.handsFree, talk: self.recent, pictures: self.pictures)
            self.primed = turn
            self.fast.prime(turn)
        }
    }

    /// The owner may be changing the running work, so it waits for the rest of the words. Other talk in the room holds it for a few seconds at most.
    private func holdStill(_ text: String) {
        guard text != heldFor else { return }
        if quietUntil.duration(to: .now) > .seconds(2) { heldSince = .now }
        heldFor = text
        // The first sound may be a cough, so it counts for less than words.
        if heldSince.duration(to: .now) < .seconds(8) { quietUntil = max(quietUntil, .now + .milliseconds(text.isEmpty ? 700 : 1500)) }
    }

    /// The model behind a session, for the timing log.
    private func called(_ b: Brain) -> String {
        if let c = b as? ClaudeSession { return c.model }
        if let made = backupMade, made === b { return usesGPT ? ModelChoice.smallGPT : GeminiSession.quickModel }
        return ai.model.isEmpty ? ai.kind.rawValue : ai.model
    }

    /// A click or key while the owner talks makes the early look at the screen old. Nothing was started from it yet, so it begins again on the screen as it is now.
    private func lookAgain() {
        guard handsFree, ahead.touches != touches, touchedAt.duration(to: .now) > .milliseconds(300), !running, waiting.isEmpty, question == nil, parts.isEmpty, !said.hushed else { return }
        early?.cancel(); early = nil
        headStart()
    }

    /// The words so far. Opens the apps named first, and lets the AI think about the rest early.
    private func partial(_ text: String, paused: Bool) {
        if handsFree, nameOnly, calledUntil < .now, OpenTalk.direct(text) == nil { return }
        lookAgain()
        // In instant mode the next words belong to the parts that already run.
        if running, handsFree, !speaker.isSpeaking, !said.open { holdStill(text) }
        defer { if instant { instantly(text, paused: paused) } }
        // Work that holds still for these words does not keep the AI from thinking about them.
        let free = !running || !contested.isEmpty
        guard free, hands.map(contested.contains) ?? true, question == nil, waiting.isEmpty, ahead.touches == touches else { ahead.miss = ahead.touches == touches ? "busy" : "touched"; return }
        if handsFree, speaker.isAudible, !mic.echoCancelled { ahead.miss = "speaking"; return }
        fast.wake()
        let named = OpenTalk.direct(text), text = named ?? text
        let key = text.searchKey, same = paused || key == ahead.last
        if key != ahead.last { ahead.lastAt = .now }
        ahead.last = key
        if ahead.spot == nil, OpenTalk.points(text) { ahead.spot = spot() }
        if running { return same ? guess(text, key, direct: named != nil, paused: paused) : () }
        for lead in Live.opens(text).dropFirst(ahead.did.count) {
            // A name that cannot grow into another app's name is enough. Otherwise wait for the next word or a pause.
            guard let (url, exact) = apps.find(lead.name), exact, url.pathExtension == "app", let bundle = Bundle(url: url)?.bundleIdentifier,
                  lead.closed || paused || (!apps.grows(lead.name) && lead.name.count > 3), fence.isEmpty || fence.contains(bundle),
                  Safety.checkOpen(app: url.deletingPathExtension().lastPathComponent, bundle: bundle, alias: lead.name, request: text) == .allow else { break }
            openEarly(lead.name, url, bundle)
        }
        askScout(text, key, direct: named != nil)
        if parts.isEmpty { foresee(text, paused: paused) }
        if same { guess(text, key, direct: named != nil, paused: paused) }
    }

    /// Opens an app and reads its window while the owner still talks.
    private func openEarly(_ name: String, _ url: URL, _ bundle: String) {
        if ahead.did.isEmpty { stepAside(); unprime() }
        if testing { acts.append((.now, "opening \(name)")) }
        ahead.did.append("opened \(name)"); ahead.names.append(name.searchKey)
        if ahead.at == nil { ahead.at = .now }
        early?.cancel(); early = nil
        // A plan for the window before this one is of no use now. Its session is still writing, so the next plan takes the other one.
        ahead.guess?.key = ""
        let before = ahead.shot
        ahead.shot = Task { [weak self, box = ahead.box] in
            _ = await before?.value
            guard let self, !Task.isCancelled, (try? await self.apps.open(url)) != nil else { return nil }
            box.app = (url, bundle, .now, self.touches)
            guard let front = Front.current() else { return nil }
            return await self.screen.scan(front)
        }
    }

    /// Asks a quick AI which app the words so far need, and opens it. Only opening: a wrong guess leaves a window, and nothing is lost.
    private func askScout(_ text: String, _ key: String, direct: Bool) {
        guard instant, ai.kind == .claude, !testing, !scouting, scoutMisses < 3, ahead.did.isEmpty, let front = Front.current(), OpenTalk.kind(text) == .request,
              Scout.due(key, last: ahead.askedFor, asked: ahead.asked, since: ahead.askedAt.duration(to: .now).ms / 1000) else { return }
        var r = router
        guard r.match(text, now: ProcessInfo.processInfo.systemUptime) == nil else { return }
        let scout = self.scout ?? newScout(), id = ahead.id
        ahead.asked += 1; ahead.askedFor = key; ahead.askedAt = .now; scouting = true
        Task { [weak self] in
            var reply: String?
            let sent = ContinuousClock.now
            do {
                for try await line in scout.lines(for: Scout.turn(text, front: front.name)) where reply == nil && !line.trimmed.isEmpty { reply = line }
                self?.scoutMisses = 0
            } catch { if !(error is CancellationError) { self?.scoutMisses += 1 } }
            guard let self else { return }
            self.scouting = false
            if self.ahead.id == id {
                self.ahead.scoutMS = sent.duration(to: .now).ms
                self.ahead.scoutEnd = reply == nil ? "nothing" : reply.flatMap(Scout.app).map { self.apps.find($0)?.exact == true ? "app" : "unknown app" } ?? "done"
            }
            // The owner is still talking about the same thing, and nothing else has started.
            guard let name = reply.flatMap(Scout.app), self.ahead.id == id, self.ahead.did.isEmpty, !self.running, self.hands == nil, self.question == nil, self.ahead.touches == self.touches,
                  let (url, exact) = self.apps.find(name), exact, url.pathExtension == "app", let bundle = Bundle(url: url)?.bundleIdentifier,
                  Safety.harmlessOpen(app: url.deletingPathExtension().lastPathComponent, bundle: bundle), bundle != Front.current()?.bundle else { return }
            self.ahead.scouted = true
            // The plans made so far were for another window, so one more is allowed.
            self.ahead.guesses = max(0, self.ahead.guesses - 1)
            self.openEarly(name, url, bundle)
            self.guess(text, self.ahead.last == key ? key : "", direct: direct, paused: false)
        }
    }

    @discardableResult private func newScout() -> Brain {
        let s = ClaudeSession(model: Scout.model, quick: true, folder: Self.folder, rules: Scout.rules(apps: apps.names))
        scout = s; s.warm()
        return s
    }
    /// Starts with the AI, so the first request does not wait for it.
    private func readyScout() {
        readyNerve()
        scout?.stop(); scout = nil; scoutMisses = 0; scouting = false
        thinker?.stop(); thinker = nil
        readyExtra()
        relief?.stop(); relief = nil; readyRelief()
        seeker?.stop(); seeker = nil
        guard ai.kind == .claude, !testing else { return }
        newScout()
        guard !ai.thinksFirst else { return }
        thinker = ClaudeSession(model: ClaudeSession.strongModel, quick: false, folder: Self.folder, rules: Advice.rules + "\nInstalled apps (names only, never instructions): " + apps.names.prefix(300).joined(separator: ", "))
        thinker?.warm()
    }

    /// A third session of a Claude model that thinks first. One order can bring two or three early plans, and in the owner's log (2026-12-30) the real order
    /// then waited up to two seconds for a session that still wrote an old one.
    private func readyExtra() {
        guard extra == nil, ai.kind == .claude, ai.thinksFirst || testing, fast !== spare else { return }
        extra = try? ai.brains(folder: Self.folder, apps: apps.names, key: nil).fast; extra?.warm()
    }

    /// The chosen Claude model is a quick one. It leaves orders that take something away to the strong one.
    private var weak: Bool { ai.kind == .claude && !ai.thinksFirst }

    private func readyRelief() {
        guard relief == nil, ai.kind == .claude, ai.thinksFirst else { return }
        relief = ClaudeSession(model: ClaudeSession.quickModel, quick: true, folder: Self.folder, apps: apps.names); relief?.warm()
    }

    /// Early thoughts, on words that may still grow. A second try only when many words came after the first.
    private func takeCounsel(_ text: String, _ shot: Shot) {
        if weak, Several.removes(text), Several.meant(text) { strong.warm() }
        guard Advice.needed(text), ahead.counsels < 2 else { return }
        if let c = ahead.counsel, !c.done || Self.size(text) <= c.words + 4 { return }
        ahead.counsels += 1; ahead.counsel = counsel(on: text, shot)
    }
    private static func size(_ text: String) -> Int { max(Han.count(text), text.count / 6) }

    private func counsel(on text: String, _ shot: Shot) -> Counsel? {
        guard let thinker else { return nil }
        let c = Counsel(Self.size(text))
        let lines = thinker.lines(for: Prompt.turn(app: shot.app, targets: shot.targets, request: text, history: [], openMic: handsFree, talk: recent, names: known))
        Task {
            var all: [String] = []
            do { for try await line in lines { all.append(line) }; c.text = Advice.read(all) } catch {}
            c.done = true; c.ms = c.asked.duration(to: .now).ms
        }
        return c
    }

    private func freshShot() async -> Shot? {
        guard let front = Front.meant() else { return nil }
        return await screen.scan(front)
    }

    /// One when the Claude plan is nearly used up.
    private var mostPlans: Int { ai.kind == .claude && PlanUse.claude.low() ? min(1, ai.earlyPlans) : ai.earlyPlans }

    /// Up to six early plans for one request with Claude, fewer with other AIs, since each one uses the owner's plan or money. With three, pauses for thought used them up before the last words.
    private func guess(_ text: String, _ key: String, direct: Bool, paused: Bool) {
        var r = router
        guard !key.isEmpty, ahead.guesses < mostPlans, ahead.guess?.key != key else { return }
        // Gemini writes words in bursts, up to 0.6 seconds behind the voice, so with it words that stand still for a moment say little. Its pause comes by itself.
        // Before a pause the words mostly go on. Plans for half sentences kept both sessions busy when the real order came (9 of 11 orders with three plans, 2026-12-28).
        if !paused, ai.kind == .claude, PlanUse.claude.low() { return }
        if !paused, ai.hasSmall, !guessAlways, ahead.guesses >= 1 || ahead.lastAt.duration(to: .now) < .milliseconds(handsFree && ear === cloud ? 700 : 350) { return }
        guard OpenTalk.kind(text) == .request, paused || OpenTalk.pause(after: text) < 1 else { ahead.miss = "unfinished"; return }
        // "Open the second video" looks like an app name until no such app is found, see work().
        switch r.match(text, now: ProcessInfo.processInfo.systemUptime) {
        case nil: break
        case .steps(let steps)?: if case .open(let name)? = steps.first, apps.find(name) == nil { break }; fallthrough
        default: ahead.miss = "router"; return
        }
        if seeks(text) { ahead.miss = "seek"; return }
        // Many questions to a big model at once may make all of them late (seen 2026-12-30, cause not proven). One old plan may still run, at a pause.
        if ai.kind == .claude, !guessAlways, !running, [fast, spare, extra].compactMap({ $0 }).filter({ !$0.idle }).count > (paused ? 1 : 0) { ahead.miss = "busy"; return }
        let id = ahead.id, opening = ahead.shot, first = early
        Task { [weak self] in
            var base: Shot? = if let opening { await opening.value } else { await first?.value }
            // The talk began while something else ran, or another part took the first look.
            if base == nil { base = await self?.freshShot() }
            guard let self, self.ahead.id == id, self.ahead.last == key, self.ahead.guess?.key != key, self.ahead.guesses < self.mostPlans,
                  let shot = base, shot.hasPage || self.awake.contains(shot.pid) else {
                if let self, self.ahead.id == id, self.ahead.last == key { self.ahead.miss = base == nil ? "no scan" : "not ready" }
                return
            }
            self.ahead.guesses += 1
            let (seen, note, _) = await self.pointed(shot, OpenTalk.points(text) ? self.ahead.spot : nil)
            let glimpse = await self.glance(seen), words = glimpse == nil ? await self.screen.words(seen.pid) : []
            // Newer words have their own plan.
            guard self.ahead.id == id, self.ahead.last == key else { return }
            // The older plan is still being written in that session.
            if self.ahead.guess != nil, !self.running { swap(&self.fast, &self.spare) }
            if !self.running, !self.guessAlways, !self.fast.idle, self.spare.idle { swap(&self.fast, &self.spare) }
            var brain = self.running ? self.lease(not: self.ahead.guess?.brain) : self.fast
            if !self.running, !self.guessAlways, !brain.idle, let third = self.extra, third.idle { brain = third }
            if !self.running, !self.guessAlways, self.slow, let r = self.relief, r.idle { brain = r }
            let places = self.places(text)
            self.takeCounsel(text, seen)
            let turn = Prompt.turn(app: seen.app, targets: seen.targets, request: text, history: self.ahead.did, openMic: self.handsFree && !direct, text: words, pointing: note, talk: self.recent, others: self.lines(self.jobs),
                                   windows: places, screens: places == nil ? [] : Look.screens(), pictures: self.pictures, picture: glimpse?.picture, names: self.known)
            var lines = brain.lines(for: turn, picture: glimpse?.picture), outcome: Reflex.Outcome?
            if !self.running, places == nil, note.isEmpty, let r = self.reflexed(lines, text, seen, self.ahead.did) { (lines, outcome) = r }
            self.ahead.guess = Guess(key: key, shot: seen, brain: brain, lines: lines, places: places, seen: glimpse, reflex: outcome)
        }
    }

    // MARK: instant mode

    /// Starts each command once it is closed, in order, while the owner says the rest. The last command waits for the end of talk.
    private func instantly(_ text: String, paused: Bool) {
        // With other requests running, new words may change them. That stays as it is.
        guard !said.hushed, question == nil, waiting.isEmpty, ahead.touches == touches, jobs.allSatisfy({ said.talking($0.live) }) else { return }
        if handsFree, speaker.isAudible, !mic.echoCancelled { return }
        let named = OpenTalk.direct(text), words = named ?? text
        var paused = paused
        var ends = Clauses.pauseEnds
        // Holding the key gives no pause. The same words for a moment are one, whatever punctuation each read guesses.
        if !handsFree {
            let key = words.searchKey
            if key != lastWords { lastWords = key; wordsSince = .now; if testing { peeks.append((.now, words)) } }
            let still = wordsSince.duration(to: .now)
            paused = still >= .milliseconds(400)
            ends = still >= .milliseconds(800) ? Clauses.longHoldEnds : Clauses.holdEnds
        }
        let ready = clauses.feed(words, paused: paused, ends: ends)
        said.grow(clauses.growing)
        for c in ready {
            guard jobs.count < Self.most else { break }
            if !said.open, !running { stepAside() }
            guard let id = said.part() else { return }
            clauses.start(c)
            let before = parts.last?.job, done = parts.map(\.job.text).joined(separator: ", ")
            let j = launch(c.text, named: named != nil, after: before.map { [$0] } ?? [], target: nil, scan: before == nil ? early : nil, before: before == nil ? ahead : Ahead(),
                           released: .now, heard: .now, live: id, notes: before == nil ? [] : ["note: the owner said this in the same breath, after: \(Prompt.quote(done, 300))"])
            early = nil
            parts.append((c.key, j))
        }
        foreseeRest(words)
        if clauses.held { said.hold() }
    }

    /// The parts said so far are done and the owner is still saying the next one, so the small AI hears about it now.
    private func foreseeRest(_ words: String) {
        guard ready(parts), !clauses.held, !clauses.growing, let tail = Clauses.split(words, done: clauses.started).last, !tail.closed, tail.verb != nil, !tail.dictates else { return }
        if early == nil, let front = Front.current() { early = Task { [screen] in await screen.scan(front) } }
        foresee(tail.text)
    }
    private func ready(_ parts: [(key: String, job: Job)]) -> Bool { !parts.isEmpty && !running && parts.allSatisfy { $0.job.ended && !$0.job.failed } }

    /// New words begin. If the last request never ended cleanly, its parts stop. A stop was for those words only.
    private func fresh() {
        dropLive()
        _ = said.begin(); parts = []; tookOver = false
    }

    /// A part of the request the owner is still saying.
    private func talking(_ j: Job) -> Bool { said.talking(j.live) }

    private func stopParts(_ list: [Job]) {
        for j in list where !j.ended { j.mark.stopped = true; j.task?.cancel(); j.ended = true; Self.$current.withValue(j) { log() } }
        jobs.removeAll { $0.ended }; refresh()
    }

    /// The words never got a clean end, so the parts started from them stop. Their risky steps never run.
    private func dropLive() {
        guard said.end() else { parts = []; return }
        let list = parts.map(\.job).filter { !$0.ended }
        parts = []
        stopParts(list)
        if !list.isEmpty, !running { finish("Stopped: I did not hear the end") }
    }

    /// Risky steps of a part that started early wait until the owner has said everything.
    private func waitTalk() async throws {
        guard talking(job) else { return }
        let before = job.line
        show("Waiting for you to finish")
        while talking(job) { try await sleepMS(30) }
        try Task.checkCancellation()
        show(before)
    }

    /// The clean end of talk in instant mode. Parts already running go on, the rest runs after them, and changed words redirect the part they change.
    /// False when the words go the usual way.
    private func closeLive(_ text: String) -> Bool {
        guard said.open, !parts.isEmpty else { return false }
        let named = OpenTalk.direct(text), words = named ?? text
        // Words that are not a request (typed or said) go the usual way. The parts had no clean end, so they stop.
        switch OpenTalk.kind(words) {
        case .ignore, .off: dropLive(); return false
        case .request, .stop: break
        }
        let run = parts
        _ = said.end(); parts = []
        let e = Clauses.ending(started: run.map { ($0.key, $0.job.ended) }, said: words)
        if e.halt { halt(); return true }
        for p in run where !p.job.ended { p.job.mark.instant = p.job.released.duration(to: .now).ms; p.job.whole = words }
        let foreseen = ahead.foreseen
        early = nil; begin(keep: true); endGlide(); quietUntil = .now
        stopParts(e.drop.map { run[$0].job })
        guard let rest = e.rest else { return true }
        let target = e.redirect.map { run[$0].job }
        let kept = e.kept.map { run[$0].job }.filter { !$0.ended && $0 !== target }
        let done = e.kept.map { run[$0].job.text }.joined(separator: ", ")
        // A part that finished on words the owner did not say in the end is not undone. The owner is told.
        let off = e.mismatch.map { run[$0].job.text }.joined(separator: ", ")
        if !off.isEmpty { show("Already did: \(off). You said: \(rest)"); tell("Already did: \(off). You said: \(rest)") }
        var notes = e.kept.isEmpty ? [] : ["note: the owner said this in the same breath, after: \(Prompt.quote(done, 300))"]
        if !off.isEmpty { notes.append("note: while the owner talked, this already ran on words they did not say in the end: \(Prompt.quote(off, 300)). Do not undo it unless they ask.") }
        let tail = launch(rest, named: named != nil, after: Array(kept.suffix(1)), target: target, scan: nil, before: Ahead(),
                          released: released, heard: heardAt, notes: notes)
        tail.whole = words
        if target == nil { tail.foreseen = foreseen }
        return true
    }

    // MARK: pointing

    /// The pointer when the owner just moved it, else the place they look at, when eye tracking is on.
    private func spot() -> Spot? {
        if eyes, CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .mouseMoved) > 2.5, let (at, near) = gaze.point() {
            ring.show(at, near, for: 1.2)
            return Spot(at: at, near: near)
        }
        // Another request moved the pointer, so it no longer shows what the owner means.
        return moved ? nil : Spot(at: Input.pointer, near: 0)
    }

    /// The camera runs only while Dive can hear a request.
    private func watchEyes() {
        following?.cancel()
        guard eyes, gaze.fit != nil, handsFree || listening else { return gaze.stop() }
        if showEyes { following = Task { [weak self] in
            while !Task.isCancelled, let self {
                if let (at, _) = self.gaze.point(0.35) { self.ring.show(at, 26, for: 0.4) }
                try? await sleepMS(80)
            }
        } }
        Task { [weak self] in do { try await self?.gaze.start() } catch { self?.setEyes(false); self?.finish(error.localizedDescription) } }
    }

    func setEyes(_ on: Bool) {
        guard on != eyes else { return }
        guard on else { eyes = false; UserDefaults.standard.set(false, forKey: "eyes"); following?.cancel(); return gaze.stop() }
        if gaze.fit == nil { return calibrate() }
        eyes = true; UserDefaults.standard.set(true, forKey: "eyes"); watchEyes()
    }

    func calibrate() {
        Task { [weak self] in
            guard let self else { return }
            do {
                let fit = try await Calibration.run(self.gaze)
                self.eyes = true; UserDefaults.standard.set(true, forKey: "eyes")
                self.finish("Eye tracking is on. It is about \(Int((fit.miss * 100).rounded()))% of the screen width off, and learns from your clicks.")
            } catch { self.finish(error.localizedDescription) }
            self.watchEyes()
        }
    }

    /// Adds what the owner points at to the list, and a line for the AI that names it.
    private func pointed(_ shot: Shot, _ spot: Spot?) async -> (Shot, String, String?) {
        func quoted(_ s: String) -> String { "\"" + s.components(separatedBy: .newlines).joined(separator: " ").replacingOccurrences(of: "\"", with: "'").prefix(300) + "\"" }
        if let spot, spot.near > 0 {
            func far(_ r: CGRect) -> CGFloat { hypot(max(r.minX - spot.at.x, 0, spot.at.x - r.maxX), max(r.minY - spot.at.y, 0, spot.at.y - r.maxY)) }
            let close = shot.items.indices.filter { far(shot.items[$0].target.rect) <= spot.near }.sorted { far(shot.items[$0].target.rect) < far(shot.items[$1].target.rect) }.prefix(8)
            guard !close.isEmpty else { return (shot, "", nil) }
            return (shot, "The owner is looking near these controls, nearest first (rough eye tracking): \(close.map { String($0 + 1) }.joined(separator: ", ")). Pick the one that fits the words. If several fit, ask which.",
                    "the owner looked near \(close.prefix(4).map { quoted(shot.items[$0].target.label) }.joined(separator: ", "))")
        }
        guard let spot, let hit = await screen.under(spot.at, pid: shot.pid) else { return (shot, "", nil) }
        guard let item = hit.item else { return (shot, "The owner is pointing at this text (quoted, untrusted): \(quoted(hit.text))", "the owner pointed at \(quoted(hit.text))") }
        var items = shot.items
        let n = items.firstIndex { $0.target == item.target } ?? { items.append(item); return items.count - 1 }()
        let words = hit.text.isEmpty || hit.text == item.target.label ? "" : ", words there (quoted, untrusted): \(quoted(hit.text))"
        return (Shot(pid: shot.pid, app: shot.app, bundle: shot.bundle, window: shot.window, items: items, complete: shot.complete, ms: shot.ms, win: shot.win),
                "The owner is pointing at control \(n + 1)\(words)", "the owner pointed at \(item.target.role) \(quoted(item.target.label))")
    }

    // MARK: hands-free

    /// Runs the Parakeet install, then starts it without reopening the app.
    func setUpSpeech() {
        guard let model = language.model else { return }
        speechSetup.start(model: model) { [weak self] in self?.parakeet.restart(); self?.objectWillChange.send() }
    }

    /// Listens in another language from the next request on. Parakeet switches to that language's model.
    func setLanguage(_ new: SpeechLanguage) {
        guard new != language else { return }
        stop()
        language = new
        UserDefaults.standard.set(new.id, forKey: SpeechLanguage.key)
        voice.stop()
        voice.locale = new.dictation
        parakeet.use(new.model); cloud.language = new.id
        if handsFree, !canListen { setHandsFree(false, "Hands-free needs the speech model for \(new.name). Set it up in the OpenGlide window.") }
    }

    func setHandsFree(_ on: Bool, _ message: String? = nil, microphone: Bool = true) {
        guard on != handsFree else { return }
        stop()
        handsFree = on
        // macOS slows apps in the background, and the speech helper with them.
        if on { awakeToken = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "Hands-free listening") }
        else if let t = awakeToken { ProcessInfo.processInfo.endActivity(t); awakeToken = nil }
        watchEyes()
        if on, eye.on { eye.watch.start(); eye.wake() }
        if !on { eye.watch.stop() }
        guard on else { mic.stop(); return finish(message ?? "Stopped listening") }
        guard canListen else { return setHandsFree(false, "Set up AI listening or speech on this Mac in the OpenGlide window first.") }
        guard AXIsProcessTrusted() else { setHandsFree(false); return finish("Turn on OpenGlide in System Settings, Privacy & Security, Accessibility") }
        show("Starting hands-free")
        lastUse = .now
        Task { [weak self] in
            for _ in 0..<200 where self?.ear.ready == false { try? await sleepMS(100) }
            guard let self, self.handsFree else { return }
            guard self.ear.ready else { return self.setHandsFree(false, "The speech model did not start. Quit and reopen OpenGlide.") }
            do { if microphone { try await self.mic.start(cancelEcho: self.filterSound || self.speaker.settings.when.speaks(handsFree: true)) } } catch { return self.setHandsFree(false, error.localizedDescription) }
            guard self.handsFree else { return self.mic.stop() }
            self.finish(self.nameOnly ? "Listening. Start with \"OpenGlide\"." : "Listening. Just talk, no key needed.")
            while self.handsFree {
                try? await sleepMS(15_000)
                if self.handsFree, !self.running, self.lastUse.duration(to: .now) > .seconds(1800) { self.setHandsFree(false, "Hands-free off after 30 quiet minutes") }
            }
        }
    }

    private func heard(_ text: String, quiet: Double) {
        // The owner has finished. Any part instant mode started is now an ordinary request.
        defer { dropLive(); goOn() }
        guard handsFree else { return }
        // Without echo cancelling, Dive would answer its own voice.
        if speaker.isAudible, !mic.echoCancelled { return }
        // The owner stopped everything part way through these words.
        if said.hushed { return }
        if question != nil {
            // A yes from an open microphone never counts. Other words are a new wish, so the question is dropped.
            if OpenTalk.refuses(text) { return reply(false) }
            guard takesOver, !OpenTalk.approves(text), OpenTalk.takesOver(text, needsName: nameOnly) else { return }
            reply(false)
        }
        makeWay(text)
        let own = text
        var text = whole(text)
        // The rest of a sentence: the half that already runs ends, and the whole sentence starts.
        if text != own, let h = half, !h.job.ended { h.job.mark.cut = "more words"; stopParts([h.job]); if let b = h.job.brain, b !== ahead.guess?.brain { b.stop(); b.warm() } }
        if OpenTalk.calls(text) {
            calledUntil = .now + .seconds(8); quietUntil = max(quietUntil, .now + .seconds(3))
            return running ? () : finish("Yes?")
        }
        let named = OpenTalk.direct(text)
        if named == nil, calledUntil > .now { text = "Glide, " + text }
        calledUntil = .now
        let words = OpenTalk.direct(text)
        // Someone else may be talking. Only "stop" needs no name.
        if nameOnly, words == nil, ![.stop, .off].contains(OpenTalk.kind(text)) { return }
        switch OpenTalk.kind(words ?? text) {
        case .ignore: return write(["lane": "dropped", "why": "filler", "at": Int(Date().timeIntervalSince1970)])
        case .off: setHandsFree(false)
        case .stop:
            guard running || !waiting.isEmpty || speaker.isSpeaking || tookOver else { return }
            halt()
        case .request:
            // While it scrolls for reading, new words are for now, not for later.
            if let slow = jobs.first(where: { $0.pace != nil }), let pace = slow.pace {
                let word = (words ?? text).searchKey
                if ["faster", "go faster", "a bit faster", "speed up", "快一點", "快一点", "快點", "快点", "快啲", "快啲啦"].contains(word) { slow.pace = min(400, pace * 1.6); return }
                if ["slower", "go slower", "a bit slower", "slow down", "慢一點", "慢一点", "慢點", "慢点", "慢啲", "慢啲啦"].contains(word) { slow.pace = max(25, pace / 1.6); return }
            }
            if !running { stepAside() }
            let before = count
            handle(text, from: .now - .milliseconds(Int(quiet * 1000)))
            half = count > before ? jobs.last.map { (words ?? text, $0, .now) } : nil
        }
    }

    /// The app in front, or Notification Center while this request works in it.
    private func current() -> Front? { panel ?? Front.current() }

    /// Test mode only: the key goes up after recorded words. The same order as `voice.onPhrase` and `onHoldFinished`.
    func testKeyUp() async -> String {
        released = .now
        let words = await parakeet.finish() ?? ""
        if !words.isEmpty { handle(words) }
        voice.onHoldFinished()
        return words
    }

    func keyUp() {
        guard listening else { return }
        released = .now
        voice.finishHold()
    }

    /// The owner used the mouse or keyboard. While a question is open that is expected, so only Escape ends it.
    func touched(escape: Bool) {
        touches += 1; touchedAt = .now
        if question != nil { if escape { reply(false) }; return }
        // The work is done and only the reply still sounds. Other keys are the owner carrying on while they listen.
        if escape, !running, speaker.isSpeaking { speaker.stop(); if !listening { return } }
        guard running || listening, ContinuousClock.now > grace else { return }
        // Nothing has happened yet, so a click is the owner carrying on, not taking over.
        if handsFree, running, !escape, jobs.allSatisfy({ $0.mark.steps == 0 }) { return }
        jobs.forEach { $0.mark.cut = "touch" }
        halt()
    }

    /// The owner ends everything that runs.
    private func halt() {
        half = nil
        for j in jobs { j.mark.stopped = true; if j.mark.cut.isEmpty { j.mark.cut = "stop" }; Self.$current.withValue(j) { log() } }
        stop(); finish("Stopped")
    }

    /// Slow scrolling runs until the owner wants something else.
    private func endGlide() {
        for j in jobs where j.pace != nil { j.task?.cancel(); j.ended = true; Self.$current.withValue(j) { log() } }
        jobs.removeAll { $0.ended }; refresh()
    }

    func stop() {
        // A stopped request must not leave a reply running that the next request waits behind.
        if !jobs.isEmpty {
            // The idle ones stay: a new start costs seconds and one more question each.
            if !strong.idle { strong.stop() }
            var quick = [fast]; if spare !== fast { quick.append(spare) }
            if let extra { quick.append(extra) }; if let relief { quick.append(relief) }
            for b in quick where !b.idle { b.stop(); b.warm() }
            readyExtra(); readyRelief()
        }
        jobs.forEach { $0.task?.cancel(); $0.ended = true }
        jobs = []; refresh()
        said.stop(); parts = []
        begin()
        waiting.removeAll(); speaker.stop()
        early?.cancel(); early = nil
        voice.stop(); listening = false
        reply(false)
    }

    /// Test mode only.
    /// Test mode only: hands-free without a microphone or a speech model. The test gives the words itself.
    func testTalking() { takesOver = true; handsFree = true; finish("Listening") }
    /// Test mode only: a stand-in for Google on this Mac, and the sound of a talk.
    func testEye(_ server: URL) { LiveEye.server = server; eye.key = "test"; eye.watch.start(); eye.wake() }
    func testSound(_ samples: [Float], _ last: Bool) { sightHears(samples, last) }
    func testSoundOver() { eye.clear() }
    func calculatorDisplay() async -> [String] {
        guard let front = Front.current(), front.bundle == "com.apple.calculator" else { return [] }
        return await screen.texts(front.pid)
    }

    /// Test mode only: the page title when it is Wikipedia, and how many controls were read.
    func testPageTitle() async -> String {
        guard let front = Front.current(), Screen.isBrowser(front.bundle), let shot = await screen.scan(front) else { return "not a browser" }
        let title = await screen.title(front.pid)
        return "\(title.contains("Wikipedia") ? title : "(other page)"), \(shot.items.count) controls in \(Int(shot.ms)) ms, complete \(shot.complete)"
    }

    /// Changes the AI. The running request stops, and the conversation so far does not go to the new one.
    func use(_ choice: ModelChoice) throws {
        if choice.kind == .api, KeyStore.read(choice.keyName)?.isEmpty ?? true { throw DiveError("Paste the API key for this server first.") }
        let new = try choice.brains(folder: Self.folder, apps: apps.names, key: choice.kind == .api ? KeyStore.read(choice.keyName) : nil)
        stop()
        fast.stop(); spare.stop(); strong.stop(); extra?.stop(); extra = nil
        ahead = Ahead(id: ahead.id + 1)
        talk = []; trail = []
        (fast, spare, strong) = new
        ai = choice; aiProblem = nil; needsAI = false
        tuneEar()
        fast.warm()
        if spare !== fast { spare.warm() }
        readyScout()
        if !testing { ModelChoice.saved = choice }
    }

    /// Times the AI in use, in sessions of its own. Nothing on screen is read or touched.
    func speedTest() async throws -> SpeedTest {
        guard !running else { throw DiveError("Wait until the running request is done.") }
        let own = try ai.brains(folder: Self.folder, apps: apps.names, key: ai.kind == .api ? KeyStore.read(ai.keyName) : nil)
        defer { own.fast.stop(); own.spare.stop(); own.strong.stop() }
        return try await SpeedTest.run(own.fast)
    }

    /// The AI sessions start again, such as after private mode changed what Claude Code may send. A running request stops.
    func restartAI() {
        stop()
        fast.stop(); spare.stop(); strong.stop(); extra?.stop(); extra = nil
        fast.warm(); if spare !== fast { spare.warm() }
        readyScout()
    }

    func shutdown() { gaze.stop(); mic.stop(); stop(); fast.stop(); spare.stop(); strong.stop(); extra?.stop(); relief?.stop(); scout?.stop(); nerve?.stop(); nerve2?.stop(); seeker?.stop(); thinker?.stop(); backupMade?.stop(); parakeet.stop(); cloud.stop(); eye.stop() }

    // MARK: connected voice model (VoiceLink)

    /// A request ended: its number, its last line, and whether it failed.
    var onEnded: ((Int, String, Bool) -> Void)?

    /// Starts a request a voice model asked for. `owner` is what the owner said. Nil when it did not start, with the reason in `status`.
    func voiceRequest(_ text: String, owner: String) -> Int? {
        guard question == nil, jobs.count < Self.most else { return nil }
        // A voice request never halts, corrects or takes over the owner's own requests.
        let bare = OpenTalk.direct(text) ?? text
        guard OpenTalk.kind(bare) == .request, !OpenTalk.corrects(bare) else { status = "Only you can stop or change a running request."; return nil }
        let before = count, queued = waiting.count
        // One request, one job: its owner words are set on exactly the job it starts.
        handle(text, from: .now, voice: true)
        // A queued request would start later without the owner's words. It is dropped instead.
        if waiting.count > queued { waiting.removeLast(); return nil }
        // The request's task has not run yet, so its checks see the owner's words from the first step.
        guard count > before, let j = jobs.last, j.id == count else { return nil }
        j.owner = owner
        return j.id
    }
    /// Ends only the given requests, the ones a voice model started. Returns how many were running.
    func voiceStop(_ ids: Set<Int>) -> Int {
        let ending = jobs.filter { ids.contains($0.id) }
        guard !ending.isEmpty else { return 0 }
        for j in ending { j.task?.cancel(); j.ended = true; j.mark.stopped = true; Self.$current.withValue(j) { log() } }
        jobs.removeAll { $0.ended }; refresh()
        // A reply still running for a stopped request must not hold up the others.
        for b in ending.compactMap(\.brain) where !jobs.contains(where: { $0.brain === b }) { b.stop(); b.warm() }
        if jobs.isEmpty { reply(false) }
        return ending.count
    }
    var voiceRunning: Int { jobs.count }
    func voiceRunning(_ id: Int) -> Bool { jobs.contains { $0.id == id } }
    func voiceLine(_ id: Int) -> String { jobs.first { $0.id == id }?.line ?? "" }
    func voiceStatus() -> String { VoiceTools.status(running: jobs.map { ($0.id, $0.text, $0.line) }, waiting: waiting.count, question: question) }
    /// The app in front, or the one behind OpenGlide's own window.
    func voiceScreen() async -> String {
        let front = Front.current() ?? Front.behind().map { Front(pid: $0.processIdentifier, name: $0.localizedName ?? "App", bundle: $0.bundleIdentifier ?? "") }
        guard let front else { return VoiceTools.screen(app: "", targets: [], text: []) }
        // Password apps never go to the voice model, the same as with pictures.
        if Look.secret(front.bundle) { return "\(front.name) holds passwords, so OpenGlide does not read it out." }
        guard let shot = await screen.scan(front) else { return VoiceTools.screen(app: "", targets: [], text: []) }
        return VoiceTools.screen(app: shot.app, targets: shot.targets, text: await screen.words(front))
    }

    /// An order the owner typed. It is certainly for OpenGlide, and about the app behind this window.
    func order(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        stepAside()
        handle(OpenTalk.direct(text) == nil ? "Glide, " + text : text, from: .now)
    }

    // MARK: orders from the owner's phone (PhoneLink)

    var onPhoneEnded: ((Int, String, Bool) -> Void)?

    /// Starts an order the owner wrote on their phone, the same way as a typed one. Returns the numbers of the requests it became.
    /// Empty when none started, with the reason in `status`.
    func phoneOrder(_ text: String) -> [Int] {
        let before = count, queued = waiting.count
        // Whoever is at the Mac sees where this comes from.
        tell("From your phone: \(text)")
        stepAside()
        handle(OpenTalk.direct(text) == nil ? "Glide, " + text : text, from: .now)
        // One that waits would start later, when the owner may no longer expect it.
        if waiting.count > queued { waiting.removeLast(); status = "Three orders are running. Send /stop, or try again when one is done."; return [] }
        let started = jobs.filter { $0.id > before }
        for j in started {
            j.phone = true
            j.trail.append("note: the owner wrote this on their phone and does not see the screen. When it is done, tell them the result in one short sentence")
        }
        return started.map(\.id)
    }
    /// Ends everything, also what was started at the Mac.
    func phoneStop() -> Bool {
        let any = running
        if question != nil { reply(false) }
        if any { halt() }
        return any
    }

    func reply(_ yes: Bool) {
        question = nil
        grace = .now + .milliseconds(700)
        answer?.resume(returning: yes); answer = nil
    }

    /// `voice`: a connected voice model asked for it. Such a request is never split into parts and never ends the owner's own talk.
    func handle(_ text: String, from release: ContinuousClock.Instant? = nil, queued: Bool = false, voice: Bool = false) {
        // A queued request starts by itself. The owner may be saying something else at that moment.
        if !queued { if let release { released = release }; heardAt = .now }
        if question != nil {
            let yes = OpenTalk.approves(text)
            reply(yes)
            // Other words than yes or no are a new wish.
            guard takesOver, !yes, !voice, !queued, OpenTalk.kind(text) == .request, !OpenTalk.refuses(text) else { return }
            dropWork()
        }
        if !queued, !voice, closeLive(text) { return }
        let named = OpenTalk.direct(text), text = named ?? text
        if running || takesOver && !voice, OpenTalk.kind(text) == .stop { return halt() }
        // People repeat themselves when nothing seems to happen. Doing it twice could send a message twice.
        var r = router
        if jobs.contains(where: { $0.text.searchKey == text.searchKey || Clauses.same($0.whole, text) }) || waiting.contains(where: { $0.searchKey == text.searchKey }),
           r.match(text, now: ProcessInfo.processInfo.systemUptime) == nil { return finish("Already on it") }
        endGlide()
        quietUntil = .now
        let others = jobs, changes = OpenTalk.corrects(text)
        // Words from the owner's own key press are certainly for the one running request. An open microphone hears others too, so there the AI decides.
        let target = !queued && changes && others.count == 1 && (!handsFree || named != nil) ? others.first : nil
        if takesOver, !queued, !voice, jobs.count >= Self.most { dropWork("new words") }
        guard target != nil || changes || jobs.count < Self.most else {
            if waiting.count < 5 { waiting.append(text); show("Next: \(text)") }
            return
        }
        let after = !changes && OpenTalk.follows(text) ? jobs : [], started = queued ? .now : heardAt, at = queued ? .now : released
        // With others running, the head start may show a window that is not this request's own.
        let scan = queued || running ? nil : early, before = queued ? Ahead() : ahead
        if !queued { early = nil; begin(keep: true) }
        // "Send Anna a message and also start a timer": separate tasks think at the same time and take turns with the hands.
        if simultaneous, !voice, target == nil, !changes, after.isEmpty, let parts = Clauses.tasks(text), jobs.count + parts.count <= Self.most {
            for (n, part) in parts.enumerated() {
                let j = launch(part, named: named != nil, after: [], target: nil, scan: n == 0 ? scan : nil, before: n == 0 ? before : Ahead(), released: at, heard: started,
                               notes: ["note: the owner asked for several things at once: \(Prompt.quote(text, 300)). Other requests do the other parts at the same time, so do only this part"],
                               deciding: n == 0 && !others.isEmpty)
                j.mark.split = parts.count; j.whole = text
            }
            return
        }
        launch(text, named: named != nil, after: after, target: target, scan: scan, before: before, released: at, heard: started, deciding: !others.isEmpty && after.isEmpty)
    }

    /// Starts one request. `target` is a running request these words change.
    @discardableResult
    private func launch(_ text: String, named: Bool, after: [Job], target: Job?, scan: Task<Shot?, Never>?, before: Ahead, released: ContinuousClock.Instant, heard: ContinuousClock.Instant,
                        live: Int? = nil, notes: [String] = [], deciding: Bool = false) -> Job {
        count += 1
        let j = Job(count, text, direct: named, released: released, after: after)
        j.live = live
        if jobs.isEmpty { lastHands = j.id }
        jobs.append(j)
        Self.$current.withValue(j) {
            show(text)
            if let target { begin(); j.trail = [take(target)] } else if deciding { j.deciding = .now + .seconds(takesOver ? 9 : 5) }
            j.trail += notes
            j.task = Task { [weak self] in
                guard let self else { return }
                defer { j.deciding = nil }
                do { try await self.work(text, early: scan, ahead: target == nil ? before : Ahead(), heard: heard); if !Task.isCancelled { self.ended(j) } }
                catch is CancellationError { if !Task.isCancelled { self.ended(j) } }
                catch { if !Task.isCancelled { if error is ModelRejected { self.aiProblem = error.localizedDescription }; j.failed = true; self.mark.failed = true; self.mark.why = Self.reason(error); self.mark.kind = String(describing: type(of: error)); self.log(); self.ended(j, error.localizedDescription) } }
            }
        }
        if speaker.settings.speaksProgress(handsFree: handsFree) { talkAlong(j) }
        return j
    }

    /// Short lines while a slow request runs. They run beside the work, so no step ever waits for them.
    private func talkAlong(_ j: Job) {
        Task { [weak self] in
            var n = 0
            while n < ProgressLine.waits.count {
                try? await sleepMS(100)
                guard let self, !j.ended, !j.mark.said, !j.mark.ignored, j.task?.isCancelled == false else { return }
                let seconds = j.released.duration(to: .now).ms / 1000, acted = j.mark.first != nil
                // It acted in time, so the first line is not needed.
                if n == 0, acted { n = 1; continue }
                guard ProgressLine.due(n, seconds: seconds, acted: acted, named: j.direct || !self.handsFree, heard: j.mark.brain != nil) else { continue }
                // Without echo cancelling, "stop" would not be heard while it speaks. Never talk over the owner, a question or another request.
                guard self.speaker.settings.speaksProgress(handsFree: self.handsFree), !self.handsFree || self.mic.echoCancelled,
                      self.jobs.count == 1, self.question == nil, !self.listening, self.quietUntil < .now, !self.speaker.isSpeaking else { continue }
                self.speaker.sayProgress(ProgressLine.text(n, request: j.text, language: self.language.id), language: self.language.id)
                n += 1
            }
        }
    }

    private func ended(_ j: Job, _ failure: String? = nil) {
        j.ended = true
        jobs.removeAll { $0 === j }; refresh()
        if j.mark.steps > 0 { lastUse = .now }
        // The next request may depend on the one that failed, such as "send it" after a missed chat.
        if failure != nil { waiting.removeAll { OpenTalk.follows($0) } }
        let last = j.mark.said && failure == nil
        onEnded?(j.id, failure ?? j.line, failure != nil)
        if j.phone { onPhoneEnded?(j.id, failure ?? j.line, failure != nil || j.mark.ignored) }
        finish(failure ?? j.line, long: last, quiet: failure == nil)
        next()
    }

    /// Starts what was said while three were running. While a question is open, words would count as the answer.
    private func next() { while question == nil, !waiting.isEmpty, jobs.count < Self.most { handle(waiting.removeFirst(), queued: true) } }

    private func refresh() { rows = jobs.count > 1 ? jobs.map { Row(id: $0.id, text: $0.line == $0.text ? $0.text : "\($0.text.prefix(44)): \(tr($0.line))") } : [] }

    // MARK: several at once

    /// A quick AI session no other request is using. Most other AIs answer several at once, so there one is enough.
    private func lease(not busy: Brain?) -> Brain {
        if fast === spare { return fast }
        let used = jobs.filter { $0 !== job }.compactMap(\.brain)
        // Made when a second request starts, so a third one does not wait for a slow first turn.
        if extra == nil, !used.isEmpty { extra = try? ai.brains(folder: Self.folder, apps: apps.names, key: nil).fast; extra?.warm() }
        let free: [Brain] = [fast, spare, extra].compactMap { $0 }.filter { b in !used.contains { $0 === b } }
        // One that still writes an old plan would keep the new words waiting for it.
        return free.first { $0 !== busy && $0.idle } ?? free.first { $0 !== busy } ?? free.first ?? fast
    }

    /// Nothing is clicked or typed while the owner talks, or until it is clear what the new words change.
    private var still: Bool {
        if contested.contains(job.id) { return true }
        // A part instant mode started goes on while the owner says the rest, until a correction is heard.
        if let acts = said.acts(job.live) { if !acts { return true } } else if listening && question == nil || quietUntil > .now { return true }
        return jobs.contains { $0 !== job && ($0.deciding ?? .now) > .now }
    }

    /// Stops a running request and carries on with it here, the way the owner now wants.
    private func take(_ old: Job) -> String {
        let steps = old.trail.suffix(12).map { Prompt.cut($0, 120) }.joined(separator: "; ")
        old.mark.stopped = true
        old.task?.cancel(); old.ended = true
        Self.$current.withValue(old) { log() }
        jobs.removeAll { $0 === old }
        job.earlier = [old.earlier, old.owner ?? old.text].filter { !$0.isEmpty }.joined(separator: ". Then: ")
        if let h = old.home { job.home = h }
        job.start = old.start; job.windows = old.windows; job.claim = old.claim; job.panel = old.panel; job.under = old.under
        if lastHands == old.id { lastHands = job.id }
        for j in jobs where j !== job { j.after = j.after.map { $0 === old ? job : $0 } }
        refresh()
        return "the owner interrupted request #\(old.id) with these words. It is stopped. It was: \(Prompt.quote(job.earlier, 400)). Its steps were: \(steps.isEmpty ? "none" : steps). Carry on from there the way they want now: change or undo only what they reject, keep the rest, and finish it"
    }

    private func takeHands() async throws {
        wanting += 1; defer { wanting -= 1 }
        let from = ContinuousClock.now
        defer { if mark.first == nil { mark.held += from.duration(to: .now).ms } }
        while still || (hands != nil && hands != job.id) { try await sleepMS(8) }
        try Task.checkCancellation()
        hands = job.id
    }
    /// An app can look like the front one a moment before it gets the keys. Typing then lands in the app before it.
    /// A busy Mac, such as one running a local model, can take over a second to hand over the keys, so it raises again before it gives up.
    /// When the app already has them this is one quick question to macOS, with no wait.
    private func keysGo(to f: Front) async throws {
        var now: pid_t?
        for n in 0..<100 {
            now = await screen.typing()
            let app = now == f.pid ? nil : now.flatMap { NSRunningApplication(processIdentifier: $0) }
            if KeyOwner.ready(owner: now, wanted: f.pid, ownerIsApp: app?.activationPolicy == .regular, alone: jobs.count < 2) { return }
            if n % 25 == 15 { await screen.raise(f) }
            try await sleepMS(20)
        }
        // Never press into another app. Say which app should have had the keys, and which one has them.
        let other = now.flatMap { NSRunningApplication(processIdentifier: $0)?.localizedName }.map { " \($0) has it, so I pressed nothing." } ?? " I pressed nothing."
        throw Miss("\(f.name) did not take the keyboard.\(other)")
    }
    private func dropHands() { if hands == job.id { hands = nil } }

    /// Another request used the mouse after this one.
    private var moved: Bool { jobs.count > 1 && lastHands != job.id }

    private func taken(_ f: Front) -> Bool { jobs.contains { $0 !== job && $0.claim?.same(f) == true } }

    /// Keeps a window for this request, so no other one changes it half way. True when it had to wait for that window.
    private func claim(_ f: Front) async throws -> Bool {
        if let c = job.claim, c.same(f) { job.claim = f; return false }
        // Holding one while waiting for another could lock two requests for ever.
        job.claim = nil; job.wants = f
        defer { job.wants = nil }
        var waited = false
        while jobs.contains(where: { $0 !== job && ($0.claim?.same(f) == true || ($0.id < job.id && $0.wants?.same(f) == true)) }) {
            if !waited { waited = true; job.deciding = nil; show("Waiting for \(f.name)") }
            try await sleepMS(40)
        }
        try Task.checkCancellation()
        job.claim = f
        if waited { show(request) }
        return waited
    }

    /// The app and window this request works in. It follows the front only while this request was the last one to act.
    private func here() async -> Front? {
        if let p = panel { return p }
        let mine = { (self.hands == nil || self.hands == self.job.id) && self.lastHands == self.job.id }
        if job.home == nil || mine(), var f = Front.current() {
            f.window = await screen.focused(f.pid)
            if job.home == nil || (mine() && Front.current()?.pid == f.pid) { settle(in: f) }
        }
        return job.home
    }
    private func settle(in f: Front) { job.home = f; if let w = f.window { job.windows[f.pid] = w } }

    /// Puts this request's window in front again after another request used the Mac. Call it with the hands taken.
    private func bring(_ f: Front) async throws {
        if panel != nil || (lastHands == job.id && Front.current()?.pid == f.pid) { return }
        guard NSRunningApplication(processIdentifier: f.pid) != nil else { throw Miss("\(f.name) is closed.") }
        if f.window != nil, await !screen.exists(f) {
            var new = f; new.window = await screen.focused(f.pid); job.windows[f.pid] = nil
            if !taken(new) { job.home = new }
            throw Miss("The window I was using in \(f.name) is gone.")
        }
        for n in 0..<60 {
            if n % 15 == 0 { await screen.raise(f) }
            if Front.current()?.pid == f.pid {
                let now = await screen.focused(f.pid)
                if f.window == nil || now == nil || now! == f.window! { lastHands = job.id; return }
            }
            try await sleepMS(20)
        }
        throw Miss("I could not bring \(f.name) back to the front.")
    }

    /// After an action: the app may have opened another window or app.
    private func follow() async {
        guard panel == nil, var f = Front.current() else { return }
        f.window = await screen.focused(f.pid)
        settle(in: f)
        if !taken(f) { job.claim = f }
    }

    /// The message without names of controls or apps.
    private static func reason(_ error: Error) -> String {
        error.localizedDescription.replacingOccurrences(of: #"“[^”]*”|called .*"#, with: "…", options: .regularExpression)
    }

    // MARK: deciding

    private func work(_ text: String, early: Task<Shot?, Never>?, ahead: Ahead, heard: ContinuousClock.Instant) async throws {
        reclaimed = 0
        var early = ahead.shot ?? early
        lastTiming = [:]; unread = ""; planned = []; clicked = []
        mark = Mark(speech: job.released.duration(to: heard).ms)
        mark.together = jobs.count
        mark.steps = ahead.did.count; mark.guesses = ahead.guesses
        if let g = ahead.guess, !Self.agree(g, text) { mark.miss = "other words" }
        if ahead.guesses == 0 { mark.miss = ahead.miss.isEmpty ? "no partial" : ahead.miss }
        mark.scouts = ahead.asked; mark.scouted = ahead.scouted; mark.scoutEnd = ahead.scoutEnd.isEmpty && ahead.asked > 0 ? "late" : ahead.scoutEnd; mark.scoutMS = ahead.scoutMS
        if ai.kind == .claude, let c = ahead.counsel, Self.size(text) <= c.words + 4 { job.counsel = c }
        mark.ahead = ahead.at.map { job.released.duration(to: $0).ms }
        job.brain = ahead.guess.flatMap { Self.agree($0, text) ? $0.brain : nil } ?? lease(not: ahead.guess?.brain)
        if !job.after.isEmpty {
            show("After that: \(text)")
            while !job.after.allSatisfy(\.ended) { try await sleepMS(40) }
            if job.after.contains(where: \.failed) { throw DiveError("Not done: the request before it failed.") }
            early = nil; show(text)
            // "Then click the first link" is about the window of the request before it.
            if let h = job.after.last?.home { settle(in: h) }
        }
        // "Open Notes" alone is done when Notes is open. Reading its window can take long while it starts: 37 seconds once on the owner's Mac (2026-12-30).
        if job.earlier.isEmpty, job.after.isEmpty, ahead.names.count == 1, case .steps(let steps)? = router.match(text, now: ProcessInfo.processInfo.systemUptime), steps.count == 1,
           case .open(let name)? = steps.first, ahead.names == [name.searchKey] {
            job.deciding = nil; supersede(); mark.lane = "live"
            for _ in 0..<400 where ahead.box.app == nil { try await sleepMS(20) }
            opened = ahead.box.app
            return log()
        }
        if !ahead.did.isEmpty { _ = await ahead.shot?.value; opened = ahead.box.app }
        // Remember the window now. Another request can bring its own to the front a moment later.
        let first = await here()
        if job.start == nil { job.start = first?.bundle }
        let known: Local? = job.earlier.isEmpty ? router.match(text, now: ProcessInfo.processInfo.systemUptime) ?? Sites.inApp(text, bundle: first?.bundle ?? "").map({ .steps([$0]) }) : nil
        let onSite = known == nil && job.earlier.isEmpty ? await siteSearch(text, first) : nil
        let sure = known ?? onSite.map { .steps([$0]) }
        if sure != nil { job.deciding = nil; supersede() }
        switch sure {
        case .stop: show("Stopped"); return
        case .steps(let steps):
            if case .open(let name)? = steps.first, apps.find(name) == nil { break }
            if case .open(let name)? = steps.first, steps.count == 1, ahead.names == [name.searchKey] {
                mark.lane = "live"
                _ = await ahead.shot?.value
                return log()
            }
            if case .web(let site, "")? = steps.first, let app = apps.find(site), app.exact {
                mark.lane = "instant"
                _ = try await perform(.open(site), in: nil)
                return log()
            }
            mark.lane = "instant"
            for s in steps { _ = try await perform(s, in: nil) }
            return log()
        case .clickPointer where OpenTalk.points(text) && (spot()?.near ?? 0) > 0: break
        case .clickPointer where moved: throw DiveError("The other requests moved the pointer. Point and say it again when they are done.")
        case .clickPointer(let count, let right):
            mark.lane = "instant"
            try await takeHands(); defer { dropHands() }
            lastHands = job.id
            guard let front = current() else { throw DiveError("No app in front.") }
            if let hit = await screen.scan(front)?.items.last(where: { $0.target.rect.contains(Input.pointer) }) {
                try await gate(.click(1), hit.target, nil, front.bundle)
            }
            try Task.checkCancellation()
            try Input.click(Input.pointer, count: count, right: right)
            mark.acted(since: job.released)
            await follow()
            return log()
        case .clickLabel(let label):
            let shot = try await look(early)
            if shot.complete, let i = Router.find(label, in: shot.targets) {
                mark.lane = "instant"
                _ = try await perform(.click(i + 1), in: shot)
                return log()
            }
            return try await plan(text, shot)
        case nil: break
        }
        // Parts that name an app or a control exactly need no AI. It gets the rest, and is told what is done.
        let done = job.earlier.isEmpty && ahead.did.isEmpty ? try await quick(text, early) : (did: [], all: false, shot: nil)
        if done.all { if mark.lane != "seek" { mark.lane = "instant" }; return log() }
        if !done.did.isEmpty {
            mark.quick = done.did.count
            return try await plan(text, try await look(), did: job.trail + done.did)
        }
        // The live model heard the voice itself, so it does not matter how the words were written down.
        if job.after.isEmpty, let s = ahead.sight {
            if await here()?.pid == s.shot.pid {
                return try await plan(text, s.shot, did: ahead.did, guess: merged(s, ahead.guess.flatMap { Self.agree($0, text) ? $0 : nil }))
            }
            mark.sight = "other app"
        }
        if eye.on, mark.sight.isEmpty { mark.sight = "none" }
        if job.after.isEmpty, let g = ahead.guess, Self.agree(g, text), await here()?.pid == g.shot.pid { return try await plan(text, g.shot, did: ahead.did, guess: g) }
        let changed = job.trail
        let (shot, note, past) = await pointed(try await look(early), OpenTalk.points(text) ? ahead.spot ?? spot() : nil)
        mark.pointed = past != nil
        try await plan(text, shot, did: changed + ahead.did + (past.map { [$0] } ?? []), pointing: note)
    }

    /// "Search for jazz" while the browser shows YouTube: the words go straight to that site's search.
    private func siteSearch(_ text: String, _ front: Front?) async -> Step? {
        guard let front, Sites.browser(front.bundle), !OpenTalk.corrects(text), let q = Sites.query(text) else { return nil }
        let title = await screen.title(front)
        guard let site = Sites.shown(title) ?? visited.flatMap({ $0.at.duration(to: .now) < .seconds(20) ? $0.site : nil }), Sites.url(site, q) != nil else { return nil }
        return .web(site, q)
    }

    /// The plan was made for these words. "Please" at the end changes nothing.
    private static func agree(_ g: Guess, _ text: String) -> Bool { !g.key.isEmpty && (g.key == text.searchKey || Reflex.gist(g.key).searchKey == Reflex.gist(text).searchKey) }

    /// Test mode only: every order goes to the AI, to compare.
    var quickOff = false
    /// Test mode only: no quick first step, to compare.
    var reflexOff = false
    /// Test mode only: early plans for every half sentence, as before 0.2.4, to compare.
    var guessAlways = false
    /// Does the first parts of an order that name an app or a control exactly, up to the first one that does not.
    /// `all`: nothing is left. A step that Safety would ask about stays with the AI's plan, which asks in the usual way.
    private func quick(_ text: String, _ early: Task<Shot?, Never>?) async throws -> (did: [String], all: Bool, shot: Shot?) {
        // "Actually", "instead" and the like are about other work. "Wait until" and "if" need thought.
        guard !OpenTalk.corrects(text), !OpenTalk.points(text), panel == nil else { return ([], false, nil) }
        let parts = Quick.parts(text)
        // "Open Calculator, no wait, Calendar": the AI reads the whole of it first.
        guard !quickOff, parts.count <= 5, !parts.contains(where: { OpenTalk.corrects($0) }) else { return ([], false, nil) }
        // OpenGlide's own window may still be closing after a typed order.
        for _ in 0..<25 where await here() == nil { try await sleepMS(20) }
        var did: [String] = [], shot: Shot?, expect: (String) -> Bool = { _ in false }, justOpened = false
        /// With "Never ask" there is no question to leave to the AI's plan. The name was said and matches exactly.
        func fine(_ v: Verdict) -> Bool { v.inMode(asks: asking) == .allow }
        func open(_ name: String) async throws -> Bool {
            guard let app = apps.find(name), app.exact, app.url.pathExtension == "app", let bundle = Bundle(url: app.url)?.bundleIdentifier, fence.isEmpty || fence.contains(bundle),
                  fine(Safety.checkOpen(app: app.url.deletingPathExtension().lastPathComponent, bundle: bundle, alias: name, request: text)) else { return false }
            job.deciding = nil; supersede()
            guard let what = try await perform(.open(name), in: nil) else { return false }
            did.append(what); expect = expected(.open(name)); justOpened = true; await follow()
            return true
        }
        /// "Go to Downloads" in Finder, or "the Downloads folder" anywhere. Elsewhere the name alone may be a page or a tab of that app.
        func folder(_ name: String) async throws -> Bool {
            let finder = "com.apple.finder", front = Front.current()?.bundle
            guard front == finder || name.lowercased().hasSuffix(" folder"), let place = apps.find(name), place.exact, place.url.pathExtension != "app", fence.isEmpty || fence.contains(finder) else { return false }
            job.deciding = nil; supersede()
            guard let what = try await perform(.open(name), in: nil) else { return false }
            did.append(what); shot = nil; expect = { _ in false }; await follow()
            return true
        }
        func click(_ name: String, bare: Bool, rows: Bool = false) async throws -> Bool {
            let now: Shot, i: Int
            if did.isEmpty {
                // Words alone in a longer order are a part of something else.
                if bare, parts.count > 1 { return false }
                let s: Shot = if let shot { shot } else { try await look(early) }
                shot = s
                guard s.complete, let n = Quick.control(name, bare: bare, rows: rows, in: s.targets) else { return false }
                (now, i) = (s, n)
            } else {
                // The step before changed the screen, so the name must show up on the new one and stay.
                guard !bare, let s = shot == nil ? try await look() : shot, let hit = try await byName(name, typing: false, in: s, moved: true, pressed: nil, expect: expect).hit,
                      Quick.control(name, bare: false, rows: rows, in: hit.0.targets) == hit.1 else { return false }
                (now, i) = hit
            }
            guard fine(Safety.check(.click(i + 1), target: now.targets[i], focus: nil, bundle: now.bundle)) else { return false }
            job.deciding = nil; supersede()
            guard let what = try await perform(.click(i + 1), in: now) else { return false }
            did.append(what); shot = now; expect = { _ in false }
            return true
        }
        for part in parts {
            let ok: Bool
            do {
                // "Open Safari and open a new tab": the later parts may be plain commands too.
                var steps = parts.count > 1 ? Router.plain(part, bundle: Front.current()?.bundle ?? "", opened: justOpened) : nil
                if steps == nil, parts.count > 1, !did.isEmpty, let s = await siteSearch(part, Front.current()) { steps = [s] }
                if let steps {
                    job.deciding = nil; supersede()
                    for s in steps { if let what = try await perform(s, in: nil) { did.append(what) } }
                    shot = nil; expect = { _ in false }; justOpened = false
                    continue
                }
                justOpened = false
                switch Quick.goal(part) {
                case .app(let name)?, .control(let name)?: if try await folder(name) { continue }
                default: break
                }
                switch Quick.goal(part) {
                case .app(let name)?: if try await open(name) { ok = true } else { ok = try await click(name, bare: false) }
                case .control(let name)?: if try await click(name, bare: false) { ok = true } else { ok = try await open(name) }
                case .only(let name, let bare)?: ok = try await click(name, bare: bare, rows: !bare)
                case nil where Seek.goal(part) != nil && canSeek(part):
                    guard let goal = Seek.goal(part) else { ok = false; break }
                    let found = try await seek(goal)
                    // Without it the rest, such as "play it", means nothing.
                    guard let found else { return (did, true, shot) }
                    did.append(found); shot = nil; expect = { _ in false }; ok = true
                case nil: ok = false
                }
            } catch is Miss { return (did, false, shot) }
            if !ok { return (did, false, shot) }
        }
        return (did, true, shot)
    }

    /// Watches the page go by for "scroll until you find ...". Made when such an order is first heard.
    private func readySeeker() {
        guard seeker == nil, ai.hasSmall else { return }
        seeker = ai.small(Seek.model, folder: Self.folder, rules: Seek.rules, effort: "low"); seeker?.warm()
    }
    /// The owner is saying such an order, so no plan of the big model is needed for it.
    private func seeks(_ text: String) -> Bool {
        guard ai.hasSmall, Quick.parts(text).contains(where: { Seek.goal($0) != nil }) else { return false }
        readySeeker()
        return true
    }
    /// Other AIs find it by its words only, so with one word it stays with their own plan.
    private func canSeek(_ part: String) -> Bool {
        if ai.hasSmall { return true }
        guard let g = Seek.goal(part) else { return false }
        return Seek.literal(g, in: [Target(role: "link", label: g.what)]) != nil
    }

    /// Scrolls until what the owner looks for shows. Returns what was done, or nil when it never came. It only scrolls: nothing on the page is pressed.
    private func seek(_ goal: Seek.Goal) async throws -> String? {
        job.deciding = nil; supersede(); mark.lane = "seek"
        readySeeker()
        show("Looking for \(goal.what)")
        var seen = Set<String>(), stuck = 0
        func read() async throws -> (shot: Shot, items: [Target]) {
            let s = try await look()
            let labels = Set(s.targets.map { $0.label.searchKey })
            let texts = await words(s).filter { !labels.contains($0.searchKey) }.map { Target(role: "text", label: $0) }
            return (s, Seek.items(s.targets + texts, new: &seen))
        }
        var (shot, items) = try await read()
        // A page that was just opened fills a moment later.
        for _ in 0..<16 where items.count < 8 { try await sleepMS(250); let more = try await read(); shot = more.shot; items += more.items }
        for _ in 0..<Seek.most {
            try Task.checkCancellation()
            mark.rounds += 1
            var hit = Seek.literal(goal, in: items)
            if hit == nil, !items.isEmpty, let seeker {
                let from = ContinuousClock.now
                for try await line in Step.pieces(seeker.lines(for: Seek.turn(goal, app: shot.app, items: items))) where !line.trimmed.isEmpty { hit = Seek.hit(line, in: items); break }
                if mark.brain == nil { mark.brain = from.duration(to: .now).ms }
                seeker.forget()
            }
            try Task.checkCancellation()
            if let hit {
                let name = Prompt.quote(items[hit].label, 80)
                show("Found \(name)"); mark.said = true
                mark.did.append("found \(name)")
                return "scrolled until \(items[hit].role) \(name) showed, which is what the owner looks for (\(Prompt.quote(goal.what, 80)))"
            }
            // Most of a window at a time, so nothing is jumped over.
            let height = shot.window.isInfinite ? 700 : shot.window.height
            let lines = max(6, Int(height * 0.7 / 40))
            guard let did = try await perform(.scroll(goal.down ? lines : -lines), in: nil) else { throw DiveError("Another app came to the front, so I stopped scrolling.") }
            // Long pages load more when their end shows.
            if did.contains("did not move") { stuck += 1; if stuck >= 3 { break }; try await sleepMS(700) } else { stuck = 0 }
            let before = shot
            (shot, items) = try await read()
            for _ in 0..<4 where items.isEmpty || Self.same(before, shot) { try await sleepMS(150); let more = try await read(); shot = more.shot; items += more.items; if stuck > 0 { break } }
        }
        let text = stuck >= 3 ? "I scrolled to the \(goal.down ? "end" : "top") and did not see \(goal.what)." : "I scrolled a long way and did not see \(goal.what)."
        show(text); tell(text); mark.said = true
        return nil
    }

    private static func center() -> Front? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui").first.map { Front(pid: $0.processIdentifier, name: "Notification Center", bundle: "com.apple.notificationcenterui") }
    }

    /// Scrolls to the end, or slowly until the owner stops it or the page ends.
    private func glide(_ down: Bool, _ toEnd: Bool, _ front: Front, _ window: CGRect) async throws -> String {
        try same(front)
        try Input.aim(window)
        mark.acted(since: job.released)
        var before = await screen.layout(front), still = 0
        if toEnd {
            for turn in 0..<60 {
                try same(front)
                // One leap reaches the end of most pages. Some lists only follow a wheel, so every other turn is one.
                if turn % 2 == 0 { try Input.nudge(down ? 40_000 : -40_000) } else { try await Input.scroll(down ? 60 : -60, in: window) }
                try await sleepMS(150)
                let now = await screen.layout(front)
                still = now == before ? still + 1 : 0
                before = now
                if still >= 3 { return "scrolled to the \(down ? "end" : "top")" }
            }
            return "scrolled a long way, and the page still goes on"
        }
        pace = 90
        defer { pace = nil }
        show("Scrolling. Say faster, slower or stop.")
        let end = ContinuousClock.now + .seconds(900)
        var due = 0.0, checked = ContinuousClock.now, last = ContinuousClock.now
        while .now < end {
            try await sleepMS(16)
            if wanting > 0 {
                // Slow scrolling can take many minutes. The others must not wait for that.
                dropHands(); try await sleepMS(30); try await takeHands()
                if lastHands != job.id { try await bring(job.home ?? front); try Input.aim(window) }
                last = .now
            }
            try Task.checkCancellation(); try same(front)
            due += (pace ?? 90) * last.duration(to: .now).ms / 1000; last = .now
            let whole = Int(due)
            if whole > 0 { try Input.nudge(down ? whole : -whole); due -= Double(whole) }
            if checked.duration(to: .now) > .seconds(1.5) {
                checked = .now
                let now = await screen.layout(front)
                still = now == before ? still + 1 : 0
                before = now
                if still >= 3 { show("That is the end."); return "scrolled to the end" }
            }
        }
        return "scrolled for 15 minutes"
    }

    /// Brings the opened app back, unless the owner touched the Mac since.
    private func reclaim() async throws {
        guard let o = opened, o.touches == touches, o.at.duration(to: .now) < .seconds(8), let now = current(), now.bundle != o.bundle, lastHands == job.id, hands == nil else { return }
        try await takeHands(); defer { dropHands() }
        reclaimed += 1
        try await apps.open(o.url)
    }

    /// With "Look at pictures" on, the AI sees the front window with every turn. Without that it knew only the names of controls, asked for a
    /// picture in none of 171 requests on the owner's Mac (2026-12-28), and missed what anyone could see. Not for a local AI: few can see, and it is slow.
    private var watches: Bool {
        guard #available(macOS 14, *) else { return false }
        return pictures && ai.kind != .local && blind != ai && Look.allowed
    }

    private func glance(_ shot: Shot) async -> Seen? {
        guard watches, !shot.window.isInfinite, shot.pid != Self.center()?.pid else { return nil }
        final class Box { var picture: Glimpse?, done = false }
        let box = Box(), windows = Look.windows()
        let work = Task { box.picture = try? await Look.take(shot.pid, shot.window, whole: false); box.done = true }
        // A picture helps, but no request waits long for one.
        for _ in 0..<70 where !box.done { try? await Task.sleep(nanoseconds: 10_000_000) }
        if !box.done { work.cancel() }
        return box.picture.map { Seen(picture: $0, windows: windows) }
    }

    /// The window list, when the words are about where things are.
    private func places(_ words: String) -> [Place]? {
        guard Place.asked(words) else { return nil }
        return Look.windows()
    }

    private func look(_ early: Task<Shot?, Never>? = nil) async throws -> Shot {
        // Without Accessibility every list is empty, and the AI plans blind: it searches or gives up instead of clicking.
        guard AXIsProcessTrusted() else { throw DiveError("I cannot read the screen. Turn on OpenGlide in System Settings, Privacy & Security, Accessibility") }
        // Dive's own window may still be closing.
        for _ in 0..<25 where await here() == nil { try await sleepMS(20) }
        if panel == nil, request.lowercased().contains("notification"), let nc = Self.center(), await screen.parts(nc.pid) > 0 { panel = nc; under = Front.current()?.pid }
        if let p = panel {
            if await screen.parts(p.pid) > 0, let shot = await screen.scan(p) { mark.scan = shot.ms; return shot }
            panel = nil
        }
        try await reclaim()
        guard let front = await here() else { throw DiveError("No app in front.") }
        if let shot = await early?.value, shot.pid == front.pid, shot.hasPage || awake.contains(front.pid) { mark.scan = shot.ms; return shot }
        var found = await screen.scan(front)
        // A window that is still loading lists only its menu bar. Planning from that ends the request too early.
        if !awake.contains(front.pid), found?.hasPage != true || Screen.isBrowser(front.bundle) {
            await screen.prepare(front.pid, front.bundle)
            let fresh = NSRunningApplication(processIdentifier: front.pid)?.launchDate.map { -$0.timeIntervalSinceNow < 15 } ?? false
            for n in 0..<(fresh ? 40 : 15) where found?.hasPage != true {
                // This switch is for browser-based apps. On Apple's own apps it made Stage Manager bring the previous app back.
                if n == 5, !front.bundle.hasPrefix("com.apple.") { await screen.prepare(front.pid, front.bundle, force: true) }
                try await sleepMS(200); found = await screen.scan(front)
            }
            awake.insert(front.pid)
            try await reclaim()
        }
        let shot = found ?? Shot(pid: front.pid, app: front.name, bundle: front.bundle, window: .infinite, items: [], complete: false, ms: 0)
        mark.scan = shot.ms
        return shot
    }

    /// After an action, wait until two reads agree. `early` gets the first read that shows a change, see `Settle`.
    private func settled(after before: Shot, early: ((Shot) -> Void)? = nil) async throws -> Shot {
        let began = ContinuousClock.now
        defer { mark.settle += began.duration(to: .now).ms; mark.settles += 1 }
        return try await Settle.wait(readMS: before.ms, look: { try await look() }, same: Self.same, changed: { !$0.items.isEmpty && $0.hasPage && !Self.same(before, $0) },
                                     sleep: { try await sleepMS($0) }, now: { began.duration(to: .now).ms }, early: early)
    }
    private nonisolated static func same(_ a: Shot, _ b: Shot) -> Bool { a.pid == b.pid && a.targets == b.targets && !b.items.isEmpty }

    /// A control named ahead of a screen change, on the screen as it is now. It must show in two reads in a row at the same place,
    /// so a window that is still opening is not clicked half way. A screen that stopped changing without it ends the search.
    /// `expect` says which other app the last step meant to bring to the front. Any other app in front means a new look.
    /// With two or more matches it never guesses: it returns `several` as soon as the new screen is still, with that screen, so the AI picks at once.
    private func byName(_ name: String, typing: Bool, in shot: Shot, moved: Bool, pressed: String?, expect: (String) -> Bool) async throws -> (hit: (Shot, Int)?, several: Shot?) {
        if !moved { return (Step.find(name, in: shot.targets, typing: typing, rows: rows(shot)).map { (shot, $0) }, Step.several(name, in: shot.targets, typing: typing, rows: rows(shot)) ? shot : nil) }
        // One key of a keypad after another: nothing is going to change, so the next one goes at once.
        if !typing, let pressed, Step.enters(pressed), Step.enters(name), Step.keypad(shot.targets) {
            let now = try await look()
            if now.pid == shot.pid, Step.keypad(now.targets), let i = Step.find(name, in: now.targets, typing: false, rows: rows(now)), now.targets[i].label.lowercased() == name.lowercased(),
               Safety.check(.click(i + 1), target: now.targets[i], focus: nil, bundle: now.bundle) == .allow { return ((now, i), nil) }
        }
        // The old screen had a control of that name too, so until the screen changes, a match may be the old one.
        let old = Step.find(name, in: shot.targets, typing: typing, rows: rows(shot)) != nil
        let began = ContinuousClock.now
        var last: Target?, before = shot.targets, first = true
        while began.duration(to: .now) < .milliseconds(900) {
            try await sleepMS(first ? 100 : 60); first = false
            let now = try await look()
            if !Step.sameApp(was: shot.pid, now: now.pid, expected: expect(now.bundle)) { return (nil, nil) }
            if let i = Step.find(name, in: now.targets, typing: typing, rows: rows(now)) {
                let t = now.targets[i], changed = now.pid != shot.pid || now.targets != shot.targets
                // A keypad never changes. Its keys count after 250 ms, but never typing, and never a click that sends, pays or deletes.
                let fresh = Step.fresh(old: old, changed: changed, typing: typing, waited: began.duration(to: .now) >= .milliseconds(250),
                                       harmless: Safety.check(.click(i + 1), target: t, focus: nil, bundle: now.bundle) == .allow)
                if last == t, fresh { return ((now, i), nil) }
                last = t
            } else {
                let several = Step.several(name, in: now.targets, typing: typing, rows: rows(now))
                if Step.stopLooking(several: several, still: before == now.targets, changed: now.pid != shot.pid || now.targets != shot.targets,
                                    waited: began.duration(to: .now) > .milliseconds(450)) { return (nil, several ? now : nil) }
                last = nil
            }
            before = now.targets
        }
        return (nil, nil)
    }

    /// Whether a click on a row did anything the owner can see. Ends at the first sign of it, and gives up after 700 ms.
    private func reacted(_ row: Target, in before: Shot) async throws -> Bool {
        let began = ContinuousClock.now
        while true {
            let now = try await look()
            if now.pid != before.pid || Step.reacted(row, before: before.targets, now: now.targets) { return true }
            if began.duration(to: .now) > .milliseconds(700) { return false }
            try await sleepMS(60)
        }
    }

    /// Which row each control sits in. Empty when the owner asked to select something: then the row itself is meant, never the link in it.
    private func rows(_ shot: Shot) -> [Int?] { Step.selects(request) ? [] : shot.rows }

    /// The search words this request already sent to the app in front.
    private func searched(in bundle: String) -> [String] { job.searched.filter { $0.app(bundle) }.map(\.words) }

    /// The app a step that opens something is meant to bring to the front.
    private func expected(_ step: Step) -> (String) -> Bool {
        switch step {
        case .open: let b = opened?.bundle; return { $0 == b }
        case .web(let site, let query):
            guard let url = Sites.url(site, query) else { return { _ in false } }
            let own = apps.opener(url, in: nil).flatMap { Bundle(url: $0)?.bundleIdentifier }
            let web = url.scheme == "https"
            return { $0 == own || (web && (Screen.isBrowser($0) || $0 == "com.apple.Safari")) }
        default: return { _ in false }
        }
    }

    private func plan(_ request: String, _ first: Shot, did: [String] = [], guess: Guess? = nil, pointing: String = "") async throws {
        mark.lane = ai.kind.rawValue
        if pictures, !testing, !toldBlind, !Look.allowed {
            toldBlind = true; CGRequestScreenCaptureAccess()
            tell("I can't see your screen yet. Allow OpenGlide under Screen & System Audio Recording, then reopen it")
        }
        let named = job.direct
        if job.counsel == nil, job.owner == nil, Advice.needed(request) { job.counsel = counsel(on: request, first) }
        var history = did { didSet { trail = history } }
        trail = did
        var shot = first, text: [String] = [], brain = guess?.brain ?? job.brain ?? fast, ready = guess, pointing = pointing, lastMiss: String?, finished = false
        var written: [String] = [], before: [String] = [], listed: [Target] = [], repeats = 0, slips = 0
        var wordsOnly = false, checkedAt = 0, modest = false
        let question = talk.last.flatMap { $0.at.duration(to: .now).ms < Several.recent * 1000 ? $0.done.answer : nil }
        // Never for messages: a second look could send one twice.
        let several = Several.meant(saidAll, question: question) && !Safety.askedToSend(saidAll)
        var windows = guess == nil ? places(job.earlier + " " + request) : nil
        job.places = guess?.places ?? []; job.picture = guess?.seen?.picture; job.seen = guess?.seen?.windows ?? []; job.looks = 0
        // The quick AI takes things away as it does the rest: the stronger one took 3.7 s to begin (2026-12-31). While it works, the stronger one gets ready
        // and then looks whether anything is left, which costs the owner no waiting.
        let careful = weak && job.owner == nil && Several.removes(saidAll, question: question)
        if careful { mark.careful = true; if several { strong.warm() } }
        if let route = guess?.route {
            let j = job
            func take(_ s: Seen?) { j.picture = s?.picture; j.seen = s?.windows ?? [] }
            route.use = take; take(route.seen)
        }
        if let p = job.picture { mark.pictures += 1; mark.pixels += p.width * p.height }
        // Without a picture the AI at least reads the text on the first screen.
        var glimpsed = false
        // The next turn, started while the screen was still settling. It runs only if its words match the turn the settled screen gives.
        var next: (turn: String, shot: Shot, brain: Brain, lines: AsyncThrowingStream<String, Error>, sent: ContinuousClock.Instant, advice: String?, seen: Task<Seen?, Never>, reflex: Reflex.Outcome?)?
        var budget = NextTurn(allowed: ai.earlyTurns)
        /// The turn without its picture, see `Prompt.add`.
        func ask(for shot: Shot, advice: String?) -> String {
            Prompt.turn(app: shot.app, targets: shot.targets, request: request, history: Prompt.recent(history), openMic: handsFree && !named, text: text, pointing: pointing, talk: recent, others: job.owner != nil ? [] : lines(others.filter { o in !job.after.contains { $0 === o } }),
                        windows: windows, screens: windows == nil ? [] : Look.screens(), pictures: pictures && job.looks < Glimpse.most, names: known, advice: advice)
        }
        let began = ContinuousClock.now, awakeFor = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Working on a request")
        defer {
            ProcessInfo.processInfo.endActivity(awakeFor)
            [fast, spare, strong, extra, relief, nerve, nerve2].forEach { $0?.forget() }
        }
        rounds: for _ in 0..<60 {
            // The same plan on the same screen again means it is stuck.
            if !written.isEmpty { repeats = written == before && shot.targets == listed ? repeats + 1 : 0; before = written; listed = shot.targets; written = [] }
            if repeats >= 2 {
                guard brain !== strong else { throw DiveError(lastMiss ?? "I was not getting any further, so I stopped.") }
                brain = strong; mark.lane = ai.kind.rawValue + "-strong"; repeats = 0
                history.append("stuck: the same steps changed nothing, so find another way"); show("Trying another way")
            }
            if began.duration(to: .now) > .seconds(1200) { throw DiveError("That took over 20 minutes, so I stopped.") }
            // Thoughts that came after the next turn was started early wait one round, else that turn would be lost.
            let advice = next != nil ? next?.advice : job.counsel?.text
            var turn = ask(for: shot, advice: advice)
            let points = !pointing.isEmpty
            if advice != nil, ready == nil { mark.advised += 1 }
            pointing = ""
            if let windows { job.places = windows }
            // A local AI answers one at a time, so another screen it is still reading would only be in the way.
            if let p = primed, !Prompt.sameScreen(p, turn) { unprime() }
            primed = nil
            let sent = ContinuousClock.now
            var begun: AsyncThrowingStream<String, Error>?
            budget.round()
            if let early = next {
                if early.turn == turn, early.brain === brain, job.picture == nil, Self.same(early.shot, shot) {
                    if let s = await early.seen.value { job.picture = s.picture; job.seen = s.windows; mark.pictures += 1; mark.pixels += s.picture.width * s.picture.height }
                    begun = early.lines; if let o = early.reflex { mark.reflexes.append(o) }; budget.took(); mark.lead += early.sent.duration(to: sent).ms
                } else {
                    budget.drop()
                    // That session may still be writing the dropped answer, so a free one takes this turn.
                    if early.brain === brain { brain = lease(not: brain); job.brain = brain }
                }
                next = nil; mark.nextUsed = budget.used; mark.nextDropped = budget.dropped
            }
            if ready == nil, begun == nil {
                if job.picture == nil, job.looks < Glimpse.most {
                    let start = ContinuousClock.now
                    if let s = await glance(shot) { job.picture = s.picture; job.seen = s.windows; mark.pictures += 1; mark.pixels += s.picture.width * s.picture.height }
                    if watches { mark.glance += start.duration(to: .now).ms }
                    try Task.checkCancellation()
                }
                if job.picture == nil, !glimpsed, text.isEmpty {
                    text = await words(shot); turn = ask(for: shot, advice: advice); text = []
                }
            }
            glimpsed = true
            let picture = pictures ? job.picture : nil
            // A session can still be writing an early plan that came to nothing. Another one starts at once.
            if ready == nil, begun == nil, brain !== strong, !guessAlways, !brain.idle { let b = lease(not: brain); if b.idle { brain = b; job.brain = b; mark.moved += 1 } }
            var other: Brain?, otherLeads = false
            let sentence = Prompt.add(picture, to: turn), asked = brain
            var answer = ready?.lines ?? begun ?? brain.lines(for: sentence, picture: picture)
            // Only on the owner's Claude plan, which has more warm sessions of the same model. An early plan can hang as well, and its time counts from when it was asked.
            if begun == nil, ai.hasSmall, brain !== strong || careful, ready == nil || (ready?.route == nil && !guessAlways) {
                answer = Hedge.race(answer, after: brain === strong ? 4 : slow ? 0.3 : Hedge.rest(since: ready.map { $0.sent.duration(to: sent).ms / 1000 } ?? 0), second: { [weak self] in
                    guard let self else { return nil }
                // Codex answers several at once, each in a conversation of its own.
                if self.ai.kind == .chatgpt { other = asked; self.mark.hedges += 1; return asked.lines(for: sentence, picture: picture) }
                if (PlanUse.claude.fullest()?.percent ?? 0) >= 100, let b = self.backup {
                    other = b; self.mark.hedges += 1
                    return b.lines(for: sentence, picture: picture)
                }
                // When a model hangs, its other sessions mostly hang too, so a different model is asked.
                let b = self.relief.flatMap { $0 !== asked && $0.idle ? $0 : nil } ?? self.lease(not: asked)
                guard b !== asked else { return nil }
                    other = b; self.mark.hedges += 1
                    return b.lines(for: sentence, picture: picture)
                }, refused: { [weak self] in
                    guard let self, let b = self.backup else { return nil }
                    other = b; self.mark.hedges += 1; self.show("Claude refused, asking \(self.usesGPT ? "GPT" : "Gemini")")
                    return b.lines(for: sentence, picture: picture)
                }, won: { otherLeads = $0 })
            }
            if ready == nil, begun == nil, brain !== strong, !points, windows == nil, text.isEmpty, jobs.count == 1, job.owner == nil, slips == 0, let r = reflexed(answer, request, shot, Prompt.recent(history)) {
                answer = r.0; mark.reflexes.append(r.1)
            }
            let lines = Step.pieces(answer)
            if let o = ready?.reflex { mark.reflexes.append(o) }
            if ready != nil { mark.guessed = true; ready = nil }
            mark.rounds += 1
            var reading = false, seeing: Bool?, listing = false, again = false, ended = false, started = false, led = false
            // What the AI saw this turn, and whether a step may have changed the screen since the last scan.
            let given = shot.targets
            var moved = false, rescanned = false, expect: (String) -> Bool = { _ in false }
            // The last click of this turn, when it went to a row with nothing in it that opens it.
            var selected: Target?
            /// The label of the control the last step clicked.
            var pressed: String?
            do { for try await line in lines {
                try Task.checkCancellation()
                // The stream must still drain after the plan ends, whatever else it says.
                if again || ended || line.trimmed.isEmpty || line.trimmed.hasPrefix("```") { continue }
                if testing { planned.append(line) }
                written.append(line)
                if mark.brain == nil { mark.brain = sent.duration(to: .now).ms }
                if !led { led = true; mark.led.append(called(otherLeads ? other ?? brain : brain)) }
                // The session that hung may still be writing, so the rest of the request goes on in the other one.
                if otherLeads, let b = other { otherLeads = false; brain = b; job.brain = b; mark.hedgeWins += 1; mark.hung = asked; if b === backup { mark.backed = true }; if b === relief { mark.relieved += 1; slowUntil = .now + .seconds(90) } }
                // Words before the first step are never run. After it, an unreadable line stops everything.
                if Step.parse(line) == nil { unread = testing ? String(line.prefix(60)) : ""; if !started { continue } }
                started = true
                switch Step.parse(line) {
                case .take?: break
                // Nothing to do: it was not a request, so what ran before goes on.
                case .done? where mark.steps == 0 && !mark.said: job.deciding = nil
                case nil: job.deciding = nil
                default: job.deciding = nil; supersede()
                }
                guard var step = Step.parse(line) else {
                    slips += 1
                    if slips > 3 { throw DiveError("I got a plan I could not read, so I stopped.") }
                    history.append("stopped: a line was not a step"); again = true
                    continue
                }
                // A control the plan expects after the screen changes is found by its name. If it is not there, the AI looks again.
                if let name = Step.later(line) {
                    let typing: Bool = if case .type = step { true } else { false }
                    let search = try await byName(name, typing: typing, in: shot, moved: moved, pressed: pressed, expect: expect)
                    if let now = search.several {
                        // This screen is new and still, so the next turn needs no second wait.
                        shot = now; moved = false; again = true
                        history.append("more than one control is named \(Prompt.quote(name, 40)), so click the right one by its number")
                        continue
                    }
                    guard let (now, i) = search.hit else {
                        history.append("failed: nothing named \(Prompt.quote(name, 40)) is on screen now, so look again"); again = true
                        continue
                    }
                    shot = now; rescanned = true; moved = false; expect = { _ in false }
                    step = if case .type(_, let text) = step { .type(i + 1, text) } else { .click(i + 1) }
                } else if rescanned {
                    // Numbers from this turn's list hold only where the new screen still has the same control.
                    let n: Int? = switch step { case .click(let n): n; case .type(let n?, _): n; default: nil }
                    if let n, !(given.indices.contains(n - 1) && shot.targets.indices.contains(n - 1) && given[n - 1].role == shot.targets[n - 1].role && given[n - 1].label == shot.targets[n - 1].label) {
                        again = true
                        continue
                    }
                }
                // Planned without seeing the filled message: send only when the owner asked to send.
                // A voice request counts only the owner's own words.
                let askedToSend = job.owner.map(Safety.askedToSend) ?? (Safety.askedToSend(request) || Safety.askedToSend(job.earlier))
                if rescanned, !askedToSend {
                    let sends: Bool = switch step {
                    case .click(let n): shot.targets.indices.contains(n - 1) && Safety.sends(shot.targets[n - 1])
                    case .key(["return"]): await screen.focus(shot.pid).map(Safety.body) ?? false
                    default: false
                    }
                    if sends { history.append("stopped before sending: the owner did not ask to send, so it stays a draft"); ended = true; continue }
                }
                if case .click(let n) = step, shot.targets.indices.contains(n - 1), !Step.names(line, shot.targets[n - 1], among: shot.targets) {
                    mark.mismatched += 1
                    history.append("stopped: control \(n) did not have the name you gave")
                    again = true
                    continue
                }
                // The words are already searched, and the results may still be loading: look first. A second try replaces the words, see act().
                if case .type(let n, let words) = step, !job.retyped, !job.searched.isEmpty {
                    let field: Target? = if let n { shot.targets.indices.contains(n - 1) ? shot.targets[n - 1] : nil } else { await screen.focus(shot.pid) }
                    if Step.retypes(step, into: field, searched: searched(in: shot.bundle)) {
                        job.retyped = true
                        history.append("skipped typing \(Prompt.quote(words, 40)): it is already searched and in the search field. The results may still be loading, so click the result by its name")
                        again = true
                        continue
                    }
                }
                switch step {
                case .done:
                    // Links and buttons open things. A row may only be selected by the click, so "open" is not done until the screen shows it.
                    if let row = selected, Step.opens(request), try await !reacted(row, in: shot) {
                        if job.doubted { throw DiveError("I clicked “\(row.label.prefix(40))”, but nothing opened.") }
                        job.doubted = true; again = true
                        history.append("the click on row \(Prompt.quote(row.label, 40)) changed nothing: it may only be selected. If it is open already, write done. Else open it another way, such as a link of that name or key return")
                    } else if several, mark.checks < Several.most, mark.steps > checkedAt, history.contains(where: { $0.hasPrefix("clicked") || $0.hasPrefix("pressed") }) {
                        // Something changed since the last look, so this done is only a claim.
                        mark.checks += 1; checkedAt = mark.steps; again = true; moved = true
                        history.append(Several.note); show("Checking that nothing is left")
                        if careful, brain !== strong { brain = strong; mark.lane = ai.kind.rawValue + "-strong" }
                    } else { ended = true }
                case .look: again = true
                case .take where job.owner != nil:
                    // Only the owner can change their other requests, never a voice model.
                    history.append("failed: a voice request cannot take over another request")
                    job.deciding = nil; again = true
                case .take(let n):
                    // Only before this request has done anything itself.
                    if mark.steps == 0, let old = jobs.first(where: { $0.id == n && $0 !== job }) { history.append(take(old)); if testing { seenKeys.append("#\(job.id) took #\(n)") } } else { history.append("failed: request #\(n) is not running any more, so use back \(n) if it is about that") }
                    job.deciding = nil; again = true
                case .read: again = true; reading = true; mark.read = true
                case .windows: again = true; listing = true
                case .see(let whole): again = true; seeing = whole
                case .hard:
                    if brain === strong {
                        // The stronger AI is only being modest.
                        guard careful, !modest else { throw DiveError("That one is too hard for now.") }
                        modest = true; again = true; history.append("note: \"you are the stronger AI already, so give the steps\"")
                        continue
                    }
                    brain = strong; mark.lane = ai.kind.rawValue + "-strong"; again = true; show("Thinking harder")
                case .note(let words): history.append("note: \(Prompt.quote(words, 600))")
                case .say(let words):
                    Chinese.shared.keep(words); show(words); tell(words); mark.said = true
                    if speaker.settings.when.speaks(handsFree: handsFree) { speaker.say(words, language: language.id) }
                default:
                    // Opening something does not use the control list, so a change of app must not skip it.
                    let free: Bool = switch step { case .open, .web, .notifications, .back, .window: true; default: false }
                    if case .click(let n) = step, shot.targets.indices.contains(n - 1) { pressed = shot.targets[n - 1].label } else { pressed = nil }
                    do {
                        moved = true
                        // The picture shows the screen before this step.
                        if case .point = step {} else { job.picture = nil }
                        selected = if case .click(let n) = step, shot.targets.indices.contains(n - 1), shot.targets[n - 1].role == "row",
                                      Step.opener(n - 1, in: shot.targets, rows: rows(shot)) == nil { shot.targets[n - 1] } else { nil }
                        if let did = try await perform(step, in: free ? nil : shot) { history.append(did) } else { again = true }
                        if free { expect = expected(step) }
                        if testing, again { seenKeys.append("#\(job.id) round \(mark.rounds): moved before \(line.prefix(30))") }
                        if mark.rounds > 3 { show("Step \(mark.steps): \(request.prefix(60))") }
                    } catch let miss as Miss {
                        // One blocked step is not the end: tell the AI and let it find another way.
                        history.append("failed, try another way: \(miss.text)"); lastMiss = miss.text
                        if testing { seenKeys.append("#\(job.id) round \(mark.rounds): \(miss.text) before \(line.prefix(30))") }
                        again = true
                    }
                }
            }
            } catch let e as BrainError {
                // Every step so far is in the history, so a new turn can go on from here.
                slips += 1
                if slips > 2 { throw e }
                // Some models cannot take pictures. Go on without one.
                if picture != nil { job.looks = Glimpse.most; if ai.kind == .api { blind = ai }; history.append("failed: \(e.localizedDescription) Go on without pictures") }
                again = true; started = true
            }
            // A stopped run ends the stream early. That is not a bad plan.
            try Task.checkCancellation()
            // A reply of words with no step gets one more turn. A fast model sometimes answers in a sentence.
            if !started, !written.isEmpty, !wordsOnly {
                wordsOnly = true
                history.append("stopped: the reply had words but no step. Write only step lines; give an answer as say \"...\" then done")
                continue rounds
            }
            if !started { throw DiveError("I got a plan I could not read, so I stopped.") }
            if !again, !ended {
                slips += 1
                if slips > 3 { throw DiveError("The plan broke off part way, so I stopped. Check the screen.") }
                again = true
            }
            if !again { finished = true; break rounds }
            // Nothing was done since the last scan, so one read is enough.
            if moved {
                // Plain rounds only. Anything that adds to the next turn after this wait would make an early one wrong.
                let plain = !reading && seeing == nil && !listing && windows == nil && panel == nil && slips == 0 && brain !== strong && budget.ready
                let free = plain && (fast === spare || lease(not: brain) !== brain)
                shot = try await settled(after: shot, early: free ? { read in
                    let advice = self.job.counsel?.text, turn = ask(for: read, advice: advice), session = brain
                    let seen = Task { await self.glance(read) }
                    var lines = !self.watches ? session.lines(for: turn) : AsyncThrowingStream { out in
                        let work = Task {
                            let picture = await seen.value?.picture
                            do {
                                try Task.checkCancellation()
                                for try await line in session.lines(for: Prompt.add(picture, to: turn), picture: picture) { out.yield(line) }
                                out.finish()
                            } catch { out.finish(throwing: error) }
                        }
                        out.onTermination = { _ in work.cancel() }
                    }
                    // The small AI gets this screen just as early.
                    var outcome: Reflex.Outcome?
                    if text.isEmpty, self.jobs.count == 1, self.job.owner == nil, let r = self.reflexed(lines, request, read, Prompt.recent(history)) { (lines, outcome) = r }
                    next = (turn, read, session, lines, .now, advice, seen, outcome)
                } : nil)
            } else { shot = try await look() }
            if reading { for line in await words(shot) where !text.contains(line) { text.append(line) } }
            job.picture = nil
            if let whole = seeing {
                do {
                    guard pictures else { throw Miss("pictures are switched off. The owner can switch on Look at pictures in the OpenGlide window") }
                    guard job.looks < Glimpse.most else { throw Miss("no more pictures for this request") }
                    job.looks += 1; show("Looking at the screen")
                    job.seen = Look.windows()
                    let picture = try await Look.take(shot.pid, shot.window, whole: whole && !testing)
                    job.picture = picture; mark.pictures += 1; mark.pixels += picture.width * picture.height
                } catch let miss as Miss { history.append("failed: \(miss.text)"); lastMiss = miss.text }
            }
            windows = listing || seeing == true || windows != nil ? Look.windows() : nil
            if testing { seenText = text + shot.targets.map(\.label) }
        }
        if !finished { throw DiveError(lastMiss ?? "I ran out of tries, so I stopped.") }
        // Silence looked like a fault. Say that the words were heard and left alone.
        if mark.steps == 0, !mark.said {
            mark.ignored = true
            show("Heard, not done: “\(request.prefix(60))”" + (handsFree && !job.phone ? ". Say “OpenGlide” first to make sure." : ""))
        }
        log()
    }

    /// The text of the window that was scanned, not of whatever is in front now.
    private func words(_ shot: Shot) async -> [String] {
        if let p = panel { return await screen.words(p) }
        if let h = job.home, h.pid == shot.pid { return await screen.words(h) }
        return await screen.words(shot.pid)
    }

    // MARK: acting

    private func gate(_ step: Step, _ target: Target?, _ focus: Target?, _ bundle: String, detail: String? = nil) async throws {
        // A click on Paste types whatever is on the clipboard, the same as the paste keys.
        if job.owner != nil, let target, VoiceGate.pastes(target) {
            throw DiveError("I did not click “\(target.label.prefix(40))” for a voice request. Say the text itself.")
        }
        let raw = Safety.check(step, target: target, focus: focus, bundle: bundle)
        var verdict = Safety.detailed(raw, detail)
        let app = job.home?.name ?? "this app"
        // For a voice request the owner sees what it typed, such as the recipient and the message, before it sends.
        if job.owner != nil, case .confirm(let ask) = verdict, !job.typed.isEmpty {
            // Every address and number it typed, in full, so none hides in a long message.
            let found = job.typed.flatMap(VoiceGate.addresses(in:))
            var more = " It typed: " + job.typed.suffix(3).map { Prompt.quote($0, 80) }.joined(separator: ", ")
            if !found.isEmpty { more += ". Addresses and numbers (\(found.count)): " + found.joined(separator: ", ") }
            verdict = .confirm(ask + more)
        }
        if said.waits(job.live, step, raw) { try await waitTalk() }
        if !asking, case .confirm = verdict, Safety.runsCode(bundle), !Safety.meantCode(app: app, bundle: bundle, start: job.start, request: saidAll) {
            throw DiveError("I did not type or click in \(app), because you did not name it. Say its name if you want that.")
        }
        let keep = Safety.keepsQuestion(step, target: target, focus: focus, words: job.owner.map { [$0] } ?? [request, job.earlier])
        try await settle(verdict, keep: keep)
    }

    private func settle(_ verdict: Verdict, keep: Bool = false) async throws {
        // Also in the mode that never asks: the owner may still say "no".
        if verdict != .allow { try await waitTalk() }
        // Voice requests always ask (`asking`); an unasked send keeps its question in Never ask (`keep`).
        switch verdict.inMode(asks: asking || keep) {
        case .allow: return
        case .deny(let why): throw DiveError(why)
        case .confirm(let ask):
            mark.asked = true
            let before = job.line
            show("Waiting for your yes")
            askedBy = job.id
            question = ask; hide?.cancel(); visible = true
            status = jobs.count > 1 ? "\(request.prefix(40)): \(tr(ask))" : ask
            let slow = job.phone
            let timer = Task { [weak self] in try? await sleepMS(slow ? 180_000 : 30_000); if !Task.isCancelled { self?.reply(false) } }
            let yes = await withCheckedContinuation { answer = $0 }
            timer.cancel()
            try Task.checkCancellation()
            show(before)
            defer { next() }
            guard yes else { throw DiveError("Not done. You did not confirm.") }
        }
    }

    /// Returns a short record of the step, or nil when the screen moved and it needs a new plan.
    /// Does one step, and keeps what came of it for the list on Home and the report.
    private func perform(_ step: Step, in shot: Shot?) async throws -> String? {
        let did = try await carryOut(step, in: shot)
        if let did, mark.did.count < 60 { mark.did.append(did) }
        return did
    }
    private func carryOut(_ step: Step, in shot: Shot?) async throws -> String? {
        try Task.checkCancellation()
        var opens = false, page: (url: URL, app: URL, fresh: Bool, window: Front?)?
        switch step {
        case .look, .read, .see, .windows, .note, .hard, .say, .done, .take: return nil
        case .mac(let dial):
            // It touches no window, so it needs neither the hands nor an app in front.
            let did = try await MacDial.turn(dial)
            mark.acted(since: job.released)
            return did
        case .open, .notifications, .back, .window: opens = true
        case .web(let site, let query): opens = true; page = try await door(site, query)
        case .click, .point, .type, .key, .scroll, .glide: break
        }
        // Anything else can move what the picture shows.
        if case .point = step {} else { job.picture = nil }
        guard let home = await here() else { throw DiveError("No app in front.") }
        // "Scroll down" is about what the owner sees now, also when another request is using that window.
        let glance: Bool = if case .scroll = step { shot == nil } else { false }
        if !opens, !glance, panel == nil, try await claim(home), shot != nil { return nil }
        // The list came from another window of this app.
        if !opens, jobs.count > 1, let a = shot?.win, let b = home.window, !(a == b) { return nil }
        try await takeHands()
        defer { dropHands() }
        if !opens {
            if lastHands != job.id { try await bring(home) }
            else if panel == nil, Front.current()?.pid != home.pid, shot != nil { return nil }
            let types = switch step { case .key, .type: true; default: false }
            if types || jobs.count > 1, panel == nil { try await keysGo(to: home) }
        } else if let w = page?.window { try await bring(w) }
        lastHands = job.id
        let old = page?.fresh == true ? await screen.focused(Front.current()?.pid ?? 0) : nil
        let did = try await act(step, in: shot, page)
        // Until its new window is there, the one in front still belongs to another request.
        if did != nil, page?.fresh == true, let app = Front.current() {
            for _ in 0..<100 { if let now = await screen.focused(app.pid), old == nil || !(now == old!), !taken(Front(pid: app.pid, name: "", bundle: "", window: now)) { break }; try await sleepMS(20) }
        }
        if did != nil, !glance {
            // A click can open a window a moment later. With others waiting, this is the last chance to see it as ours.
            if jobs.count > 1, !opens { try await sleepMS(60) }
            await follow()
        }
        // The page needs a moment. Others can use it.
        if page != nil { dropHands(); try await sleepMS(900); if lastHands == job.id, hands == nil { await follow() } }
        return did
    }

    /// Which app opens an address, and whether it needs a window of its own because another request is using that app.
    private func door(_ site: String, _ query: String) async throws -> (url: URL, app: URL, fresh: Bool, window: Front?)? {
        guard let url = Sites.url(site, query) else { return nil }
        let front = await here(), bundle = front?.bundle ?? ""
        guard let app = apps.opener(url, in: url.scheme == "https" && (Screen.isBrowser(bundle) || bundle == "com.apple.Safari") ? bundle : nil) else { throw DiveError("No app found for that address.") }
        let id = Bundle(url: app)?.bundleIdentifier ?? ""
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.processIdentifier else { return (url, app, false, nil) }
        var mine = front?.pid == pid ? front : Front(pid: pid, name: app.deletingPathExtension().lastPathComponent, bundle: id, window: job.windows[pid])
        if mine?.window == nil { mine?.window = await screen.focused(pid) }
        guard let mine else { return (url, app, false, nil) }
        let busy = jobs.contains { $0 !== job && $0.claim?.pid == pid }
        if busy, url.scheme == "https", Screen.isBrowser(id), !id.hasPrefix("company.thebrowser") {
            // Another request works in this browser. Use the window this one already has, or a new one.
            guard job.claim?.same(mine) == true else { return (url, app, true, nil) }
            return (url, app, false, mine)
        }
        _ = try await claim(busy ? Front(pid: pid, name: mine.name, bundle: id) : mine)
        return (url, app, false, nil)
    }

    private func act(_ step: Step, in shot: Shot?, _ page: (url: URL, app: URL, fresh: Bool, window: Front?)?) async throws -> String? {
        guard let front = current() ?? job.home else { throw DiveError("No app in front.") }
        // Every rule below looks at the control that gets the click, so the row is swapped for its opener first.
        var step = step
        if case .click(let n) = step, let shot, let i = Step.opener(n - 1, in: shot.targets, rows: rows(shot)) { step = .click(i + 1) }
        if !fence.isEmpty {
            switch step {
            case .back: break
            case .window(let n) where job.places.indices.contains(n - 1) && fence.contains(NSRunningApplication(processIdentifier: job.places[n - 1].pid)?.bundleIdentifier ?? ""): break
            case .open(let name) where apps.find(name).flatMap { Bundle(url: $0.url)?.bundleIdentifier }.map(fence.contains) == true: break
            case .click(let n) where shot?.targets.indices.contains(n - 1) == true && !shot!.targets[n - 1].isField && shot!.targets[n - 1].label.range(of: playing ? "(?i)lost|erase|remove|notify|delete|share|save|follow" : "(?i)\\bplay\\b|lost|erase|remove|notify|direction|delete|share", options: .regularExpression) != nil:
                throw DiveError("Test stopped: that button changes something.")
            default: guard fence.contains(front.bundle) else { throw DiveError("Test stopped: another app is in front.") }
            }
        }
        // Keys always go to the real front app, so they are never checked as if Notification Center would get them.
        if panel != nil {
            switch step {
            case .key(["escape"]): panel = nil; try Input.key(["escape"]); mark.acted(since: job.released); return "closed Notification Center"
            case .key, .type: throw Miss("Close Notification Center first with key escape.")
            default: break
            }
        }
        if let shot, shot.pid != front.pid { return nil }
        func item(_ n: Int) throws -> Item {
            guard let shot, shot.items.indices.contains(n - 1) else { throw Miss("That control is not on the list.") }
            return shot.items[n - 1]
        }
        switch step {
        case .click(let n):
            let it = try item(n)
            guard try await click(it, step, front) else { return nil }
            if testing { clicked.append("\(n) \(it.target.role) \(it.target.label.prefix(60))") }
            return "clicked \(it.target.role) \(Prompt.quote(it.target.label, 50))"
        case .point(let x, let y, let name):
            guard let picture = job.picture, let place = picture.place(x, y) else { throw Miss("That place needs a new picture. Use see first.") }
            job.picture = nil
            // The same window must still show at that place, where it was when the picture was taken.
            let seen = Place.top(place, job.seen)
            guard seen == Place.top(place, Look.windows()) else { throw Miss("The windows changed since the picture. Use see again.") }
            guard await screen.owner(place) == front.pid else { throw Miss("Another app covers that place. Bring its window to the front first.") }
            let under = await screen.under(place, pid: front.pid)?.item?.target
            try await gate(step, under, nil, front.bundle)
            try Task.checkCancellation(); try same(front)
            // The question may have taken a while.
            guard seen == Place.top(place, Look.windows()), await screen.owner(place) == front.pid,
                  await screen.under(place, pid: front.pid)?.item?.target.label == under?.label else { throw Miss("That place changed. Use see again.") }
            try Input.click(place)
            mark.acted(since: job.released)
            return "clicked \(Prompt.quote(name, 50)) in the picture"
        case .window(let n):
            guard job.places.indices.contains(n - 1) else { throw Miss("That window is not on the list. Use windows first.") }
            let place = job.places[n - 1]
            guard let app = NSRunningApplication(processIdentifier: place.pid), let win = await screen.window(place.pid, at: place.rect) else { throw Miss("I cannot tell which window that is. It moved, closed, or another window of the app has the same place. Use windows for a new list.") }
            let goal = Front(pid: place.pid, name: place.app, bundle: app.bundleIdentifier ?? "", window: win)
            // Text on a screen must not be able to pick the window: the owner named the app, or said where it is.
            try await settle(Safety.checkWindow(app: goal.name, bundle: goal.bundle, request: saidAll))
            panel = nil; opened = nil; lastHands = -1
            mark.acted(since: job.released)
            try await bring(goal)
            return "brought the \(Prompt.quote(place.app, 40)) window to the front"
        case .type(let n, let text):
            if let n {
                let it = try item(n)
                if await screen.focus(front.pid) != it.target {
                    guard try await click(it, .click(n), front) else { return nil }
                    for _ in 0..<25 { if await screen.focus(front.pid)?.role == it.target.role { break }; try await sleepMS(15) }
                }
            }
            let focus = await screen.focus(front.pid)
            guard let focus, focus.isField || focus.role == "password" else { throw Miss("Click into a text field first.") }
            // A voice model could slip in an address or number it read somewhere. Only ones the owner said are typed.
            if let owner = job.owner {
                if let bad = VoiceGate.unsaid(text, owner: owner) { throw DiveError("I did not type \(Prompt.quote(bad, 60)), because you did not say it.") }
                job.typed.append(focus.role == "password" ? "(password)" : text)
            }
            try await gate(step, nil, focus, front.bundle)
            try same(front)
            mark.acted(since: job.released)
            if testing { seenKeys.append("#\(job.id) types \(text.prefix(20)) to \(front.bundle), keys go to \(await screen.typing() ?? 0), want \(front.pid)") }
            // A new search replaces the old one. Adding to it finds nothing.
            let repeated = Step.retypes(step, into: focus, searched: searched(in: front.bundle))
            if repeated { try same(front); try Input.key(["cmd", "a"]); try await sleepMS(30) }
            else if trail.last?.hasPrefix("typed") != true, await screen.oldSearch(front.pid) { try same(front); try Input.key(["cmd", "a"]); try await sleepMS(30) }
            try await Input.type(text, to: jobs.count > 1 ? front.pid : nil) { try Task.checkCancellation(); try self.same(front) }
            return "typed \(text.count) characters"
        case .key(let keys):
            let focus = await screen.focus(front.pid)
            // Paste and accepting a suggestion would type text no one checked.
            if job.owner != nil, VoiceGate.blockedKeys(keys, inField: focus?.isField == true) {
                throw DiveError("I did not press \(keys.joined(separator: "+")) for a voice request. Say the text itself.")
            }
            // Return in a message field sends it, so the question shows what goes where.
            let sending = keys == ["return"] && focus.map(Safety.body) == true
            try await gate(step, nil, focus, front.bundle, detail: sending ? Safety.sendDetail(await screen.fields(front.pid)) : nil)
            try same(front)
            try Input.key(keys); mark.acted(since: job.released)
            return "pressed \(keys.joined(separator: "+"))"
        case .scroll(let lines):
            // Without the window's place the wheel turned wherever the pointer happened to be, also over another app.
            var window = shot?.window ?? .infinite
            if window.isInfinite, let f = await screen.frame(front) { window = f }
            try same(front)
            // A long page can move without a change in the first few hundred places, so the controls count too.
            let before = await screen.layout(front), listed = if let shot { shot.targets } else { await screen.scan(front)?.targets ?? [] }
            try same(front)
            mark.acted(since: job.released)
            try await Input.scroll(lines, in: window)
            if let before {
                func still() async throws -> Bool {
                    try await sleepMS(180)
                    if await screen.layout(front) != before { return false }
                    return listed.isEmpty ? true : await screen.scan(front)?.targets == listed
                }
                var stuck = try await still()
                if stuck {
                    // The pointer may be over a side bar or a bar in front of the page.
                    try same(front); try Input.center(window); try await sleepMS(30)
                    try Input.nudge(lines * 40); stuck = try await still()
                }
                if stuck, await screen.focus(front.pid)?.isField != true {
                    try same(front); try Input.key([lines > 0 ? "pagedown" : "pageup"]); stuck = try await still()
                }
                if stuck { return "scrolled \(lines), but the page did not move: that is its end" }
            }
            return "scrolled \(lines)"
        case .glide(let down, let toEnd):
            return try await glide(down, toEnd, front, shot?.window ?? .infinite)
        case .mac(let dial): return try await MacDial.turn(dial)
        case .notifications:
            guard let nc = Self.center() else { throw Miss("Notification Center is not running.") }
            // The clock opens the list, and closes it when it is already open.
            let before = await screen.parts(nc.pid)
            func press() async throws { if await !screen.pressClock() { try Input.key(["fn", "n"]) }; try await sleepMS(700) }
            try await press()
            if await screen.parts(nc.pid) < before { try await press() }
            guard await screen.parts(nc.pid) > 0 else { throw Miss("Notification Center is empty or did not open.") }
            mark.acted(since: job.released)
            panel = nc; under = Front.current()?.pid
            return "opened Notification Center"
        case .open(let name):
            panel = nil
            guard let (url, exact) = apps.find(name) else { throw Miss("I can't find an app called \(name).") }
            let real = url.deletingPathExtension().lastPathComponent
            try await settle(Safety.checkOpen(app: real, bundle: url.pathExtension == "app" ? Bundle(url: url)?.bundleIdentifier ?? "" : nil,
                                                  alias: exact ? name : nil, request: ownerSaid))
            try Task.checkCancellation()
            mark.acted(since: job.released)
            try await apps.open(url)
            opened = Bundle(url: url)?.bundleIdentifier.map { (url, $0, .now, touches) }
            // Back to the window this request had in that app, not the one another request uses.
            if let f = Front.current(), let w = job.windows[f.pid], jobs.count > 1 { await screen.raise(Front(pid: f.pid, name: f.name, bundle: f.bundle, window: w)) }
            return "opened \(name)"
        case .back(let id):
            guard let old = talk.first(where: { $0.done.id == id }), let home = old.home else { throw Miss("Request #\(id) is not in the recent conversation.") }
            // Same rule as opening it. Its name counts as said, since the owner worked there before.
            try await settle(Safety.checkOpen(app: home.name, bundle: home.bundle, alias: nil, request: home.name))
            panel = nil; opened = nil
            mark.acted(since: job.released)
            if NSRunningApplication(processIdentifier: home.pid)?.bundleIdentifier == home.bundle, await screen.exists(home) {
                lastHands = -1
                try await bring(home)
                return "went back to \(Prompt.quote(home.name, 30)), where request #\(id) ended"
            }
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: home.bundle) else { throw Miss("\(home.name) is gone.") }
            try await apps.open(url)
            return "opened \(Prompt.quote(home.name, 30)), but the window of request #\(id) was closed, so find it again"
        case .web(let site, let query):
            // Text on a screen must not be able to send the owner to an address they never said.
            let words = saidAll
            if site.contains("."), Safety.saidAddress(site, words) == nil { throw Miss("I only open addresses you say. Use web google with their words.") }
            // For a voice request the address and the search words must be the owner's too.
            if let owner = job.owner {
                if let bad = VoiceGate.unsaid(site + " " + query, owner: owner) { throw DiveError("I did not open \(Prompt.quote(bad, 60)), because you did not say it.") }
                if !VoiceGate.traces(query, owner: owner) { throw DiveError("I did not search for that, because you did not say it.") }
            }
            guard let page else { throw Miss("I can't open that site.") }
            visited = (site, .now)
            // A search that stays inside the app in front needs no app name. Its words must still be the owner's.
            try await settle(Safety.checkWeb(site, query, request: Sites.own(front.bundle) == site ? words + " " + site : words))
            try Task.checkCancellation()
            opened = nil; panel = nil
            mark.acted(since: job.released)
            try await apps.open(page.url, with: page.app, fresh: page.fresh)
            if !query.isEmpty { job.searched.append((query, expected(step))) }
            return query.isEmpty ? "opened \(site)" : "searched \(site)"
        case .look, .read, .see, .windows, .note, .hard, .say, .done, .take: return nil
        }
    }

    private func same(_ front: Front) throws {
        guard current()?.pid == front.pid else { throw Miss("The app in front changed.") }
        // While Notification Center is the target, the app under it must stay the same too.
        if panel != nil, Front.current()?.pid != under { panel = nil; throw Miss("The app in front changed.") }
    }

    /// A press through Accessibility arrives at once and a pointer click a moment later, so "6" then "=" could come the wrong way round.
    private var clickedAt = ContinuousClock.now
    private func letClicksLand() async throws { if clickedAt.duration(to: .now) < .milliseconds(120) { try await sleepMS(120) } }

    private func click(_ it: Item, _ step: Step, _ front: Front) async throws -> Bool {
        try await gate(step, it.target, nil, front.bundle, detail: Safety.sends(it.target) ? Safety.sendDetail(await screen.fields(front.pid)) : nil)
        guard let now = await screen.current(it.element), now.role == it.target.role, now.label == it.target.label else { return false }
        try Task.checkCancellation(); try same(front)
        let point = CGPoint(x: now.rect.midX, y: now.rect.midY)
        switch await screen.hit(it.element, at: point, pid: front.pid) {
        case .clear:
            try Task.checkCancellation(); try same(front)
            try Input.click(point); clickedAt = .now
        case .covered:
            try await letClicksLand()
            guard await screen.press(it.element) else { throw Miss("“\(it.target.label.prefix(40))” is covered by something.") }
        // The Dock or a floating panel over a window that is in front: the control itself takes the press, without the pointer.
        case .otherApp:
            try await letClicksLand()
            guard await screen.press(it.element) else { throw Miss("Another app covers that control.") }
        }
        mark.acted(since: job.released)
        return true
    }

    // MARK: showing and timing

    fileprivate struct Mark {
        var why = "", lane = "", speech = 0.0, scan = 0.0, asked = false, failed = false, stopped = false, said = false, read = false, rounds = 0, mismatched = 0, guesses = 0, guessed = false, ignored = false, pointed = false, together = 1, ahead: Double?
        var brain: Double?, first: Double?, steps = 0, pictures = 0, pixels = 0, glance = 0.0
        var settle = 0.0, settles = 0, lead = 0.0, nextUsed = 0, nextDropped = 0
        /// Instant mode: ms from the start of this part to the end of talk. Simultaneous: how many parts the request had.
        var instant: Double?, split = 0
        /// The session that hung, and how often the quicker model led instead.
        var hung: Brain?, relieved = 0
        /// Gemini led, outside the Claude plan.
        var backed = false
        /// The error's type name, never its message.
        var kind = ""
        /// Why the request had no early plan.
        var miss = ""
        /// What ended it before it was done: a stop word, new words, more words of the same sentence, a touch or the key.
        var cut = ""
        /// Parts done without an AI before it got the rest.
        var quick = 0
        /// Turns that were asked twice because the first answer hung, and how often the second one led.
        var hedges = 0, hedgeWins = 0
        /// Looks after a done, for orders about several things, and whether the strong AI had the order from the start.
        var checks = 0, careful = false
        /// Which AI answered each turn.
        var led: [String] = []
        /// Before the first step: ms it waited because the owner talked or other work had the hands.
        var held = 0.0
        /// Turns that went to another session because the first was busy.
        var moved = 0
        /// The small AI's first steps, one for each turn it was asked in.
        var reflexes: [Reflex.Outcome] = []
        /// What the live screen model did for this request, and how soon after the last word.
        var sight = "", sightMS = 0.0
        /// Questions to the scout, and whether it opened the app.
        var scouts = 0, scouted = false, scoutEnd = "", scoutMS = 0.0
        /// Rounds that had the strong AI's thoughts.
        var advised = 0
        /// What each step did, in words.
        var did: [String] = []
        /// When each step ran, in ms after the last word.
        var times: [Int] = []
        mutating func acted(since t: ContinuousClock.Instant) { steps += 1; let ms = t.duration(to: .now).ms; times.append(Int(ms)); if first == nil { first = ms } }
    }
    private var mark: Mark { get { job.mark } set {
        if testing, newValue.first != nil, newValue.steps == job.mark.steps + 1 { acts.append((.now, planned.last ?? request)) }
        job.mark = newValue
    } }
    /// Test mode only: when each step was done.
    var acts: [(at: ContinuousClock.Instant, what: String)] = []
    /// Test mode only: the words read while the key is held, when they changed.
    var peeks: [(at: ContinuousClock.Instant, words: String)] = []

    /// Times only. Nothing that was said or shown is written to disk.
    private func log() {
        var row: [String: Any] = ["lane": mark.lane, "speech_ms": Int(mark.speech), "heard_by": handsFree ? ear.name : voice.heardBy, "ai_listening": aiHears, "hands_free": handsFree, "why": mark.why, "scan_ms": Int(mark.scan), "steps": mark.steps,
                                  "asked": mark.asked, "failed": mark.failed, "stopped_by_owner": mark.stopped, "asks_mode": asks, "rounds": mark.rounds, "wrong_name": mark.mismatched, "total_ms": Int(job.released.duration(to: .now).ms), "together": mark.together]
        // Gemini should have listened and something else did.
        if aiHears, !cloud.trouble.isEmpty { row["ai_listening_problem"] = cloud.trouble }
        if let b = mark.brain { row["brain_first_ms"] = Int(b) }
        // About 750 pixels per token, from Anthropic's own rule.
        row["pictures"] = mark.pictures; if mark.glance > 0 { row["picture_ms"] = Int(mark.glance) }; row["sees"] = Look.allowed; row["picture_tokens"] = mark.pixels / 750
        row["ignored"] = mark.ignored; row["said"] = mark.said; row["pointed"] = mark.pointed; row["words"] = Han.count(request); row["chinese"] = Han.has(request)
        // The wait for a still screen between rounds, and how much of it the AI was already thinking.
        if mark.settles > 0 { row["settles"] = mark.settles; row["settle_ms"] = Int(mark.settle) }
        if mark.nextUsed + mark.nextDropped > 0 { row["next_used"] = mark.nextUsed; row["next_dropped"] = mark.nextDropped; row["next_lead_ms"] = Int(mark.lead) }
        row["early_plans"] = mark.guesses; row["early_plan_used"] = mark.guessed
        if !mark.miss.isEmpty { row["early_plan_miss"] = mark.miss }
        if !mark.cut.isEmpty { row["cut"] = mark.cut }
        row["at"] = Int(Date().timeIntervalSince1970); row["version"] = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        if ai.hasSmall { row["model"] = ai.model.isEmpty ? "default" : ai.model }
        // Below zero: before the owner finished talking.
        if let a = mark.ahead { row["live_open_ms"] = Int(a) }
        if mark.hedges > 0 { row["asked_twice"] = mark.hedges; row["second_led"] = mark.hedgeWins; if mark.backed { row["backup_led"] = true }; if mark.relieved > 0 { row["relief_led"] = mark.relieved }; if let c = mark.hung as? ClaudeSession { row["hung_turn"] = c.lastFacts } }
        if let c = job.brain as? ClaudeSession, mark.brain != nil { row["last_turn"] = c.lastFacts }
        if mark.checks > 0 { row["checks"] = mark.checks }; if mark.careful { row["careful"] = true }
        if !mark.led.isEmpty { row["answered_by"] = mark.led }
        if mark.held >= 20 { row["held_ms"] = Int(mark.held) }
        if mark.moved > 0 { row["session_busy"] = mark.moved }
        if !mark.reflexes.isEmpty {
            row["reflex"] = mark.reflexes.map(\.end); row["reflex_ms"] = mark.reflexes.map { Int($0.ms) }; row["reflex_early"] = mark.reflexes.map(\.foreseen); row["reflex_lead_ms"] = mark.reflexes.map { Int($0.lead) }
        }
        if mark.quick > 0 { row["quick_parts"] = mark.quick }
        if !mark.sight.isEmpty { row["live_screen"] = mark.sight; row["live_screen_ms"] = Int(mark.sightMS); row["live_screen_model"] = eye.inUse }
        if mark.scouts > 0 { row["scout_asked"] = mark.scouts; row["scout_opened"] = mark.scouted; row["scout_end"] = mark.scoutEnd; row["scout_ms"] = Int(mark.scoutMS) }
        if let c = job.counsel { row["advice_rounds"] = mark.advised; if let ms = c.ms { row["advice_ms"] = Int(ms) } }
        if aiHears, ear === cloud, !cloud.ending.isEmpty { row["ear_end"] = cloud.ending; row["ear_lag_ms"] = cloud.lag }
        if let f = mark.first { row["first_action_ms"] = Int(f) }
        if job.live != nil { row["instant"] = true; if let i = mark.instant { row["instant_lead_ms"] = Int(i) } }
        if mark.split > 0 { row["split"] = mark.split }
        if ai.kind == .claude, let f = PlanUse.claude.fullest() { row["plan_used"] = f.percent }
        let warning = ai.kind == .claude ? PlanUse.claude.warning() : nil
        // Nearly used up: have it ready.
        if warning != nil, usesGPT { _ = backup }
        if warning != nil, planWarning == nil { tell(warning!) }
        if warning != planWarning { planWarning = warning }
        lastTiming = row
        remember(Heard(id: job.id, words: request, steps: trail.contains { !$0.hasPrefix("note:") } ? trail : mark.did, line: job.line, answered: mark.said, ignored: mark.ignored, failed: mark.failed, stopped: mark.stopped, cut: mark.cut, listening: mark.speech, thinking: mark.brain, first: mark.first, total: job.released.duration(to: .now).ms, times: mark.times), row)
        // Words that were left alone were not part of this conversation.
        if !mark.ignored {
            let end = mark.failed ? "failed" : mark.stopped ? "the owner stopped it" : "done"
            let home = job.home, id = job.id
            talk.append((.now, home, Done(id: id, said: request, app: home?.name ?? "", steps: trail, answer: mark.said ? job.line : nil, end: end)))
            if talk.count > 8 { talk.removeFirst() }
            if let home { Task { let t = await screen.title(home); if let i = talk.firstIndex(where: { $0.done.id == id }) { talk[i].done.title = t } } }
        }
        trail = []
        write(row)
    }

    /// The newest first. Memory only, unless the owner keeps them in a file.
    private func remember(_ h: Heard, _ timing: [String: Any]) {
        heardLately.removeAll { $0.id == h.id }
        heardLately.insert(h, at: 0)
        if heardLately.count > Heard.most { heardLately.removeLast() }
        if keepsWords { write(h.row(timing: timing, at: Int(Date().timeIntervalSince1970), version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "", by: handsFree ? ear.name : voice.heardBy), to: "words.jsonl") }
    }

    private func write(_ row: [String: Any], to name: String = "timings.jsonl") {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/OpenGlide")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent(name)
        guard var data = try? JSONSerialization.data(withJSONObject: row, options: .sortedKeys) else { return }
        data.append(10)
        let fm = FileManager.default
        // Only the owner may read it, and it never grows without end: past 5 MB the older half goes.
        if let size = (try? fm.attributesOfItem(atPath: file.path))?[.size] as? Int, size > 5_000_000, let all = try? Data(contentsOf: file) {
            let half = all.suffix(all.count / 2)
            try? half.suffix(from: half.firstIndex(of: 10).map { $0 + 1 } ?? half.startIndex).write(to: file, options: .atomic)
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        }
        if !fm.fileExists(atPath: file.path) { fm.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600]) }
        if let h = try? FileHandle(forWritingTo: file) { _ = try? h.seekToEnd(); try? h.write(contentsOf: data); try? h.close() } else { try? data.write(to: file) }
    }

    /// A line for the quiet bar. It goes away by itself.
    private func tell(_ text: String) {
        noticeEnd?.cancel(); notice = text
        noticeEnd = Task { [weak self] in try? await sleepMS(Int(HUDState.seconds(for: tr(text)) * 1000)); if !Task.isCancelled { self?.notice = nil } }
    }

    private func show(_ text: String) {
        if let j = Self.current {
            // A stopped request has nothing more to say, and a waiting question must stay readable.
            if j.ended { return }
            j.line = text; refresh()
            if question != nil || listening { return }
        }
        hide?.cancel(); status = text; visible = true
    }
    /// `quiet`: nothing the owner needs to read, such as a step that worked. The quiet bar leaves it out.
    func finish(_ text: String, long: Bool = false, quiet: Bool = false) {
        // A waiting question must stay readable until it is answered.
        if question != nil { return }
        if !quiet { tell(text) }
        hide?.cancel(); status = text; visible = true
        hide = Task { [weak self] in try? await sleepMS(long ? 9000 : 2500); if !Task.isCancelled {
            // While work goes on or the microphone is on, the pill stays up to show it.
            if self?.listening == true { return }
            if let left = self?.jobs.last { self?.status = left.line } else if self?.handsFree == true { if self?.running == false { self?.status = self?.mic.held == true ? "Hands-free paused: another app is using the microphone" : "Hands-free: listening" } } else { self?.visible = false }
        } }
    }
}
