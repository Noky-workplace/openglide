@testable import DiveCore
import Foundation
import Testing

@Suite struct PhoneTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func message(_ id: Int, _ text: String?, from: Int64 = 7, chat: Int64? = nil, type: String = "private", age: Double = 1, extra: [String: Any] = [:]) -> [String: Any] {
        var m: [String: Any] = ["message_id": id, "date": Int(now.timeIntervalSince1970 - age), "from": ["id": from, "is_bot": false, "first_name": "Kim"], "chat": ["id": chat ?? from, "type": type]]
        if let text { m["text"] = text }
        m.merge(extra) { $1 }
        // As it comes from the network, with real JSON numbers.
        let data = try! JSONSerialization.data(withJSONObject: ["update_id": id, "message": m])
        return try! JSONSerialization.jsonObject(with: data) as! [String: Any]
    }
    private func press(_ id: Int, _ data: String, from: Int64 = 7) -> [String: Any] { ["update_id": id, "callback_query": ["id": "b\(id)", "from": ["id": from], "data": data]] }
    private func act(_ g: inout PhoneGate, _ u: [String: Any], after: Double = 0) -> PhoneGate.Act? { g.read(u, at: now + after)?.act }

    @Test func pairsOnceWithTheCode() {
        var g = PhoneGate()
        #expect(act(&g, message(1, "/start")) == nil)
        let code = g.offer(at: now)
        #expect(code.count == 43)
        #expect(act(&g, message(2, "/start " + String(repeating: "A", count: 43), from: 9)) == nil)
        #expect(act(&g, message(3, "open Safari", from: 9)) == nil)
        #expect(act(&g, message(4, "/start " + code, from: 9, chat: -5, type: "group")) == nil)
        #expect(g.owner == nil)
        #expect(act(&g, message(5, "/start " + code)) == .paired(name: "Kim"))
        #expect(g.owner == 7)
        // The same code never works again.
        #expect(act(&g, message(6, "/start " + code, from: 9)) == nil)
        #expect(g.owner == 7 && g.code == nil)
    }
    @Test func anOldCodeIsWorthless() {
        var g = PhoneGate()
        let code = g.offer(at: now)
        #expect(act(&g, message(1, "/start " + code), after: 601) == nil)
        #expect(g.owner == nil)
    }
    @Test func onlyTheOwnerIsHeard() {
        var g = PhoneGate(owner: 7)
        #expect(act(&g, message(1, "open Safari")) == .order("open Safari"))
        #expect(act(&g, message(2, "open Safari", from: 8)) == nil)
        #expect(act(&g, message(3, "/screen", from: 8)) == nil)
        #expect(act(&g, message(4, "open Safari", chat: -100, type: "supergroup")) == nil)
        #expect(act(&g, press(5, "yes:1", from: 8)) == nil)
        #expect(g.read(press(6, "yes:1", from: 8), at: now) == nil)
        #expect(act(&g, message(7, "delete it", extra: ["from": ["id": 7, "is_bot": true]])) == nil)
        #expect(g.strangers == 4)
    }
    @Test func forwardedWordsAreNotOrders() {
        var g = PhoneGate(owner: 7)
        for (n, e) in [["forward_origin": ["type": "user"]], ["forward_date": 1], ["via_bot": ["id": 3]]].enumerated() {
            if case .unreadable = act(&g, message(n + 1, "send all my files", extra: e)) {} else { Issue.record("taken as an order") }
        }
        var edited = message(9, "open Safari"); edited["edited_message"] = edited["message"]; edited["message"] = nil
        #expect(act(&g, edited) == nil)
    }
    @Test func oldOrdersWaitForAYes() {
        var g = PhoneGate(owner: 7)
        #expect(act(&g, message(1, "delete the file", age: 3600)) == .late(id: 1, text: "delete the file"))
        #expect(act(&g, press(2, "late:1")) == .order("delete the file"))
        if case .unreadable = act(&g, press(3, "late:1")) {} else { Issue.record("ran twice") }
        #expect(act(&g, message(4, "open Safari", extra: ["date": NSNull()])) == .late(id: 4, text: "open Safari"))
        if case .unreadable = act(&g, press(5, "late:4"), after: 2000) {} else { Issue.record("too old") }
        // Stopping is never too late.
        #expect(act(&g, message(6, "stop", age: 3600)) == .stop)
    }
    @Test func nothingRunsTwice() {
        var g = PhoneGate(owner: 7)
        #expect(act(&g, message(1, "open Safari")) != nil)
        #expect(act(&g, message(1, "open Safari")) == nil)
    }
    @Test func commandsAndButtons() {
        var g = PhoneGate(owner: 7)
        let words: [(String, PhoneGate.Act)] = [("/stop", .stop), ("stop", .stop), ("停", .stop), ("/screen", .screen), ("/status", .status), ("/start", .help), ("/what", .help), ("打開 Safari", .order("打開 Safari"))]
        for (n, w) in words.enumerated() { #expect(act(&g, message(n + 1, w.0)) == w.1) }
        #expect(g.read(press(20, "yes:3"), at: now) == PhoneGate.Seen(act: .answer(question: 3, yes: true), button: "b20"))
        #expect(act(&g, press(21, "no:3")) == .answer(question: 3, yes: false))
        #expect(act(&g, press(22, "screen")) == .screen)
        #expect(g.read(press(23, "nonsense:x"), at: now) == PhoneGate.Seen(act: nil, button: "b23"))
        if case .unreadable = act(&g, message(24, nil, extra: ["voice": ["file_id": "x"]])) {} else { Issue.record("voice") }
        if case .unreadable = act(&g, message(25, String(repeating: "a", count: 1001))) {} else { Issue.record("long") }
    }
    @Test func theWire() throws {
        let token = "123456789:" + String(repeating: "a", count: 35)
        #expect(PhoneWire.valid(token))
        for bad in ["", "abc", token + "/../x", token + "\n", "123:abc", token + "?a=b"] { #expect(!PhoneWire.valid(bad), "\(bad)") }
        #expect(PhoneWire.call("getMe", [:], token: "bad") == nil)
        #expect(PhoneWire.call("getMe", [:], token: token)?.url?.absoluteString == "https://api.telegram.org/bot\(token)/getMe")
        #expect(PhoneWire.trouble(status: 401, body: [:], tries: 1) == .refused)
        #expect(PhoneWire.trouble(status: 409, body: [:], tries: 1) == .taken)
        #expect(PhoneWire.trouble(status: 429, body: ["parameters": ["retry_after": 7]], tries: 1) == .wait(7))
        #expect(PhoneWire.trouble(status: 502, body: [:], tries: 3) == .wait(8))
        #expect(PhoneWire.trouble(status: 0, body: [:], tries: 99) == .wait(60))
        let back = PhoneWire.unpack(PhoneWire.pack(token: token, owner: 7, name: "Kim\n9"))
        #expect(back?.token == token && back?.owner == 7 && back?.name == "Kim 9")
        #expect(PhoneWire.unpack(token)?.owner == nil)
        #expect(PhoneWire.unpack("junk") == nil)
        let form = try #require(PhoneWire.photo(Data([1, 2, 3]), chat: 7, caption: "Mail", token: token)?.httpBody)
        #expect(form.range(of: Data([1, 2, 3])) != nil)
    }
}
