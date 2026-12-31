import AppKit
import DiveCore
import SwiftUI

// OpenGlide's own texts are written in English in the views. These take the place of SwiftUI's own versions, which would look
// for a translation file, and show the text in the language of the window. Texts are in DiveCore/ChineseTexts.swift.
// `Text(verbatim:)` shows words that are not OpenGlide's own.

extension Text { init(_ english: String) { self.init(verbatim: tr(english)) } }
extension Button where Label == Text {
    init(_ english: String, action: @escaping @MainActor () -> Void) { self.init(action: action) { Text(english) } }
}
extension Toggle where Label == Text {
    init(_ english: String, isOn: Binding<Bool>) { self.init(isOn: isOn) { Text(english) } }
}
extension TextField where Label == Text {
    init(_ english: String, text: Binding<String>, prompt: Text? = nil) { self.init(text: text, prompt: prompt) { Text(english) } }
}
extension SecureField where Label == Text {
    init(_ english: String, text: Binding<String>, prompt: Text? = nil) { self.init(text: text, prompt: prompt) { Text(english) } }
}
extension Label where Title == Text, Icon == Image {
    init(_ english: String, systemImage: String) { self.init { Text(english) } icon: { Image(systemName: systemImage) } }
}
extension Picker where Label == Text {
    init(_ english: String, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) { self.init(selection: selection, content: content) { Text(english) } }
}
extension Menu where Label == Text {
    init(_ english: String, @ViewBuilder content: () -> Content) { self.init(content: content) { Text(english) } }
}
extension Section where Parent == Text, Content: View, Footer == EmptyView {
    init(_ english: String, @ViewBuilder content: () -> Content) { self.init(content: content) { Text(english) } }
}
extension View {
    func accessibilityLabel(_ english: String) -> some View { accessibilityLabel(Text(english)) }
    func accessibilityHint(_ english: String) -> some View { accessibilityHint(Text(english)) }
    func help(_ english: String) -> some View { help(Text(english)) }
}

/// The menus are not views. Each text in them is set again when the owner picks another language.
@MainActor enum MenuWords {
    private static var each: [() -> Void] = []
    static func add(_ set: @escaping () -> Void) { set(); each.append(set) }
    static func name(_ item: NSMenuItem, _ english: String) { add { item.title = tr(english) } }
    static func refresh() { each.forEach { $0() } }
}

/// The language of the window, menus and bar.
struct InterfaceRow: View {
    @AppStorage(Interface.key) private var chosen = ""
    var body: some View {
        SettingRow("Interface language", symbol: "character.bubble.fill", tint: .blue, detail: "The language of OpenGlide's own texts. The language you speak is under Listening.") {
            Picker("Interface language", selection: Binding(get: { chosen }, set: { chosen = $0; MenuWords.refresh() })) {
                ForEach(Interface.allCases, id: \.rawValue) { Text($0.name).tag($0.rawValue) }
            }
            .labelsHidden().fixedSize()
        }
    }
}
