import SwiftUI

/// Library shelves: collections that aren't tied to a day, each with its own reminders.
enum Shelf: String, Codable, CaseIterable, Identifiable, Hashable {
    case sayings, workplace
    var id: String { rawValue }

    var title: String { self == .sayings ? "Proverbs & Idioms" : "Workplace" }
    var icon: String { self == .sayings ? "quote.bubble.fill" : "briefcase.fill" }
    var kinds: [EntryKind] { self == .sayings ? [.proverb, .idiom] : [.workPhrase, .starter] }
    var tint: Color { self == .sayings ? .wlAmber : .teal }
    var gradient: LinearGradient {
        self == .sayings
            ? LinearGradient(colors: [.wlAmber, .wlPink], startPoint: .topLeading, endPoint: .bottomTrailing)
            : LinearGradient(colors: [.teal, .wlBlue], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var blurb: String {
        self == .sayings
            ? "Wisdom and colour for your conversations. Capture proverbs and idioms as you meet them."
            : "Phrases and conversation starters that make you sound clear, warm and confident at work."
    }
    var addTitle: String { self == .sayings ? "Add a proverb or idiom" : "Add a workplace phrase" }
    var meaningLabel: String { self == .sayings ? "What it means" : "When to use it" }
    var meaningPlaceholder: String {
        self == .sayings ? "The meaning in plain words" : "e.g. To politely disagree in a meeting"
    }
    var exampleLabel: String { self == .sayings ? "Example" : "Example in context" }
    var examplePlaceholder: String {
        self == .sayings ? "Optional — how you'd use it" : "Optional — a full sentence you might say"
    }
    func placeholder(for kind: EntryKind) -> String {
        switch kind {
        case .proverb: "e.g. Actions speak louder than words"
        case .idiom: "e.g. Spill the beans"
        case .starter: "e.g. How did you get into this field?"
        default: "e.g. Let's circle back on this"
        }
    }

    /// Best guess at kind for quick capture (editable later).
    func inferKind(_ text: String) -> EntryKind {
        switch self {
        case .sayings: text.split(separator: " ").count >= 5 ? .proverb : .idiom
        case .workplace: text.trimmed.hasSuffix("?") ? .starter : .workPhrase
        }
    }

    var ideas: [Suggestion] { self == .sayings ? LibraryIdeas.sayings : LibraryIdeas.workplace }

    /// Built-in ideas are listed in order: proverbs then idioms; phrases then conversation starters.
    func kind(ofIdea idea: Suggestion) -> EntryKind {
        let i = ideas.firstIndex(of: idea) ?? 0
        switch self {
        case .sayings: return i < LibraryIdeas.proverbCount ? .proverb : .idiom
        case .workplace: return i < LibraryIdeas.workPhraseCount ? .workPhrase : .starter
        }
    }
}

extension WordStore {
    func items(in shelf: Shelf) -> [WordEntry] {
        entries.filter { $0.shelf == shelf }.sorted { $0.createdAt > $1.createdAt }
    }

    func addToLibrary(text: String, meaning: String, example: String, kind: EntryKind) {
        let t = text.trimmed
        guard !t.isEmpty, let shelf = kind.shelf,
              !items(in: shelf).contains(where: { $0.text.lowercased() == t.lowercased() }) else { return }
        insert(WordEntry(text: t, meaning: meaning.trimmed, example: example.trimmed, kind: kind,
                         day: Calendar.current.startOfDay(for: Date()), source: .library))
    }

    func quickAddToLibrary(_ text: String, shelf: Shelf) {
        addToLibrary(text: text, meaning: "", example: "", kind: shelf.inferKind(text))
    }

    /// Items to remind about on a given day: anything added in the last 3 days first (fresh items
    /// need more repetition), then a rotation that walks through the whole shelf over successive days.
    func reminderPicks(_ shelf: Shelf, on day: Date, count n: Int) -> [WordEntry] {
        let all = items(in: shelf).filter { $0.createdAt < Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: day))! }
        guard n > 0, !all.isEmpty else { return [] }
        let cal = Calendar.current
        let freshCutoff = cal.date(byAdding: .day, value: -3, to: cal.startOfDay(for: day))!
        let fresh = all.filter { $0.createdAt >= freshCutoff }
        let rest = all.filter { $0.createdAt < freshCutoff }.sorted { $0.createdAt < $1.createdAt }
        var picks = Array(fresh.prefix(n))
        if picks.count < n, !rest.isEmpty {
            let ref = cal.date(from: DateComponents(year: 2024, month: 1, day: 1))!
            let dayIndex = max(0, cal.dateComponents([.day], from: ref, to: cal.startOfDay(for: day)).day ?? 0)
            let start = (dayIndex * n) % rest.count
            for k in 0..<min(n - picks.count, rest.count) {
                picks.append(rest[(start + k) % rest.count])
            }
        }
        return picks
    }
}

/// Starter ideas shown in each shelf, one click to add.
enum LibraryIdeas {
    static let proverbCount = 10
    static let workPhraseCount = 12

    static let sayings: [Suggestion] = [
        .init(text: "Actions speak louder than words", meaning: "What you do matters more than what you say", example: "He promised to help — but actions speak louder than words."),
        .init(text: "Rome wasn't built in a day", meaning: "Important things take time and patience", example: "The new process will feel slow at first; Rome wasn't built in a day."),
        .init(text: "Don't put all your eggs in one basket", meaning: "Don't rely on a single plan or resource", example: "Apply to a few roles — don't put all your eggs in one basket."),
        .init(text: "Two heads are better than one", meaning: "Working together gives better results", example: "Let's pair on it — two heads are better than one."),
        .init(text: "Every cloud has a silver lining", meaning: "Something good can come from a bad situation", example: "The delay gave us time to polish it — every cloud has a silver lining."),
        .init(text: "Where there's a will, there's a way", meaning: "Determination will find a solution", example: ""),
        .init(text: "The early bird catches the worm", meaning: "Those who act early gain the advantage", example: ""),
        .init(text: "Don't count your chickens before they hatch", meaning: "Don't rely on something good before it actually happens", example: "The client hasn't signed yet — don't count your chickens."),
        .init(text: "When in Rome, do as the Romans do", meaning: "Follow the customs of the place you're in", example: ""),
        .init(text: "A picture is worth a thousand words", meaning: "An image can explain more than a description", example: "Add a diagram — a picture is worth a thousand words."),
        .init(text: "spill the beans", meaning: "to reveal a secret", example: "Come on, spill the beans — who got the promotion?"),
        .init(text: "a piece of cake", meaning: "something very easy", example: "The setup was a piece of cake."),
        .init(text: "beat around the bush", meaning: "to avoid saying something directly", example: "Stop beating around the bush and tell me what happened."),
        .init(text: "burn the midnight oil", meaning: "to work late into the night", example: "We burned the midnight oil before the launch."),
        .init(text: "cost an arm and a leg", meaning: "to be very expensive", example: "That conference costs an arm and a leg."),
        .init(text: "let the cat out of the bag", meaning: "to reveal a secret by mistake", example: "I let the cat out of the bag about the surprise party."),
        .init(text: "barking up the wrong tree", meaning: "looking for a solution or cause in the wrong place", example: "If you think it's the database, you're barking up the wrong tree."),
        .init(text: "miss the boat", meaning: "to miss an opportunity", example: "Register today or you'll miss the boat."),
        .init(text: "the best of both worlds", meaning: "a situation with the advantages of two different things", example: "Hybrid work gives us the best of both worlds."),
        .init(text: "a drop in the ocean", meaning: "a very small amount compared to what's needed", example: "Our donation is a drop in the ocean, but it helps."),
    ]

    static let workplace: [Suggestion] = [
        .init(text: "Let's circle back on this", meaning: "To return to a topic later, once you have more information", example: "We're short on time — let's circle back on this on Thursday."),
        .init(text: "Could you walk me through it?", meaning: "To ask someone to explain something step by step", example: "Could you walk me through how the pricing works?"),
        .init(text: "Just to make sure I understand…", meaning: "To check your understanding before moving on", example: "Just to make sure I understand — we're launching in two phases?"),
        .init(text: "I'd love to get your take on this", meaning: "To invite someone's opinion respectfully", example: "I'd love to get your take on this draft before Friday."),
        .init(text: "I see where you're coming from, but…", meaning: "To disagree politely while acknowledging their view", example: "I see where you're coming from, but the timeline worries me."),
        .init(text: "Can we align on next steps?", meaning: "To end a meeting with clear actions and owners", example: "Before we wrap up, can we align on next steps?"),
        .init(text: "Thanks for flagging this", meaning: "To appreciate someone raising an issue early", example: "Thanks for flagging this — I'll look into it today."),
        .init(text: "Let me loop in the right person", meaning: "To bring someone else into the conversation", example: "Good question — let me loop in the right person from finance."),
        .init(text: "Building on that point…", meaning: "To add to someone's idea and give them credit", example: "Building on Priya's point, we could also test it with clients."),
        .init(text: "Would it help if I…?", meaning: "To offer help without taking over", example: "Would it help if I drafted the summary?"),
        .init(text: "I'll keep you posted", meaning: "To promise updates as things progress", example: "Still waiting on legal — I'll keep you posted."),
        .init(text: "That's a fair point", meaning: "To acknowledge a good argument gracefully", example: "That's a fair point — let's add a buffer to the estimate."),
        .init(text: "How's your week going so far?", meaning: "A friendly opener with a colleague", example: ""),
        .init(text: "Working on anything exciting at the moment?", meaning: "To start a conversation about someone's work", example: ""),
        .init(text: "How did you get into this field?", meaning: "To get to know a colleague or new contact", example: ""),
        .init(text: "What's keeping you busy these days?", meaning: "A relaxed opener when catching up", example: ""),
        .init(text: "Any plans for the weekend?", meaning: "Light small talk, often on a Thursday or Friday", example: ""),
        .init(text: "What would make your work easier right now?", meaning: "To open a supportive 1:1 or team check-in", example: ""),
        .init(text: "How are you finding the new project?", meaning: "To check in on a colleague's experience", example: ""),
        .init(text: "I've been meaning to ask — how did it go?", meaning: "To follow up on something a colleague mentioned before", example: "I've been meaning to ask — how did the client pitch go?"),
    ]
}
