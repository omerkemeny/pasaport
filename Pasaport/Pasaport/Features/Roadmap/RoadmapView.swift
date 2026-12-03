import SwiftUI

/// Home: the route across Romania. Each unit is a city; finishing it inks that city's stamp.
/// The page reads top to bottom like a travel document: holder, where to continue, the map, the itinerary.
struct RoadmapView: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var sectionId: String?
    @State private var openUnit: CourseUnit?
    @State private var showSettings = false
    @Namespace private var sectionMarker

    private var sections: [CourseSection] { state.content.course.sections }

    private var section: CourseSection? {
        sections.first { $0.id == sectionId } ?? defaultSection
    }

    /// The section of the lesson the learner should do next.
    private var defaultSection: CourseSection? {
        if let lesson = state.continueLesson, let unit = state.content.unitOfLesson[lesson.id],
           let s = state.content.sectionOfUnit[unit.id] { return s }
        return sections.first
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    holder
                    continueCover
                    questionSlip
                    if let section {
                        VStack(alignment: .leading, spacing: 14) {
                            sectionIndex
                            RouteMap(section: section, accent: Theme.accent(named: section.color)) { unit in
                                openUnit = unit
                                Haptics.tap()
                            }
                            .id("map-" + section.id)
                            .transition(reduceMotion ? .opacity : .pageTurn)
                            Itinerary(section: section, accent: Theme.accent(named: section.color)) { unit in
                                openUnit = unit
                                Haptics.tap()
                            }
                            .id("list-" + section.id)
                            .transition(.opacity)
                        }
                    } else {
                        MascotSays(text: state.t("לא נמצא תוכן לימודי.", "No course content found."), mood: .sad)
                    }
                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
            }
            .screenBackground()
            .onChange(of: sectionId) { _, _ in
                // Bring the map of the newly chosen section into view.
                withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo("section-index", anchor: .top) }
            }
        }
        .sheet(item: $openUnit) { unit in
            UnitSheet(unit: unit)
                .environment(state)
                .environment(router)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environment(state)
        }
    }

    // MARK: Holder (who is travelling, and how far along)

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: return "Bună dimineața"
        case 12..<18: return "Bună ziua"
        default: return "Bună seara"
        }
    }

    private var holder: some View {
        let goal = max(state.profile.dailyGoal, 1)
        let today = state.progress.todayXP
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Button { showSettings = true } label: {
                    SealAvatar(name: state.profile.name, key: state.profile.avatar, size: 48)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.t("הגדרות", "Settings"))

                VStack(alignment: .leading, spacing: 1) {
                    Text(greeting)
                        .font(.print(15, .medium))
                        .italic()
                        .foregroundStyle(Theme.textSoft)
                        .environment(\.layoutDirection, .leftToRight)
                    Text(state.profile.name.isEmpty ? "Pașaport" : state.profile.name)
                        .font(.fun(24, .bold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Theme.textSoft)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.t("הגדרות", "Settings"))
            }

            // One strip of data fields, ruled like the holder page of a passport.
            HStack(alignment: .top, spacing: 0) {
                field(state.t("ימים ברצף", "Day streak"), "\(state.progress.streak())", "flame.fill", Theme.orange)
                rule
                field(state.t("יעד יומי", "Today's goal"), "\(min(today, 999))/\(goal)", today >= goal ? "checkmark.circle.fill" : "target", today >= goal ? Theme.green : Theme.gold)
                rule
                field(state.t("חותמות", "Stamps"), "\(state.stampsEarned.count)/\(state.content.course.allUnits.count)", "checkmark.seal.fill", Theme.blue)
            }
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(state.t("הדרך לדרכון", "Road to the passport"))
                        .font(.fun(13, .semibold))
                        .foregroundStyle(Theme.textSoft)
                    Spacer()
                    Text(state.t("\(state.lessonsDone) מתוך \(state.content.totalLessons) שיעורים", "\(state.lessonsDone) of \(state.content.totalLessons) lessons"))
                        .font(.fun(13, .semibold))
                        .foregroundStyle(Theme.textSoft)
                        .monospacedDigit()
                }
                FunProgressBar(value: state.courseProgress, accent: Theme.burgundy, height: 8)
            }
        }
    }

    private var rule: some View {
        Rectangle().fill(Theme.line).frame(width: 1, height: 38)
    }

    private func field(_ caption: String, _ value: String, _ symbol: String, _ accent: Accent) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption)
                .font(.fun(11, .medium))
                .foregroundStyle(Theme.textSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accent.main)
                Text(value)
                    .font(.fun(19, .bold))
                    .foregroundStyle(Theme.text)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .accessibilityElement(children: .combine)
    }

    // MARK: Continue (the passport cover)

    @ViewBuilder
    private var continueCover: some View {
        if let lesson = state.continueLesson, let unit = state.content.unitOfLesson[lesson.id] {
            let n = (unit.lessons.firstIndex(of: lesson) ?? 0) + 1
            let saved = state.resumePoint(forLesson: lesson.id)
            Button {
                router.start(SessionBuilder.lesson(lesson))
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        Rosette(petals: 14, depth: 0.22, strands: 3)
                            .stroke(Theme.passport.onMain.opacity(0.75), lineWidth: 0.8)
                        IconGlyph(unit.icon, size: 22, weight: .semibold)
                    }
                    .frame(width: 62, height: 62)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(saved != nil ? state.t("ממשיכים מאיפה שעצרתם", "Pick up where you left off")
                             : state.lessonsDone == 0 ? state.t("מתחילים כאן", "Start here") : state.t("ממשיכים מכאן", "Continue here"))
                            .font(.fun(13, .semibold))
                            .opacity(0.85)
                        Text(unit.titleRo)
                            .font(.print(23, .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .environment(\.layoutDirection, .leftToRight)
                        Text(saved.map { state.t("שיעור \(n) · שאלה \($0.question) מתוך \($0.of)", "Lesson \(n) · question \($0.question) of \($0.of)") }
                             ?? state.t("שיעור \(n): \(lesson.title.he)", "Lesson \(n): \(lesson.title.en)"))
                            .font(.fun(14, .medium))
                            .monospacedDigit()
                            .opacity(0.9)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.forward")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.passport.main)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Theme.passport.onMain))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(accent: Theme.passport, radius: 16))
        } else if state.content.totalLessons > 0 {
            HStack(spacing: 14) {
                Mascot(mood: .cheer, size: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(state.t("כל המסלול הושלם", "The whole route is complete"))
                        .font(.fun(18, .bold)).foregroundStyle(Theme.text)
                    Text(state.t("ממשיכים לתרגל כדי לשמור על הכושר.", "Keep practicing to stay sharp."))
                        .font(.fun(14, .medium)).foregroundStyle(Theme.textSoft)
                }
                Spacer(minLength: 0)
            }
            .card()
        }
    }

    // MARK: Interview question of the day

    /// One interview question per calendar day: a 30-second habit that keeps the real goal in view.
    private var dailyQuestion: Exercise? {
        let open = state.content.course.sections.flatMap { $0.units }.flatMap(\.lessons).flatMap(\.exercises)
            .filter { $0.type == .speak && state.content.area(ofSkill: $0.skill) == .interview }
        guard !open.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        return open[day % open.count]
    }

    @ViewBuilder
    private var questionSlip: some View {
        if let ex = dailyQuestion {
            let done = (state.progress.items[ex.id]?.lastSeen).map { Calendar.current.isDateInToday($0) } ?? false
            Button {
                router.start(SessionPlan(kind: .practice, title: LText(he: "שאלת הראיון של היום", en: "Interview question of the day"), exercises: [ex]))
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(state.t("שאלת הראיון של היום", "Today's interview question"))
                            .font(.fun(13, .semibold))
                            .foregroundStyle(Theme.burgundy.ink)
                        Spacer(minLength: 8)
                        if done {
                            InkStamp(text: "FĂCUT", accent: Theme.green, size: 10, tilt: -5)
                        } else {
                            Image(systemName: "mic")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.burgundy.ink)
                        }
                    }
                    Perforation()
                    Text(ex.ro ?? "")
                        .font(.print(19, .semibold))
                        .foregroundStyle(Theme.text)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .environment(\.layoutDirection, .leftToRight)
                }
                .card(padding: 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(SquishStyle())
        }
    }

    // MARK: Section index

    private var sectionIndex: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .bottom, spacing: 22) {
                ForEach(sections) { s in
                    let selected = s.id == section?.id
                    let accent = Theme.accent(named: s.color)
                    Button {
                        guard !selected else { return }
                        Haptics.tap()
                        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.85)) { sectionId = s.id }
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(s.titleRo)
                                .font(.print(selected ? 21 : 18, selected ? .bold : .medium))
                                .foregroundStyle(selected ? Theme.text : Theme.textSoft)
                                .environment(\.layoutDirection, .leftToRight)
                            Text(state.t(s.title) + "  " + "\(Int((state.sectionProgress(s) * 100).rounded()))%")
                                .font(.fun(12, .medium))
                                .foregroundStyle(selected ? accent.ink : Theme.textSoft)
                                .monospacedDigit()
                            ZStack(alignment: .leading) {
                                Color.clear.frame(height: 3)
                                if selected {
                                    Capsule().fill(accent.main).frame(height: 3)
                                        .matchedGeometryEffect(id: "section", in: sectionMarker)
                                }
                            }
                        }
                        .frame(minHeight: 48, alignment: .bottom)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2)
        }
        .id("section-index")
    }
}

// MARK: - The map

/// Where everything on a section's map goes: a projection zoomed onto the section's cities, the stops
/// nudged apart until no two markers touch, and a free slot for each city's name.
struct RouteLayout {
    struct Stop: Identifiable {
        let unit: CourseUnit
        /// 1-based position on the route.
        let number: Int
        var point: CGPoint
        /// Where the city's name goes; nil when there is no free room for it.
        var label: CGRect?
        var id: String { unit.id }
    }

    static let marker: CGFloat = 24
    static let currentMarker: CGFloat = 30

    private(set) var stops: [Stop] = []
    private let scale: CGFloat
    private let offset: CGPoint
    private static let squeeze = cos(46.0 * .pi / 180)

    init(units: [CourseUnit], size: CGSize, currentId: String?) {
        let placed: [(CourseUnit, Int, (Double, Double))] = units.enumerated().compactMap { i, unit in
            RomaniaGeo.places[unit.stamp].map { (unit, i + 1, $0) }
        }
        func flat(_ c: (Double, Double)) -> CGPoint { CGPoint(x: c.0 * RouteLayout.squeeze, y: -c.1) }

        // The whole country fitted to the frame is the widest the map ever gets; a section's cities are
        // then enlarged to fill the frame, up to a limit so a compact section does not turn into a street plan.
        let country = RomaniaGeo.outline.map(flat)
        let countryBox = RouteLayout.box(of: country)
        let wholeCountry = min(size.width / max(countryBox.width, 0.01), size.height / max(countryBox.height, 0.01))
        let cityBox = RouteLayout.box(of: placed.isEmpty ? country : placed.map { flat($0.2) })
        let room = CGSize(width: max(size.width - 96, 40), height: max(size.height - 84, 40))
        let fit = min(room.width / max(cityBox.width, 0.01), room.height / max(cityBox.height, 0.01))
        let s = min(max(fit, wholeCountry), wholeCountry * 3.2)
        scale = s
        offset = CGPoint(x: size.width / 2 - cityBox.midX * s, y: size.height / 2 + 4 - cityBox.midY * s)

        var points = placed.map { CGPoint(x: flat($0.2).x * s + offset.x, y: flat($0.2).y * s + offset.y) }
        RouteLayout.spread(&points, gap: RouteLayout.currentMarker + 2, in: CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 20))
        stops = placed.enumerated().map { i, p in Stop(unit: p.0, number: p.1, point: points[i], label: nil) }
        placeLabels(in: CGRect(origin: .zero, size: size).insetBy(dx: 5, dy: 5), currentId: currentId)
    }

    /// Projects (longitude, latitude) onto the zoomed map.
    func project(_ lonLat: (Double, Double)) -> CGPoint {
        CGPoint(x: CGFloat(lonLat.0 * RouteLayout.squeeze) * scale + offset.x, y: CGFloat(-lonLat.1) * scale + offset.y)
    }

    func path(_ coords: [(Double, Double)], closed: Bool) -> Path {
        var p = Path()
        for (i, c) in coords.enumerated() {
            if i == 0 { p.move(to: project(c)) } else { p.addLine(to: project(c)) }
        }
        if closed { p.closeSubpath() }
        return p
    }

    /// A row of small peaks along `coords`: the map sign for a mountain range, which cannot be mistaken for a road.
    func ridge(_ coords: [(Double, Double)], every step: CGFloat = 16) -> Path {
        var p = Path()
        let points = coords.map(project)
        var next = step / 2
        for (a, b) in zip(points, points.dropFirst()) {
            let length = hypot(b.x - a.x, b.y - a.y)
            while next < length {
                let t = next / length
                let c = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                p.move(to: CGPoint(x: c.x - 4.5, y: c.y + 2.5))
                p.addLine(to: CGPoint(x: c.x, y: c.y - 3))
                p.addLine(to: CGPoint(x: c.x + 4.5, y: c.y + 2.5))
                next += step
            }
            next -= length
        }
        return p
    }

    private static func box(of points: [CGPoint]) -> CGRect {
        guard let first = points.first else { return .zero }
        var r = CGRect(origin: first, size: .zero)
        for p in points.dropFirst() { r = r.union(CGRect(origin: p, size: .zero)) }
        return r
    }

    /// Pushes points apart until every pair is at least `gap` away. Same input, same result.
    private static func spread(_ points: inout [CGPoint], gap: CGFloat, in bounds: CGRect) {
        guard points.count > 1 else { return }
        for _ in 0..<60 {
            var moved = false
            for i in 0..<points.count {
                for j in (i + 1)..<points.count {
                    var dx = points[j].x - points[i].x, dy = points[j].y - points[i].y
                    var d = (dx * dx + dy * dy).squareRoot()
                    if d >= gap { continue }
                    if d < 0.01 {
                        // Two cities on the same spot: part them along a direction that depends only on their order.
                        let angle = CGFloat(i * 7 + j) * 0.9
                        dx = cos(angle); dy = sin(angle); d = 1
                    }
                    let push = (gap - d) / 2 + 0.25
                    points[i].x -= dx / d * push; points[i].y -= dy / d * push
                    points[j].x += dx / d * push; points[j].y += dy / d * push
                    moved = true
                }
            }
            for i in points.indices {
                points[i].x = min(max(points[i].x, bounds.minX), bounds.maxX)
                points[i].y = min(max(points[i].y, bounds.minY), bounds.maxY)
            }
            if !moved { break }
        }
    }

    /// Estimated size of a city name on the map (10.5 pt serif); the next stop's name sits in a larger filled tag.
    static func labelSize(_ name: String, current: Bool) -> CGSize {
        current ? CGSize(width: CGFloat(name.count) * 6.6 + 16, height: 21)
                : CGSize(width: CGFloat(name.count) * 5.2 + 7, height: 15)
    }

    /// Gives each stop the slot around its marker that collides least with markers, other names and the
    /// route line. The next stop chooses first. A name with no reasonably free slot is left out.
    private mutating func placeLabels(in bounds: CGRect, currentId: String?) {
        let markers = stops.map { s -> CGRect in
            let d = (s.unit.id == currentId ? RouteLayout.currentMarker : RouteLayout.marker) + 2
            return CGRect(x: s.point.x - d / 2, y: s.point.y - d / 2, width: d, height: d)
        }
        // Points along the route line, so a name avoids sitting on it.
        var routeDots: [CGPoint] = []
        for (a, b) in zip(stops, stops.dropFirst()) {
            let length = hypot(b.point.x - a.point.x, b.point.y - a.point.y)
            let steps = max(Int(length / 5), 1)
            for k in 0...steps {
                let t = CGFloat(k) / CGFloat(steps)
                routeDots.append(CGPoint(x: a.point.x + (b.point.x - a.point.x) * t, y: a.point.y + (b.point.y - a.point.y) * t))
            }
        }
        var taken: [CGRect] = []
        let order = stops.indices.sorted { a, b in
            (stops[a].unit.id == currentId ? 0 : 1, a) < (stops[b].unit.id == currentId ? 0 : 1, b)
        }
        for i in order {
            let isCurrent = stops[i].unit.id == currentId
            let size = RouteLayout.labelSize(stops[i].unit.stamp, current: isCurrent)
            let p = stops[i].point
            let r = (isCurrent ? RouteLayout.currentMarker : RouteLayout.marker) / 2
            let w = size.width / 2, h = size.height / 2
            // Below and above first: a name centred on its marker reads most clearly.
            let centres: [CGPoint] = [
                CGPoint(x: p.x, y: p.y + r + h + 2), CGPoint(x: p.x, y: p.y - r - h - 2),
                CGPoint(x: p.x + r + w + 3, y: p.y), CGPoint(x: p.x - r - w - 3, y: p.y),
                CGPoint(x: p.x + r * 0.6 + w, y: p.y + r * 0.8 + h), CGPoint(x: p.x - r * 0.6 - w, y: p.y + r * 0.8 + h),
                CGPoint(x: p.x + r * 0.6 + w, y: p.y - r * 0.8 - h), CGPoint(x: p.x - r * 0.6 - w, y: p.y - r * 0.8 - h),
                // A crowded corner of the map: a name tucked under or over the marker's shoulder
                // still reads as belonging to it, and is better than no name at all.
                CGPoint(x: p.x + r + w * 0.5, y: p.y + r + h), CGPoint(x: p.x - r - w * 0.5, y: p.y + r + h),
                CGPoint(x: p.x + r + w * 0.5, y: p.y - r - h), CGPoint(x: p.x - r - w * 0.5, y: p.y - r - h),
            ]
            var best: (rect: CGRect, cost: CGFloat, clash: CGFloat)?
            for (k, c) in centres.enumerated() {
                var rect = CGRect(x: c.x - w, y: c.y - h, width: size.width, height: size.height)
                // Slide back inside the map rather than giving the slot up.
                rect.origin.x = min(max(rect.minX, bounds.minX), bounds.maxX - rect.width)
                rect.origin.y = min(max(rect.minY, bounds.minY), bounds.maxY - rect.height)
                var clash: CGFloat = 0
                for m in markers { clash += RouteLayout.area(rect.intersection(m)) }
                for t in taken { clash += RouteLayout.area(rect.intersection(t.insetBy(dx: -2, dy: -1))) }
                let onRoute = CGFloat(routeDots.filter { rect.contains($0) }.count)
                let cost = clash + onRoute * 9 + CGFloat(k) * 4
                if best == nil || cost < best!.cost { best = (rect, cost, clash) }
            }
            if let best, isCurrent || best.clash < size.width * size.height * 0.22 {
                stops[i].label = best.rect
                taken.append(best.rect)
            }
        }
    }

    private static func area(_ r: CGRect) -> CGFloat { r.isNull ? 0 : r.width * r.height }
}

/// The section's route on a map of its part of Romania. Stops are numbered in the order they are
/// studied; the line is solid as far as the learner has come and dashed from there on.
struct RouteMap: View {
    @Environment(AppState.self) private var state
    let section: CourseSection
    let accent: Accent
    var onTap: (CourseUnit) -> Void

    @State private var pulse = false

    private var current: CourseUnit? { section.units.first { !state.isUnitDone($0) } }
    private var doneCount: Int { section.units.filter { state.isUnitDone($0) }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                let layout = RouteLayout(units: section.units, size: geo.size, currentId: current?.id)
                ZStack {
                    // Abroad and the sea are the darker paper; the country is the page itself.
                    Theme.cardAlt
                    layout.path(RomaniaGeo.outline, closed: true).fill(Theme.card)
                    // Terrain stays in the background: the Carpathians as a row of peaks, the Danube as a hairline.
                    layout.ridge(RomaniaGeo.carpathians)
                        .stroke(Theme.lineStrong.opacity(0.8), style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
                    layout.path(RomaniaGeo.danube, closed: false)
                        .stroke(Theme.blue.main.opacity(0.28), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                    layout.path(RomaniaGeo.outline, closed: true).stroke(Theme.lineStrong, lineWidth: 1.2)

                    // Cities of the other sections that are already stamped: faint dots, so the whole country fills in over time.
                    ForEach(otherEarned, id: \.id) { unit in
                        if let place = RomaniaGeo.places[unit.stamp] {
                            Circle().fill(Theme.textSoft.opacity(0.3)).frame(width: 4, height: 4).position(layout.project(place))
                        }
                    }

                    // The road still ahead, then the road already travelled on top of it.
                    route(layout.stops, travelled: false)
                        .stroke(Theme.lineStrong, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round, dash: [2, 5]))
                    route(layout.stops, travelled: true)
                        .stroke(accent.main, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

                    ForEach(layout.stops) { stop in
                        if let rect = stop.label {
                            cityLabel(stop).position(x: rect.midX, y: rect.midY).allowsHitTesting(false)
                        }
                    }
                    ForEach(layout.stops) { stop in
                        marker(stop).position(stop.point)
                    }
                }
            }
            .aspectRatio(1.18, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            // The map itself is always west-left, east-right.
            .environment(\.layoutDirection, .leftToRight)

            HStack(spacing: 12) {
                legend(.done, state.t("הושלם", "Done"))
                legend(.next, state.t("התחנה הבאה", "Next stop"))
                legend(.ahead, state.t("בהמשך", "Later"))
                Spacer(minLength: 0)
                Text(state.t("\(doneCount) מתוך \(section.units.count)", "\(doneCount) of \(section.units.count)"))
                    .font(.fun(12, .semibold))
                    .foregroundStyle(accent.ink)
                    .monospacedDigit()
            }
            Text(state.t("המספרים הם סדר הלימוד. הקישו על עיר כדי לפתוח אותה.",
                         "The numbers are the study order. Tap a city to open it."))
                .font(.fun(12, .medium))
                .foregroundStyle(Theme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) { pulse = true }
        }
    }

    private var otherEarned: [CourseUnit] {
        let mine = Set(section.units.map(\.id))
        return state.stampsEarned.filter { !mine.contains($0.id) }
    }

    /// The line through the stops: the part up to the next stop (`travelled`) or the part from it onward.
    private func route(_ stops: [RouteLayout.Stop], travelled: Bool) -> Path {
        let reached = stops.firstIndex { !state.isUnitDone($0.unit) } ?? (stops.count - 1)
        let part = travelled ? Array(stops.prefix(reached + 1)) : Array(stops.dropFirst(reached))
        var path = Path()
        for (i, stop) in part.enumerated() {
            if i == 0 { path.move(to: stop.point) } else { path.addLine(to: stop.point) }
        }
        return path
    }

    private enum StopState { case done, next, ahead }

    private func stopState(_ unit: CourseUnit) -> StopState {
        if state.isUnitDone(unit) { return .done }
        return unit.id == current?.id ? .next : .ahead
    }

    @ViewBuilder
    private func marker(_ stop: RouteLayout.Stop) -> some View {
        let kind = stopState(stop.unit)
        let size = kind == .next ? RouteLayout.currentMarker : RouteLayout.marker
        Button { onTap(stop.unit) } label: {
            ZStack {
                if kind == .next {
                    Circle().stroke(accent.main.opacity(0.55), lineWidth: 2)
                        .frame(width: size + 6, height: size + 6)
                        .scaleEffect(pulse ? 1.45 : 0.85)
                        .opacity(pulse ? 0 : 1)
                }
                disc(kind, number: stop.number, size: size)
            }
            .frame(width: 38, height: 38)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .zIndex(kind == .next ? 1 : 0)
        .accessibilityLabel("\(stop.number). \(stop.unit.stamp), \(state.t(stop.unit.title))")
    }

    /// The numbered disc of a stop: inked when done, inked and larger for the next stop, blank paper when still ahead.
    private func disc(_ kind: StopState, number: Int, size: CGFloat) -> some View {
        ZStack {
            Circle().fill(kind == .ahead ? Theme.card : accent.main)
            Circle().strokeBorder(kind == .ahead ? Theme.lineStrong : accent.shadow, lineWidth: 1.5)
            if kind == .next {
                Circle().strokeBorder(accent.onMain.opacity(0.9), lineWidth: 1.2).padding(3)
            }
            Text("\(number)")
                .font(.fun(size * 0.44, .bold))
                .monospacedDigit()
                .foregroundStyle(kind == .ahead ? Theme.textSoft : accent.onMain)
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder
    private func cityLabel(_ stop: RouteLayout.Stop) -> some View {
        let kind = stopState(stop.unit)
        if kind == .next {
            Text(stop.unit.stamp)
                .font(.print(12, .bold))
                .foregroundStyle(accent.onMain)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(accent.main))
                .fixedSize()
        } else {
            Text(stop.unit.stamp)
                .font(.print(10.5, kind == .done ? .bold : .medium))
                .foregroundStyle(kind == .done ? accent.ink : Theme.textSoft)
                .padding(.horizontal, 3)
                .background(RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Theme.card.opacity(0.82)))
                .fixedSize()
        }
    }

    private func legend(_ kind: StopState, _ text: String) -> some View {
        HStack(spacing: 5) {
            ZStack {
                Circle().fill(kind == .ahead ? Theme.card : accent.main)
                Circle().strokeBorder(kind == .ahead ? Theme.lineStrong : accent.shadow, lineWidth: 1.2)
                if kind == .next { Circle().strokeBorder(accent.onMain.opacity(0.9), lineWidth: 1).padding(2) }
            }
            .frame(width: kind == .next ? 13 : 10, height: kind == .next ? 13 : 10)
            Text(text).font(.fun(12, .medium)).foregroundStyle(Theme.textSoft).lineLimit(1)
        }
    }
}

// MARK: - The itinerary

/// The stops of the section in order, each with its postmark. The next stop is opened up with its action.
struct Itinerary: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    let section: CourseSection
    let accent: Accent
    var onTap: (CourseUnit) -> Void

    private var current: CourseUnit? { section.units.first { !state.isUnitDone($0) } }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(section.units.enumerated()), id: \.element.id) { i, unit in
                stopRow(index: i, unit: unit)
                if i < section.units.count - 1 {
                    Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 86)
                }
            }
        }
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
    }

    @ViewBuilder
    private func stopRow(index: Int, unit: CourseUnit) -> some View {
        let done = state.isUnitDone(unit)
        let unlocked = state.isUnitUnlocked(unit)
        let isCurrent = unit.id == current?.id && unlocked
        let lessonsDone = unit.lessons.filter { state.isLessonDone($0.id) }.count

        VStack(alignment: .leading, spacing: 12) {
            Button { onTap(unit) } label: {
                HStack(spacing: 14) {
                    StampView(unit: unit, accent: accent, earned: done, size: 60)
                    VStack(alignment: .leading, spacing: 3) {
                        // The same number as on the map, so a marker and its row are easy to pair up.
                        Text(state.t("תחנה \(index + 1) · \(unit.stamp)", "Stop \(index + 1) · \(unit.stamp)"))
                            .font(.fun(11, .semibold))
                            .foregroundStyle(unlocked ? accent.ink : Theme.lockedText)
                            .monospacedDigit()
                            .lineLimit(1)
                        Text(unit.titleRo)
                            .font(.print(19, .bold))
                            .foregroundStyle(unlocked ? Theme.text : Theme.lockedText)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .environment(\.layoutDirection, .leftToRight)
                        Text(state.t(unit.title))
                            .font(.fun(14, .medium))
                            .foregroundStyle(unlocked ? Theme.textSoft : Theme.lockedText)
                            .lineLimit(1)
                        // One tick per lesson.
                        HStack(spacing: 4) {
                            ForEach(0..<unit.lessons.count, id: \.self) { l in
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(l < lessonsDone ? accent.main : Theme.line)
                                    .frame(width: 18, height: 3)
                            }
                        }
                        .padding(.top, 2)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: unlocked ? "chevron.forward" : "lock")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(unlocked ? Theme.textSoft : Theme.lockedText)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isCurrent, let next = state.nextLesson(in: unit) {
                let n = (unit.lessons.firstIndex(of: next) ?? 0) + 1
                BigButton(title: state.resumePoint(forLesson: next.id) != nil
                                 ? state.t("להמשיך את שיעור \(n)", "Continue lesson \(n)")
                                 : state.t("להתחיל את שיעור \(n)", "Start lesson \(n)"),
                          accent: accent, icon: "arrow.forward") {
                    router.start(SessionBuilder.lesson(next))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(isCurrent ? accent.soft.opacity(0.5) : Color.clear)
        .id(unit.id)
    }
}

// MARK: - Unit sheet

struct UnitSheet: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let unit: CourseUnit

    @State private var showGuide = false

    private var accent: Accent {
        state.content.sectionOfUnit[unit.id].map { Theme.accent(named: $0.color) } ?? Theme.blue
    }

    var body: some View {
        let unlocked = state.isUnitUnlocked(unit)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 16) {
                    StampView(unit: unit, accent: accent, earned: state.isUnitDone(unit), size: 104)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(unit.titleRo)
                            .font(.print(27, .bold))
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .environment(\.layoutDirection, .leftToRight)
                        Text(state.t(unit.title))
                            .font(.fun(17, .semibold))
                            .foregroundStyle(accent.ink)
                        Text(state.t(unit.subtitle))
                            .font(.fun(14, .medium))
                            .foregroundStyle(Theme.textSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }

                if !unlocked {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.textSoft)
                        Text(state.t("העיר הזאת נפתחת כשמסיימים את הקודמות במסלול. כבר מכירים את החומר שלפניה? עברו מבחן קפיצה קצר והיא תיפתח.",
                                     "This city opens once the earlier stops are done. Already know what comes before it? Pass a short jump test and it opens."))
                            .font(.fun(14, .medium))
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.cardAlt))
                }

                // Lessons, as lines of a ruled page.
                VStack(spacing: 0) {
                    ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { i, lesson in
                        lessonRow(index: i, lesson: lesson)
                        if i < unit.lessons.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
                    }
                }
                .padding(.horizontal, 14)
                .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))

                if unlocked, let next = state.nextLesson(in: unit) {
                    let n = (unit.lessons.firstIndex(of: next) ?? 0) + 1
                    BigButton(title: state.resumePoint(forLesson: next.id) != nil ? state.t("להמשיך את שיעור \(n)", "Continue lesson \(n)")
                                     : state.isUnitDone(unit) ? state.t("לתרגל שוב את שיעור \(n)", "Practice lesson \(n) again")
                                                              : state.t("להתחיל את שיעור \(n)", "Start lesson \(n)"),
                              accent: accent, icon: "arrow.forward") {
                        start(next)
                    }
                }

                // Skip ahead: a short test instead of the lessons, for material the learner already knows.
                if !state.isUnitDone(unit) {
                    let blocking = SessionBuilder.unitsBlocking(unit, state: state)
                    if unlocked {
                        skipCard(title: state.t("כבר מכירים את הנושא?", "Know this already?"),
                                 detail: state.t("10 שאלות בלי רמזים. 80% נכון — והחותמת שלכם, בלי לעבור את השיעורים.",
                                                 "10 questions, no hints. Score 80% and the stamp is yours without the lessons."),
                                 button: state.t("מבחן דילוג", "Skip test")) {
                            start(SessionBuilder.skipTest(units: [unit], state: state))
                        }
                    } else if !blocking.isEmpty {
                        skipCard(title: state.t("לקפוץ ישר לכאן", "Jump straight here"),
                                 detail: state.t("מבחן על \(blocking.count) התחנות שלפני העיר הזאת. 80% נכון — והן מסומנות כמוכרות.",
                                                 "A test on the \(blocking.count) stops before this city. Score 80% and they count as known."),
                                 button: state.t("מבחן קפיצה", "Jump test")) {
                            start(SessionBuilder.skipTest(units: blocking, state: state))
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button { showGuide = true } label: {
                        Label(state.t("הסבר קצר", "Quick guide"), systemImage: "book")
                            .font(.fun(15, .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                    }
                    .buttonStyle(PressableStyle(accent: Theme.blue, radius: 12, filled: false))
                    Button {
                        dismiss()
                        router.openTutor(.explain(unitId: unit.id))
                    } label: {
                        Label(state.t("לשאול את Râsu", "Ask Râsu"), systemImage: "bubble.left.and.text.bubble.right")
                            .font(.fun(15, .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                    }
                    .buttonStyle(PressableStyle(accent: Theme.blue, radius: 12, filled: false))
                }
            }
            .padding(20)
        }
        .screenBackground()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        .sheet(isPresented: $showGuide) {
            GuideSheet(unit: unit).environment(state)
        }
    }

    private func start(_ lesson: Lesson) {
        start(SessionBuilder.lesson(lesson))
    }

    private func start(_ plan: SessionPlan) {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { router.start(plan) }
    }

    /// A ticket-like slip offering the skip-ahead test.
    private func skipCard(title: String, detail: String, button: String, action: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.fun(15, .bold))
                    .foregroundStyle(Theme.text)
                Text(detail)
                    .font(.fun(13, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button {
                Feedback.tap()
                action()
            } label: {
                Label(button, systemImage: "forward.end")
                    .font(.fun(14, .bold))
                    .padding(.horizontal, 14)
                    .frame(height: 44)
            }
            .buttonStyle(PressableStyle(accent: Theme.gold, radius: 12, filled: false))
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.cardAlt))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.gold.main.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        )
    }

    private func lessonRow(index: Int, lesson: Lesson) -> some View {
        let done = state.isLessonDone(lesson.id)
        let unlocked = state.isLessonUnlocked(lesson.id)
        let stars = state.stars(lesson.id)
        return Button {
            guard unlocked else { return }
            start(lesson)
        } label: {
            HStack(spacing: 14) {
                Text("\(index + 1)")
                    .font(.print(20, .bold))
                    .foregroundStyle(done ? accent.ink : (unlocked ? Theme.text : Theme.lockedText))
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.t(lesson.title))
                        .font(.fun(16, .semibold))
                        .foregroundStyle(unlocked ? Theme.text : Theme.lockedText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let saved = state.resumePoint(forLesson: lesson.id) {
                        // Left in the middle: say so, and where it picks up.
                        Text(state.t("באמצע · ממשיכים משאלה \(saved.question) מתוך \(saved.of)", "In progress · continues from question \(saved.question) of \(saved.of)"))
                            .font(.fun(12, .semibold))
                            .foregroundStyle(accent.ink)
                            .monospacedDigit()
                    } else {
                        Text(state.t("\(lesson.exercises.count) תרגילים", "\(lesson.exercises.count) exercises"))
                            .font(.fun(12, .medium))
                            .foregroundStyle(Theme.textSoft)
                    }
                }
                Spacer(minLength: 0)
                if done {
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { s in
                            Image(systemName: s < stars ? "star.fill" : "star")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(s < stars ? Theme.gold.main : Theme.lineStrong)
                        }
                    }
                    .environment(\.layoutDirection, .leftToRight)
                } else {
                    Image(systemName: unlocked ? "chevron.forward" : "lock")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(unlocked ? Theme.textSoft : Theme.lockedText)
                }
            }
            .padding(.vertical, 8)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
    }
}
