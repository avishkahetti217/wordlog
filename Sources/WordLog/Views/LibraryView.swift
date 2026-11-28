import SwiftUI

/// A Library shelf: Proverbs & Idioms, or Workplace phrases & conversation starters.
struct LibraryView: View {
    let shelf: Shelf
    @EnvironmentObject private var store: WordStore
    @AppStorage(Prefs.sayingsPerDay) private var sayingsPerDay = 3
    @AppStorage(Prefs.workplacePerDay) private var workplacePerDay = 3
    @State private var filter: EntryKind?
    @State private var query = ""
    @State private var sheet: SheetTarget?
    @State private var composerID = UUID()
    @State private var ideaSeed = 0

    private var perDay: Int { shelf == .sayings ? sayingsPerDay : workplacePerDay }
    private var all: [WordEntry] { store.items(in: shelf) }
    private var filtered: [WordEntry] {
        all.filter { e in
            (filter == nil || e.kind == filter) &&
            (query.trimmed.isEmpty
             || e.text.localizedCaseInsensitiveContains(query)
             || e.meaning.localizedCaseInsensitiveContains(query)
             || e.example.localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header

                EntryEditor(day: Date(), existing: nil, prominent: false, shelf: shelf, autoFocus: false) {
                    // Fresh, empty composer after each save.
                    withAnimation(.snappy) { composerID = UUID() }
                }
                .id(composerID)

                if !all.isEmpty {
                    HStack(spacing: 12) {
                        Picker("Filter", selection: $filter) {
                            Text("All \(all.count)").tag(EntryKind?.none)
                            ForEach(shelf.kinds) { k in
                                Text("\(k.shortLabel)s \(all.filter { $0.kind == k }.count)").tag(EntryKind?.some(k))
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 300)

                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                            TextField("Search", text: $query).textFieldStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .card(radius: 10)
                    }

                    if filtered.isEmpty {
                        Text("No matches.").foregroundStyle(.secondary).padding(.vertical, 20)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16)], spacing: 16) {
                            ForEach(filtered) { e in
                                LibraryCard(entry: e, shelf: shelf)
                                    .onTapGesture { sheet = SheetTarget(day: e.day, entryID: e.id) }
                                    .contextMenu {
                                        Button("Edit…") { sheet = SheetTarget(day: e.day, entryID: e.id) }
                                        Button("Pronounce") { Speaker.shared.speak(e.text) }
                                        Button("Copy") { Clipboard.copy(e.text) }
                                        Divider()
                                        Button("Delete", role: .destructive) { withAnimation { store.delete(e) } }
                                    }
                            }
                        }
                    }
                }

                ideas
            }
            .padding(.horizontal, 44)
            .padding(.top, 52)
            .padding(.bottom, 40)
            .frame(maxWidth: 960, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .sheet(item: $sheet) { EntrySheet(target: $0) }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(shelf.gradient)
                .frame(width: 56, height: 56)
                .overlay(Image(systemName: shelf.icon).font(.system(size: 24, weight: .semibold)).foregroundStyle(.white))
                .shadow(color: shelf.tint.opacity(0.35), radius: 10, y: 4)
            VStack(alignment: .leading, spacing: 4) {
                Text(shelf.title).font(.system(size: 34, weight: .bold, design: .serif))
                Text(shelf.blurb).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Router.shared.route = .settings
            } label: {
                Label(perDay == 0 ? "Reminders off" : "\(perDay) reminders a day",
                      systemImage: perDay == 0 ? "bell.slash" : "bell.badge")
            }
            .buttonStyle(.bordered)
            .help("Change in Settings")
        }
    }

    /// One-click starter ideas, excluding anything already on the shelf.
    @ViewBuilder private var ideas: some View {
        let have = Set(all.map { $0.text.lowercased() })
        let pool = shelf.ideas.filter { !have.contains($0.text.lowercased()) }
        if !pool.isEmpty {
            let start = (ideaSeed * 4) % pool.count
            let shown = (0..<min(4, pool.count)).map { pool[(start + $0) % pool.count] }
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(all.isEmpty ? "Ideas to get you started" : "More ideas", systemImage: "lightbulb.fill")
                        .font(.headline)
                        .foregroundStyle(shelf.tint)
                    Spacer()
                    Button { withAnimation(.snappy) { ideaSeed += 1 } } label: {
                        Label("Show more", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(.borderless)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                    ForEach(shown, id: \.text) { idea in
                        IdeaTile(idea: idea, shelf: shelf) {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                store.addToLibrary(text: idea.text, meaning: idea.meaning, example: idea.example,
                                                   kind: shelf.kind(ofIdea: idea))
                            }
                        }
                    }
                }
            }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(shelf.tint.opacity(0.07)))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(shelf.tint.opacity(0.2)))
        }
    }
}

struct LibraryCard: View {
    let entry: WordEntry
    let shelf: Shelf
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Pill(text: entry.kind.label.uppercased(), tint: shelf.tint)
                Spacer()
                if hovering {
                    Button { Speaker.shared.speak(entry.text) } label: { Image(systemName: "speaker.wave.2.fill") }
                        .buttonStyle(.borderless)
                        .help("Pronounce")
                }
            }
            Text(entry.kind == .proverb ? "“\(entry.text)”" : entry.text)
                .font(.system(size: 21, weight: .semibold, design: .serif))
                .fixedSize(horizontal: false, vertical: true)
            if !entry.meaning.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if shelf == .workplace {
                        Image(systemName: "lightbulb").font(.caption).foregroundStyle(shelf.tint)
                    }
                    Text(entry.meaning).font(.callout).foregroundStyle(.secondary)
                }
            }
            if !entry.example.isEmpty {
                Text("“\(entry.example)”")
                    .font(.system(.callout, design: .serif).italic())
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
            Text("Added \(entry.createdAt.formatted(.dateTime.month(.abbreviated).day()))")
                .font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .card(radius: 18)
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 18, style: .continuous)
                .fill(shelf.gradient)
                .frame(width: 4)
        }
        .scaleEffect(hovering ? 1.012 : 1)
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: hovering)
        .contentShape(Rectangle())
    }
}

private struct IdeaTile: View {
    let idea: Suggestion
    let shelf: Shelf
    let onAdd: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(idea.text).font(.system(.body, design: .serif).weight(.semibold))
                Text(idea.meaning).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 0)
            Button(action: onAdd) {
                Image(systemName: "plus.circle.fill").font(.title3)
            }
            .buttonStyle(.plain)
            .foregroundStyle(shelf.tint)
            .help("Add to \(shelf.title)")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(nsColor: .controlBackgroundColor)))
    }
}
