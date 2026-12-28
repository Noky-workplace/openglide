import AppKit
import DiveCore
import SwiftUI

/// Gemini listens to the owner. Needs a free Gemini key, whichever AI does the work.
struct HearingRow<M: DiveModel>: View {
    @ObservedObject var engine: M
    @State private var note = ""

    var body: some View {
        if engine.hasEarKey {
            ToggleRow(title: "AI listening", symbol: "ear.fill", tint: .purple, detail: "Google Gemini hears you, and knows the names of your apps.", badge: "Recommended",
                      isOn: Binding(get: { engine.aiHears }, set: { engine.setAIHears($0) }))
        } else {
            SettingRow("AI listening", symbol: "ear.fill", tint: .purple,
                       detail: note.isEmpty ? "Google Gemini hears you far better than Apple speech. Copy a free key, then press Paste Key. Your voice goes to Google." : note, badge: "Recommended") {
                HStack(spacing: 6) {
                    Button("Get a Key") { if let p = KeyHelp.provider(for: try? ModelChoice.gemini().server()) { NSWorkspace.shared.open(p.page) } }
                    Button("Paste Key") { paste() }
                }
                .fixedSize()
            }
        }
    }

    /// The clipboard text is never shown.
    private func paste() {
        guard let key = KeyHelp.key(in: NSPasteboard.general.string(forType: .string) ?? "", for: try? ModelChoice.gemini().server()) else {
            note = "The clipboard has no Gemini key. Copy it, then press Paste Key."
            return
        }
        do { try engine.saveEarKey(key); note = "" } catch { note = error.localizedDescription }
    }
}
