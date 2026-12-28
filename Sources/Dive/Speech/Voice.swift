import AVFoundation
import Foundation
import Speech

@MainActor
final class Voice {
    let meter = VoiceMeter()
    private var engine: AVAudioEngine?
    private var input: AsyncThrowingStream<SpeechBlock, Error>.Continuation?
    private var reader: Task<Void, Never>?
    private var startup: Task<Void, Never>?
    private var drainTimeout: Task<Void, Never>?
    private var generation = UUID()
    private var source: SpeechSource?
    private var hold = false
    private var releasing = false
    private var boundary = SpeechBoundary()
    private var text = ""
    private var textChanged = 0.0
    private var delay: TimeInterval?
    private var final = false
    private var askedForFinal = false
    private var activeSpeech = false
    private var precedingText = ""
    private var preferLegacy = false
    private var pending = false      // Parakeet is still working on the final text
    private var appleText: String?   // Apple's final text, kept as the backup
    private var useParakeet = false

    /// Parakeet or Gemini, set before start. Nil means Apple only.
    var parakeet: Ear?
    /// Which engine produced the last phrase.
    private(set) var heardBy = ""

    private(set) var backendName = ""
    private(set) var onsetTime: TimeInterval?
    private(set) var lastVoiceActivity: TimeInterval?
    var onText: (String) -> Void = { _ in }
    var onPhrase: (String, Bool) -> Void = { _, _ in }
    var onStop: () -> Void = {}
    var onError: (String) -> Void = { _ in }
    var onReady: () -> Void = {}
    var onSpeechBegan: () -> Void = {}
    var onSpeechEnded: () -> Void = {}
    var onHoldFinished: () -> Void = {}
    var locale = "en-US"

    /// `appleOnly` is for yes or no answers: Parakeet can turn a cough into "yeah".
    func start(holdToTalk: Bool = false, appleOnly: Bool = false) {
        stop()
        hold = holdToTalk
        // With no Apple dictation for the language, Parakeet answers questions too: there is nothing else to hear them.
        useParakeet = parakeet != nil && holdToTalk && (!appleOnly || !AppleSpeech.hearsOnDevice(locale))
        if useParakeet { parakeet?.begin() }
        onsetTime = nil
        lastVoiceActivity = nil
        let id = generation
        startup = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let allowed = await AVCaptureDevice.requestAccess(for: .audio)
            guard let self, id == self.generation else { return }
            guard allowed else {
                self.fail("Enable Microphone for OpenGlide under Privacy & Security.")
                return
            }
            let auth = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            }
            guard id == self.generation else { return }
            // Apple's own recognition is only the backup when a better one listens.
            guard auth == .authorized || (self.useParakeet && self.parakeet?.ready == true) else {
                self.fail("Allow Speech Recognition in Privacy & Security to use voice.")
                return
            }
            do { try await self.begin(id: id) } catch {
                if id == self.generation { self.fail(error.localizedDescription) }
            }
        }
    }

    private func begin(id: UUID) async throws {
        let engine = AVAudioEngine()
        let node = engine.inputNode
        let format = node.outputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0, format.commonFormat == .pcmFormatFloat32 else {
            throw DiveError("Connect a microphone to continue.")
        }
        let locale = Locale(identifier: locale)
        let callback: (SpeechUpdate) -> Void = { [weak self] update in
            guard let self, self.generation == id else { return }
            self.receive(update, at: ProcessInfo.processInfo.systemUptime)
        }
        var backend: SpeechSource?
        if #available(macOS 26, *), !preferLegacy {
            backend = try? await StreamingTranscription.make(locale: locale, format: format, report: callback)
        }
        guard id == generation, !Task.isCancelled else {
            backend?.cancel()
            return
        }
        if let backend {
            source = backend
        } else if hold, useParakeet, parakeet?.ready == true, !AppleSpeech.hearsOnDevice(self.locale) || SFSpeechRecognizer.authorizationStatus() != .authorized {
            source = HeardLater(report: callback)
        } else {
            do { source = try LocalDictation(locale: locale, report: callback) } catch {
                guard hold, useParakeet, parakeet?.ready == true else { throw error }
                source = HeardLater(report: callback)
            }
        }
        guard format == node.outputFormat(forBus: 0) else {
            throw DiveError("The microphone changed. Restart voice.")
        }
        backendName = source?.name ?? ""
        let (blocks, continuation) = AsyncThrowingStream<SpeechBlock, Error>.makeStream(
            bufferingPolicy: .bufferingOldest(24))
        self.engine = engine
        input = continuation
        node.installTap(onBus: 0, bufferSize: 480, format: format, block: Self.tap(continuation))
        reader = Task { [weak self] in
            do {
                for try await block in blocks {
                    guard let self, id == self.generation else { return }
                    // Never act on stale audio after an extended UI stall.
                    guard ProcessInfo.processInfo.systemUptime - block.receivedAt < 0.50 else {
                        throw DiveError("Audio processing fell behind. Please repeat your request.")
                    }
                    try self.consume(block)
                }
                if let self, id == self.generation, self.releasing { self.finishAudio() }
            } catch {
                if let self, id == self.generation { self.fail(error.localizedDescription) }
            }
        }
        try engine.start()
        meter.start()
        onReady()
    }

    /// Keep Speech and UI tasks off the audio callback thread. No unbounded queue.
    private nonisolated static func tap(_ target: AsyncThrowingStream<SpeechBlock, Error>.Continuation)
        -> AVAudioNodeTapBlock
    {
        { buffer, when in
            guard buffer.frameLength > 0 else { return }
            let now = ProcessInfo.processInfo.systemUptime
            let length = Double(buffer.frameLength) / buffer.format.sampleRate
            let timestamp =
                when.isHostTimeValid && when.hostTime > 0
                ? min(now, AVAudioTime.seconds(forHostTime: when.hostTime) + length) : now
            guard let block = SpeechBlock(buffer, time: timestamp) else {
                target.finish(throwing: DiveError("Audio capture failed. Please try again."))
                return
            }
            if case .dropped = target.yield(block) {
                target.finish(throwing: DiveError("Speech recognition fell behind. Please repeat your request."))
            }
        }
    }

    // Inject a recognizer for deterministic replay without hardware or permission prompts.
    #if DEBUG
        func startReplay(
            holdToTalk: Bool = false, make: (@escaping (SpeechUpdate, TimeInterval) -> Void) -> SpeechSource
        )
            -> (SpeechBlock) throws -> Void
        {
            stop()
            hold = holdToTalk
            useParakeet = parakeet != nil && holdToTalk
            if useParakeet { parakeet?.begin() }
            onsetTime = nil
            lastVoiceActivity = nil
            let id = generation
            source = make { [weak self] update, time in
                guard let self, self.generation == id else { return }
                self.receive(update, at: time)
            }
            backendName = source?.name ?? ""
            meter.start()
            onReady()
            return { [weak self] block in
                guard let self, self.generation == id, !self.releasing else { return }
                try self.consume(block)
            }
        }
    #endif

    private func consume(_ block: SpeechBlock) throws {
        let id = generation
        let (edges, peak) = boundary.inspect(block.buffer, end: block.time)
        defer {
            if generation == id, !releasing { meter.record(peak) }
        }
        if let last = boundary.lastVoice { lastVoiceActivity = last }
        for edge in edges {
            if edge == .began {
                onsetTime = boundary.onset
                activeSpeech = true
                if !text.isEmpty { precedingText = text.searchKey }
                final = false
                askedForFinal = false
                onSpeechBegan()
            } else {
                endSpeech()
            }
            guard generation == id else { return }
        }
        if useParakeet { parakeet?.append(block.buffer) }
        do { try source?.append(block) } catch { if !carryOn() { throw error } }
        guard !hold, !text.isEmpty else { return }
        // Catch up with queued microphone data before dispatching. A correction
        // may already be buffered behind this pause after a main-thread stall.
        if reader != nil, ProcessInfo.processInfo.systemUptime - block.receivedAt > 0.075 { return }
        let stable = block.time - textChanged
        if !boundary.voiced, boundary.quiet > 3, stable > 3 {
            fail("I couldn’t confirm the whole request. Please repeat it or use hold to talk.")
            return
        }
        guard boundary.ready(delay: delay, stableFor: stable, holding: hold) else { return }
        if final {
            guard text.searchKey != precedingText else { return }
            let value = text
            source?.clearTurn()
            resetTurn()
            onText("")
            if generation == id { onPhrase(value, false) }
            if generation == id {
                onsetTime = nil
                lastVoiceActivity = nil
            }
        } else if !askedForFinal {
            askedForFinal = true
            source?.finalizeRange()
        }
    }

    private func receive(_ update: SpeechUpdate, at time: TimeInterval) {
        switch update {
        case .words(let words, let isFinal):
            let value = words.trimmed
            if !hold, SpeechBoundary.stops(value) {
                stop()
                onStop()
                return
            }
            guard value.count <= 1400 else {
                fail("The spoken request is too long. Try a shorter instruction.")
                return
            }
            final = isFinal
            guard value != text else { return }
            text = value
            textChanged = time
            delay = SpeechBoundary.delay(for: value)
            onText(value)
        case .failed(let reason):
            if backendName == "SpeechAnalyzer" { preferLegacy = true }
            if releasing, pending { return }
            if carryOn() { return }
            fail(reason)
        case .drained:
            guard releasing else { return }
            let confirmed = text.isEmpty || (final && text.searchKey != precedingText)
            if pending { appleText = confirmed ? text : nil; return }
            if !confirmed {
                fail("Couldn’t confirm the last words. Please repeat the instruction.")
                return
            }
            deliver(text, by: "apple")
        }
    }

    /// Apple's recognition is only the backup while Parakeet or Gemini listens. When it ends early the better one goes on alone.
    private func carryOn() -> Bool {
        guard hold, useParakeet, parakeet?.ready == true else { return false }
        source?.cancel()
        let id = generation
        source = HeardLater { [weak self] update in
            guard let self, self.generation == id else { return }
            self.receive(update, at: ProcessInfo.processInfo.systemUptime)
        }
        backendName = source?.name ?? ""
        return true
    }

    private func deliver(_ value: String, by engine: String) {
        stop()
        heardBy = engine
        let id = generation
        onText("")
        if generation == id, !value.isEmpty { onPhrase(value, false) }
        if generation == id { onHoldFinished() }
    }

    /// Parakeet answered, or gave up. Silence never becomes words: one of the
    /// level meter and Apple must also have heard speech.
    private func settle(_ words: String?) {
        pending = false
        if let words, !words.isEmpty, words.count <= 1400, onsetTime != nil || !text.isEmpty { return deliver(words, by: parakeet?.name ?? "") }
        if let appleText { return deliver(appleText, by: "apple") }
        // Apple is still working. Its own result or the drain timeout ends this.
    }

    private func endSpeech() {
        guard activeSpeech else { return }
        activeSpeech = false
        onSpeechEnded()
    }

    func finishHold() {
        guard hold, !releasing else { return }
        guard source != nil else {
            stop()
            onHoldFinished()
            return
        }
        releasing = true
        stopCapture()
        if reader == nil {
            finishAudio()
            return
        }
        let id = generation
        drainTimeout = Task { [weak self] in
            try? await sleepMS(2500)
            guard !Task.isCancelled, let self, self.generation == id else { return }
            self.fail("Couldn’t confirm the last words. Please repeat the instruction.")
        }
    }

    private func finishAudio() {
        endSpeech()
        if useParakeet, let parakeet {
            pending = true
            let id = generation
            Task { [weak self] in
                let words = await parakeet.finish()
                if let self, self.generation == id { self.settle(words) }
            }
        }
        source?.finish()
    }

    private func resetTurn() {
        boundary = SpeechBoundary()
        text = ""
        textChanged = 0
        delay = nil
        final = false
        askedForFinal = false
        activeSpeech = false
        precedingText = ""
    }

    private func fail(_ message: String) {
        stop()
        onError(message)
    }

    private func stopCapture() {
        meter.stop()
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        input?.finish()
        input = nil
    }

    func stop() {
        generation = UUID()
        startup?.cancel()
        startup = nil
        reader?.cancel()
        reader = nil
        drainTimeout?.cancel()
        drainTimeout = nil
        stopCapture()
        source?.cancel()
        source = nil
        hold = false
        releasing = false
        pending = false
        appleText = nil
        useParakeet = false
        parakeet?.giveUp()
        resetTurn()
    }
}

#if DEBUG
/// `Dive --check-voice`: Apple's recognition breaks off while the key is held. With a better ear the words still arrive, without one the error shows.
@MainActor enum VoiceCheck {
    private final class Heard: Ear {
        let name = "gemini"
        var ready = true
        func begin() {}
        func wake() {}
        func append(_ buffer: AVAudioPCMBuffer) {}
        func peek() async -> String? { nil }
        func finish() async -> String? { "open notes" }
        func hear(_ samples: [Float], last: Bool) async -> String? { nil }
        func clear() {}
        func giveUp() {}
    }
    private final class Broken: SpeechSource {
        let name = "On-device speech"
        func append(_ block: SpeechBlock) throws {}
        func finalizeRange() {}
        func clearTurn() {}
        func finish() {}
        func cancel() {}
    }

    private static func words(ready: Bool) async -> (heard: String, by: String, error: String) {
        let voice = Voice(), ear = Heard()
        ear.ready = ready; voice.parakeet = ear
        var heard = "", problem = "", done = false, report: ((SpeechUpdate, TimeInterval) -> Void)?
        voice.onPhrase = { text, _ in heard = text }
        voice.onError = { problem = $0; done = true }
        voice.onHoldFinished = { done = true }
        _ = voice.startReplay(holdToTalk: true) { report = $0; return Broken() }
        report?(.words("open", final: false), 1)
        report?(.failed("broke off"), 2)
        voice.finishHold()
        for _ in 0..<100 where !done { try? await sleepMS(20) }
        return (heard, voice.heardBy, problem)
    }

    static func run() async -> Bool {
        let good = await words(ready: true), bad = await words(ready: false)
        print("with a better ear: \(good), without: \(bad)")
        return good.heard == "open notes" && good.by == "gemini" && good.error.isEmpty && bad.heard.isEmpty && bad.error == "broke off"
    }
}
#endif
