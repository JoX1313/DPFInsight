import SwiftUI

/// A section through a ceramic cartridge. Coordinates are in a 340 × 150 design grid.
struct FilterDrawing: View {
    var fill: Double
    var burning: Bool
    var phase: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 340, y: size.height / 150)
            let hot: Color = burning ? Color(red: 1, green: 0.32, blue: 0.09) : .amber
            func metal(_ top: CGFloat, _ bottom: CGFloat) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors: [
                    Color(white: 0.37), Color(white: 0.89), Color(white: 0.62),
                    Color(white: 0.31), Color(white: 0.17), Color(white: 0.5)
                ]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom))
            }
            func plate(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
                Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
            }
            context.fill(plate(4, 61, 332, 28, 4), with: metal(61, 89))
            var taper = Path()
            taper.addLines([CGPoint(x: 37, y: 58), CGPoint(x: 79, y: 27),
                            CGPoint(x: 265, y: 27), CGPoint(x: 303, y: 58),
                            CGPoint(x: 303, y: 92), CGPoint(x: 265, y: 123),
                            CGPoint(x: 79, y: 123), CGPoint(x: 37, y: 92)])
            taper.closeSubpath()
            context.fill(taper, with: metal(27, 123))
            for x: CGFloat in [27, 306] {
                context.fill(plate(x, 54, 7, 42, 2), with: metal(54, 96))
            }
            context.fill(plate(69, 22, 202, 106, 19), with: metal(22, 128))
            for x: CGFloat in [72, 257] {
                context.fill(plate(x, 17, 11, 116, 4), with: metal(17, 133))
                context.stroke(plate(x, 17, 11, 116, 4), with: .color(.white.opacity(0.35)), lineWidth: 0.8)
                for y: CGFloat in [27, 75, 123] {
                    context.fill(Path(ellipseIn: CGRect(x: x+3, y: y-2.5, width: 5, height: 5)), with: .color(.black.opacity(0.6)))
                }
            }
            let window = plate(91, 34, 158, 82, 10)
            context.fill(window, with: .color(Color(white: 0.095)))
            context.stroke(window, with: .color(.white.opacity(0.55)), lineWidth: 1.3)
            context.drawLayer { mesh in
                mesh.clip(to: window)
                let boundary = 116 - 82 * CGFloat(fill / 100)
                for row in 0...12 {
                    for col in 0...17 {
                        let x = 91 + CGFloat(col) * 9.5 + (row.isMultiple(of: 2) ? 0 : 4.75)
                        let y = 35 + CGFloat(row) * 8.25
                        var cell = Path()
                        for n in 0..<6 {
                            let a = Double(n) * .pi / 3
                            let point = CGPoint(x: x + 4.85 * CGFloat(sin(a)), y: y + 4.85 * CGFloat(cos(a)))
                            if n == 0 { cell.move(to: point) } else { cell.addLine(to: point) }
                        }
                        cell.closeSubpath()
                        let lit = fill > 0 && y >= boundary
                        if fill < 0 && !burning {
                            mesh.fill(cell,with:.color(.white.opacity((row+col).isMultiple(of:3) ? 0.095 : 0.035)))
                        }
                        let pulse = burning && !reduceMotion ? sin(Double(col + row + phase)) * 0.18 : 0
                        if lit { mesh.fill(cell, with: .color(hot.opacity(0.45 + pulse))) }
                        mesh.stroke(cell, with: .color(lit ? hot : .white.opacity(0.23)), lineWidth: 0.95)
                    }
                }
                if burning {
                    mesh.fill(window, with: .radialGradient(Gradient(colors: [hot.opacity(0.65), .clear]),
                        center: CGPoint(x: 170, y: 75), startRadius: 1, endRadius: 80))
                }
            }
            if phase > 0 && !reduceMotion {
                for i in 0..<12 {
                    let k = CGFloat((phase + i*7) % 30) / 30
                    let x: CGFloat = (i < 6 ? 4.0 : 270.0) + k*56
                    let y = CGFloat(66 + (i*11)%18)
                    context.fill(plate(x, y, 7, 1.6, 0.8), with: .color(hot.opacity(0.65)))
                }
            }
            for x: CGFloat in [105, 223] {
                context.fill(plate(x, 12, 12, 10, 2), with: metal(12, 22))
                context.fill(plate(x-3, 10, 18, 5, 1), with: metal(10, 15))
            }
        }
        .aspectRatio(340.0 / 150, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
