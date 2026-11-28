import AppKit
import UserNotifications

/// Builds the day's notification plan:
///  • today's word every N minutes inside the active window (only after it's logged),
///  • a few past words resurfaced at random-but-stable times,
///  • an evening nudge if nothing has been logged yet (reply inline to add a word).
/// macOS caps pending local notifications at 64, so we schedule today + tomorrow and
/// re-plan on launch, on every change, on wake, at midnight, and periodically.
@MainActor
final class NotificationScheduler: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationScheduler()

    @Published private(set) var authorization: UNAuthorizationStatus = .notDetermined
    @Published private(set) var nextReminder: Date?
    @Published private(set) var upcomingToday: Int = 0

    private let center = UNUserNotificationCenter.current()
    private var pending: Task<Void, Never>?

    enum Category {
        static let daily = "DAILY"
        static let recall = "RECALL"
        static let addWord = "ADD_WORD"
        static let suggestion = "SUGGESTION"
        static let library = "LIBRARY"
    }
    enum Action {
        static let saveSuggestion = "SAVE_SUGGESTION"
        static let useSuggestion = "USE_SUGGESTION"
        static let pauseToday = "PAUSE_TODAY"
        static let addWordInput = "ADD_WORD_INPUT"
        static let open = "OPEN"
        static let addExtraInput = "ADD_EXTRA_INPUT"
    }

    func setup() {
        center.delegate = self
        let pause = UNNotificationAction(identifier: Action.pauseToday, title: "Pause for today", options: [])
        let input = UNTextInputNotificationAction(
            identifier: Action.addWordInput, title: "Add word", options: [],
            textInputButtonTitle: "Save", textInputPlaceholder: "Today's word or phrase")
        let open = UNNotificationAction(identifier: Action.open, title: "Open WordLog", options: [.foreground])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Category.daily, actions: [
                UNTextInputNotificationAction(identifier: Action.addExtraInput, title: "Add a word", options: [],
                                              textInputButtonTitle: "Add", textInputPlaceholder: "Another word or phrase"),
                pause,
            ], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.recall, actions: [open], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.library, actions: [open], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.addWord, actions: [input, open], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.suggestion, actions: [
                UNNotificationAction(identifier: Action.saveSuggestion, title: "Save to collection", options: []),
                UNNotificationAction(identifier: Action.useSuggestion, title: "Make it today's word", options: []),
            ], intentIdentifiers: []),
        ])
        Task {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorization()
            reschedule()
        }
    }

    func requestAuthorization() {
        Task {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorization()
            reschedule()
        }
    }

    func refreshAuthorization() async {
        let s = await center.notificationSettings()
        authorization = s.authorizationStatus
    }

    /// Debounced re-plan.
    func reschedule() {
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            await apply()
        }
    }

    private func apply() async {
        await refreshAuthorization()
        center.removeAllPendingNotificationRequests()

        let store = WordStore.shared
        if store.today != nil { await clearDeliveredEveningNudges() }

        guard Prefs.enabled, authorization == .authorized || authorization == .provisional else {
            nextReminder = nil
            upcomingToday = 0
            return
        }

        let plan = buildPlan(now: Date())
        for item in plan {
            try? await center.add(item.request)
        }
        nextReminder = plan.first?.date
        upcomingToday = plan.filter { Calendar.current.isDateInToday($0.date) }.count
    }

    private func clearDeliveredEveningNudges() async {
        let delivered = await center.deliveredNotifications()
        let ids = delivered.map(\.request.identifier).filter { $0.hasPrefix("evening-") }
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    // MARK: Plan

    private struct Planned {
        let date: Date
        let request: UNNotificationRequest
    }

    private func buildPlan(now: Date) -> [Planned] {
        let cal = Calendar.current
        let store = WordStore.shared
        var plan: [Planned] = []

        let startM = Prefs.start
        let endM = max(Prefs.end, startM)
        let interval = Prefs.interval

        for offset in 0...1 {
            let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now))!
            func at(_ minutes: Int) -> Date { cal.date(byAdding: .minute, value: minutes, to: day)! }
            let entry = store.entry(for: day)

            // 1. Today's words, every `interval` minutes — rotating through the word of the day and any extras.
            let rotation = store.rotation(for: day)
            if !rotation.isEmpty, !(offset == 0 && Prefs.isPausedToday) {
                var m = startM
                var index = 0
                let total = (endM - startM) / interval + 1
                while m <= endM {
                    let t = at(m)
                    let item = rotation[index % rotation.count]
                    index += 1
                    if t > now {
                        plan.append(Planned(date: t, request: dailyRequest(item, at: t, index: index, total: total)))
                    }
                    m += interval
                }
            }

            // 2. Resurface past words at random — but stable for the day — times.
            var rng = SeededRNG(seed: UInt64(abs(Prefs.dayKey(day).hashValueStable)))
            let past = store.past(before: day)
            let n = min(Prefs.recall, past.count)
            if n > 0 {
                let picks = Array(past.shuffled(using: &rng).prefix(n))
                let window = max(endM - startM, 60)
                for (i, pick) in picks.enumerated() {
                    let slot = window / n
                    var m = startM + slot * i + Int.random(in: 0..<max(slot, 1), using: &rng)
                    let rel = (m - startM) % interval
                    if rel < 6 || rel > interval - 6 { m += interval / 2 } // keep clear of the daily pings
                    m = min(m, 24 * 60 - 1)
                    let t = at(m)
                    if t > now { plan.append(Planned(date: t, request: recallRequest(pick, at: t))) }
                }
            }

            // 3. Morning suggestion from the everyday-English deck.
            if Prefs.suggestionNotification {
                let s = store.suggestion(for: day)
                let t = at(startM + 10)
                if t > now && !store.contains(text: s.text) {
                    plan.append(Planned(date: t, request: suggestionRequest(s, at: t)))
                }
            }

            // 4. Library shelves: a few proverbs/idioms and workplace phrases spread through the day.
            for shelf in Shelf.allCases {
                let picks = store.reminderPicks(shelf, on: day, count: Prefs.perDay(shelf))
                guard !picks.isEmpty else { continue }
                var srng = SeededRNG(seed: UInt64(abs((Prefs.dayKey(day) + shelf.rawValue).hashValueStable)))
                let window = max(endM - startM, 60)
                let slot = window / picks.count
                for (i, item) in picks.enumerated() {
                    var m = startM + slot * i + Int.random(in: 0..<max(slot, 1), using: &srng)
                    let rel = (m - startM) % interval
                    if rel < 6 || rel > interval - 6 { m += interval / 2 }
                    m = min(m, 24 * 60 - 1)
                    let t = at(m)
                    if t > now { plan.append(Planned(date: t, request: libraryRequest(item, shelf: shelf, at: t))) }
                }
            }

            // 5. Evening nudge if nothing logged.
            if entry == nil {
                let t = at(Prefs.evening)
                if t > now { plan.append(Planned(date: t, request: eveningRequest(at: t))) }
            }
        }

        return Array(plan.sorted { $0.date < $1.date }.prefix(60))
    }

    private func trigger(_ date: Date) -> UNCalendarNotificationTrigger {
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return UNCalendarNotificationTrigger(dateMatching: c, repeats: false)
    }

    private func dailyRequest(_ e: WordEntry, at date: Date, index: Int, total: Int) -> UNNotificationRequest {
        let c = UNMutableNotificationContent()
        c.title = e.text
        c.subtitle = e.isExtra ? "Also learning today · \(index) of \(total)"
                               : "\(e.kind.label) of the day · \(index) of \(total)"
        c.body = !e.meaning.isEmpty ? e.meaning
            : !e.example.isEmpty ? "“\(e.example)”"
            : "Say it out loud. Use it once today."
        c.categoryIdentifier = Category.daily
        c.threadIdentifier = "today"
        c.userInfo = ["entryID": e.id.uuidString]
        if Prefs.sound { c.sound = .default }
        return UNNotificationRequest(identifier: "daily-\(Int(date.timeIntervalSince1970))", content: c, trigger: trigger(date))
    }

    private func recallRequest(_ e: WordEntry, at date: Date) -> UNNotificationRequest {
        let c = UNMutableNotificationContent()
        c.title = e.text
        c.subtitle = "Remember this? · from \(e.day.formatted(.dateTime.month(.abbreviated).day()))"
        c.body = e.meaning.isEmpty ? (e.example.isEmpty ? "Do you still remember what it means?" : "“\(e.example)”") : e.meaning
        c.categoryIdentifier = Category.recall
        c.threadIdentifier = "recall"
        c.userInfo = ["entryID": e.id.uuidString]
        if Prefs.sound { c.sound = .default }
        return UNNotificationRequest(identifier: "recall-\(Int(date.timeIntervalSince1970))", content: c, trigger: trigger(date))
    }

    private func libraryRequest(_ e: WordEntry, shelf: Shelf, at date: Date) -> UNNotificationRequest {
        let c = UNMutableNotificationContent()
        c.title = e.kind == .proverb ? "“\(e.text)”" : e.text
        c.subtitle = shelf == .sayings ? "\(e.kind.label) · Proverbs & Idioms" : "Workplace · \(e.kind.label)"
        let detail = [e.meaning, e.example.isEmpty ? "" : "“\(e.example)”"].filter { !$0.isEmpty }
        c.body = detail.isEmpty
            ? (shelf == .sayings ? "Try to use it in a conversation today." : "Find a moment to use it at work today.")
            : detail.joined(separator: "\n")
        c.categoryIdentifier = Category.library
        c.threadIdentifier = "library-\(shelf.rawValue)"
        c.userInfo = ["entryID": e.id.uuidString, "shelf": shelf.rawValue]
        if Prefs.sound { c.sound = .default }
        return UNNotificationRequest(identifier: "library-\(shelf.rawValue)-\(Int(date.timeIntervalSince1970))",
                                     content: c, trigger: trigger(date))
    }

    private func suggestionRequest(_ s: Suggestion, at date: Date) -> UNNotificationRequest {
        let c = UNMutableNotificationContent()
        c.title = "✦ \(s.text)"
        c.subtitle = "Suggested for you today"
        c.body = "\(s.meaning)\n“\(s.example)”"
        c.categoryIdentifier = Category.suggestion
        c.threadIdentifier = "suggestion"
        c.userInfo = ["suggestion": s.text]
        if Prefs.sound { c.sound = .default }
        return UNNotificationRequest(identifier: "suggestion-\(Int(date.timeIntervalSince1970))", content: c, trigger: trigger(date))
    }

    private func eveningRequest(at date: Date) -> UNNotificationRequest {
        let c = UNMutableNotificationContent()
        c.title = "What did you learn today?"
        c.body = "No word logged yet. Reply right here to capture one — it takes ten seconds."
        c.categoryIdentifier = Category.addWord
        c.threadIdentifier = "evening"
        c.sound = .default
        return UNNotificationRequest(identifier: "evening-\(Int(date.timeIntervalSince1970))", content: c, trigger: trigger(date))
    }

    func sendTest() {
        let c = UNMutableNotificationContent()
        if let e = WordStore.shared.today {
            c.title = e.text
            c.subtitle = "\(e.kind.label) of the day"
            c.body = e.meaning.isEmpty ? "This is how your reminders will look." : e.meaning
            c.categoryIdentifier = Category.daily
        } else {
            c.title = "What did you learn today?"
            c.body = "Try it: use “Add word” on this notification to log one."
            c.categoryIdentifier = Category.addWord
        }
        c.sound = .default
        let req = UNNotificationRequest(identifier: "test-\(UUID().uuidString)", content: c,
                                        trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false))
        center.add(req)
    }

    // MARK: Delegate

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let action = response.actionIdentifier
        let typed = (response as? UNTextInputNotificationResponse)?.userText
        let suggestionText = response.notification.request.content.userInfo["suggestion"] as? String
        let shelfRaw = response.notification.request.content.userInfo["shelf"] as? String
        Task { @MainActor in
            switch action {
            case Action.saveSuggestion:
                if let s = suggestionText.flatMap(Suggestions.find) { WordStore.shared.saveSuggestion(s) }
            case Action.useSuggestion:
                if let s = suggestionText.flatMap(Suggestions.find) {
                    if WordStore.shared.today == nil { WordStore.shared.useSuggestionAsToday(s) }
                    else { WordStore.shared.saveSuggestion(s) }
                }
            case Action.addWordInput, Action.addExtraInput:
                if let text = typed { WordStore.shared.quickAdd(text) }
            case Action.pauseToday:
                Prefs.pauseToday()
                self.reschedule()
            case UNNotificationDismissActionIdentifier:
                break
            default:
                Router.shared.route = shelfRaw.flatMap(Shelf.init(rawValue:)).map { .library($0) } ?? .today
                AppDelegate.shared?.showMainWindow()
            }
            completionHandler()
        }
    }
}

/// SplitMix64 — deterministic randomness so a day's recall times stay stable across re-plans.
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension String {
    /// `hashValue` is randomized per launch; this one isn't.
    var hashValueStable: Int {
        var h: UInt64 = 1469598103934665603
        for b in utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return Int(truncatingIfNeeded: h >> 1)
    }
}
