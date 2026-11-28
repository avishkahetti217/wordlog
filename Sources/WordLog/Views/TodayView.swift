import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: WordStore
    @EnvironmentObject private var scheduler: NotificationScheduler
    @State private var editing = false
    @State private var resurfaced: WordEntry?
    @AppStorage(Prefs.suggestionsEnabled) private var suggestionsOn = true

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Hello, night owl"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header

                if scheduler.authorization == .denied || scheduler.authorization == .notDetermined {
                    NotificationBanner()
                }

                ZStack {
                    if let entry = store.today, !editing {
                        HeroCard(entry: entry) {
                            withAnimation(.snappy) { editing = true }
                        }
                        .transition(.asymmetric(insertion: .scale(scale: 0.94).combined(with: .opacity),
                                                removal: .opacity))
                    } else {
                        EntryEditor(day: Date(), existing: store.today, prominent: true) {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { editing = false }
                        }
                        .transition(.opacity)
                    }
                }

                ExtrasSection()

                if suggestionsOn { SuggestionCard() }

                stats

                if let r = resurfaced ?? store.randomPast() {
                    resurfaceCard(r)
                }
            }
            .padding(.horizontal, 44)
            .padding(.top, 52)
            .padding(.bottom, 40)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .onAppear { if resurfaced == nil { resurfaced = store.randomPast() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()).uppercased())
                .font(.system(size: 12, weight: .semibold))
                .tracking(1)
                .foregroundStyle(.secondary)
            Text(greeting)
                .font(.system(size: 34, weight: .bold, design: .serif))
        }
    }

    private var stats: some View {
        HStack(spacing: 14) {
            StatTile(icon: "flame.fill", value: "\(store.streak)",
                     label: store.streak == 1 ? "day streak" : "day streak", tint: .orange)
            StatTile(icon: "calendar", value: "\(store.thisMonthCount)", label: "this month", tint: .wlIndigo)
            StatTile(icon: "books.vertical.fill", value: "\(store.entries.count)", label: "words, sayings & phrases", tint: .wlViolet)
            StatTile(icon: "bell.badge.fill",
                     value: scheduler.nextReminder.map { $0.formatted(date: .omitted, time: .shortened) } ?? "—",
                     label: "next reminder", tint: .wlPink)
        }
    }

    private func resurfaceCard(_ e: WordEntry) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("From your collection", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Button {
                    withAnimation(.snappy) { resurfaced = store.randomPast(excluding: e) }
                } label: {
                    Label("Shuffle", systemImage: "shuffle")
                }
                .buttonStyle(.bordered)
            }
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(e.text)
                        .font(.system(size: 28, weight: .semibold, design: .serif))
                        .id(e.id)
                        .transition(.push(from: .bottom))
                    if !e.meaning.isEmpty {
                        Text(e.meaning).foregroundStyle(.secondary)
                    }
                    if !e.example.isEmpty {
                        Text("“\(e.example)”").font(.system(.callout, design: .serif).italic()).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    Text(e.day.formatted(.dateTime.month(.abbreviated).day().year()))
                        .font(.caption).foregroundStyle(.secondary)
                    CircleIconButton(systemImage: "speaker.wave.2.fill", help: "Pronounce", onDark: false) {
                        Speaker.shared.speak(e.text)
                    }
                }
            }
        }
        .padding(22)
        .card()
    }
}

struct HeroCard: View {
    let entry: WordEntry
    var onEdit: () -> Void
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Pill(text: "\(entry.kind.label) of the day".uppercased(), onDark: true)
                Spacer()
                HStack(spacing: 8) {
                    CircleIconButton(systemImage: "speaker.wave.2.fill", help: "Pronounce") {
                        Speaker.shared.speak(entry.text)
                    }
                    CircleIconButton(systemImage: copied ? "checkmark" : "doc.on.doc", help: "Copy") {
                        Clipboard.copy(entry.meaning.isEmpty ? entry.text : "\(entry.text) — \(entry.meaning)")
                        withAnimation { copied = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { withAnimation { copied = false } }
                    }
                    CircleIconButton(systemImage: "pencil", help: "Edit", action: onEdit)
                }
            }
            Spacer(minLength: 24)
            Text(entry.text)
                .font(.system(size: 64, weight: .bold, design: .serif))
                .lineLimit(2)
                .minimumScaleFactor(0.4)
                .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
            if !entry.meaning.isEmpty {
                Text(entry.meaning)
                    .font(.title3)
                    .opacity(0.94)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !entry.example.isEmpty {
                Text("“\(entry.example)”")
                    .font(.system(.body, design: .serif).italic())
                    .opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .padding(34)
        .frame(maxWidth: .infinity, minHeight: 300, alignment: .leading)
        .background(LivingGradient())
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.white.opacity(0.18)))
        .shadow(color: Color.wlViolet.opacity(0.35), radius: 30, y: 14)
    }
}

struct NotificationBanner: View {
    @EnvironmentObject private var scheduler: NotificationScheduler

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "bell.slash.fill")
                .font(.title2)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Reminders are off").font(.headline)
                Text("Allow notifications so WordLog can remind you through the day.")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if scheduler.authorization == .notDetermined {
                Button("Allow") { scheduler.requestAuthorization() }.buttonStyle(.borderedProminent)
            } else {
                Button("Open Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.orange.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.orange.opacity(0.25)))
    }
}
