import SwiftUI

// Drawn artwork of the identity: security-paper guilloche, rosettes, Romanian cross-stitch,
// perforations and the outline of Romania. Everything is vector, so it is crisp at any size.

// MARK: - Security paper

/// The page background: flat paper colour with a faint guilloche of interleaved waves, as on passport pages.
struct PaperBackground: View {
    var body: some View {
        ZStack {
            Theme.bg
            Canvas { ctx, size in
                // Bands of sine lines whose phase drifts from line to line produce the woven guilloche look.
                let bandHeight: CGFloat = 86
                let bands = Int(size.height / bandHeight) + 2
                for b in 0..<bands {
                    let y0 = CGFloat(b) * bandHeight - 20
                    for l in 0..<5 {
                        var path = Path()
                        let phase = Double(l) * 0.55 + Double(b) * 1.3
                        let amp = 9.0 + Double(l) * 1.5
                        var x: CGFloat = -10
                        var first = true
                        while x <= size.width + 10 {
                            let t = Double(x) / 46.0
                            let y = y0 + CGFloat(sin(t + phase) * amp + sin(t * 0.5 - phase) * 5)
                            if first { path.move(to: CGPoint(x: x, y: y)); first = false } else { path.addLine(to: CGPoint(x: x, y: y)) }
                            x += 6
                        }
                        ctx.stroke(path, with: .color(Theme.guilloche.opacity(0.32)), lineWidth: 0.6)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A guilloche rosette (the spirograph-like medallion printed on banknotes and passports).
struct Rosette: Shape {
    /// Number of lobes.
    var petals: Int = 12
    /// 0...1 — how deep the lobes cut toward the centre.
    var depth: CGFloat = 0.35
    /// How many interleaved curves are drawn.
    var strands: Int = 3

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let steps = 360
        for s in 0..<max(strands, 1) {
            let offset = Double(s) / Double(max(strands, 1)) * (2 * .pi / Double(petals))
            for i in 0...steps {
                let a = Double(i) / Double(steps) * 2 * .pi
                let wobble = 1 - depth * CGFloat(0.5 + 0.5 * cos(Double(petals) * (a + offset)))
                let p = CGPoint(x: c.x + radius * wobble * CGFloat(cos(a)), y: c.y + radius * wobble * CGFloat(sin(a)))
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
        }
        return path
    }
}

// MARK: - Romanian cross-stitch

/// Three stitched crosses: the small mark that opens a section heading.
struct StitchMark: View {
    var color: Color = Theme.burgundy.main

    var body: some View {
        Canvas { ctx, size in
            let n = 3
            let cell = min(size.height, size.width / CGFloat(n))
            for i in 0..<n {
                let x = CGFloat(i) * cell + cell / 2
                let y = size.height / 2
                let r = cell * 0.34
                var p = Path()
                p.move(to: CGPoint(x: x - r, y: y - r)); p.addLine(to: CGPoint(x: x + r, y: y + r))
                p.move(to: CGPoint(x: x + r, y: y - r)); p.addLine(to: CGPoint(x: x - r, y: y + r))
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: max(1.6, cell * 0.2), lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A band of traditional embroidery ("ie" blouse border): rhombus-and-cross motif stitched on a grid.
struct StitchBand: View {
    var color: Color = Theme.burgundy.main
    var secondary: Color = Theme.text
    /// Size of one stitch.
    var cell: CGFloat = 4

    /// One repeat of the motif, 9 columns × 7 rows. 1 = main thread, 2 = second thread.
    private static let motif: [[UInt8]] = [
        [0, 0, 0, 0, 1, 0, 0, 0, 0],
        [0, 0, 0, 1, 2, 1, 0, 0, 0],
        [0, 0, 1, 2, 0, 2, 1, 0, 0],
        [2, 1, 2, 0, 1, 0, 2, 1, 2],
        [0, 0, 1, 2, 0, 2, 1, 0, 0],
        [0, 0, 0, 1, 2, 1, 0, 0, 0],
        [0, 0, 0, 0, 1, 0, 0, 0, 0],
    ]

    var body: some View {
        Canvas { ctx, size in
            let rows = StitchBand.motif.count
            let cols = StitchBand.motif[0].count
            let s = min(cell, size.height / CGFloat(rows))
            let top = (size.height - s * CGFloat(rows)) / 2
            let repeats = Int(size.width / (s * CGFloat(cols))) + 1
            let left = (size.width - CGFloat(repeats * cols) * s) / 2
            for rep in 0..<repeats {
                for r in 0..<rows {
                    for c in 0..<cols {
                        let v = StitchBand.motif[r][c]
                        guard v != 0 else { continue }
                        let x = left + CGFloat(rep * cols + c) * s
                        let y = top + CGFloat(r) * s
                        // Each stitch is a tiny X, like real cross-stitch.
                        var p = Path()
                        let inset = s * 0.14
                        p.move(to: CGPoint(x: x + inset, y: y + inset)); p.addLine(to: CGPoint(x: x + s - inset, y: y + s - inset))
                        p.move(to: CGPoint(x: x + s - inset, y: y + inset)); p.addLine(to: CGPoint(x: x + inset, y: y + s - inset))
                        ctx.stroke(p, with: .color(v == 1 ? color : secondary), style: StrokeStyle(lineWidth: max(0.9, s * 0.26), lineCap: .round))
                    }
                }
            }
        }
        .frame(height: cell * 7)
        .accessibilityHidden(true)
    }
}

/// Row of punched holes, like the tear line of a ticket.
struct Perforation: View {
    var color: Color = Theme.lineStrong
    var body: some View {
        Canvas { ctx, size in
            let d: CGFloat = 3
            var x: CGFloat = d
            while x < size.width {
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: (size.height - d) / 2, width: d, height: d)), with: .color(color))
                x += d * 2.6
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

// MARK: - Romania

/// Geography used by the roadmap: the country outline and where each stamp's city is.
enum RomaniaGeo {
    /// Border polygon, (longitude, latitude), clockwise from the western tip. Hand-simplified.
    static let outline: [(Double, Double)] = [
        (20.26, 46.12), (20.75, 46.17), (21.10, 46.28), (21.30, 46.62), (21.55, 46.92), (21.80, 47.10), (22.00, 47.40),
        (22.30, 47.75), (22.90, 48.00), (23.50, 48.00), (24.20, 47.90), (24.90, 47.72), (25.20, 47.90), (26.00, 47.98),
        (26.63, 48.26), (27.00, 48.10), (27.30, 47.70), (27.75, 47.15), (28.10, 46.80), (28.25, 46.40), (28.12, 45.95),
        (28.20, 45.47), (28.70, 45.23), (29.30, 45.43), (29.60, 45.40), (29.69, 45.16), (29.60, 44.85), (28.95, 44.60),
        (28.65, 44.18), (28.58, 43.74), (28.00, 43.83), (27.40, 44.05), (27.27, 44.12), (26.10, 43.98), (25.97, 43.89),
        (25.39, 43.62), (24.87, 43.72), (24.50, 43.77), (23.95, 43.76), (22.93, 43.99), (22.68, 44.20), (22.66, 44.63),
        (22.40, 44.72), (22.00, 44.55), (21.67, 44.72), (21.39, 44.82), (21.37, 45.00), (21.00, 45.30), (20.75, 45.50),
        (20.60, 45.75),
    ]

    /// Arc of the Carpathians, drawn as a faint ridge inside the outline.
    static let carpathians: [(Double, Double)] = [
        (23.6, 47.75), (24.6, 47.55), (25.3, 47.1), (25.9, 46.5), (26.3, 45.9), (26.0, 45.5), (25.3, 45.4),
        (24.5, 45.5), (23.6, 45.35), (22.8, 45.2), (22.3, 44.9),
    ]

    /// Course of the Danube along the south, then north to the delta.
    static let danube: [(Double, Double)] = [
        (21.39, 44.82), (22.0, 44.55), (22.66, 44.63), (22.93, 43.99), (23.95, 43.76), (25.39, 43.62), (25.97, 43.89),
        (27.27, 44.12), (28.0, 44.35), (27.95, 45.25), (28.2, 45.47), (28.8, 45.2), (29.6, 45.15),
    ]

    /// Stamp name → (longitude, latitude).
    static let places: [String: (Double, Double)] = [
        "Timișoara": (21.23, 45.75), "Arad": (21.31, 46.18), "Oradea": (21.93, 47.05), "Cluj-Napoca": (23.60, 46.77),
        "Turda": (23.78, 46.57), "Alba Iulia": (23.57, 46.07), "Sibiu": (24.15, 45.80), "Sighișoara": (24.79, 46.22),
        "Brașov": (25.60, 45.65), "Bran": (25.37, 45.52), "Sinaia": (25.55, 45.35), "Târgu Mureș": (24.56, 46.54),
        "Bistrița": (24.50, 47.13), "Baia Mare": (23.58, 47.66), "Satu Mare": (22.88, 47.79),
        "Suceava": (26.25, 47.65), "Iași": (27.59, 47.16), "Botoșani": (26.67, 47.75), "Piatra Neamț": (26.37, 46.93),
        "Bacău": (26.91, 46.57), "Vaslui": (27.73, 46.64), "Focșani": (27.18, 45.70), "Galați": (28.05, 45.44),
        "Brăila": (27.97, 45.27), "Buzău": (26.82, 45.15), "Ploiești": (26.02, 44.94),
        "Constanța": (28.65, 44.18), "Mangalia": (28.58, 43.82), "Tulcea": (28.80, 45.18), "Delta Dunării": (29.40, 45.10),
        "Călărași": (27.33, 44.20), "Slobozia": (27.37, 44.56), "Giurgiu": (25.97, 43.90), "Alexandria": (25.33, 43.97),
        "Pitești": (24.87, 44.86), "Târgoviște": (25.46, 44.93), "Râmnicu Vâlcea": (24.37, 45.10), "Craiova": (23.80, 44.32),
        "Târgu Jiu": (23.27, 45.04), "Drobeta-Turnu Severin": (22.66, 44.63), "Reșița": (21.89, 45.30),
        "Hunedoara": (22.90, 45.75), "Deva": (22.90, 45.88), "Sarmizegetusa": (23.31, 45.62), "Zalău": (23.06, 47.19),
        "Curtea de Argeș": (24.67, 45.14), "Transfăgărășan": (24.61, 45.60), "Putna": (25.60, 47.87),
        "Palatul Parlamentului": (26.06, 44.43), "Ipotești": (26.62, 47.72), "Maramureș": (24.00, 47.75),
        "București": (26.10, 44.43),
        // Practice exams at the end of "Primii pași", west of Satu Mare.
        "Carei": (22.47, 47.68), "Marghita": (22.34, 47.35),
        // Lessons 16–20 of "Primii pași": down through the Apuseni hills, in the open area between
        // Oradea, Cluj-Napoca and Alba Iulia, then back north to the practice exams.
        "Jibou": (23.25, 47.26), "Huedin": (23.03, 46.87), "Câmpeni": (23.05, 46.36),
        "Beiuș": (22.35, 46.67), "Tășnad": (22.58, 47.48),
        // "Partea a doua": up through the Szekler lands and the north of Transylvania.
        "Făgăraș": (24.97, 45.84), "Sfântu Gheorghe": (25.79, 45.87), "Miercurea Ciuc": (25.80, 46.36),
        "Odorheiu Secuiesc": (25.29, 46.30), "Gheorgheni": (25.59, 46.72), "Toplița": (25.35, 46.93),
        "Reghin": (24.71, 46.78), "Năsăud": (24.41, 47.28), "Dej": (23.87, 47.14), "Gherla": (23.91, 47.03),
        // A spa town for the holiday unit.
        "Băile Herculane": (22.41, 44.88),
    ]

    private static let lonMin = 20.1, lonMax = 29.85, latMin = 43.5, latMax = 48.4
    /// Width / height of the map so that distances look right at Romania's latitude.
    static let aspect: CGFloat = CGFloat((lonMax - lonMin) * cos(46.0 * .pi / 180) / (latMax - latMin))

    /// Projects (longitude, latitude) into `rect`.
    static func point(_ lonLat: (Double, Double), in rect: CGRect) -> CGPoint {
        let x = (lonLat.0 - lonMin) / (lonMax - lonMin)
        let y = 1 - (lonLat.1 - latMin) / (latMax - latMin)
        return CGPoint(x: rect.minX + CGFloat(x) * rect.width, y: rect.minY + CGFloat(y) * rect.height)
    }

    static func point(forStamp stamp: String, in rect: CGRect) -> CGPoint? {
        places[stamp].map { point($0, in: rect) }
    }

    static func path(_ coords: [(Double, Double)], in rect: CGRect, closed: Bool) -> Path {
        var p = Path()
        for (i, c) in coords.enumerated() {
            let pt = point(c, in: rect)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        if closed { p.closeSubpath() }
        return p
    }
}

/// Outline of Romania.
struct RomaniaShape: Shape {
    func path(in rect: CGRect) -> Path {
        RomaniaGeo.path(RomaniaGeo.outline, in: rect, closed: true)
    }
}

// MARK: - Ink stamp verdicts

/// A rubber-stamp word slammed onto the page ("CORECT"), used for answer verdicts and milestones.
struct InkStamp: View {
    var text: String
    var accent: Accent
    var size: CGFloat = 20
    var tilt: Double = -8

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: .heavy, design: .serif))
            .tracking(size * 0.12)
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(accent.ink)
            .padding(.horizontal, size * 0.6)
            .padding(.vertical, size * 0.28)
            .overlay(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous).strokeBorder(accent.ink, lineWidth: max(2, size * 0.13)))
            .padding(size * 0.14)
            .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).strokeBorder(accent.ink.opacity(0.55), lineWidth: 1))
            .rotationEffect(.degrees(tilt))
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityLabel(text)
    }
}

/// Makes a view land like a stamp: it drops from above the page, thumps, and the ink settles.
struct StampIn: ViewModifier {
    var delay: Double = 0
    @State private var landed = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(landed ? 1 : 1.9)
            .opacity(landed ? 1 : 0)
            .blur(radius: landed ? 0 : 3)
            .onAppear {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.56).delay(delay)) { landed = true }
            }
    }
}

extension View {
    func stampIn(delay: Double = 0) -> some View { modifier(StampIn(delay: delay)) }
}

// MARK: - Page turn

/// Turning a passport page: the outgoing page swings away around its spine, the next one swings in.
struct PageTurn: ViewModifier {
    var angle: Double
    var leading: Bool

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), anchor: leading ? .leading : .trailing, perspective: 0.45)
            .opacity(abs(angle) > 60 ? 0 : 1 - abs(angle) / 110)
    }
}

extension AnyTransition {
    /// The next page arrives from the trailing edge and the old one folds away at the leading edge.
    static var pageTurn: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: PageTurn(angle: 38, leading: false), identity: PageTurn(angle: 0, leading: false)),
            removal: .modifier(active: PageTurn(angle: -52, leading: true), identity: PageTurn(angle: 0, leading: true)))
    }
}
