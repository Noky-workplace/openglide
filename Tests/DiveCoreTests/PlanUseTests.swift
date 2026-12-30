import Foundation
import Testing
@testable import DiveCore

@Test func planUseWarnsUntilTheReset() {
    let p = PlanUse(), now = Date(timeIntervalSince1970: 1_798_646_600), zone = TimeZone(identifier: "Asia/Hong_Kong")!
    #expect(p.warning(now: now) == nil && !p.low(now: now))
    p.read(["rate_limit_info": ["status": "allowed_warning", "rateLimitType": "five_hour", "utilization": 0.91, "resetsAt": 1_798_652_400]])
    p.read(["rate_limit_info": ["status": "allowed_warning", "rateLimitType": "seven_day", "utilization": 56, "resetsAt": 1_799_000_000]])
    #expect(p.low(now: now) && p.warning(now: now, zone: zone) == "Claude plan: 91% of its 5-hour limit is used. It resets at 01:40.")
    #expect(!p.low(now: Date(timeIntervalSince1970: 1_798_652_401)))
    p.read(["rate_limit_info": ["status": "rejected", "rateLimitType": "five_hour", "resetsAt": 1_798_652_400]])
    #expect(p.fullest(now: now)?.percent == 100)
    p.read(["rate_limit_info": ["status": "allowed", "rateLimitType": "five_hour"]]); p.read(["odd": 1])
    #expect(!p.low(now: now))
}
