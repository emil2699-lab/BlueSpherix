import AppKit
import SwiftUI

enum BlueSpherixPalette {
    static let aqua = Color(red: 0.337, green: 0.851, blue: 0.792)
    static let lightAqua = Color(red: 0.031, green: 0.498, blue: 0.459)
    static let red = Color(red: 1.0, green: 0.435, blue: 0.49)
    static let amber = Color(red: 1.0, green: 0.722, blue: 0.361)
    static let violet = Color(red: 0.616, green: 0.545, blue: 1.0)
    static let ink = Color(red: 0.09, green: 0.153, blue: 0.18)
    static let muted = Color.secondary.opacity(0.82)

    static func accent(_ scheme: ColorScheme) -> Color { scheme == .dark ? aqua : lightAqua }
    static func signed(_ value: Double, scheme: ColorScheme) -> Color {
        value > 0 ? accent(scheme) : value < 0 ? red : .secondary
    }
}

struct BlueSpherixBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            if scheme == .dark {
                Color(red: 0.027, green: 0.039, blue: 0.059)
                RadialGradient(colors: [BlueSpherixPalette.violet.opacity(0.18), .clear],
                               center: .topTrailing, startRadius: 0, endRadius: 520)
                RadialGradient(colors: [BlueSpherixPalette.aqua.opacity(0.12), .clear],
                               center: .bottomLeading, startRadius: 0, endRadius: 460)
            } else {
                LinearGradient(colors: [
                    Color(red: 0.957, green: 0.973, blue: 0.965),
                    Color(red: 0.918, green: 0.949, blue: 0.949),
                    Color(red: 0.902, green: 0.937, blue: 0.941)
                ], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [.white.opacity(0.9), .clear], center: .topTrailing,
                               startRadius: 0, endRadius: 480)
                RadialGradient(colors: [BlueSpherixPalette.aqua.opacity(0.12), .clear],
                               center: .leading, startRadius: 0, endRadius: 480)
            }
        }
        .ignoresSafeArea()
    }
}

struct GlassSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var radius: CGFloat = 34
    var interactive = false
    var tint: Color? = nil
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(faceGradient)
                    if let tint {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(tint.opacity(scheme == .dark ? 0.08 : 0.055))
                    }
                    RoundedRectangle(cornerRadius: radius - 1, style: .continuous)
                        .strokeBorder(edgeGradient, lineWidth: scheme == .dark ? 1 : 1.35)
                    RoundedRectangle(cornerRadius: max(1, radius - 5), style: .continuous)
                        .strokeBorder(.white.opacity(scheme == .dark ? 0.035 : 0.3), lineWidth: 1)
                        .padding(3)
                    Ellipse()
                        .fill(.white.opacity(scheme == .dark ? 0.035 : 0.23))
                        .frame(maxWidth: 180, maxHeight: 20)
                        .blur(radius: 7)
                        .offset(x: -42, y: -34)
                        .mask(RoundedRectangle(cornerRadius: radius, style: .continuous))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: shadowColor, radius: hovering ? 24 : 15, x: 0, y: hovering ? 10 : 6)
            .scaleEffect(interactive && hovering ? 1.008 : 1)
            .offset(y: interactive && hovering ? -2 : 0)
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: hovering)
            .onHover { value in
                guard interactive else { return }
                hovering = value
            }
    }

    private var faceGradient: LinearGradient {
        let colors: [Color]
        if scheme == .dark {
            colors = [.white.opacity(0.065), .white.opacity(0.018), BlueSpherixPalette.aqua.opacity(0.025)]
        } else {
            colors = [.white.opacity(0.49), .white.opacity(0.11), BlueSpherixPalette.aqua.opacity(0.035)]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var edgeGradient: LinearGradient {
        LinearGradient(colors: [
            .white.opacity(scheme == .dark ? 0.18 : 0.92),
            BlueSpherixPalette.aqua.opacity(scheme == .dark ? 0.16 : 0.38),
            .white.opacity(scheme == .dark ? 0.055 : 0.55)
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var shadowColor: Color {
        scheme == .dark ? .black.opacity(0.28) : BlueSpherixPalette.ink.opacity(0.11)
    }
}

extension View {
    func glassSurface(radius: CGFloat = 34, interactive: Bool = false, tint: Color? = nil) -> some View {
        modifier(GlassSurface(radius: radius, interactive: interactive, tint: tint))
    }
}

struct SectionTitle: View {
    let eyebrow: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(eyebrow.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(2.2)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.system(size: 38, weight: .semibold, design: .rounded))
                .tracking(-1.3)
            Text(subtitle)
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }
}

struct MetricCard: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    let value: String
    let detail: String
    let icon: String
    var signedValue: Double? = nil
    var tint: Color = BlueSpherixPalette.aqua

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(tint)
                .frame(width: 42, height: 42)
                .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 25, weight: .semibold, design: .rounded))
                    .foregroundStyle(signedValue.map { BlueSpherixPalette.signed($0, scheme: scheme) } ?? .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
        .glassSurface(radius: 30, interactive: true, tint: tint)
    }
}

struct StatusBadge: View {
    let state: SyncState

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(state.label)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.thinMaterial, in: Capsule())
    }

    private var color: Color {
        switch state {
        case .ready: BlueSpherixPalette.aqua
        case .loading: BlueSpherixPalette.amber
        case .offline, .failed: BlueSpherixPalette.red
        case .signedOut: .secondary
        }
    }
}

struct PrivacyText: View {
    let value: String
    let hidden: Bool

    var body: some View {
        Text(hidden ? String(repeating: "•", count: min(9, max(4, value.count))) : value)
            .privacySensitive(hidden)
    }
}
