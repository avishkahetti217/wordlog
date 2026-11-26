import SwiftUI

/// A daily everyday-English suggestion, separate from the user's own word.
struct SuggestionCard: View {
    @EnvironmentObject private var store: WordStore
    // Observed so "Show another" re-renders.
    @AppStorage(Prefs.suggestionOffset) private var offset = 0
    @AppStorage(Prefs.suggestionOffsetDay) private var offsetDay = ""

    var body: some View {
        let s = store.suggestion(for: Date())
        let isToday = store.today?.text.lowercased() == s.text.lowercased()
        let saved = store.contains(text: s.text)

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Label("Suggested for you", systemImage: "sparkles")
                    .font(.headline)
                    .foregroundStyle(brandGradient)
                Pill(text: s.kind.label.uppercased(), tint: s.kind == .word ? .wlIndigo : .wlPink)
                Spacer()
                CircleIconButton(systemImage: "speaker.wave.2.fill", help: "Pronounce", onDark: false) {
                    Speaker.shared.speak(s.text)
                }
                CircleIconButton(systemImage: "arrow.triangle.2.circlepath", help: "Show another", onDark: false) {
                    withAnimation(.snappy) { Prefs.nextSuggestion() }
                    NotificationScheduler.shared.reschedule()
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(s.text)
                    .font(.system(size: 30, weight: .semibold, design: .serif))
                Text(s.meaning)
                    .foregroundStyle(.secondary)
                Text("“\(s.example)”")
                    .font(.system(.callout, design: .serif).italic())
                    .foregroundStyle(.secondary)
            }
            .id(s.text)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity))

            HStack(spacing: 10) {
                if isToday {
                    Label("Today's word", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                } else {
                    if store.today == nil {
                        Button {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { store.useSuggestionAsToday(s) }
                        } label: {
                            Label("Make it today's word", systemImage: "star.fill")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    if saved {
                        Label("In your collection", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button {
                            withAnimation(.snappy) { store.saveSuggestion(s) }
                        } label: {
                            Label("Save to collection", systemImage: "plus")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                Spacer()
                Text("Everyday English · \(Suggestions.all.count) in the deck")
                    .font(.caption).foregroundStyle(.tertiary)
            }
            .controlSize(.large)
        }
        .padding(22)
        .card()
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(brandGradient.opacity(0.35), lineWidth: 1)
        )
    }
}
