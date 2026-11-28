import SwiftUI

struct MainView: View {
    @EnvironmentObject private var router: Router

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
            Divider()
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .windowBackgroundColor))
        }
        .ignoresSafeArea()
        .frame(minWidth: 800, minHeight: 560)
    }

    @ViewBuilder private var detail: some View {
        switch router.route {
        case .today: TodayView()
        case .collection: CollectionView()
        case .month(let m): MonthView(month: m).id(m)
        case .library(let shelf): LibraryView(shelf: shelf).id(shelf)
        case .settings: SettingsView()
        }
    }
}

struct Sidebar: View {
    @EnvironmentObject private var store: WordStore
    @EnvironmentObject private var router: Router

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                AppGlyph(size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text("WordLog").font(.headline)
                    Text("A word a day").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 50)
            .padding(.bottom, 18)

            SidebarRow(route: .today, title: "Today", icon: "sun.max.fill",
                       badge: store.today == nil ? "•" : nil)
            SidebarRow(route: .collection, title: "All words", icon: "square.grid.2x2.fill",
                       badge: store.daily.isEmpty ? nil : "\(store.daily.count)")

            Text("LIBRARY")
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.top, 20)
                .padding(.bottom, 4)
            ForEach(Shelf.allCases) { shelf in
                let n = store.items(in: shelf).count
                SidebarRow(route: .library(shelf), title: shelf.title, icon: shelf.icon,
                           badge: n == 0 ? nil : "\(n)")
            }

            Text("BY MONTH")
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.top, 20)
                .padding(.bottom, 4)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 2) {
                    ForEach(store.months) { m in
                        SidebarRow(route: .month(m.month),
                                   title: m.month.formatted(.dateTime.month(.wide).year()),
                                   icon: "calendar",
                                   badge: m.entries.isEmpty ? nil : "\(m.entries.count)")
                    }
                }
            }

            Spacer(minLength: 8)

            if store.streak > 0 {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                        .symbolEffect(.pulse, options: .repeating)
                    Text("\(store.streak)-day streak").font(.callout.weight(.medium))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.orange.opacity(0.12)))
                .padding(.bottom, 6)
            }

            SidebarRow(route: .settings, title: "Settings", icon: "gearshape.fill")
        }
        .padding(10)
        .padding(.bottom, 6)
        .frame(width: 236)
        .background(VisualEffect(material: .sidebar))
    }
}

struct SidebarRow: View {
    @EnvironmentObject private var router: Router
    let route: Route
    let title: String
    let icon: String
    var badge: String? = nil
    @State private var hovering = false

    private var selected: Bool { router.route == route }

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) { router.route = route }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selected ? Color.white : Color.accentColor)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(selected ? AnyShapeStyle(brandGradient) : AnyShapeStyle(Color.accentColor.opacity(0.12)))
                    )
                Text(title).font(.system(size: 13, weight: selected ? .semibold : .regular))
                Spacer()
                if let badge {
                    Text(badge)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(badge == "•" ? Color.wlPink : Color.secondary)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(selected ? Color.primary.opacity(0.09) : hovering ? Color.primary.opacity(0.05) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
