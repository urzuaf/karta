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

    @MainActor
    static func exportAppIconPNG(to path: String, size: CGFloat = 1024) throws {
        let renderer = ImageRenderer(content: KartaAppIconView(size: size))
        renderer.scale = 1
        guard let cgImage = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else {
            throw NSError(domain: "KartaBrand", code: 1)
        }
        try data.write(to: URL(fileURLWithPath: path))
    }
}

/// Raven perched on stacked books (512x512 coordinate space), rendered in `color` with transparent cutouts.
struct RavenLogo: View {
    var color: Color = KartaBrand.ivory

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 512.0
            let dx = (size.width - 512.0 * s) / 2.0
            let dy = (size.height - 512.0 * s) / 2.0
            ctx.translateBy(x: dx, y: dy)
            ctx.scaleBy(x: s, y: s)

            let ink = GraphicsContext.Shading.color(color)
            let cut = GraphicsContext.Shading.color(.black)

            func fillInk(_ p: Path) {
                ctx.blendMode = .normal
                ctx.fill(p, with: ink)
            }
            func strokeInk(_ p: Path, width: CGFloat, join: CGLineJoin = .miter, cap: CGLineCap = .butt) {
                ctx.blendMode = .normal
                ctx.stroke(p, with: ink, style: StrokeStyle(lineWidth: width, lineCap: cap, lineJoin: join))
            }
            func cutFill(_ p: Path) {
                ctx.blendMode = .destinationOut
                ctx.fill(p, with: cut)
            }
            func cutStroke(_ p: Path, width: CGFloat, cap: CGLineCap = .round) {
                ctx.blendMode = .destinationOut
                ctx.stroke(p, with: cut, style: StrokeStyle(lineWidth: width, lineCap: cap))
            }

            // MARK: Lower book
            var lbPages = Path()
            lbPages.move(to: CGPoint(x: 246, y: 422))
            lbPages.addLine(to: CGPoint(x: 372, y: 401))
            lbPages.addCurve(to: CGPoint(x: 372, y: 438), control1: CGPoint(x: 365, y: 413), control2: CGPoint(x: 365, y: 428))
            lbPages.addLine(to: CGPoint(x: 246, y: 460))
            lbPages.closeSubpath()
            cutFill(lbPages)
            strokeInk(lbPages, width: 6, join: .round)

            var lbLines = Path()
            lbLines.move(to: CGPoint(x: 292, y: 429))
            lbLines.addLine(to: CGPoint(x: 362, y: 417))
            lbLines.move(to: CGPoint(x: 314, y: 436))
            lbLines.addLine(to: CGPoint(x: 362, y: 428))
            strokeInk(lbLines, width: 2.4, cap: .round)

            var lbTop = Path()
            lbTop.move(to: CGPoint(x: 108, y: 398))
            lbTop.addLine(to: CGPoint(x: 136, y: 392))
            lbTop.addLine(to: CGPoint(x: 378, y: 399))
            lbTop.addCurve(to: CGPoint(x: 378, y: 406), control1: CGPoint(x: 383, y: 400), control2: CGPoint(x: 383, y: 405))
            lbTop.addLine(to: CGPoint(x: 246, y: 426))
            lbTop.addLine(to: CGPoint(x: 108, y: 402))
            lbTop.closeSubpath()
            fillInk(lbTop)

            var lbSpine = Path()
            lbSpine.move(to: CGPoint(x: 108, y: 398))
            lbSpine.addLine(to: CGPoint(x: 248, y: 422))
            lbSpine.addCurve(to: CGPoint(x: 248, y: 461), control1: CGPoint(x: 239, y: 434), control2: CGPoint(x: 239, y: 449))
            lbSpine.addLine(to: CGPoint(x: 108, y: 436))
            lbSpine.addCurve(to: CGPoint(x: 108, y: 398), control1: CGPoint(x: 91, y: 431), control2: CGPoint(x: 91, y: 403))
            lbSpine.closeSubpath()
            fillInk(lbSpine)
            strokeInk(lbSpine, width: 5, join: .round)

            var lbSpineCut = Path()
            lbSpineCut.move(to: CGPoint(x: 116, y: 402))
            lbSpineCut.addLine(to: CGPoint(x: 130, y: 405))
            lbSpineCut.addCurve(to: CGPoint(x: 130, y: 438), control1: CGPoint(x: 123, y: 416), control2: CGPoint(x: 123, y: 428))
            lbSpineCut.addLine(to: CGPoint(x: 116, y: 435))
            lbSpineCut.addCurve(to: CGPoint(x: 116, y: 402), control1: CGPoint(x: 108, y: 425), control2: CGPoint(x: 108, y: 412))
            lbSpineCut.closeSubpath()
            cutFill(lbSpineCut)

            var lbEdgeCut = Path()
            lbEdgeCut.move(to: CGPoint(x: 114, y: 401))
            lbEdgeCut.addLine(to: CGPoint(x: 240, y: 423))
            cutStroke(lbEdgeCut, width: 2.6)

            var lbBottom = Path()
            lbBottom.move(to: CGPoint(x: 246, y: 461))
            lbBottom.addLine(to: CGPoint(x: 378, y: 438))
            strokeInk(lbBottom, width: 7, cap: .round)

            // MARK: Upper book
            var ubPages = Path()
            ubPages.move(to: CGPoint(x: 244, y: 382))
            ubPages.addLine(to: CGPoint(x: 354, y: 364))
            ubPages.addCurve(to: CGPoint(x: 354, y: 395), control1: CGPoint(x: 348, y: 374), control2: CGPoint(x: 348, y: 386))
            ubPages.addLine(to: CGPoint(x: 244, y: 414))
            ubPages.closeSubpath()
            cutFill(ubPages)
            strokeInk(ubPages, width: 5.5, join: .round)

            var ubSpine = Path()
            ubSpine.move(to: CGPoint(x: 134, y: 361))
            ubSpine.addLine(to: CGPoint(x: 246, y: 382))
            ubSpine.addCurve(to: CGPoint(x: 246, y: 415), control1: CGPoint(x: 238, y: 392), control2: CGPoint(x: 238, y: 405))
            ubSpine.addLine(to: CGPoint(x: 134, y: 395))
            ubSpine.addCurve(to: CGPoint(x: 134, y: 361), control1: CGPoint(x: 120, y: 391), control2: CGPoint(x: 120, y: 365))
            ubSpine.closeSubpath()
            cutFill(ubSpine)
            strokeInk(ubSpine, width: 6, join: .round)

            var ubRib = Path()
            ubRib.move(to: CGPoint(x: 148, y: 364))
            ubRib.addCurve(to: CGPoint(x: 148, y: 397), control1: CGPoint(x: 141, y: 373), control2: CGPoint(x: 141, y: 387))
            strokeInk(ubRib, width: 6)

            var ubTop = Path()
            ubTop.move(to: CGPoint(x: 132, y: 361))
            ubTop.addCurve(to: CGPoint(x: 240, y: 347), control1: CGPoint(x: 170, y: 353), control2: CGPoint(x: 206, y: 348))
            ubTop.addLine(to: CGPoint(x: 360, y: 365))
            ubTop.addCurve(to: CGPoint(x: 360, y: 371), control1: CGPoint(x: 364, y: 366), control2: CGPoint(x: 364, y: 370))
            ubTop.addLine(to: CGPoint(x: 246, y: 387))
            ubTop.addLine(to: CGPoint(x: 132, y: 366))
            ubTop.addCurve(to: CGPoint(x: 132, y: 361), control1: CGPoint(x: 126, y: 365), control2: CGPoint(x: 126, y: 362))
            ubTop.closeSubpath()
            fillInk(ubTop)

            var ubBottom = Path()
            ubBottom.move(to: CGPoint(x: 246, y: 415))
            ubBottom.addLine(to: CGPoint(x: 360, y: 395))
            strokeInk(ubBottom, width: 6.5, cap: .round)

            // MARK: Raven
            var raven = Path()
            raven.move(to: CGPoint(x: 76, y: 126))
            raven.addCurve(to: CGPoint(x: 134, y: 98), control1: CGPoint(x: 86, y: 108), control2: CGPoint(x: 108, y: 99))
            raven.addCurve(to: CGPoint(x: 194, y: 87), control1: CGPoint(x: 148, y: 84), control2: CGPoint(x: 172, y: 80))
            raven.addCurve(to: CGPoint(x: 236, y: 130), control1: CGPoint(x: 214, y: 94), control2: CGPoint(x: 226, y: 112))
            raven.addCurve(to: CGPoint(x: 268, y: 160), control1: CGPoint(x: 244, y: 144), control2: CGPoint(x: 252, y: 152))
            raven.addCurve(to: CGPoint(x: 332, y: 214), control1: CGPoint(x: 294, y: 174), control2: CGPoint(x: 316, y: 194))
            raven.addCurve(to: CGPoint(x: 394, y: 266), control1: CGPoint(x: 356, y: 230), control2: CGPoint(x: 380, y: 248))
            raven.addCurve(to: CGPoint(x: 382, y: 271), control1: CGPoint(x: 396, y: 270), control2: CGPoint(x: 390, y: 272))
            raven.addCurve(to: CGPoint(x: 452, y: 324), control1: CGPoint(x: 412, y: 288), control2: CGPoint(x: 438, y: 308))
            raven.addCurve(to: CGPoint(x: 434, y: 327), control1: CGPoint(x: 454, y: 328), control2: CGPoint(x: 446, y: 330))
            raven.addCurve(to: CGPoint(x: 396, y: 312), control1: CGPoint(x: 420, y: 323), control2: CGPoint(x: 408, y: 318))
            raven.addCurve(to: CGPoint(x: 458, y: 368), control1: CGPoint(x: 420, y: 330), control2: CGPoint(x: 442, y: 350))
            raven.addCurve(to: CGPoint(x: 436, y: 373), control1: CGPoint(x: 461, y: 372), control2: CGPoint(x: 452, y: 378))
            raven.addCurve(to: CGPoint(x: 412, y: 358), control1: CGPoint(x: 428, y: 370), control2: CGPoint(x: 420, y: 365))
            raven.addCurve(to: CGPoint(x: 424, y: 373), control1: CGPoint(x: 417, y: 365), control2: CGPoint(x: 422, y: 370))
            raven.addCurve(to: CGPoint(x: 376, y: 350), control1: CGPoint(x: 412, y: 374), control2: CGPoint(x: 394, y: 366))
            raven.addCurve(to: CGPoint(x: 336, y: 314), control1: CGPoint(x: 360, y: 336), control2: CGPoint(x: 346, y: 322))
            raven.addCurve(to: CGPoint(x: 294, y: 309), control1: CGPoint(x: 322, y: 312), control2: CGPoint(x: 308, y: 310))
            raven.addCurve(to: CGPoint(x: 286, y: 330), control1: CGPoint(x: 296, y: 318), control2: CGPoint(x: 294, y: 325))
            raven.addLine(to: CGPoint(x: 266, y: 360))
            raven.addLine(to: CGPoint(x: 255, y: 358))
            raven.addLine(to: CGPoint(x: 272, y: 328))
            raven.addCurve(to: CGPoint(x: 260, y: 307), control1: CGPoint(x: 268, y: 320), control2: CGPoint(x: 265, y: 312))
            raven.addCurve(to: CGPoint(x: 250, y: 304), control1: CGPoint(x: 256, y: 306), control2: CGPoint(x: 253, y: 305))
            raven.addCurve(to: CGPoint(x: 242, y: 325), control1: CGPoint(x: 252, y: 312), control2: CGPoint(x: 250, y: 320))
            raven.addLine(to: CGPoint(x: 214, y: 352))
            raven.addLine(to: CGPoint(x: 202, y: 350))
            raven.addLine(to: CGPoint(x: 230, y: 320))
            raven.addCurve(to: CGPoint(x: 218, y: 296), control1: CGPoint(x: 226, y: 310), control2: CGPoint(x: 222, y: 302))
            raven.addCurve(to: CGPoint(x: 148, y: 206), control1: CGPoint(x: 182, y: 276), control2: CGPoint(x: 158, y: 244))
            raven.addLine(to: CGPoint(x: 145, y: 218))
            raven.addCurve(to: CGPoint(x: 140, y: 170), control1: CGPoint(x: 138, y: 204), control2: CGPoint(x: 136, y: 188))
            raven.addCurve(to: CGPoint(x: 124, y: 134), control1: CGPoint(x: 143, y: 152), control2: CGPoint(x: 138, y: 138))
            raven.addCurve(to: CGPoint(x: 76, y: 126), control1: CGPoint(x: 108, y: 131), control2: CGPoint(x: 92, y: 130))
            raven.closeSubpath()
            fillInk(raven)

            // Eye cutout
            cutFill(Path(ellipseIn: CGRect(x: 160 - 5.5, y: 108 - 5.5, width: 11, height: 11)))

            // Wing cutouts
            var wing1 = Path()
            wing1.move(to: CGPoint(x: 226, y: 168))
            wing1.addCurve(to: CGPoint(x: 224, y: 252), control1: CGPoint(x: 190, y: 172), control2: CGPoint(x: 184, y: 216))
            wing1.addCurve(to: CGPoint(x: 276, y: 280), control1: CGPoint(x: 242, y: 268), control2: CGPoint(x: 260, y: 276))
            wing1.addCurve(to: CGPoint(x: 226, y: 244), control1: CGPoint(x: 258, y: 272), control2: CGPoint(x: 240, y: 260))
            wing1.addCurve(to: CGPoint(x: 226, y: 168), control1: CGPoint(x: 194, y: 210), control2: CGPoint(x: 198, y: 176))
            wing1.closeSubpath()
            cutFill(wing1)

            var wing2 = Path()
            wing2.move(to: CGPoint(x: 284, y: 236))
            wing2.addCurve(to: CGPoint(x: 372, y: 271), control1: CGPoint(x: 314, y: 256), control2: CGPoint(x: 344, y: 268))
            wing2.addCurve(to: CGPoint(x: 284, y: 236), control1: CGPoint(x: 346, y: 263), control2: CGPoint(x: 316, y: 250))
            wing2.closeSubpath()
            cutFill(wing2)

            var wing3 = Path()
            wing3.move(to: CGPoint(x: 268, y: 256))
            wing3.addCurve(to: CGPoint(x: 396, y: 308), control1: CGPoint(x: 306, y: 278), control2: CGPoint(x: 352, y: 296))
            wing3.addCurve(to: CGPoint(x: 268, y: 256), control1: CGPoint(x: 354, y: 290), control2: CGPoint(x: 308, y: 272))
            wing3.closeSubpath()
            cutFill(wing3)

            // Claw cutouts
            var claw1 = Path()
            claw1.move(to: CGPoint(x: 216, y: 368))
            claw1.addCurve(to: CGPoint(x: 248, y: 361), control1: CGPoint(x: 224, y: 360), control2: CGPoint(x: 236, y: 359))
            claw1.addCurve(to: CGPoint(x: 262, y: 346), control1: CGPoint(x: 254, y: 358), control2: CGPoint(x: 258, y: 352))
            cutStroke(claw1, width: 3.2)

            var claw2 = Path()
            claw2.move(to: CGPoint(x: 265, y: 361))
            claw2.addCurve(to: CGPoint(x: 288, y: 365), control1: CGPoint(x: 273, y: 362), control2: CGPoint(x: 281, y: 359))
            cutStroke(claw2, width: 3.0)
        }
        .compositingGroup()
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

            RavenLogo(color: KartaBrand.ivory)
                .frame(width: cardSize * 0.90, height: cardSize * 0.90)
                .shadow(color: .black.opacity(0.22), radius: size * 0.014, y: size * 0.008)
        }
        .frame(width: cardSize, height: cardSize)
        .frame(width: size, height: size)
    }
}
