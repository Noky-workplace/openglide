import Foundation

/// How much of the owner's Claude plan is used, as Claude Code reports it after an answer. All sessions share it.
public final class PlanUse: @unchecked Sendable {
    public static let claude = PlanUse()
    /// From here on OpenGlide asks fewer questions ahead of time and says so.
    public static let full = 85
    private let lock = NSLock()
    private var windows: [String: (percent: Int, resets: Date?)] = [:]
    public init() {}

    /// A `rate_limit_event` line. The share comes as 0.91 or as 91.
    public func read(_ event: [String: Any]) {
        guard let info = event["rate_limit_info"] as? [String: Any], let kind = info["rateLimitType"] as? String else { return }
        var percent: Int?
        if let u = (info["utilization"] as? NSNumber)?.doubleValue { percent = Int((u > 1.5 ? u : u * 100).rounded()) }
        if info["status"] as? String == "rejected" { percent = 100 }
        let at = (info["resetsAt"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue > 1e11 ? $0.doubleValue / 1000 : $0.doubleValue) }
        lock.withLock { if let percent { windows[kind] = (percent, at) } else { windows[kind] = nil } }
    }
    /// The fullest limit that still counts.
    public func fullest(now: Date = Date()) -> (percent: Int, resets: Date?, week: Bool)? {
        lock.withLock { windows.filter { $0.value.resets.map { $0 > now } ?? true }.max { $0.value.percent < $1.value.percent }.map { ($0.value.percent, $0.value.resets, $0.key != "five_hour") } }
    }
    public func low(now: Date = Date()) -> Bool { (fullest(now: now)?.percent ?? 0) >= Self.full }
    /// For the owner, when it is nearly used up.
    public func warning(now: Date = Date(), zone: TimeZone = .current) -> String? {
        guard let f = fullest(now: now), f.percent >= Self.full else { return nil }
        let clock = DateFormatter(); clock.locale = Locale(identifier: "en_US_POSIX"); clock.timeZone = zone; clock.dateFormat = f.week ? "EEE HH:mm" : "HH:mm"
        return "Claude plan: \(f.percent)% of its \(f.week ? "weekly" : "5-hour") limit is used." + (f.resets.map { " It resets at \(clock.string(from: $0))." } ?? "")
    }
}
