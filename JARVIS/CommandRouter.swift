import AppKit

nonisolated enum CommandRouter {
    static func run(_ text: String, _ low: String) {
        func rest(_ verb: String) -> String? {
            low.hasPrefix(verb + " ") ? String(text.dropFirst(verb.count + 1)) : nil
        }
        let keys: [String: (CGKeyCode, CGEventFlags)] = [
            "select all": (0, .maskCommand), "copy": (8, .maskCommand),
            "paste": (9, .maskCommand), "cut": (7, .maskCommand),
            "undo": (6, .maskCommand), "save": (1, .maskCommand),
            "delete": (51, []), "new line": (36, [])
        ]
        if low == "quit sphere" || low == "quit jarvis" {
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
        else if let k = keys[low] { SystemActions.press(k.0, k.1) }
        else if let name = rest("open") { SystemActions.openApp(name) }
        else if let name = rest("close") { SystemActions.closeApp(name) }
        else if let words = rest("select") { SystemActions.select(words) }
        else if let words = rest("type") ?? rest("replace with") { SystemActions.typeText(words) }
    }
}
