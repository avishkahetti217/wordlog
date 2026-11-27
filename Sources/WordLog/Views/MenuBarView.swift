import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var store: WordStore
    @EnvironmentObject private var scheduler: NotificationScheduler
    @State private var quick = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(Date().formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).uppercased())
                    .font(.system(size: 11, weight: .semibold)).tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                if store.streak > 0 {
                    Label("\(store.streak)", systemImage: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }

            if let e = store.today {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Pill(text: "\(e.kind.label) of the day".uppercased(), onDark: true)
                        Spacer()
                        Button { Speaker.shared.speak(e.text) } label: {
                            Image(systemName: "speaker.wave.2.fill")
                        }
                        .buttonStyle(.plain)
                        .help("Pronounce")
                    }
                    Text(e.text)
                        .font(.system(size: 28, weight: .bold, design: .serif))
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                    if !e.meaning.isEmpty {
                        Text(e.meaning).font(.callout).opacity(0.92).lineLimit(4)
                    }
                }
                .foregroundStyle(.white)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LivingGradient(animated: false))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                let extras = store.extras(for: Date())
                if !extras.isEmpty {
                    Text("Also today: " + extras.map(\.text).joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                TextField("Add another word or phrase…", text: $quick)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(saveQuick)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("What's today's word?").font(.headline)
                    TextField("Type it and press Return", text: $quick)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.large)
                        .onSubmit(saveQuick)
                    Text("The meaning is filled in from the Dictionary — refine it anytime.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            if Prefs.suggestions {
                let s = store.suggestion(for: Date())
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "sparkles").foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.text).font(.system(.body, design: .serif).weight(.semibold))
                        Text(s.meaning).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    if !store.contains(text: s.text) {
                        Button { store.saveSuggestion(s) } label: { Image(systemName: "plus.circle.fill") }
                            .buttonStyle(.plain)
                            .foregroundStyle(Color.accentColor)
                            .help("Save to collection")
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
            }

            if let next = scheduler.nextReminder {
                Label("Next reminder at \(next.formatted(date: .omitted, time: .shortened))", systemImage: "bell")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Divider()

            VStack(spacing: 2) {
                MenuRow(title: "Open WordLog", icon: "macwindow") {
                    Router.shared.route = .today
                    AppDelegate.shared?.showMainWindow()
                }
                MenuRow(title: "Settings…", icon: "gearshape") {
                    Router.shared.route = .settings
                    AppDelegate.shared?.showMainWindow()
                }
                MenuRow(title: "Quit WordLog", icon: "power") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 310)
    }

    private func saveQuick() {
        let t = quick.trimmed
        guard !t.isEmpty else { return }
        withAnimation(.snappy) { store.quickAdd(t) }
        quick = ""
    }
}

private struct MenuRow: View {
    let title: String
    let icon: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).frame(width: 18)
                Text(title)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(hovering ? Color.primary.opacity(0.08) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
