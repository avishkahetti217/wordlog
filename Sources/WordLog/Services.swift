import AppKit
import AVFoundation
import CoreServices
import ServiceManagement

/// Looks terms up in the built-in macOS Dictionary.
enum DictionaryLookup {
    static func define(_ term: String) -> String? {
        let t = term.trimmed
        guard !t.isEmpty else { return nil }
        let range = CFRange(location: 0, length: (t as NSString).length)
        guard let raw = DCSCopyTextDefinition(nil, t as CFString, range)?.takeRetainedValue() as String? else {
            return nil
        }
        // The dictionary matches sub-terms (e.g. "bite the bullet" → "bite"); only accept the exact headword.
        let headword = raw.components(separatedBy: "|").first?.trimmed.lowercased() ?? ""
        guard headword == t.lowercased() || headword.hasPrefix(t.lowercased() + " ") else { return nil }
        return clean(raw)
    }

    /// The raw output looks like: "ephemeral | əˈfem(ə)rəl | adjective [mass noun] lasting for a very short time: fashions are …"
    static func clean(_ raw: String) -> String {
        var s = raw
        // Strip "headword | pronunciation |".
        if let r = s.range(of: #"^[^|]*\|[^|]*\|\s*"#, options: .regularExpression) { s.removeSubrange(r) }
        // Strip grammar tags like [mass noun], [with object].
        s = s.replacingOccurrences(of: #"\[[^\]]*\]\s*"#, with: "", options: .regularExpression)
        s = s.trimmed
        // Drop a leading part-of-speech word so the meaning reads naturally, but keep it as a prefix tag.
        let pos = ["noun", "verb", "adjective", "adverb", "exclamation", "phrase", "preposition", "pronoun", "conjunction"]
        var prefix = ""
        for p in pos where s.lowercased().hasPrefix(p + " ") {
            prefix = "(\(p)) "
            s = String(s.dropFirst(p.count)).trimmed
            break
        }
        // Drop inflection groups like "(runs) (past; ran | ran |)".
        if let r = s.range(of: #"^(\([^)]*\)\s*)+"#, options: .regularExpression) { s.removeSubrange(r) }
        // Remove a leading sense number like "1 ".
        if let first = s.first, first.isNumber, s.dropFirst().first == " " { s = String(s.dropFirst(2)) }
        // Cut at the first example colon or sentence end.
        if let idx = s.firstIndex(where: { $0 == ":" || $0 == "." || $0 == "▸" || $0 == "•" }),
           s.distance(from: s.startIndex, to: idx) > 12 {
            s = String(s[..<idx])
        }
        if s.count > 220 { s = String(s.prefix(220)) + "…" }
        return (prefix + s).trimmed
    }
}

@MainActor
final class Speaker {
    static let shared = Speaker()
    private let synth = AVSpeechSynthesizer()

    func speak(_ text: String) {
        synth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.rate = 0.42
        synth.speak(u)
    }
}

enum Clipboard {
    static func copy(_ s: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }
}

enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) throws {
        if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    }

    /// On first run from /Applications, turn on "open at login" so reminders keep flowing.
    static func setupOnFirstRunIfInstalled() {
        let d = UserDefaults.standard
        guard !d.bool(forKey: Prefs.didSetupLoginItem),
              Bundle.main.bundlePath.hasPrefix("/Applications") else { return }
        try? set(true)
        d.set(true, forKey: Prefs.didSetupLoginItem)
    }
}
