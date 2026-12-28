import AppKit

nonisolated enum SystemActions {
    static func openApp(_ name: String) {
        for folder in ["/Applications", "/System/Applications",
                       "/System/Applications/Utilities", "/System/Cryptexes/App/System/Applications"] {
            let files = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
            if let file = files.first(where: { $0.lowercased() == name.lowercased() + ".app" }) {
                NotificationCenter.default.post(name: Notification.Name("jarvisText"),
                                                object: "Opening \(file.dropLast(4))…")
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: folder + "/" + file),
                                                   configuration: .init())
                return
            }
        }
    }

    static func closeApp(_ name: String) {
        for app in NSWorkspace.shared.runningApplications
        where app.localizedName?.lowercased() == name.lowercased() { app.terminate() }
    }

    static func press(_ key: CGKeyCode, _ flags: CGEventFlags) {
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
            e?.flags = flags
            e?.post(tap: .cghidEventTap)
        }
    }

    static func typeText(_ words: String) {
        for ch in words {
            let units = Array(String(ch).utf16)
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)
                e?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                e?.post(tap: .cghidEventTap)
            }
        }
    }

    static func select(_ words: String) {
        var focused: CFTypeRef?
        AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(),
                                      kAXFocusedUIElementAttribute as CFString, &focused)
        guard let focused else { return }
        let element = focused as! AXUIElement
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value)
        guard let full = value as? String else { return }
        let found = (full as NSString).range(of: words, options: [.caseInsensitive, .backwards])
        guard found.location != NSNotFound else { return }
        var range = CFRange(location: found.location, length: found.length)
        if let ax = AXValueCreate(.cfRange, &range) {
            AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, ax)
        }
    }
}
