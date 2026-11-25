import SwiftUI

/// The learner's passport, opened: the burgundy cover with gold lettering, a map of Romania with every
/// city stamped so far, then one visa page per roadmap section with its postmarks.
struct PassportView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let sections = state.content.course.sections
        ScrollView {
            VStack(spacing: 22) {
                PassportCover()
                if !sections.isEmpty {
                    JourneyMap()
                }
                ForEach(Array(sections.enumerated()), id: \.element.id) { i, section in
                    VisaPage(section: section, pageNumber: i + 1)
                }
                if sections.isEmpty {
                    InsightEmptyState(text: state.t("הדרכון עוד ריק.", "The passport is still empty."))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .screenBackground()
        .navigationTitle(state.t("הדרכון שלי", "My passport"))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

// MARK: - Cover

private struct PassportCover: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let foil = Theme.passport.onMain
        let earned = state.stampsEarned.count
        let total = state.content.course.allUnits.count
        VStack(spacing: 14) {
            Text("ROMÂNIA")
                .font(.system(size: 22, weight: .heavy, design: .serif))
                .tracking(6)
            ZStack {
                Rosette(petals: 20, depth: 0.2, strands: 3)
                    .stroke(foil.opacity(0.85), lineWidth: 0.7)
                Circle()
                    .strokeBorder(foil.opacity(0.7), lineWidth: 1)
                    .padding(22)
                RomaniaShape()
                    .fill(foil)
                    .frame(width: 54, height: 54 / RomaniaGeo.aspect)
            }
            .frame(width: 118, height: 118)
            Text("PAȘAPORT")
                .font(.system(size: 17, weight: .bold, design: .serif))
                .tracking(7)
            Rectangle().fill(foil.opacity(0.4)).frame(width: 120, height: 1)
            Text(state.profile.name.isEmpty ? "—" : state.profile.name)
                .font(.fun(20, .semibold))
                .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
            VStack(spacing: 6) {
                Text(state.t("\(earned) מתוך \(total) חותמות", "\(earned) of \(total) stamps"))
                    .font(.fun(14, .medium))
                    .monospacedDigit()
                    .opacity(0.85)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(foil.opacity(0.18))
                        Capsule().fill(foil)
                            .frame(width: total == 0 || earned == 0 ? 0 : max(4, geo.size.width * Double(earned) / Double(total)))
                    }
                }
                .frame(width: 180, height: 4)
            }
            .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        }
        .foregroundStyle(foil)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 16)
        .background {
            ZStack {
                Theme.passport.main
                // Leather grain: a very faint large guilloche pressed into the cover.
                Rosette(petals: 28, depth: 0.18, strands: 5)
                    .stroke(Color.black.opacity(0.12), lineWidth: 0.6)
                    .frame(width: 520, height: 520)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(foil.opacity(0.4), lineWidth: 1)
                .padding(8)
        )
        .shadow(color: Theme.passport.shadow.opacity(0.4), radius: 0, x: 0, y: 4)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pașaport, \(state.profile.name). \(state.t("\(earned) מתוך \(total) חותמות", "\(earned) of \(total) stamps"))")
    }
}

// MARK: - Map

/// Romania with an inked dot on every city whose stamp was earned; the rest are pin-pricks in the paper.
private struct JourneyMap: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let units = state.content.course.allUnits
        let earnedIds = Set(state.stampsEarned.map(\.id))
        let cities = units.filter { RomaniaGeo.places[$0.stamp] != nil }
        let visited = cities.filter { earnedIds.contains($0.id) }
        let latest = state.stampsEarned.last
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.t("מפת המסע", "Your journey"))
                        .font(.fun(17, .bold))
                        .foregroundStyle(Theme.text)
                    Text(state.t("כל חותמת היא עיר ברומניה", "Every stamp is a city in Romania"))
                        .font(.fun(13, .regular))
                        .foregroundStyle(Theme.textSoft)
                }
                Spacer(minLength: 8)
                PassportField(caption: state.t("ערים", "Cities"), value: "\(visited.count)/\(cities.count)", size: 20)
                    .fixedSize()
            }

            Canvas { ctx, size in
                let rect = CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4)
                let outline = RomaniaGeo.path(RomaniaGeo.outline, in: rect, closed: true)
                ctx.fill(outline, with: .color(Theme.cardAlt))
                ctx.stroke(RomaniaGeo.path(RomaniaGeo.carpathians, in: rect, closed: false),
                           with: .color(Theme.guilloche), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                ctx.stroke(RomaniaGeo.path(RomaniaGeo.danube, in: rect, closed: false),
                           with: .color(Theme.blue.main.opacity(0.45)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                ctx.stroke(outline, with: .color(Theme.lineStrong), lineWidth: 1.2)
                for unit in cities where !earnedIds.contains(unit.id) {
                    guard let p = RomaniaGeo.point(forStamp: unit.stamp, in: rect) else { continue }
                    ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 2.5, y: p.y - 2.5, width: 5, height: 5)), with: .color(Theme.lineStrong), lineWidth: 1)
                }
                for unit in visited {
                    guard let p = RomaniaGeo.point(forStamp: unit.stamp, in: rect) else { continue }
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(Theme.burgundy.main))
                    ctx.stroke(Path(ellipseIn: CGRect(x: p.x - 6.5, y: p.y - 6.5, width: 13, height: 13)), with: .color(Theme.burgundy.main.opacity(0.35)), lineWidth: 1)
                }
                // The most recent stamp is named on the map.
                if let latest, let p = RomaniaGeo.point(forStamp: latest.stamp, in: rect) {
                    let label = ctx.resolve(Text(latest.stamp).font(.print(13, .bold)).foregroundColor(Theme.burgundy.ink))
                    let s = label.measure(in: size)
                    let x = min(max(p.x, s.width / 2 + 2), size.width - s.width / 2 - 2)
                    ctx.draw(label, at: CGPoint(x: x, y: p.y - 15), anchor: .center)
                }
            }
            .aspectRatio(RomaniaGeo.aspect, contentMode: .fit)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement()
            .accessibilityLabel(state.t("מפת רומניה", "Map of Romania"))
            .accessibilityValue(visited.map(\.stamp).joined(separator: ", "))

            HStack(spacing: 16) {
                legendDot(filled: true, text: state.t("נאספה חותמת", "Stamp collected"))
                legendDot(filled: false, text: state.t("עוד לא", "Not yet"))
                Spacer(minLength: 0)
            }
        }
        .card()
    }

    private func legendDot(filled: Bool, text: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(filled ? Theme.burgundy.main : Color.clear)
                .overlay(Circle().strokeBorder(filled ? Theme.burgundy.main : Theme.lineStrong, lineWidth: 1))
                .frame(width: filled ? 8 : 6, height: filled ? 8 : 6)
            Text(text)
                .font(.fun(12, .medium))
                .foregroundStyle(Theme.textSoft)
        }
    }
}

// MARK: - Visa pages

private struct VisaPage: View {
    @Environment(AppState.self) private var state
    var section: CourseSection
    var pageNumber: Int

    var body: some View {
        let accent = Theme.accent(named: section.color)
        let earned = section.units.filter { state.isUnitDone($0) }.count
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                GlyphTile(icon: section.icon, accent: accent, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.t(section.title))
                        .font(.fun(17, .bold))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(section.titleRo)
                        .font(.print(15, .medium))
                        .foregroundStyle(accent.ink)
                        .romanian()
                }
                Spacer(minLength: 8)
                PassportField(caption: state.t("חותמות", "Stamps"), value: "\(earned)/\(section.units.count)", size: 18)
                    .fixedSize()
            }
            .padding(16)

            Hairline(color: accent.main.opacity(0.35))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 18) {
                ForEach(section.units) { unit in
                    let done = state.isUnitDone(unit)
                    VStack(spacing: 6) {
                        StampView(unit: unit, accent: accent, earned: done, size: 88)
                            .offset(jitter(unit))
                        Text(unit.stamp)
                            .font(.print(14, .semibold))
                            .foregroundStyle(done ? Theme.text : Theme.lockedText)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .romanian()
                        Text(state.t(unit.title))
                            .font(.fun(12, .regular))
                            .foregroundStyle(done ? Theme.textSoft : Theme.lockedText)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(done ? state.t("נאספה", "Collected") : state.t("נעולה", "Locked"))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 18)

            HStack(spacing: 10) {
                Hairline(color: accent.main.opacity(0.3)).frame(width: 28)
                Text("\(pageNumber)")
                    .font(.print(13, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSoft)
                Hairline(color: accent.main.opacity(0.3)).frame(width: 28)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 14)
            .accessibilityHidden(true)
        }
        .background {
            ZStack {
                Theme.card
                VisaGuilloche(color: accent.main)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .card(padding: 0)
    }

    /// Small stable offset per stamp so the page looks stamped by hand, not laid out on a grid.
    private func jitter(_ unit: CourseUnit) -> CGSize {
        let h = unit.id.unicodeScalars.reduce(7) { ($0 &* 33 &+ Int($1.value)) & 0xFFFF }
        return CGSize(width: Double(h % 9) - 4, height: Double((h / 9) % 9) - 4)
    }
}

/// The faint woven security print of a visa page, in the section's ink.
private struct VisaGuilloche: View {
    var color: Color

    var body: some View {
        Canvas { ctx, size in
            let band: CGFloat = 64
            let bands = Int(size.height / band) + 2
            for b in 0..<bands {
                let y0 = CGFloat(b) * band - 12
                for l in 0..<4 {
                    var path = Path()
                    let phase = Double(l) * 0.7 + Double(b) * 0.9
                    let amp = 7.0 + Double(l) * 1.4
                    var x: CGFloat = -8
                    var first = true
                    while x <= size.width + 8 {
                        let t = Double(x) / 34.0
                        let y = y0 + CGFloat(sin(t + phase) * amp + sin(t * 0.45 - phase) * 4)
                        if first { path.move(to: CGPoint(x: x, y: y)); first = false } else { path.addLine(to: CGPoint(x: x, y: y)) }
                        x += 5
                    }
                    ctx.stroke(path, with: .color(color.opacity(0.09)), lineWidth: 0.6)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
