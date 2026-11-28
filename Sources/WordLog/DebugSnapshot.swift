#if DEBUG
import AppKit
import SwiftUI

/// Debug-only: `WORDLOG_DATA_DIR=/tmp/x WORDLOG_SNAPSHOT=/tmp/out .build/debug/WordLog`
/// seeds sample data in the given folder and renders each screen to PNG, then exits.
@MainActor
enum DebugSnapshot {
    static func runIfRequested() {
        guard let out = ProcessInfo.processInfo.environment["WORDLOG_SNAPSHOT"],
              ProcessInfo.processInfo.environment["WORDLOG_DATA_DIR"] != nil else { return }
        // Offscreen-only process: keep App Nap from throttling the render loop.
        let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical], reason: "Snapshot")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        let store = WordStore.shared
        let cal = Calendar.current
        let samples: [(String, String, String)] = [
            ("Ephemeral", "(adjective) lasting for a very short time", "The beauty of the sunset was ephemeral."),
            ("Serendipity", "(noun) the occurrence of events by chance in a happy or beneficial way", ""),
            ("Bite the bullet", "decide to do something difficult or unpleasant that one has been putting off", "I bit the bullet and booked the dentist."),
            ("Petrichor", "(noun) a pleasant smell that accompanies the first rain after a dry spell", ""),
            ("Ubiquitous", "(adjective) present, appearing, or found everywhere", "Smartphones are ubiquitous now."),
            ("Laconic", "(adjective) using very few words", ""),
            ("Sonder", "the realisation that each passer-by has a life as vivid as your own", ""),
            ("Mellifluous", "(adjective) sweet or musical; pleasant to hear", ""),
        ]
        if store.entries.isEmpty {
            for (i, s) in samples.enumerated() {
                let day = cal.date(byAdding: .day, value: -(i * 4), to: Date())!
                store.upsert(day: day, text: s.0, meaning: s.1, example: s.2, kind: s.0.contains(" ") ? .phrase : .word)
            }
        }
        if store.extras(for: Date()).isEmpty {
            store.addExtra(text: "Candid", meaning: "(adjective) truthful and straightforward; frank", example: "", kind: .word)
            store.addExtra(text: "touch base", meaning: "to briefly make contact or check in", example: "Let's touch base on Friday.", kind: .phrase)
            store.addExtra(text: "Quixotic", meaning: "", example: "", kind: .word)
        }
        if store.items(in: .sayings).isEmpty {
            for idea in LibraryIdeas.sayings.prefix(3) { store.addToLibrary(text: idea.text, meaning: idea.meaning, example: idea.example, kind: Shelf.sayings.kind(ofIdea: idea)) }
            store.addToLibrary(text: "spill the beans", meaning: "to reveal a secret", example: "", kind: .idiom)
            for idea in LibraryIdeas.workplace.prefix(2) + LibraryIdeas.workplace.suffix(2) { store.addToLibrary(text: idea.text, meaning: idea.meaning, example: idea.example, kind: Shelf.workplace.kind(ofIdea: idea)) }
        }
        let routes: [(String, Route)] = [
            ("sayings", .library(.sayings)), ("workplace", .library(.workplace)),
            ("today", .today), ("collection", .collection),
            ("month", .month(cal.dateInterval(of: .month, for: Date())!.start)), ("settings", .settings),
        ]
        let snapH = CGFloat(Double(ProcessInfo.processInfo.environment["WORDLOG_SNAPSHOT_HEIGHT"] ?? "") ?? 720)
        for (name, route) in routes {
            Router.shared.route = route
            let view = MainView()
                .environmentObject(store)
                .environmentObject(NotificationScheduler.shared)
                .environmentObject(Router.shared)
                .frame(width: 1040, height: snapH)
            let host = NSHostingView(rootView: view)
            host.frame = NSRect(x: 0, y: 0, width: 1040, height: snapH)
            let win = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            win.contentView = host
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.6))
            let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(out)-\(name).png"))
        }
        exit(0)
    }
}
#endif
