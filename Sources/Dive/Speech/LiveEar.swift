import AVFoundation
import DiveCore
import Foundation

/// Something that turns the owner's voice into words: Parakeet on this Mac, or Gemini.
@MainActor protocol Ear: AnyObject {
    var name: String { get }
    var ready: Bool { get }
    /// Key down.
    func begin()
    func wake()
    func append(_ buffer: AVAudioPCMBuffer)
    /// The words so far, while the owner still talks.
    func peek() async -> String?
    /// Key up. Nil means it was not ready, failed or was too slow.
    func finish() async -> String?
    /// The hands-free microphone: all sound of this talk so far. `last` when the owner paused, so the words should be final.
    func hear(_ samples: [Float], last: Bool) async -> String?
    /// The hands-free talk is over.
    func clear()
    func giveUp()
}

/// Gemini listens. The sound goes to Google while the owner talks and over one connection, so the words are almost ready at the end.
/// Used only when the owner has a Gemini key and AI listening is on. Sound goes out only during a talk, never between them.
@MainActor final class LiveEar: Ear {
    let name = "gemini"
    var key: String? { didSet { if key != oldValue { close(); rest = 0; told = false } } }
    var language = "en-US" { didSet { if language != oldValue { close() } } }
    var also = "" { didSet { if also != oldValue { renew() } } }
    var names: () -> [String] = { [] }
    /// The owner paused and the words stand still, a moment before they are certain.
    var onSettling: (String) -> Void = { _ in }
    /// New words after the owner paused, the moment they arrive.
    var onLate: (String) -> Void = { _ in }
    /// The words of this talk so far.
    var said: String { words.text }
    /// All sound of this talk so far, and whether the owner paused or let the key go. The live screen model hears it too.
    var onSound: ([Float], Bool) -> Void = { _, _ in }
    var onClear: () -> Void = {}
    /// Why it cannot hear, told once until it works again.
    var onProblem: (String) -> Void = { _ in }
    /// After a failure the speech on this Mac takes over for a while.
    var ready: Bool { key?.isEmpty == false && now > rest }
    private var rest = 0.0, told = false
    /// Why the last talk was not heard here, as one word for the timing log. Empty when it was.
    private(set) var trouble = ""

    /// Seconds without any word before a read gives up. The hands-free microphone then reads again, which often brings the words at once.
    var patience = LiveWords.longest

    /// Test mode only: a stand-in for Google on this Mac.
    static var server: URL?
    /// How many connections were opened, for the listening test.
    private(set) var opened = 0

    private var session: URLSession?, socket: URLSessionWebSocketTask?, reader: Task<Void, Never>?
    private var isOpen = false, leaving = false, openedAt = 0.0, usedAt = 0.0
    private var words = LiveWords(), resampler = Mono16()
    private var sound: [Float] = [], sent = 0
    /// A turn is open on the server, turns that wait for their end, and whether the owner paused.
    private var turning = false, waiting = 0, last = false, retried = false
    /// The owner is talking, or the final words are not there yet. Only then is a lost connection worth opening again.
    private var active = false
    private var answer: (id: Int, reply: CheckedContinuation<String?, Never>)?, count = 0
    /// The words last given out, when they last changed, when the server was told the owner is done, and whether final words came after that.
    private var seen = "", changedAt = 0.0, endedAt = 0.0, sure = false
    /// For the timing log: what ended the wait for the last words, and how long after the end of talk they still changed, in ms.
    private(set) var ending = "", lag = 0
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    // MARK: the talk

    func begin() { clear(); active = true; resampler = Mono16(); wake() }

    func append(_ buffer: AVAudioPCMBuffer) {
        guard sound.count < 180 * 16000, let more = resampler.convert(buffer) else { return }
        sound += more
        if sound.count - sent >= 1600 { push(); onSound(sound, false) }
    }

    func peek() async -> String? { latest() }

    /// New words at once. The same words only when they stood still for a moment, since the server is a little behind the owner.
    private func latest() -> String? {
        let text = words.text
        if text != seen { seen = text } else if now - changedAt < 0.2 { return nil }
        return text.isEmpty ? nil : text
    }

    func finish() async -> String? {
        onSound(sound, true); patience = LiveWords.longest
        let text = await settle()
        // Ready for the next talk, unless that one already began.
        if !active { clear() }
        return text
    }

    func hear(_ samples: [Float], last: Bool) async -> String? {
        if samples.count < sent { clear() }
        sound = samples; active = true
        onSound(samples, last)
        if last { return await settle() }
        self.last = false
        if socket == nil { wake() }
        push()
        return latest()
    }

    /// Everything is said. Waits for the final words, and takes the words so far when they are late.
    private func settle() async -> String? {
        guard ready, sound.count > 3200 else { return nil }
        dropAnswer()
        active = true; last = true; count += 1; sure = false; endedAt = now; lag = 0; ending = ""
        let id = count, from = now
        wake(); push()
        return await withCheckedContinuation { reply in
            answer = (id, reply)
            Task { [weak self] in
                var told = "", heard = ""
                while let self, self.answer?.id == id {
                    if self.words.text != heard { heard = self.words.text; self.onLate(heard) }
                    if self.words.text != told, self.now - self.changedAt > 0.12, !self.words.text.isEmpty { told = self.words.text; self.onSettling(told) }
                    let end = self.turning || !self.isOpen ? 0 : self.now - self.endedAt
                    if LiveWords.settled(sinceEnd: end, still: self.now - self.changedAt, final: self.sure, words: !self.words.text.isEmpty, patience: self.patience) {
                        return self.resolve(id, late: true, by: self.sure ? "final" : "still")
                    }
                    if self.now - from > LiveWords.longest { return self.resolve(id, late: true, by: "late") }
                    try? await sleepMS(30)
                }
            }
        }
    }

    private func resolve(_ id: Int, late: Bool = false, by how: String = "ended") {
        guard let a = answer, a.id == id else { return }
        answer = nil; active = false; ending = how
        trouble = words.text.isEmpty ? (late ? (isOpen ? "late" : "not connected") : "no words") : ""
        a.reply.resume(returning: late && words.text.isEmpty ? nil : words.text)
    }

    func giveUp() { active = false; dropAnswer() }
    private func dropAnswer() { let a = answer; answer = nil; a?.reply.resume(returning: nil) }

    func clear() {
        giveUp(); onClear()
        // An open turn on the server would mix into the next talk.
        let used = turning || waiting > 0
        if used { close() }
        sound.removeAll(keepingCapacity: true); sent = 0; last = false; retried = false; seen = ""; changedAt = now
        words.fresh()
        // A new connection right away, so the next talk does not wait for one.
        if used { wake() }
    }

    /// Sends what is new, about a tenth of a second at a time.
    private func push() {
        guard isOpen, socket != nil else { return }
        if sent < sound.count {
            if !turning { send(LiveWords.start); turning = true; words.more() }
            while sent < sound.count {
                let to = min(sound.count, sent + 1600)
                send(LiveWords.sound(sound[sent..<to])); sent = to
            }
        }
        if last, turning { send(LiveWords.end); turning = false; waiting += 1; endedAt = now } else if last, waiting == 0, answer != nil { resolve(count) }
        usedAt = now
    }

    // MARK: the connection

    /// Google ends a connection after 2 minutes without sound and after 10 minutes in all, so an old one is replaced before a talk.
    func wake() {
        guard let key, ready else { return }
        if socket != nil, turning || waiting > 0 || (!leaving && now - usedAt < 90 && now - openedAt < 480) { return }
        close()
        let session = URLSession(configuration: .ephemeral), socket = session.webSocketTask(with: Self.server.map { URLRequest(url: $0) } ?? LiveWords.request(key: key))
        self.session = session; self.socket = socket; openedAt = now; usedAt = now; opened += 1
        socket.resume()
        send(LiveWords.setup(language: language, also: also, names: ["OpenGlide"] + names()))
        reader = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let text: String
                    switch try await socket.receive() {
                    case .string(let s): text = s
                    case .data(let d): text = String(decoding: d, as: UTF8.self)
                    @unknown default: continue
                    }
                    guard let self, self.socket === socket else { return }
                    self.received(text)
                } catch {
                    guard let self, self.socket === socket else { return }
                    return self.lost(socket.closeReason.map { String(decoding: $0, as: UTF8.self) } ?? "")
                }
            }
        }
    }

    private func send(_ text: String) { socket?.send(.string(text)) { _ in } }

    private func received(_ text: String) {
        let before = words.text, events = words.read(text)
        if words.text != before { changedAt = now; if last, !turning { lag = Int((now - endedAt) * 1000) } }
        for event in events {
            switch event {
            case .ready: isOpen = true; told = false; push()
            case .words: break
            case .final: if waiting == 1, last, !turning { sure = true }
            case .ended:
                waiting = max(0, waiting - 1)
                if waiting == 0, last, !turning, let id = answer?.id { resolve(id) }
            case .leaving: leaving = true
            }
        }
    }

    /// The connection ended. In the middle of a talk it starts again once and sends the whole talk.
    private func lost(_ why: String) {
        let worked = isOpen, busy = active
        close()
        // Nobody is talking. The next talk opens it again, and tells the owner if that fails.
        if !busy { return }
        if worked, !retried {
            retried = true; sent = 0; words.fresh()
            return wake()
        }
        // Not accepted, or no internet. The speech on this Mac takes over.
        rest = now + 60; trouble = "refused or offline"
        giveUp()
        guard !told else { return }
        told = true
        let reason = VoiceWire.scrub(why, key: key ?? "").prefix(120)
        onProblem("Gemini could not listen\(reason.isEmpty ? "" : ": \(reason)"). Using this Mac's speech for now.")
    }

    private func close() {
        reader?.cancel(); reader = nil
        let old = socket
        socket = nil; isOpen = false; leaving = false; turning = false; waiting = 0
        old?.cancel(with: .normalClosure, reason: nil)
        session?.finishTasksAndInvalidate(); session = nil
    }

    /// The next talk opens a connection with the new settings.
    func renew() { if active { leaving = true } else { close() } }

    func stop() { giveUp(); close() }
}
