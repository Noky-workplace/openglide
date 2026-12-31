import AVFoundation
import DiveCore
import Speech
import SwiftUI

/// What the window and settings read and change. The Engine is the real one; `PreviewModel` feeds
/// the --render-ui pictures, so no AI session, microphone or speech helper starts to draw them.
@MainActor protocol DiveModel: ObservableObject {
    var handsFree: Bool { get }
    func switchHandsFree(_ on: Bool)
    /// A typed order.
    func order(_ text: String)
    /// The last orders, newest first, and whether they are also kept in a file.
    var heardLately: [Heard] { get }
    /// The Claude plan is nearly used up, in words.
    var planWarning: String? { get }
    /// Gemini answers when the Claude plan is used up.
    var usesBackup: Bool { get set }
    var usesGPT: Bool { get set }
    var keepsWords: Bool { get set }
    var nameOnly: Bool { get set }
    var asks: Bool { get set }
    var eyes: Bool { get }
    func setEyes(_ on: Bool)
    func calibrate()
    var showEyes: Bool { get set }
    var pictures: Bool { get }
    func setPictures(_ on: Bool)
    var speechSetup: SpeechSetup { get }
    /// The shortcut the owner holds to talk.
    var talkKey: TalkKey { get }
    /// The Parakeet model is on disk.
    var speechInstalled: Bool { get }
    /// The Parakeet helper answered.
    var speechReady: Bool { get }
    func setUpSpeech()
    /// Gemini listens, and whether its key is saved.
    var aiHears: Bool { get }
    var hasEarKey: Bool { get }
    func setAIHears(_ on: Bool)
    func saveEarKey(_ key: String) throws
    /// Gemini Live watches the whole screen while the owner talks. The state is what its test found.
    var liveScreen: Bool { get }
    var liveScreenState: String { get }
    var liveScreenBusy: Bool { get }
    func setLiveScreen(_ on: Bool)
    func testLiveScreen()
    /// Something good enough for listening without a key held is set up.
    var canListen: Bool { get }
    /// The bar shows only answers, problems and questions.
    var quietBar: Bool { get set }
    /// Names it should know, and a second language the owner mixes in (empty: none).
    var names: String { get set }
    var alsoSpeaks: String { get set }
    /// This Mac's own sound is filtered out of the hands-free microphone.
    var filterSound: Bool { get set }
    /// The language OpenGlide listens in.
    var language: SpeechLanguage { get }
    func setLanguage(_ language: SpeechLanguage)
    var ai: ModelChoice { get }
    func use(_ choice: ModelChoice) throws
    /// Times the AI in use on a made-up screen.
    func speedTest() async throws -> SpeedTest
    /// Why the chosen model did not work, such as a model the ChatGPT plan does not offer.
    var aiProblem: String? { get }
    /// First run, and no AI is set up on this Mac yet.
    var needsAI: Bool { get }
    /// What a double tap of right Option does, shown under Hands-free. A voice provider can change it
    /// (for example to start a voice conversation) by giving Engine its own `doubleTapHint`.
    var doubleTapHint: String { get }
    /// Instant mode: each finished part starts while the owner says the rest. On at first.
    var instant: Bool { get set }
    /// A small, quick Claude model takes a harmless first step while the chosen one thinks. On at first.
    var reflex: Bool { get set }
    /// New words stop what runs. Off: requests run side by side.
    var takesOver: Bool { get set }
    /// Separate tasks joined by "also" run at the same time. On at first.
    var simultaneous: Bool { get set }
    /// A connected voice model (VoiceLink): start or end the conversation.
    func toggleVoice()
    /// A key for this voice provider is in the keychain.
    func voiceKeySaved(_ provider: VoiceProvider) -> Bool
    /// Spoken replies: when, which voice, how fast.
    var speaker: Speaker { get }
}

extension DiveModel {
    var doubleTapHint: String { "Double-tap \(talkKey.shortcut.short) to start or stop listening from anywhere." }
}

extension Engine: DiveModel {
    func switchHandsFree(_ on: Bool) { setHandsFree(on) }
    var speechInstalled: Bool { Parakeet.installed }
    var speechReady: Bool { parakeet.ready }
    /// With a voice model connected, the double tap starts a conversation with it (see toggleHands in main.swift).
    var doubleTapHint: String {
        let p = VoiceChoice.saved.provider
        return p == .local ? "Double-tap right ⌥, or click the menu bar icon, to start or stop listening from anywhere."
            : "Double-tap right ⌥ to start or end a conversation with \(p.title). Hands-free here stays OpenGlide's own speech."
    }
    func toggleVoice() { VoiceLink.shared.toggle(self) }
    func voiceKeySaved(_ provider: VoiceProvider) -> Bool { provider.host.flatMap { KeyStore.read($0) }.map { !$0.isEmpty } ?? false }
}

/// Fixed values for the pictures made by --render-ui.
@MainActor final class PreviewModel: DiveModel {
    let talkKey = TalkKey()
    @Published var handsFree = false
    @Published var nameOnly = false
    @Published var keepsWords = false
    @Published var planWarning: String?
    @Published var usesBackup = false
    @Published var usesGPT = false
    @Published var heardLately = [
        Heard(id: 3, words: "go to next month", steps: ["clicked “next month”"], line: "", answered: false, ignored: false, failed: false, stopped: false, cut: ""),
        Heard(id: 2, words: "那你聽日得唔得閒", steps: [], line: "", answered: false, ignored: true, failed: false, stopped: false, cut: ""),
        Heard(id: 1, words: "what is the weather tomorrow", steps: [], line: "Sunny, 21 degrees.", answered: true, ignored: false, failed: false, stopped: false, cut: ""),
    ]
    @Published var asks = true
    @Published var eyes = false
    @Published var showEyes = false
    @Published var pictures = false
    @Published var speechInstalled = true
    @Published var speechReady = true
    @Published var ai = ModelChoice(.claude)
    @Published var language = SpeechLanguage.english
    func setLanguage(_ language: SpeechLanguage) { self.language = language }
    @Published var aiProblem: String?
    @Published var needsAI = false
    @Published var instant = false
    @Published var reflex = true
    @Published var takesOver = true
    @Published var aiHears = false
    @Published var hasEarKey = false
    @Published var quietBar = true
    @Published var filterSound = false
    @Published var names = ""
    @Published var alsoSpeaks = ""
    var canListen: Bool { speechInstalled || aiHears }
    func setAIHears(_ on: Bool) { aiHears = on }
    @Published var liveScreen = false
    @Published var liveScreenState = ""
    @Published var liveScreenBusy = false
    func setLiveScreen(_ on: Bool) { liveScreen = on }
    func testLiveScreen() {}
    func saveEarKey(_ key: String) throws { hasEarKey = true; aiHears = true }
    @Published var simultaneous = true
    let speechSetup = SpeechSetup()
    /// Basic voices only, as on a Mac where no Premium voice was downloaded.
    var speaker = Speaker(preview: SpokenReplies(), voices: [
        SystemVoice(id: "com.apple.voice.compact.en-US.Samantha", name: "Samantha", language: "en-US", quality: .compact),
        SystemVoice(id: "com.apple.voice.compact.en-GB.Daniel", name: "Daniel", language: "en-GB", quality: .compact),
        SystemVoice(id: "com.apple.voice.compact.cs-CZ.Zuzana", name: "Zuzana", language: "cs-CZ", quality: .compact),
    ])
    func toggleVoice() {}
    func voiceKeySaved(_ provider: VoiceProvider) -> Bool { false }
    func switchHandsFree(_ on: Bool) { handsFree = on }
    func order(_ text: String) {}
    func setEyes(_ on: Bool) { eyes = on }
    func calibrate() {}
    func setPictures(_ on: Bool) { pictures = on }
    func setUpSpeech() {}
    func speedTest() async throws -> SpeedTest { SpeedTest(first: 480, whole: 690, right: 4, asked: 4) }
    func use(_ choice: ModelChoice) throws { ai = choice; aiProblem = nil; needsAI = false }
}

/// The macOS switches OpenGlide needs. Read every second while the window is open.
struct Permissions {
    var trusted: Bool
    var sees: Bool
    var hears: (note: String, pane: String)?
    /// Opened from the disk image instead of Applications.
    var misplaced = false

    @MainActor static func now() -> Permissions { Permissions(trusted: AXIsProcessTrusted(), sees: Look.allowed, hears: hearing(), misplaced: Updates.misplaced(Bundle.main.bundlePath)) }

    /// The once-a-second check. Screen Recording is asked only while "Look at pictures" is on.
    @MainActor static func now(lookingAtPictures: Bool, before: Permissions) -> Permissions {
        Permissions(trusted: AXIsProcessTrusted(), sees: lookingAtPictures ? Look.allowed : before.sees, hears: hearing(), misplaced: before.misplaced)
    }

    /// Microphone and Speech Recognition. Nil when both are allowed or not asked yet.
    static func hearing() -> (note: String, pane: String)? {
        let mic = AVCaptureDevice.authorizationStatus(for: .audio), speech = SFSpeechRecognizer.authorizationStatus()
        if mic == .denied || mic == .restricted { return ("The microphone is off for OpenGlide.", "Privacy_Microphone") }
        if speech == .denied || speech == .restricted { return ("Speech Recognition is off for OpenGlide.", "Privacy_SpeechRecognition") }
        return nil
    }
}
