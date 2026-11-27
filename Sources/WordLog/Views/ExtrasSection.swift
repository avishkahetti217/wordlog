import SwiftUI

/// "Also learning today": quick-add any number of extra words/phrases; they rotate into today's reminders.
struct ExtrasSection: View {
    @EnvironmentObject private var store: WordStore
    @State private var quick = ""
    @State private var sheet: SheetTarget?
    @FocusState private var fieldFocused: Bool

    var body: some View {
        let extras = store.extras(for: Date())

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Label("Also learning today", systemImage: "plus.square.on.square")
                    .font(.headline)
                if !extras.isEmpty {
                    Text("\(extras.count)").font(.callout.weight(.semibold)).foregroundStyle(.teal)
                }
                Spacer()
                Text(store.today == nil && extras.isEmpty ? "" : "All of these appear in today's reminders")
                    .font(.caption).foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill").foregroundStyle(.teal)
                TextField("Heard another word or phrase? Type it and press Return", text: $quick)
                    .textFieldStyle(.plain)
                    .focused($fieldFocused)
                    .onSubmit(add)
                Button {
                    sheet = SheetTarget(day: Date(), newExtra: true)
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .buttonStyle(.borderless)
                .help("Add with meaning and example")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(fieldFocused ? Color.teal.opacity(0.6) : .clear, lineWidth: 1.5))

            if !extras.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                    ForEach(extras) { e in
                        ExtraTile(entry: e)
                            .onTapGesture { sheet = SheetTarget(day: e.day, entryID: e.id) }
                            .contextMenu {
                                Button("Edit…") { sheet = SheetTarget(day: e.day, entryID: e.id) }
                                Button("Pronounce") { Speaker.shared.speak(e.text) }
                                Divider()
                                Button("Delete", role: .destructive) { withAnimation { store.delete(e) } }
                            }
                            .transition(.scale(scale: 0.9).combined(with: .opacity))
                    }
                }
            }
        }
        .padding(22)
        .card()
        .sheet(item: $sheet) { EntrySheet(target: $0) }
    }

    private func add() {
        let t = quick.trimmed
        guard !t.isEmpty else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            // If there's no word of the day yet, the first one becomes it.
            store.quickAdd(t)
        }
        quick = ""
        fieldFocused = true
    }
}

private struct ExtraTile: View {
    let entry: WordEntry
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2).fill(Color.teal).frame(width: 3)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.text)
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .lineLimit(1)
                Text(entry.meaning.isEmpty ? "Tap to add a meaning" : entry.meaning)
                    .font(.caption)
                    .foregroundStyle(entry.meaning.isEmpty ? .tertiary : .secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.primary.opacity(hovering ? 0.07 : 0.035)))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}
