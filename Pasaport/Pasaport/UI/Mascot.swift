import SwiftUI

/// Râsu — the app's mascot, a Carpathian lynx ("râs" means both *lynx* and *laughter* in Romanian).
/// Drawn entirely with shapes so it scales crisply and can change mood.
struct Mascot: View {
    enum Mood { case happy, cheer, thinking, sad, wink, proud }

    var mood: Mood = .happy
    var size: CGFloat = 120
    @State private var bob = false
    @State private var blink = false

    private let fur = Color(hex: 0xF4A340)
    private let furDark = Color(hex: 0xC97A1E)
    private let cream = Color(hex: 0xFFF1D6)
    private let ink = Color(hex: 0x2B2233)

    var body: some View {
        Canvas { ctx, canvasSize in
            let s = canvasSize.width
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x * s, y: y * s, width: w * s, height: h * s) }

            // Ears (with dark tufts)
            for side in [CGFloat(-1), 1] {
                let cx = 0.5 + side * 0.27
                // Mirror every x around the ear centre so both ears are true mirror images.
                func m(_ dx: CGFloat) -> CGFloat { cx + side * dx }
                var ear = Path()
                ear.move(to: p(m(-0.13), 0.36))
                ear.addQuadCurve(to: p(m(0.07), 0.06), control: p(m(-0.02), 0.14))
                ear.addQuadCurve(to: p(m(0.13), 0.36), control: p(m(0.16), 0.2))
                ear.closeSubpath()
                ctx.fill(ear, with: .color(fur))
                var inner = Path()
                inner.move(to: p(m(-0.06), 0.33))
                inner.addQuadCurve(to: p(m(0.055), 0.15), control: p(m(0.0), 0.2))
                inner.addQuadCurve(to: p(m(0.07), 0.33), control: p(m(0.09), 0.24))
                inner.closeSubpath()
                ctx.fill(inner, with: .color(cream))
                var tuft = Path()
                tuft.move(to: p(cx + side * 0.04, 0.11))
                tuft.addLine(to: p(cx + side * 0.115, 0.0))
                tuft.addLine(to: p(cx + side * 0.085, 0.12))
                tuft.closeSubpath()
                ctx.fill(tuft, with: .color(ink))
            }

            // Head
            ctx.fill(Path(ellipseIn: r(0.1, 0.2, 0.8, 0.7)), with: .color(fur))

            // Cheek ruffs
            for side in [CGFloat(-1), 1] {
                var ruff = Path()
                let x0 = 0.5 + side * 0.36
                ruff.move(to: p(x0, 0.52))
                ruff.addLine(to: p(x0 + side * 0.13, 0.6))
                ruff.addLine(to: p(x0 + side * 0.04, 0.67))
                ruff.addLine(to: p(x0 + side * 0.12, 0.76))
                ruff.addLine(to: p(x0 - side * 0.04, 0.8))
                ruff.closeSubpath()
                ctx.fill(ruff, with: .color(fur))
            }

            // Muzzle
            ctx.fill(Path(ellipseIn: r(0.26, 0.52, 0.48, 0.36)), with: .color(cream))

            // Forehead spots
            for (x, y) in [(0.42, 0.29), (0.5, 0.26), (0.58, 0.29)] {
                ctx.fill(Path(ellipseIn: r(x - 0.018, y - 0.025, 0.036, 0.05)), with: .color(furDark))
            }

            // Eyes
            let eyeY: CGFloat = 0.47
            for side in [CGFloat(-1), 1] {
                let ex = 0.5 + side * 0.17
                let closed = blink || mood == .cheer || (mood == .wink && side > 0)
                if closed {
                    var arc = Path()
                    arc.move(to: p(ex - 0.06, eyeY + 0.01))
                    arc.addQuadCurve(to: p(ex + 0.06, eyeY + 0.01), control: p(ex, eyeY - 0.06))
                    ctx.stroke(arc, with: .color(ink), style: StrokeStyle(lineWidth: 0.028 * s, lineCap: .round))
                } else {
                    ctx.fill(Path(ellipseIn: r(ex - 0.062, eyeY - 0.075, 0.124, 0.15)), with: .color(.white))
                    let look: CGFloat = mood == .thinking ? -0.02 : 0
                    let lookY: CGFloat = mood == .thinking ? -0.02 : (mood == .sad ? 0.015 : 0)
                    ctx.fill(Path(ellipseIn: r(ex - 0.04 + look, eyeY - 0.045 + lookY, 0.08, 0.1)), with: .color(ink))
                    ctx.fill(Path(ellipseIn: r(ex - 0.012 + look, eyeY - 0.035 + lookY, 0.03, 0.035)), with: .color(.white))
                }
                // Brows
                if mood == .sad {
                    // Worried: inner ends up.
                    var brow = Path()
                    brow.move(to: p(ex - side * 0.065, eyeY - 0.105))
                    brow.addLine(to: p(ex + side * 0.055, eyeY - 0.085))
                    ctx.stroke(brow, with: .color(ink), style: StrokeStyle(lineWidth: 0.022 * s, lineCap: .round))
                } else if mood == .thinking {
                    // Curious: one eyebrow arched high, the other relaxed.
                    var brow = Path()
                    let lift: CGFloat = side > 0 ? 0.035 : 0
                    brow.move(to: p(ex - 0.055, eyeY - 0.1 - lift))
                    brow.addQuadCurve(to: p(ex + 0.055, eyeY - 0.1 - lift), control: p(ex, eyeY - 0.125 - lift * 1.6))
                    ctx.stroke(brow, with: .color(ink), style: StrokeStyle(lineWidth: 0.02 * s, lineCap: .round))
                }
            }

            // Nose
            var nose = Path()
            nose.move(to: p(0.455, 0.6))
            nose.addLine(to: p(0.545, 0.6))
            nose.addQuadCurve(to: p(0.5, 0.655), control: p(0.53, 0.65))
            nose.addQuadCurve(to: p(0.455, 0.6), control: p(0.47, 0.65))
            ctx.fill(nose, with: .color(Color(hex: 0xE5707A)))

            // Mouth
            var mouth = Path()
            switch mood {
            case .happy, .wink, .proud:
                mouth.move(to: p(0.41, 0.69))
                mouth.addQuadCurve(to: p(0.5, 0.71), control: p(0.45, 0.75))
                mouth.addQuadCurve(to: p(0.59, 0.69), control: p(0.55, 0.75))
                ctx.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 0.024 * s, lineCap: .round, lineJoin: .round))
            case .cheer:
                mouth.move(to: p(0.4, 0.69))
                mouth.addQuadCurve(to: p(0.6, 0.69), control: p(0.5, 0.67))
                mouth.addQuadCurve(to: p(0.4, 0.69), control: p(0.5, 0.86))
                ctx.fill(mouth, with: .color(ink))
                ctx.fill(Path(ellipseIn: r(0.455, 0.745, 0.09, 0.05)), with: .color(Color(hex: 0xF2707A)))
            case .thinking:
                mouth.move(to: p(0.45, 0.72))
                mouth.addLine(to: p(0.56, 0.705))
                ctx.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 0.024 * s, lineCap: .round))
            case .sad:
                mouth.move(to: p(0.42, 0.74))
                mouth.addQuadCurve(to: p(0.58, 0.74), control: p(0.5, 0.67))
                ctx.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 0.024 * s, lineCap: .round))
            }

            // Whiskers
            for side in [CGFloat(-1), 1] {
                for dy in [CGFloat(-0.02), 0.03] {
                    var w = Path()
                    w.move(to: p(0.5 + side * 0.2, 0.68 + dy))
                    w.addLine(to: p(0.5 + side * 0.34, 0.66 + dy * 2.2))
                    ctx.stroke(w, with: .color(ink.opacity(0.45)), style: StrokeStyle(lineWidth: 0.012 * s, lineCap: .round))
                }
            }

            // Cheeks blush
            if mood == .happy || mood == .cheer || mood == .proud || mood == .wink {
                for side in [CGFloat(-1), 1] {
                    ctx.fill(Path(ellipseIn: r(0.5 + side * 0.27 - 0.045, 0.6, 0.09, 0.055)), with: .color(Color(hex: 0xFF8FA3, alpha: 0.55)))
                }
            }
        }
        .frame(width: size, height: size)
        .offset(y: bob ? -size * 0.025 : size * 0.025)
        .rotationEffect(.degrees(mood == .cheer ? (bob ? 4 : -4) : 0))
        .onAppear {
            withAnimation(.easeInOut(duration: mood == .cheer ? 0.45 : 1.6).repeatForever(autoreverses: true)) { bob = true }
        }
        .task {
            // Occasional blink keeps the character alive.
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64.random(in: 2_400_000_000...4_800_000_000))
                blink = true
                try? await Task.sleep(nanoseconds: 140_000_000)
                blink = false
            }
        }
        .accessibilityHidden(true)
    }
}

/// Mascot with a speech bubble next to it.
struct MascotSays: View {
    var text: String
    var mood: Mascot.Mood = .happy
    var size: CGFloat = 84

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Mascot(mood: mood, size: size)
            Text(text)
                .font(.fun(16, .semibold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.line, lineWidth: 2)
                )
            Spacer(minLength: 0)
        }
    }
}
