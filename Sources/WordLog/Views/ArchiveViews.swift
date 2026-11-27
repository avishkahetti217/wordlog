import SwiftUI

struct MonthView: View {
    let month: Date
    @EnvironmentObject private var store: WordStore
    @State private var sheet: SheetTarget?

    private var entries: [WordEntry] { store.entries(inMonth: month) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(alignment: .lastTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(month.formatted(.dateTime.year()))
                            .font(.system(size: 12, weight: .semibold)).tracking(1)
                            .foregroundStyle(.secondary)
                        Text(month.formatted(.dateTime.month(.wide)))
                            .font(.system(size: 40, weight: .bold, design: .serif))
                    }
                    Spacer()
                    Text(entries.count == 1 ? "1 entry" : "\(entries.count) entries")
                        .foregroundStyle(.secondary)
                }

                MonthCalendar(month: month) { day in sheet = SheetTarget(day: day) }

                if entries.isEmpty {
                    ContentUnavailableView("Nothing here yet",
                                           systemImage: "text.book.closed",
                                           description: Text("Tap a day in the calendar to add a word you learned."))
                        .padding(.vertical, 30)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 16)], spacing: 16) {
                        ForEach(entries) { e in
                            EntryCard(entry: e)
                                .onTapGesture { sheet = SheetTarget(day: e.day, entryID: e.id) }
                        }
                    }
                }
            }
            .padding(.horizontal, 44)
            .padding(.top, 52)
            .padding(.bottom, 40)
        }
        .sheet(item: $sheet) { EntrySheet(target: $0) }
    }
}

/// Seven-column month calendar; logged days glow, empty past days invite back-filling.
struct MonthCalendar: View {
    let month: Date
    var onSelect: (Date) -> Void
    @EnvironmentObject private var store: WordStore

    private var cal: Calendar { Calendar.current }

    private var cells: [Date?] {
        let interval = cal.dateInterval(of: .month, for: month)!
        let first = interval.start
        let days = cal.range(of: .day, in: .month, for: first)!.count
        let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        return Array(repeating: nil, count: lead)
            + (0..<days).map { cal.date(byAdding: .day, value: $0, to: first)! }
    }

    private var weekdaySymbols: [String] {
        let s = cal.veryShortStandaloneWeekdaySymbols
        let i = cal.firstWeekday - 1
        return Array(s[i...] + s[..<i])
    }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)
        VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, s in
                    Text(s).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day { DayCell(day: day, entry: store.entry(for: day), extras: store.extras(for: day).count, onSelect: onSelect) }
                    else { Color.clear.frame(height: 44) }
                }
            }
        }
        .padding(18)
        .card()
    }
}

private struct DayCell: View {
    let day: Date
    let entry: WordEntry?
    var extras = 0
    var onSelect: (Date) -> Void
    @State private var hovering = false

    private var isFuture: Bool { day > Date() && !Calendar.current.isDateInToday(day) }
    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        Button { onSelect(day) } label: {
            VStack(spacing: 2) {
                Text(day.formatted(.dateTime.day()))
                    .font(.system(size: 13, weight: entry != nil ? .bold : .regular, design: .rounded))
                if let entry {
                    Text(entry.text)
                        .font(.system(size: 9, weight: .medium))
                        .lineLimit(1)
                        .opacity(0.9)
                        .padding(.horizontal, 3)
                } else if hovering && !isFuture {
                    Image(systemName: "plus").font(.system(size: 9, weight: .bold))
                }
            }
            .foregroundStyle(entry != nil ? Color.white : isFuture ? Color.secondary.opacity(0.5) : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(entry != nil ? AnyShapeStyle(brandGradient)
                          : AnyShapeStyle(Color.primary.opacity(hovering && !isFuture ? 0.07 : 0.03)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isToday ? Color.wlPink : .clear, lineWidth: 2)
            )
            .overlay(alignment: .topTrailing) {
                if extras > 0 {
                    Text("+\(extras)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(Capsule().fill(Color.teal))
                        .foregroundStyle(.white)
                        .offset(x: 3, y: -4)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .help(entry.map { "\($0.text)\($0.meaning.isEmpty ? "" : " — \($0.meaning)")" } ?? (isFuture ? "" : "Add a word for this day"))
        .onHover { hovering = $0 }
    }
}

struct CollectionView: View {
    @EnvironmentObject private var store: WordStore
    @State private var query = ""
    @State private var filter: EntryKind?
    @State private var sheet: SheetTarget?

    private var filtered: [WordEntry] {
        store.entries.filter { e in
            (filter == nil || e.kind == filter) &&
            (query.trimmed.isEmpty
             || e.text.localizedCaseInsensitiveContains(query)
             || e.meaning.localizedCaseInsensitiveContains(query)
             || e.example.localizedCaseInsensitiveContains(query))
        }
    }

    private var grouped: [(Date, [WordEntry])] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: filtered) { cal.dateInterval(of: .month, for: $0.day)!.start }
        return dict.sorted { $0.key > $1.key }.map { ($0.key, $0.value.sorted { $0.day > $1.day }) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .lastTextBaseline) {
                    Text("All words").font(.system(size: 40, weight: .bold, design: .serif))
                    Spacer()
                    Text("\(store.entries.count) total").foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Search words, meanings, sentences", text: $query)
                            .textFieldStyle(.plain)
                        if !query.isEmpty {
                            Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                                .buttonStyle(.plain).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .card(radius: 12)

                    Picker("Filter", selection: $filter) {
                        Text("All").tag(EntryKind?.none)
                        Text("Words").tag(EntryKind?.some(.word))
                        Text("Phrases").tag(EntryKind?.some(.phrase))
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 220)
                }

                if filtered.isEmpty {
                    ContentUnavailableView(
                        store.entries.isEmpty ? "Your collection is empty" : "No matches",
                        systemImage: store.entries.isEmpty ? "books.vertical" : "magnifyingglass",
                        description: Text(store.entries.isEmpty ? "Add today's word to get started." : "Try a different search."))
                        .padding(.top, 40)
                } else {
                    ForEach(grouped, id: \.0) { month, items in
                        VStack(alignment: .leading, spacing: 12) {
                            Text(month.formatted(.dateTime.month(.wide).year()))
                                .font(.title3.weight(.semibold))
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 16)], spacing: 16) {
                                ForEach(items) { e in
                                    EntryCard(entry: e).onTapGesture { sheet = SheetTarget(day: e.day, entryID: e.id) }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 44)
            .padding(.top, 52)
            .padding(.bottom, 40)
        }
        .sheet(item: $sheet) { EntrySheet(target: $0) }
    }
}
