import AppKit
import SwiftUI

@main
struct WordLogApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = WordStore.shared
    @StateObject private var scheduler = NotificationScheduler.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(store)
                .environmentObject(scheduler)
        } label: {
            Image(systemName: store.today == nil ? "text.book.closed" : "text.book.closed.fill")
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static private(set) weak var shared: AppDelegate?
    private var window: NSWindow?
    private var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        Prefs.register()
        #if DEBUG
        DebugSnapshot.runIfRequested()
        #endif
        NSApp.setActivationPolicy(.accessory)
        NotificationScheduler.shared.setup()
        LoginItem.setupOnFirstRunIfInstalled()

        let nc = NotificationCenter.default
        nc.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { _ in
            Task { @MainActor in NotificationScheduler.shared.reschedule() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in NotificationScheduler.shared.reschedule() }
        }
        nc.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in await NotificationScheduler.shared.refreshAuthorization() }
        }
        // Safety net: re-plan every 20 minutes (cheap, idempotent).
        timer = Timer.scheduledTimer(withTimeInterval: 20 * 60, repeats: true) { _ in
            Task { @MainActor in NotificationScheduler.shared.reschedule() }
        }

        // Greet the user with the window when there's something to do today.
        if WordStore.shared.today == nil || WordStore.shared.entries.isEmpty {
            showMainWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func showMainWindow() {
        if window == nil {
            let root = MainView()
                .environmentObject(WordStore.shared)
                .environmentObject(NotificationScheduler.shared)
                .environmentObject(Router.shared)
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1040, height: 720),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            w.title = "WordLog"
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isReleasedWhenClosed = false
            w.isMovableByWindowBackground = true
            w.minSize = NSSize(width: 800, height: 560)
            w.contentView = NSHostingView(rootView: root)
            w.delegate = self
            w.center()
            w.setFrameAutosaveName("WordLogMainWindow")
            window = w
        }
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        // Back to a quiet menu-bar app; reminders keep running.
        NSApp.setActivationPolicy(.accessory)
    }
}
