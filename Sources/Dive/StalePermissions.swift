import AppKit
import DiveCore
import Security

/// Removes OpenGlide's own dead rows from the macOS permission list after an update that changed the signature, then lets
/// macOS ask again. Support/install compares the signatures and leaves the note. A downloaded copy compares its own signature
/// rule with the one that ran before it. This gives nothing: only the owner can
/// switch a permission on.
@MainActor enum StalePermissions {
    static func clear(pictures: Bool) {
        guard !testing, let id = Bundle.main.bundleIdentifier else { return }
        let key = "signerChanged", store = UserDefaults.standard, now = rule()
        let changed = store.bool(forKey: key) || Updates.signerChanged(last: store.string(forKey: "lastSigner"), now: now, usedBefore: store.data(forKey: "ai") != nil)
        let stale = Updates.stalePermissions(path: Bundle.main.bundlePath, signerChanged: changed,
                                             trusted: AXIsProcessTrusted(), pictures: pictures, sees: !pictures || Look.allowed)
        store.removeObject(forKey: key)
        if let now, Bundle.main.bundlePath == "/Applications/OpenGlide.app" { store.set(now, forKey: "lastSigner") }
        for service in stale { reset(service, id) }
        // Accessibility is asked for right after this. This puts a fresh row in the Screen Recording list.
        if stale.contains("ScreenCapture") { CGRequestScreenCaptureAccess() }
    }

    /// The "Turn On" button. A row that is switched on and does nothing goes away first, then macOS makes a fresh one to switch on.
    static func askAgain() {
        if !AXIsProcessTrusted() {
            if !testing, let id = Bundle.main.bundleIdentifier { reset("Accessibility", id) }
            _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        }
        openAccessibilitySettings()
    }

    /// The "Turn On" button for Screen Recording. It clears no row: macOS tells a running app about this switch only after it is
    /// opened again, so a row that looks off from here can be a good one.
    static func askForScreen() {
        CGRequestScreenCaptureAccess()
        openPrivacy("Privacy_ScreenCapture")
    }

    /// Quits, and opens this same copy again once it is gone.
    static func reopen() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$2\"", "sh", "\(getpid())", Bundle.main.bundlePath]
        do { try p.run() } catch { return }
        NSApp.terminate(nil)
    }

    private static func reset(_ service: String, _ id: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        p.arguments = ["reset", service, id]
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        do { try p.run(); p.waitUntilExit() } catch {}
    }

    /// The rule macOS keeps with a permission. Without a certificate it names this exact build.
    private static func rule() -> String? {
        var code: SecCode?, still: SecStaticCode?, rule: SecRequirement?, text: CFString?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code, SecCodeCopyStaticCode(code, [], &still) == errSecSuccess, let still,
              SecCodeCopyDesignatedRequirement(still, [], &rule) == errSecSuccess, let rule,
              SecRequirementCopyString(rule, [], &text) == errSecSuccess else { return nil }
        return text as String?
    }
}
