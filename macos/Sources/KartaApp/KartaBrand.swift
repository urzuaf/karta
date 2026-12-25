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

    static let forestTop = Color(red: 0x24 / 255.0, green: 0x66 / 255.0, blue: 0x4B / 255.0)
    static let forestBottom = Color(red: 0x13 / 255.0, green: 0x3A / 255.0, blue: 0x2B / 255.0)
    static let ivory = Color(red: 0xF5 / 255.0, green: 0xF3 / 255.0, blue: 0xEE / 255.0)

    @MainActor
    static func makeAppIcon(size: CGFloat = 512) -> NSImage {
        let view = KartaAppIconView(size: size)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return renderer.nsImage ?? NSImage(size: NSSize(width: size, height: size))
    }
}

struct RavenLogo: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let ox = rect.minX
        let oy = rect.minY
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: ox + x * w, y: oy + y * h)
        }

        var p = Path()
        p.move(to: pt(0.74, 0.20))
        // Upper beak to tip
        p.addQuadCurve(to: pt(0.91, 0.27), control: pt(0.84, 0.19))
        // Lower beak to throat
        p.addQuadCurve(to: pt(0.74, 0.30), control: pt(0.82, 0.31))
        // Chest curving to lower body
        p.addCurve(to: pt(0.45, 0.73), control1: pt(0.75, 0.44), control2: pt(0.66, 0.62))
        // Tail feathers with subtle split
        p.addLine(to: pt(0.24, 0.88))
        p.addLine(to: pt(0.28, 0.79))
        p.addLine(to: pt(0.11, 0.85))
        // Swept wing and back up to nape
        p.addCurve(to: pt(0.53, 0.21), control1: pt(0.24, 0.56), control2: pt(0.41, 0.34))
        // Crown back to brow
        p.addCurve(to: pt(0.74, 0.20), control1: pt(0.57, 0.12), control2: pt(0.69, 0.12))
        p.closeSubpath()
        return p
    }
}

struct KartaAppIconView: View {
    let size: CGFloat

    var body: some View {
        let inset = size * 0.095
        let cardSize = size - inset * 2
        let corner = cardSize * 0.225

        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [KartaBrand.forestTop, KartaBrand.forestBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.22), .clear],
                                startPoint: .top,
                                endPoint: .center
                            ),
                            lineWidth: max(1, size * 0.008)
                        )
                }
                .shadow(color: .black.opacity(0.28), radius: size * 0.025, y: size * 0.012)

            RavenLogo()
                .fill(KartaBrand.ivory)
                .frame(width: cardSize * 0.64, height: cardSize * 0.64)
                .shadow(color: .black.opacity(0.20), radius: size * 0.015, y: size * 0.008)
        }
        .frame(width: cardSize, height: cardSize)
        .frame(width: size, height: size)
    }
}
