import Foundation
import SwiftUI

enum EntryKind: String, Codable, CaseIterable, Identifiable {
    case word, phrase
    case proverb, idiom          // Library: Proverbs & Idioms
    case workPhrase, starter     // Library: Workplace
    var id: String { rawValue }

    var label: String {
        switch self {
        case .word: "Word"
        case .phrase: "Phrase"
        case .proverb: "Proverb"
        case .idiom: "Idiom"
        case .workPhrase: "Phrase"
        case .starter: "Conversation starter"
        }
    }
    /// Short label for segmented pickers.
    var shortLabel: String { self == .starter ? "Starter" : label }

    /// Kinds available for daily words.
    static let daily: [EntryKind] = [.word, .phrase]

    /// Which library shelf this kind lives on (nil = daily words).
    var shelf: Shelf? {
        switch self {
        case .word, .phrase: nil
        case .proverb, .idiom: .sayings
        case .workPhrase, .starter: .workplace
        }
    }
}

struct WordEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var text: String
    var meaning: String = ""
    var example: String = ""
    var kind: EntryKind = .word
    /// Start of the day this entry belongs to.
    var day: Date
    var createdAt = Date()
    /// nil/.mine = the user's own word of the day; .suggested = saved from daily suggestions.
    var source: EntrySource? = nil

    var isSuggested: Bool { source == .suggested }
    var isExtra: Bool { source == .extra }
    /// The day's main word of the day.
    var isMain: Bool { (source == nil || source == .mine) && isDaily }
    /// Daily words (word of the day, extras, saved suggestions) as opposed to library items.
    var isDaily: Bool { kind.shelf == nil }
    var shelf: Shelf? { kind.shelf }
}

enum EntrySource: String, Codable {
    case mine, suggested, extra, library
}

struct MonthGroup: Identifiable, Hashable {
    let month: Date
    let entries: [WordEntry]
    var id: Date { month }
}

@MainActor
final class WordStore: ObservableObject {
    static let shared = WordStore()

    /// Sorted newest first.
    @Published private(set) var entries: [WordEntry] = []

    private let fileURL: URL
    private var cal: Calendar { Calendar.current }

    private init() {
        var base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WordLog", isDirectory: true)
        #if DEBUG
        if let dir = ProcessInfo.processInfo.environment["WORDLOG_DATA_DIR"] { base = URL(fileURLWithPath: dir) }
        #endif
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent("entries.json")
        load()
    }

    var dataFolderURL: URL { fileURL.deletingLastPathComponent() }

    // MARK: Queries

    var today: WordEntry? { entry(for: Date()) }

    /// The user's own word for that day (saved suggestions don't count).
    func entry(for date: Date) -> WordEntry? {
        entries.first { $0.isMain && cal.isDate($0.day, inSameDayAs: date) }
    }

    /// Additional words/phrases logged for that day, oldest first.
    func extras(for date: Date) -> [WordEntry] {
        entries.filter { $0.isExtra && cal.isDate($0.day, inSameDayAs: date) }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Everything the day's reminders rotate through: word of the day first, then extras.
    func rotation(for date: Date) -> [WordEntry] {
        [entry(for: date)].compactMap { $0 } + extras(for: date)
    }

    func entry(id: UUID) -> WordEntry? { entries.first { $0.id == id } }

    func contains(text: String) -> Bool {
        let t = text.lowercased()
        return entries.contains { $0.text.lowercased() == t }
    }

    /// Lower-cased texts of everything added before the given day.
    func knownTexts(before day: Date) -> Set<String> {
        let start = cal.startOfDay(for: day)
        return Set(entries.filter { $0.createdAt < start }.map { $0.text.lowercased() })
    }

    func suggestion(for day: Date) -> Suggestion {
        let offset = Calendar.current.isDateInToday(day) ? Prefs.todaySuggestionOffset : 0
        return Suggestions.pick(for: day, offset: offset, known: knownTexts(before: day))
    }

    /// Daily words only (excludes the Library shelves).
    var daily: [WordEntry] { entries.filter(\.isDaily) }

    func entries(inMonth month: Date) -> [WordEntry] {
        daily.filter { cal.isDate($0.day, equalTo: month, toGranularity: .month) }
    }

    /// Months that have entries, plus the current month (so it can always be browsed / back-filled).
    var months: [MonthGroup] {
        var dict = Dictionary(grouping: daily) { cal.dateInterval(of: .month, for: $0.day)!.start }
        let thisMonth = cal.dateInterval(of: .month, for: Date())!.start
        if dict[thisMonth] == nil { dict[thisMonth] = [] }
        return dict
            .map { MonthGroup(month: $0.key, entries: $0.value.sorted { $0.day > $1.day }) }
            .sorted { $0.month > $1.month }
    }

    var thisMonthCount: Int { entries(inMonth: Date()).count }

    /// Consecutive days with an entry, ending today (or yesterday if today isn't logged yet).
    var streak: Int {
        var day = cal.startOfDay(for: Date())
        if entry(for: day) == nil { day = cal.date(byAdding: .day, value: -1, to: day)! }
        var count = 0
        while entry(for: day) != nil {
            count += 1
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    func past(before day: Date) -> [WordEntry] {
        let start = cal.startOfDay(for: day)
        return daily.filter { $0.day < start }
    }

    func randomPast(excluding: WordEntry? = nil) -> WordEntry? {
        let pool = past(before: Date()).filter { $0.id != excluding?.id }
        return pool.randomElement() ?? past(before: Date()).first
    }

    // MARK: Mutations

    @discardableResult
    func upsert(day: Date, text: String, meaning: String, example: String, kind: EntryKind) -> WordEntry {
        let d = cal.startOfDay(for: day)
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let meaning = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        let example = example.trimmingCharacters(in: .whitespacesAndNewlines)
        let result: WordEntry
        if let i = entries.firstIndex(where: { $0.isMain && cal.isDate($0.day, inSameDayAs: d) }) {
            entries[i].text = text
            entries[i].meaning = meaning
            entries[i].example = example
            entries[i].kind = kind
            result = entries[i]
        } else {
            result = WordEntry(text: text, meaning: meaning, example: example, kind: kind, day: d)
            entries.append(result)
            entries.sort { $0.day > $1.day }
        }
        persist()
        return result
    }

    func update(id: UUID, text: String, meaning: String, example: String, kind: EntryKind) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[i].text = text.trimmed
        entries[i].meaning = meaning.trimmed
        entries[i].example = example.trimmed
        entries[i].kind = kind
        persist()
    }

    func addExtra(text: String, meaning: String, example: String, kind: EntryKind, day: Date = Date()) {
        let t = text.trimmed
        guard !t.isEmpty, !rotation(for: day).contains(where: { $0.text.lowercased() == t.lowercased() }) else { return }
        entries.append(WordEntry(text: t, meaning: meaning.trimmed, example: example.trimmed, kind: kind,
                                 day: cal.startOfDay(for: day), source: .extra))
        entries.sort { $0.day > $1.day }
        persist()
    }

    /// Quick add from a text field or notification: becomes the word of the day if there isn't one yet.
    func quickAdd(_ text: String) {
        let t = text.trimmed
        guard !t.isEmpty else { return }
        let meaning = DictionaryLookup.define(t) ?? ""
        let kind: EntryKind = t.contains(" ") ? .phrase : .word
        if today == nil { upsert(day: Date(), text: t, meaning: meaning, example: "", kind: kind) }
        else { addExtra(text: t, meaning: meaning, example: "", kind: kind) }
    }

    func saveSuggestion(_ s: Suggestion) {
        guard !contains(text: s.text) else { return }
        entries.append(WordEntry(text: s.text, meaning: s.meaning, example: s.example, kind: s.kind,
                                 day: cal.startOfDay(for: Date()), source: .suggested))
        entries.sort { $0.day > $1.day }
        persist()
    }

    func useSuggestionAsToday(_ s: Suggestion) {
        upsert(day: Date(), text: s.text, meaning: s.meaning, example: s.example, kind: s.kind)
    }

    func insert(_ entry: WordEntry) {
        entries.append(entry)
        entries.sort { $0.day > $1.day }
        persist()
    }

    func delete(_ entry: WordEntry) {
        entries.removeAll { $0.id == entry.id }
        persist()
    }

    // MARK: Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        if let list = try? dec.decode([WordEntry].self, from: data) {
            entries = list.sorted { $0.day > $1.day }
        }
    }

    private func persist() {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(entries) {
            try? data.write(to: fileURL, options: .atomic)
        }
        NotificationScheduler.shared.reschedule()
    }
}

// MARK: - Preferences

enum Prefs {
    static let startMinutes = "startMinutes"
    static let endMinutes = "endMinutes"
    static let intervalMinutes = "intervalMinutes"
    static let recallCount = "recallCount"
    static let eveningMinutes = "eveningMinutes"
    static let remindersEnabled = "remindersEnabled"
    static let reminderSound = "reminderSound"
    static let pausedDay = "pausedDay"
    static let didSetupLoginItem = "didSetupLoginItem"
    static let suggestionsEnabled = "suggestionsEnabled"
    static let suggestionNotify = "suggestionNotify"
    static let suggestionOffset = "suggestionOffset"
    static let suggestionOffsetDay = "suggestionOffsetDay"
    static let sayingsPerDay = "sayingsPerDay"
    static let workplacePerDay = "workplacePerDay"

    static let defaults: [String: Any] = [
        startMinutes: 8 * 60,
        endMinutes: 22 * 60,
        intervalMinutes: 30,
        recallCount: 4,
        eveningMinutes: 20 * 60,
        remindersEnabled: true,
        reminderSound: false,
        pausedDay: "",
        suggestionsEnabled: true,
        suggestionNotify: true,
        suggestionOffset: 0,
        suggestionOffsetDay: "",
        sayingsPerDay: 3,
        workplacePerDay: 3,
    ]

    static func perDay(_ shelf: Shelf) -> Int {
        d.integer(forKey: shelf == .sayings ? sayingsPerDay : workplacePerDay)
    }

    static var suggestions: Bool { d.bool(forKey: suggestionsEnabled) }
    static var suggestionNotification: Bool { suggestions && d.bool(forKey: suggestionNotify) }

    /// "Show another" bumps an offset that only applies to today.
    static var todaySuggestionOffset: Int {
        d.string(forKey: suggestionOffsetDay) == dayKey(Date()) ? d.integer(forKey: suggestionOffset) : 0
    }
    static func nextSuggestion() {
        let next = todaySuggestionOffset + 1
        d.set(dayKey(Date()), forKey: suggestionOffsetDay)
        d.set(next, forKey: suggestionOffset)
    }

    static func register() { UserDefaults.standard.register(defaults: defaults) }

    private static var d: UserDefaults { .standard }
    static var start: Int { d.integer(forKey: startMinutes) }
    static var end: Int { d.integer(forKey: endMinutes) }
    static var interval: Int { max(5, d.integer(forKey: intervalMinutes)) }
    static var recall: Int { d.integer(forKey: recallCount) }
    static var evening: Int { d.integer(forKey: eveningMinutes) }
    static var enabled: Bool { d.bool(forKey: remindersEnabled) }
    static var sound: Bool { d.bool(forKey: reminderSound) }

    static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    static var isPausedToday: Bool { d.string(forKey: pausedDay) == dayKey(Date()) }
    static func pauseToday() { d.set(dayKey(Date()), forKey: pausedDay) }
    static func resume() { d.set("", forKey: pausedDay) }
}

// MARK: - Navigation

enum Route: Hashable {
    case today, collection, month(Date), library(Shelf), settings
}

@MainActor
final class Router: ObservableObject {
    static let shared = Router()
    @Published var route: Route = .today
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
