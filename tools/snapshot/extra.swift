import AppKit
import SwiftUI

/// App icon artwork: the mascot on Romanian blue with a tricolour ribbon.
struct AppIconArt: View {
    var body: some View {
        ZStack {
            // The passport cover: burgundy with a gold guilloche medallion, Râsu looking out of it.
            LinearGradient(colors: [Color(hex: 0x8A2233), Color(hex: 0x5A1220)], startPoint: .top, endPoint: .bottom)
            Rosette(petals: 20, depth: 0.14, strands: 3)
                .stroke(Color(hex: 0xF0D58A), lineWidth: 3)
                .frame(width: 452, height: 452)
            Circle().fill(Color(hex: 0x4A0E19)).frame(width: 372, height: 372)
            Circle().strokeBorder(Color(hex: 0xF0D58A), lineWidth: 5).frame(width: 372, height: 372)
            StaticMascot(size: 300).offset(y: 8)
        }
        .frame(width: 512, height: 512)
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// The mascot without its idle animation offsets, for still artwork.
struct StaticMascot: View {
    var size: CGFloat
    var body: some View { Mascot(mood: .happy, size: size) }
}

/// Screens written by the feature agents. Kept in a separate file so the core shots still build
/// while those screens are in flux.
@MainActor
func extraShots(fresh: AppState, mid: AppState, midEn: AppState, far: AppState) {
    render("icon", state: mid, size: CGSize(width: 512, height: 512), settle: 0.2) { AppIconArt() }
    // Every pictogram must exist on this OS.
    let missing = Glyphs.allSymbols.filter { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil }
    print("missing SF Symbols: \(missing)")
    for dark in [false, true] {
        render(dark ? "00-kit-dark" : "00-kit", state: mid, dark: dark, size: CGSize(width: 393, height: 1150)) { DesignKitSheet() }
    }
    render("90-tutor-start-he", state: mid) { TutorView() }
    render("91-tutor-start-en", state: midEn) { TutorView() }
    let r1 = Router(); r1.tutorRequest = .interview
    render("92-tutor-interview-he", state: mid, router: r1, settle: 4.0) { TutorView() }
    let r2 = Router(); r2.tutorRequest = .weakSpots
    render("93-tutor-weak-en", state: midEn, router: r2, settle: 4.0) { TutorView() }
    let r3 = Router(); r3.tutorRequest = .explain(unitId: "p1-03")
    render("94-tutor-explain-he", state: mid, router: r3, settle: 5.0) { TutorView() }
    let r4 = Router(); r4.tutorRequest = .interview
    render("95-tutor-interview-dark", state: far, router: r4, dark: true, settle: 4.0) { TutorView() }
    // Graded exchanges: a short (wrong) answer, then the model answer (correct), then the next question.
    func gradedInterview(_ lang: AppLang) -> TutorEngine {
        let e = TutorEngine(state: makeState(lang: lang, lessons: 24), seed: 5, instant: true)
        e.start(.interview)
        let asked = e.messages.last(where: { $0.official })?.ro
        let model = content.exerciseIndex.values.first(where: { $0.ro == asked })?.model ?? "Sunt din Israel."
        e.send("da")
        e.send(model)
        return e
    }
    let chatTall = CGSize(width: 393, height: 1500)
    render("96-tutor-graded-he", state: mid, size: chatTall, settle: 1.5) { TutorView(engine: gradedInterview(.he)) }
    render("97-tutor-graded-en", state: midEn, size: chatTall, settle: 1.5) { TutorView(engine: gradedInterview(.en)) }
    render("98-tutor-graded-dark", state: mid, dark: true, size: chatTall, settle: 1.5) { TutorView(engine: gradedInterview(.he)) }
    func roundSummary(_ lang: AppLang) -> TutorEngine {
        let e = TutorEngine(state: makeState(lang: lang, lessons: 24), seed: 2, instant: true)
        e.start(.weakSpots)
        if let option = e.quickReplies.first(where: { $0.style == .answer }) { e.tap(option) } else { e.send("da") }
        e.finish()
        return e
    }
    render("99a-tutor-summary-he", state: mid, size: chatTall, settle: 1.5) { TutorView(engine: roundSummary(.he)) }
    render("99b-tutor-summary-dark", state: mid, dark: true, size: chatTall, settle: 1.5) { TutorView(engine: roundSummary(.he)) }
    func explainTable(_ lang: AppLang) -> TutorEngine {
        let e = TutorEngine(state: makeState(lang: lang, lessons: 24), seed: 4, instant: true)
        e.start(.explain(unitId: "p1-01"))
        return e
    }
    render("99c-tutor-page-en", state: midEn, size: chatTall, settle: 1.5) { TutorView(engine: explainTable(.en)) }
    render("99d-tutor-page-he", state: mid, size: chatTall, settle: 1.5) { TutorView(engine: explainTable(.he)) }
    let tall = CGSize(width: 393, height: 2600)
    render("70-progress-he", state: mid, size: tall) { ProgressTabView() }
    render("71-progress-en", state: midEn, size: tall) { ProgressTabView() }
    render("72-progress-fresh-he", state: fresh, size: tall) { ProgressTabView() }
    render("73-progress-dark", state: far, dark: true, size: tall) { ProgressTabView() }
    render("74-progress-top-he", state: far) { ProgressTabView() }
    render("75-passport-he", state: far, size: CGSize(width: 393, height: 1700)) { NavigationStack { PassportView() } }
    let teacherHe = makeState(lang: .he, lessons: 12, name: "Melinda", teacher: true)
    for r in StudentReport.samples(content: content) { teacherHe.reports.append(r) }
    let teacherEn = makeState(lang: .en, lessons: 12, name: "Melinda", teacher: true)
    for r in StudentReport.samples(content: content) { teacherEn.reports.append(r) }
    render("80-teacher-he", state: teacherHe, size: tall) { NavigationStack { TeacherView() } }
    render("81-teacher-en", state: teacherEn, size: tall) { NavigationStack { TeacherView() } }
    render("82-teacher-empty-he", state: mid) { NavigationStack { TeacherView() } }
    render("83-teacher-top-he", state: teacherHe) { NavigationStack { TeacherView() } }
    // Insights / teacher sub-screens and full-length pages.
    let full = CGSize(width: 393, height: 6400)
    render("76-progress-full-he", state: mid, size: full) { ProgressTabView() }
    render("76b-progress-full-dark", state: far, dark: true, size: full) { ProgressTabView() }
    render("77-area-detail-he", state: mid, size: CGSize(width: 393, height: 1500)) { NavigationStack { AreaDetailView(area: .vocab) } }
    render("78-passport-dark", state: far, dark: true, size: CGSize(width: 393, height: 1700)) { NavigationStack { PassportView() } }
    render("85-teacher-full-he", state: teacherHe, size: CGSize(width: 393, height: 5600)) { NavigationStack { TeacherView() } }
    render("86-teacher-full-dark", state: teacherEn, dark: true, size: CGSize(width: 393, height: 5600)) { NavigationStack { TeacherView() } }
    if let first = teacherHe.reports.first {
        render("87-student-he", state: teacherHe, size: CGSize(width: 393, height: 3600)) { NavigationStack { StudentDetailView(studentId: first.studentId) } }
    }
    render("50-practice-he", state: mid) { PracticeView() }
    render("51-practice-en", state: midEn) { PracticeView() }
    render("52-practice-fresh-he", state: fresh) { PracticeView() }
    render("53-practice-dark", state: far, dark: true) { PracticeView() }
    render("54-practice-tall-en", state: midEn, size: CGSize(width: 393, height: 1700)) { PracticeView() }
    render("55-practice-tall-dark", state: far, dark: true, size: CGSize(width: 393, height: 1700)) { PracticeView() }
    let newbie = AppState(content: content, persist: false, progress: { var p = Progress(); p.profile.lang = .he; p.profile.soundOn = false; return p }())
    render("60-onboarding-he", state: newbie) { OnboardingView(onDone: {}) }
    let newbieEn = AppState(content: content, persist: false, progress: { var p = Progress(); p.profile.lang = .en; p.profile.soundOn = false; return p }())
    render("61-onboarding-en", state: newbieEn) { OnboardingView(onDone: {}) }
    render("62-onboarding-dark", state: newbie, dark: true) { OnboardingView(onDone: {}) }
    let named = AppState(content: content, persist: false, progress: { var p = Progress(); p.profile.lang = .he; p.profile.name = "Noa"; p.profile.soundOn = false; return p }())
    render("63a-onboarding-holder-he", state: named) { OnboardingView(onDone: {}, startStep: 1) }
    render("63b-onboarding-how-he", state: named) { OnboardingView(onDone: {}, startStep: 2) }
    render("63c-onboarding-goal-he", state: named) { OnboardingView(onDone: {}, startStep: 3) }
    let namedEn = AppState(content: content, persist: false, progress: { var p = Progress(); p.profile.lang = .en; p.profile.name = "Noa"; p.profile.soundOn = false; return p }())
    render("64a-onboarding-holder-en", state: namedEn) { OnboardingView(onDone: {}, startStep: 1) }
    render("64b-onboarding-how-dark", state: named, dark: true) { OnboardingView(onDone: {}, startStep: 2) }
    render("64c-onboarding-goal-dark", state: namedEn, dark: true) { OnboardingView(onDone: {}, startStep: 3) }
    render("65-settings-he", state: mid, size: CGSize(width: 393, height: 1500)) { SettingsView() }
    render("66-settings-en", state: midEn, size: CGSize(width: 393, height: 1500)) { SettingsView() }
    render("67-settings-dark-full", state: far, dark: true, size: CGSize(width: 393, height: 2900)) { SettingsView() }
}

/// One sheet with the building blocks of the identity, for reviewing them side by side.
struct DesignKitSheet: View {
    @Environment(AppState.self) private var state
    var body: some View {
        let units = state.content.course.allUnits
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SectionTitle(text: "Pașaport")
                HStack(spacing: 10) {
                    StampView(unit: units[0], accent: Theme.blue, size: 110)
                    StampView(unit: units[20], accent: Theme.purple, size: 110)
                    StampView(unit: units[41], accent: Theme.burgundy, earned: false, size: 110)
                }
                HStack(spacing: 8) {
                    StampView(unit: units[3], accent: Theme.green, size: 64)
                    StampView(unit: units[40], accent: Theme.burgundy, size: 64)
                    StampView(unit: units[5], accent: Theme.blue, earned: false, size: 64)
                    InkStamp(text: "CORECT", accent: Theme.green)
                    InkStamp(text: "ÎNCĂ O DATĂ", accent: Theme.red, size: 13, tilt: 5)
                }
                StitchBand()
                HStack(spacing: 8) {
                    SealAvatar(name: "Noa", key: "burgundy")
                    SealAvatar(name: "דן", key: "blue")
                    SealAvatar(name: "Maya", key: "green")
                    StatPill(icon: "🔥", value: "12", accent: Theme.orange, caption: "ימים ברצף")
                    StatPill(icon: "🛂", value: "7/52", accent: Theme.blue, caption: "חותמות")
                }
                HStack(spacing: 8) {
                    ForEach(["👋", "🔢", "🏔️", "⚖️", "🎻", "🩺", "🚌", "🧠"], id: \.self) { e in GlyphTile(icon: e, accent: Theme.blue, size: 38) }
                }
                HStack(spacing: 8) {
                    Chip(text: "דורש חיזוק", accent: Theme.red)
                    Chip(text: "חזק", accent: Theme.green, icon: "💪")
                    Chip(text: "12 להיום", accent: Theme.orange, icon: "🎯")
                }
                Text("Bună ziua! Cum vă numiți?").font(.fun(22, .bold)).foregroundStyle(Theme.text).romanian()
                Text("ענו על שאלת המראיין").font(.fun(20, .bold)).foregroundStyle(Theme.text)
                BigButton(title: "בדיקה", accent: Theme.green) {}
                HStack(spacing: 10) {
                    BigButton(title: "המשך", accent: Theme.burgundy) {}
                    BigButton(title: "רמז", accent: Theme.blue, filled: false) {}
                }
                FunProgressBar(value: 0.45, accent: Theme.green)
                VStack(alignment: .leading, spacing: 6) {
                    Text("כרטיס").font(.fun(16, .bold)).foregroundStyle(Theme.text)
                    Perforation()
                    Text("Sunt din Israel.").font(.fun(18, .semibold)).foregroundStyle(Theme.text).romanian()
                }
                .card()
                ZStack {
                    RomaniaShape().fill(Theme.card)
                    RomaniaShape().stroke(Theme.lineStrong, lineWidth: 1.5)
                }
                .aspectRatio(RomaniaGeo.aspect, contentMode: .fit)
            }
            .padding(18)
        }
        .screenBackground()
    }
}
