import AppKit
import SwiftUI

extension Color {
    static let wlIndigo = Color(red: 0.36, green: 0.34, blue: 0.96)
    static let wlBlue = Color(red: 0.30, green: 0.52, blue: 0.98)
    static let wlViolet = Color(red: 0.64, green: 0.36, blue: 0.96)
    static let wlPink = Color(red: 0.97, green: 0.42, blue: 0.62)
    static let wlAmber = Color(red: 1.00, green: 0.66, blue: 0.38)
}

let brandGradient = LinearGradient(colors: [.wlIndigo, .wlViolet, .wlPink],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)

/// Softly drifting mesh gradient used behind the hero word.
struct LivingGradient: View {
    var animated = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animated)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
            let s = Float(sin(t * 0.35) * 0.14)
            let c = Float(cos(t * 0.27) * 0.14)
            let points: [SIMD2<Float>] = [
                SIMD2(0, 0), SIMD2(0.5 + s, 0), SIMD2(1, 0),
                SIMD2(0, 0.5 + c), SIMD2(0.5 + c, 0.5 + s), SIMD2(1, 0.5 - s),
                SIMD2(0, 1), SIMD2(0.5 - c, 1), SIMD2(1, 1),
            ]
            let colors: [Color] = [
                .wlIndigo, .wlViolet, .wlPink,
                .wlBlue, .wlViolet, .wlPink,
                .wlIndigo, .wlViolet, .wlAmber,
            ]
            MeshGradient(width: 3, height: 3, points: points, colors: colors)
        }
    }
}

struct CardStyle: ViewModifier {
    var radius: CGFloat = 22
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07))
            )
            .shadow(color: .black.opacity(0.06), radius: 14, y: 6)
    }
}

extension View {
    func card(radius: CGFloat = 22) -> some View { modifier(CardStyle(radius: radius)) }
}

struct Pill: View {
    let text: String
    var tint: Color = .accentColor
    var onDark = false

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold))
            .tracking(0.8)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .foregroundStyle(onDark ? Color.white : tint)
            .background(Capsule().fill(onDark ? Color.white.opacity(0.2) : tint.opacity(0.13)))
    }
}

struct StatTile: View {
    let icon: String
    let value: String
    let label: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(tint.opacity(0.14)))
            Text(value)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label).font(.callout).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: 18)
    }
}

struct AppGlyph: View {
    var size: CGFloat = 28
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(brandGradient)
            .frame(width: size, height: size)
            .overlay(
                Text("Aa")
                    .font(.system(size: size * 0.46, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
            )
            .shadow(color: .wlViolet.opacity(0.35), radius: 4, y: 2)
    }
}

struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .followsWindowActiveState
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) { nsView.material = material }
}

struct CircleIconButton: View {
    let systemImage: String
    let help: String
    var onDark = true
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 32, height: 32)
                .background(Circle().fill(onDark ? Color.white.opacity(hovering ? 0.32 : 0.18)
                                                 : Color.primary.opacity(hovering ? 0.12 : 0.06)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

/// Compact card used in month & collection grids.
struct EntryCard: View {
    let entry: WordEntry
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Text(entry.day.formatted(.dateTime.day()))
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(brandGradient)
                VStack(alignment: .leading, spacing: 0) {
                    Text(entry.day.formatted(.dateTime.weekday(.wide)))
                        .font(.caption.weight(.semibold))
                    Text(entry.day.formatted(.dateTime.month(.abbreviated).year()))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                if entry.isSuggested {
                    Pill(text: "✦ SUGGESTED", tint: .orange)
                } else if entry.isExtra {
                    Pill(text: "+ EXTRA", tint: .teal)
                } else {
                    Pill(text: entry.kind.label.uppercased(), tint: entry.kind == .word ? .wlIndigo : .wlPink)
                }
            }
            Text(entry.text)
                .font(.system(size: 22, weight: .semibold, design: .serif))
                .lineLimit(2)
            if !entry.meaning.isEmpty {
                Text(entry.meaning)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .card(radius: 18)
        .scaleEffect(hovering ? 1.015 : 1)
        .shadow(color: .wlViolet.opacity(hovering ? 0.15 : 0), radius: 16, y: 8)
        .onHover { hovering = $0 }
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: hovering)
        .contentShape(Rectangle())
    }
}

func timeBinding(_ minutes: Binding<Int>) -> Binding<Date> {
    Binding(
        get: {
            Calendar.current.date(byAdding: .minute, value: minutes.wrappedValue,
                                  to: Calendar.current.startOfDay(for: Date()))!
        },
        set: {
            let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
            minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        })
}
