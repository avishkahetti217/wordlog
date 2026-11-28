import SwiftUI

/// Composer for a day's word/phrase. Used inline on Today and inside sheets.
struct EntryEditor: View {
    @EnvironmentObject private var store: WordStore
    let day: Date
    let existing: WordEntry?
    var prominent = true
    var showsCancel = false
    /// .extra = adding an additional word for the day rather than the word of the day.
    var source: EntrySource = .mine
    /// Set when adding/editing a Library item (proverbs & idioms, workplace).
    var shelf: Shelf? = nil
    /// Skip auto-focusing the text field (e.g. inline composers on browse pages).
    var autoFocus = true
    var onDone: () -> Void

    @State private var text = ""
    @State private var meaning = ""
    @State private var example = ""
    @State private var kind: EntryKind = .word
    @State private var lookupMissed = false
    @State private var lookedUpFor = ""
    @FocusState private var focus: Field?
    private enum Field { case text, meaning, example }

    private var isToday: Bool { Calendar.current.isDateInToday(day) }
    private var canSave: Bool { !text.trimmed.isEmpty }

    private var activeShelf: Shelf? { shelf ?? existing?.shelf }
    private var kinds: [EntryKind] { activeShelf?.kinds ?? EntryKind.daily }

    private var title: String {
        if let sh = activeShelf { return existing != nil ? "Edit \(kind.label.lowercased())" : sh.addTitle }
        if existing != nil { return "Edit \(kind.label.lowercased())" }
        if source == .extra { return "Add another \(kind.label.lowercased())" }
        return isToday ? "What's today's \(kind.label.lowercased())?" : "Add a \(kind.label.lowercased())"
    }

    private var subtitle: String {
        if let sh = activeShelf {
            return sh == .sayings ? "You'll be reminded of these throughout the day."
                                  : "Phrases and starters you'll be reminded to use at work."
        }
        if source == .extra && existing == nil && isToday { return "It joins today's reminders alongside your word of the day." }
        return isToday ? "Capture something new — you'll be reminded of it through the day."
                : day.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title2.weight(.semibold))
                    Text(subtitle).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Type", selection: $kind) {
                    ForEach(kinds) { Text($0.shortLabel).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 170)
            }

            TextField(activeShelf?.placeholder(for: kind) ?? (kind == .word ? "e.g. Serendipity" : "e.g. Bite the bullet"),
                      text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...3)
                .font(.system(size: activeShelf != nil ? 26 : (prominent ? 42 : 32), weight: .semibold, design: .serif))
                .focused($focus, equals: .text)
                .onSubmit {
                    if activeShelf == nil { lookup(force: false) }
                    focus = .meaning
                }
                .onChange(of: text) {
                    // Gently infer the kind while typing, unless editing.
                    guard existing == nil else { return }
                    if let sh = activeShelf { kind = sh.inferKind(text) }
                    else { kind = text.trimmed.contains(" ") ? .phrase : .word }
                }

            fieldBox(label: activeShelf?.meaningLabel ?? "Meaning", icon: activeShelf == .workplace ? "lightbulb" : "text.quote") {
                if activeShelf == nil {
                    Button {
                        lookup(force: true)
                    } label: {
                        Label("Look up", systemImage: "book.pages")
                    }
                    .buttonStyle(.borderless)
                    .disabled(!canSave)
                    .help("Fill the meaning from the macOS Dictionary")
                }
            } content: {
                TextField(activeShelf?.meaningPlaceholder ?? "What does it mean?", text: $meaning, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(2...6)
                    .focused($focus, equals: .meaning)
                if lookupMissed {
                    Text("Not in the built-in dictionary — add your own meaning.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            fieldBox(label: activeShelf?.exampleLabel ?? "Use it in a sentence", icon: "quote.opening") {
                EmptyView()
            } content: {
                TextField(activeShelf?.examplePlaceholder ?? "Optional — sentences make words stick", text: $example, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .font(.system(.body, design: .serif).italic())
                    .focused($focus, equals: .example)
            }

            HStack {
                Text("⌘↩ to save").font(.caption).foregroundStyle(.tertiary)
                Spacer()
                if showsCancel || existing != nil {
                    Button("Cancel", action: onDone)
                        .keyboardShortcut(.cancelAction)
                        .controlSize(.large)
                }
                Button(action: save) {
                    Text(existing == nil ? "Save \(kind.label.lowercased())" : "Save changes")
                        .frame(minWidth: 110)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!canSave)
            }
        }
        .padding(28)
        .card(radius: 24)
        .onAppear {
            if let e = existing {
                text = e.text; meaning = e.meaning; example = e.example; kind = e.kind
                lookedUpFor = e.text
            } else if let sh = activeShelf {
                kind = sh.kinds[0]
            }
            if autoFocus { DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { focus = .text } }
        }
    }

    @ViewBuilder
    private func fieldBox<Accessory: View, Content: View>(
        label: String, icon: String,
        @ViewBuilder accessory: () -> Accessory,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(label, systemImage: icon)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                accessory()
            }
            content()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.04)))
    }

    private func lookup(force: Bool) {
        let t = text.trimmed
        guard !t.isEmpty else { return }
        guard force || (meaning.trimmed.isEmpty && lookedUpFor != t) else { return }
        lookedUpFor = t
        if let def = DictionaryLookup.define(t) {
            withAnimation(.easeOut(duration: 0.2)) { meaning = def; lookupMissed = false }
        } else {
            lookupMissed = true
        }
    }

    private func save() {
        guard canSave else { return }
        if meaning.trimmed.isEmpty && activeShelf == nil { lookup(force: false) }
        if let existing {
            store.update(id: existing.id, text: text, meaning: meaning, example: example, kind: kind)
        } else if activeShelf != nil {
            store.addToLibrary(text: text, meaning: meaning, example: example, kind: kind)
        } else if source == .extra {
            store.addExtra(text: text, meaning: meaning, example: example, kind: kind, day: day)
        } else {
            store.upsert(day: day, text: text, meaning: meaning, example: example, kind: kind)
        }
        onDone()
    }
}

/// Sheet wrapper for adding/editing a day's entry, or a specific (e.g. saved-suggestion) entry.
struct SheetTarget: Identifiable {
    let day: Date
    var entryID: UUID? = nil
    var newExtra = false
    var newShelf: Shelf? = nil
    var id: String { entryID?.uuidString ?? "\(day.timeIntervalSince1970)-\(newExtra)-\(newShelf?.rawValue ?? "")" }
}

struct EntrySheet: View {
    @EnvironmentObject private var store: WordStore
    @Environment(\.dismiss) private var dismiss
    let target: SheetTarget
    @State private var confirmDelete = false

    var body: some View {
        let existing = (target.newExtra || target.newShelf != nil) ? nil
            : target.entryID.flatMap { store.entry(id: $0) } ?? store.entry(for: target.day)
        VStack(spacing: 0) {
            EntryEditor(day: target.day, existing: existing, prominent: false, showsCancel: true,
                        source: target.newExtra ? .extra : .mine, shelf: target.newShelf) { dismiss() }
                .padding(4)
            if let existing {
                HStack {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.red)
                    Spacer()
                    Text("Added \(existing.createdAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption).foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
                .confirmationDialog("Delete “\(existing.text)”?", isPresented: $confirmDelete) {
                    Button("Delete", role: .destructive) {
                        store.delete(existing)
                        dismiss()
                    }
                }
            }
        }
        .frame(width: 580)
        .padding(12)
    }
}
