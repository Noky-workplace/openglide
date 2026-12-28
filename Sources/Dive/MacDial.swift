import AppKit
import AudioToolbox
import CoreAudio
import DiveCore

/// Sound, music and brightness of the Mac. The volume is set directly, the rest are the same keys as on the keyboard.
enum MacDial {
    static func turn(_ dial: Dial) async throws -> String {
        switch dial {
        case .volume(let n): return try set(n)
        case .louder(let more):
            guard let now = volume() else { try key(more > 0 ? 0 : 1, times: max(1, abs(more) / 6)); return more > 0 ? "turned the volume up" : "turned the volume down" }
            return try set(max(0, min(100, now + more)))
        case .mute(let on):
            guard let muted = muted() else { try key(7); return on ? "muted the sound" : "switched the sound on" }
            if muted != on { try mute(on) }
            return on ? "muted the sound" : "switched the sound on"
        case .playing(let on):
            // One key starts and stops, so it is only pressed when that changes something.
            if let now = sounds(), now == on { return on ? "something already plays" : "nothing was playing" }
            try key(16); return on ? "started the music" : "paused the music"
        case .next: try key(17); return "went to the next song"
        case .previous: try key(18); return "went to the previous song"
        case .brighter(let steps):
            try key(steps > 0 ? 2 : 3, times: abs(steps)); return steps > 0 ? "made the screen brighter" : "made the screen darker"
        }
    }

    /// The special keys of the keyboard: 0 and 1 volume, 2 and 3 brightness, 7 mute, 16 play, 17 next, 18 previous.
    private static func key(_ code: Int, times: Int = 1) throws {
        for _ in 0..<times { for down in [true, false] {
            let state = down ? 0xA : 0xB
            guard let e = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)), timestamp: 0, windowNumber: 0, context: nil,
                                             subtype: 8, data1: code << 16 | state << 8, data2: -1)?.cgEvent else { throw DiveError("macOS refused the key.") }
            e.setIntegerValueField(.eventSourceUserData, value: Input.tag)
            e.post(tap: .cghidEventTap)
        } }
    }

    // MARK: the speakers in use

    private static func address(_ what: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioDevicePropertyScopeOutput) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: what, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
    private static func read<T>(_ id: AudioObjectID, _ at: AudioObjectPropertyAddress, _ start: T) -> T? {
        var at = at, value = start, size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectHasProperty(id, &at), AudioObjectGetPropertyData(id, &at, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }
    private static func write<T>(_ id: AudioObjectID, _ at: AudioObjectPropertyAddress, _ value: T) -> Bool {
        var at = at, value = value, can = DarwinBoolean(false)
        guard AudioObjectHasProperty(id, &at), AudioObjectIsPropertySettable(id, &at, &can) == noErr, can.boolValue else { return false }
        return AudioObjectSetPropertyData(id, &at, 0, nil, UInt32(MemoryLayout<T>.size), &value) == noErr
    }
    private static var speakers: AudioObjectID? {
        read(AudioObjectID(kAudioObjectSystemObject), address(kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal), AudioObjectID(0)).flatMap { $0 == 0 ? nil : $0 }
    }
    static func volume() -> Int? { speakers.flatMap { read($0, address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume), Float32(0)) }.map { Int(($0 * 100).rounded()) } }
    private static func muted() -> Bool? { speakers.flatMap { read($0, address(kAudioDevicePropertyMute), UInt32(0)) }.map { $0 != 0 } }
    /// Some app sends sound to the speakers now.
    private static func sounds() -> Bool? { speakers.flatMap { read($0, address(kAudioDevicePropertyDeviceIsRunningSomewhere, kAudioObjectPropertyScopeGlobal), UInt32(0)) }.map { $0 != 0 } }

    private static func set(_ percent: Int) throws -> String {
        guard let id = speakers, write(id, address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume), Float32(percent) / 100) else { throw DiveError("The volume of these speakers cannot be set from the Mac.") }
        // Turning it up means that the owner wants to hear something.
        if percent > 0, muted() == true { try mute(false) }
        return "set the volume to \(percent)%"
    }
    private static func mute(_ on: Bool) throws {
        guard let id = speakers, write(id, address(kAudioDevicePropertyMute), UInt32(on ? 1 : 0)) else { return try key(7) }
    }
}
