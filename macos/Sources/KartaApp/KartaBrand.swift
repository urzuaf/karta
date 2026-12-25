import AppKit
import SwiftUI

enum KartaBrand {
    static let accentNSColor = NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            NSColor(srgbRed: 0x47 / 255.0, green: 0xA8 / 255.0, blue: 0x7E / 255.0, alpha: 1)
        } else {
            NSColor(srgbRed: 0x2E / 255.0, green: 0x7D / 255.0, blue: 0x5B / 255.0, alpha: 1)
        }
    }

    static let accent = Color(nsColor: accentNSColor)

    static let forestTop = Color(red: 0x26 / 255.0, green: 0x6B / 255.0, blue: 0x4F / 255.0)
    static let forestMid = Color(red: 0x1A / 255.0, green: 0x4D / 255.0, blue: 0x38 / 255.0)
    static let forestBottom = Color(red: 0x10 / 255.0, green: 0x31 / 255.0, blue: 0x24 / 255.0)
    static let ivoryLight = Color(red: 0xFA / 255.0, green: 0xF8 / 255.0, blue: 0xF2 / 255.0)
    static let ivoryShade = Color(red: 0xDF / 255.0, green: 0xD9 / 255.0, blue: 0xCC / 255.0)
    static let beakLight = Color(red: 0xE6 / 255.0, green: 0xE0 / 255.0, blue: 0xD3 / 255.0)
    static let beakDark = Color(red: 0xB8 / 255.0, green: 0xB1 / 255.0, blue: 0xA3 / 255.0)

    @MainActor
    static func makeAppIcon(size: CGFloat = 512) -> NSImage {
        let view = KartaAppIconView(size: size)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return renderer.nsImage ?? NSImage(size: NSSize(width: size, height: size))
    }
}

private func normPt(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
    CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
}

/// Close-up raven head silhouette (profile facing right) with ruffled throat hackles and nape plumage.
struct RavenHeadShape: Shape {
    func path(in rect: CGRect) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { normPt(x, y, in: rect) }

        var p = Path()
        // Start at base of upper beak (forehead/nasal bristles)
        p.move(to: pt(0.58, 0.31))
        // Nasal bristle tuft overlapping beak base
        p.addQuadCurve(to: pt(0.67, 0.34), control: pt(0.63, 0.30))
        // Heavy arched upper mandible (culmen) down to hooked tip
        p.addCurve(to: pt(0.94, 0.47), control1: pt(0.79, 0.33), control2: pt(0.90, 0.38))
        // Subtle hook tip to lower beak edge
        p.addQuadCurve(to: pt(0.90, 0.49), control: pt(0.93, 0.495))
        // Lower mandible back to chin
        p.addCurve(to: pt(0.60, 0.48), control1: pt(0.80, 0.49), control2: pt(0.69, 0.50))
        // Shaggy raven throat hackles (3 sculpted feather tips)
        p.addQuadCurve(to: pt(0.63, 0.57), control: pt(0.63, 0.52))
        p.addQuadCurve(to: pt(0.56, 0.59), control: pt(0.59, 0.59))
        p.addQuadCurve(to: pt(0.61, 0.69), control: pt(0.61, 0.64))
        p.addQuadCurve(to: pt(0.52, 0.71), control: pt(0.56, 0.71))
        p.addQuadCurve(to: pt(0.57, 0.83), control: pt(0.58, 0.77))
        p.addQuadCurve(to: pt(0.47, 0.85), control: pt(0.52, 0.86))
        // Lower chest down to bottom edge
        p.addCurve(to: pt(0.50, 1.00), control1: pt(0.50, 0.91), control2: pt(0.51, 0.96))
        // Bottom edge across neck base
        p.addLine(to: pt(0.06, 1.00))
        // Back of neck rising with layered nape feathers
        p.addCurve(to: pt(0.14, 0.72), control1: pt(0.08, 0.90), control2: pt(0.10, 0.80))
        p.addQuadCurve(to: pt(0.11, 0.69), control: pt(0.12, 0.71))
        p.addCurve(to: pt(0.19, 0.49), control1: pt(0.13, 0.61), control2: pt(0.16, 0.55))
        p.addQuadCurve(to: pt(0.17, 0.46), control: pt(0.17, 0.48))
        // Occiput and broad noble crown back to forehead
        p.addCurve(to: pt(0.32, 0.21), control1: pt(0.19, 0.35), control2: pt(0.24, 0.25))
        p.addCurve(to: pt(0.58, 0.31), control1: pt(0.42, 0.17), control2: pt(0.52, 0.22))
        p.closeSubpath()
        return p
    }
}

private struct RavenBeakShape: Shape {
    func path(in rect: CGRect) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { normPt(x, y, in: rect) }

        var p = Path()
        p.move(to: pt(0.61, 0.33))
        p.addQuadCurve(to: pt(0.67, 0.34), control: pt(0.64, 0.32))
        p.addCurve(to: pt(0.94, 0.47), control1: pt(0.79, 0.33), control2: pt(0.90, 0.38))
        p.addQuadCurve(to: pt(0.90, 0.49), control: pt(0.93, 0.495))
        p.addCurve(to: pt(0.60, 0.48), control1: pt(0.80, 0.49), control2: pt(0.69, 0.50))
        p.addQuadCurve(to: pt(0.61, 0.33), control: pt(0.58, 0.41))
        p.closeSubpath()
        return p
    }
}

private struct RavenBeakSplitShape: Shape {
    func path(in rect: CGRect) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { normPt(x, y, in: rect) }

        var p = Path()
        p.move(to: pt(0.59, 0.435))
        p.addCurve(to: pt(0.915, 0.472), control1: pt(0.71, 0.435), control2: pt(0.83, 0.452))
        return p
    }
}

private struct RavenPlumageDetailShape: Shape {
    func path(in rect: CGRect) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { normPt(x, y, in: rect) }

        var p = Path()
        // Cheek & auricular contour sweeping into neck
        p.move(to: pt(0.45, 0.45))
        p.addCurve(to: pt(0.24, 0.78), control1: pt(0.41, 0.57), control2: pt(0.32, 0.68))
        // Upper nape feather flow
        p.move(to: pt(0.37, 0.34))
        p.addCurve(to: pt(0.18, 0.64), control1: pt(0.30, 0.44), control2: pt(0.23, 0.54))
        // Lower throat hackle shadow line
        p.move(to: pt(0.52, 0.55))
        p.addCurve(to: pt(0.37, 0.87), control1: pt(0.49, 0.67), control2: pt(0.43, 0.78))
        return p
    }
}

/// Monochrome detailed raven head mark for empty states and UI accents.
struct RavenLogo: View {
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                RavenHeadShape()
                    .fill(.foreground)
                RavenBeakSplitShape()
                    .stroke(.background, style: StrokeStyle(lineWidth: max(1.2, s * 0.022), lineCap: .round))
                RavenPlumageDetailShape()
                    .stroke(.background.opacity(0.65), style: StrokeStyle(lineWidth: max(1.0, s * 0.018), lineCap: .round))
                Circle()
                    .fill(.background)
                    .frame(width: s * 0.085, height: s * 0.085)
                    .position(x: geo.size.width * 0.495, y: geo.size.height * 0.355)
            }
            .compositingGroup()
        }
    }
}

struct KartaAppIconView: View {
    let size: CGFloat

    var body: some View {
        let inset = size * 0.095
        let cardSize = size - inset * 2
        let corner = cardSize * 0.225
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)

        ZStack {
            // Deep forest squircle with subtle radial glow
            shape
                .fill(
                    LinearGradient(
                        colors: [KartaBrand.forestTop, KartaBrand.forestMid, KartaBrand.forestBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RadialGradient(
                        colors: [Color.white.opacity(0.14), .clear],
                        center: UnitPoint(x: 0.38, y: 0.28),
                        startRadius: cardSize * 0.04,
                        endRadius: cardSize * 0.68
                    )
                    .clipShape(shape)
                }

            // Close-up detailed raven head cropped cleanly to the squircle
            ZStack {
                RavenHeadShape()
                    .fill(
                        LinearGradient(
                            colors: [KartaBrand.ivoryLight, KartaBrand.ivoryShade],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: .black.opacity(0.32), radius: size * 0.024, x: 0, y: size * 0.012)

                // Sculpted beak with distinct tonal gradient
                RavenBeakShape()
                    .fill(
                        LinearGradient(
                            colors: [KartaBrand.beakLight, KartaBrand.beakDark],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                // Subtle plumage texture lines
                RavenPlumageDetailShape()
                    .stroke(
                        KartaBrand.forestBottom.opacity(0.24),
                        style: StrokeStyle(lineWidth: max(1.5, cardSize * 0.014), lineCap: .round)
                    )

                // Mandible separation line
                RavenBeakSplitShape()
                    .stroke(
                        KartaBrand.forestBottom.opacity(0.65),
                        style: StrokeStyle(lineWidth: max(1.8, cardSize * 0.016), lineCap: .round)
                    )

                // Expressive raven eye with orbital ring and catchlight
                ZStack {
                    Circle()
                        .fill(KartaBrand.forestBottom.opacity(0.22))
                        .frame(width: cardSize * 0.105, height: cardSize * 0.105)
                    Circle()
                        .fill(KartaBrand.forestBottom)
                        .frame(width: cardSize * 0.072, height: cardSize * 0.072)
                    Circle()
                        .fill(KartaBrand.ivoryLight)
                        .frame(width: cardSize * 0.022, height: cardSize * 0.022)
                        .offset(x: cardSize * 0.013, y: -cardSize * 0.013)
                }
                .position(x: cardSize * 0.495, y: cardSize * 0.355)
            }
            .frame(width: cardSize, height: cardSize)
            .offset(x: -cardSize * 0.03, y: cardSize * 0.06)
            .clipShape(shape)

            // Crisp macOS top inner rim highlight
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.28), .white.opacity(0.05), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: max(1, size * 0.008)
                )
        }
        .frame(width: cardSize, height: cardSize)
        .shadow(color: .black.opacity(0.28), radius: size * 0.024, y: size * 0.012)
        .frame(width: size, height: size)
    }
}
