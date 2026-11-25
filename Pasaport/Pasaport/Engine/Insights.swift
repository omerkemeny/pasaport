import Foundation

// MARK: - Strength levels

enum StrengthLevel: String, Codable, Comparable {
    case new, weak, ok, strong

    private var rank: Int {
        switch self {
        case .new: return 0
        case .weak: return 1
        case .ok: return 2
        case .strong: return 3
        }
    }
    static func < (a: StrengthLevel, b: StrengthLevel) -> Bool { a.rank < b.rank }

    var title: LText {
        switch self {
        case .new: return LText(he: "מוקדם לדעת", en: "Too early to tell")
        case .weak: return LText(he: "דורש חיזוק", en: "Needs work")
        case .ok: return LText(he: "בדרך הנכונה", en: "Getting there")
        case .strong: return LText(he: "חזק", en: "Strong")
        }
    }

    /// Classifies from attempts + accuracy numbers (shared by local insights and teacher reports).
    static func classify(attempts: Int, mastery: Double, recentAccuracy: Double) -> StrengthLevel {
        if attempts < 3 { return .new }
        if recentAccuracy < 0.65 { return .weak }
        if mastery >= 0.8 && attempts >= 6 { return .strong }
        return .ok
    }
}

struct SkillInsight: Identifiable, Hashable {
    var id: String { skill.id }
    var skill: Skill
    var attempts: Int
    var correct: Int
    var mastery: Double
    var recentAccuracy: Double
    var level: StrengthLevel
    var accuracy: Double { attempts == 0 ? 0 : Double(correct) / Double(attempts) }
}

struct AreaInsight: Identifiable, Hashable {
    var id: String { area.rawValue }
    var area: SkillArea
    var attempts: Int
    var correct: Int
    /// Mean mastery of the skills the learner has practiced in this area (0 when none yet).
    var mastery: Double
    /// Share of the area's skills that were practiced at least once, 0...1.
    var coverage: Double = 0
    /// Mean mastery over ALL skills of the area, untouched ones counting as zero. Feeds interview readiness.
    var overallMastery: Double = 0
    var recentAccuracy: Double
    var level: StrengthLevel
    var skills: [SkillInsight]
    var accuracy: Double { attempts == 0 ? 0 : Double(correct) / Double(attempts) }
}

struct MissedItem: Codable, Identifiable, Hashable {
    var id: String
    /// Short Romanian label of what was missed (the answer or the sentence).
    var label: String
    var skill: String
    var wrong: Int
    var seen: Int
}

// MARK: - Insights

struct Insights {
    var areas: [AreaInsight]
    var modalities: [(modality: Modality, stat: SkillStat)]
    var missed: [MissedItem]
    var readiness: Double

    var strongSkills: [SkillInsight] { areas.flatMap(\.skills).filter { $0.level == .strong }.sorted { $0.mastery > $1.mastery } }
    var weakSkills: [SkillInsight] { areas.flatMap(\.skills).filter { $0.level == .weak }.sorted { $0.recentAccuracy < $1.recentAccuracy } }
    var strongAreas: [AreaInsight] { areas.filter { $0.level == .strong }.sorted { $0.mastery > $1.mastery } }
    var weakAreas: [AreaInsight] { areas.filter { $0.level == .weak }.sorted { $0.recentAccuracy < $1.recentAccuracy } }

    static func recentAccuracy(_ s: SkillStat) -> Double {
        s.recent.isEmpty ? s.accuracy : Double(s.recent.filter { $0 }.count) / Double(s.recent.count)
    }

    static func compute(progress: Progress, content: ContentStore) -> Insights {
        // Skills that exist in the course, grouped by area (so untouched areas still show up as "new").
        var skillIdsByArea: [SkillArea: Set<String>] = [:]
        for ex in content.exerciseIndex.values {
            skillIdsByArea[content.area(ofSkill: ex.skill), default: []].insert(ex.skill)
        }
        for id in progress.skills.keys {
            skillIdsByArea[content.area(ofSkill: id), default: []].insert(id)
        }

        var areas: [AreaInsight] = []
        for area in SkillArea.allCases {
            guard let ids = skillIdsByArea[area], !ids.isEmpty else { continue }
            var skillInsights: [SkillInsight] = []
            var attempts = 0, correct = 0
            var recentAll: [Bool] = []
            for id in ids.sorted() {
                let stat = progress.skills[id] ?? SkillStat()
                let recent = recentAccuracy(stat)
                attempts += stat.attempts
                correct += stat.correct
                recentAll.append(contentsOf: stat.recent)
                skillInsights.append(SkillInsight(
                    skill: content.skill(id), attempts: stat.attempts, correct: stat.correct,
                    mastery: stat.mastery, recentAccuracy: recent,
                    level: StrengthLevel.classify(attempts: stat.attempts, mastery: stat.mastery, recentAccuracy: recent)))
            }
            // Overall mastery counts untouched skills as zero (it drives readiness); the area's own
            // mastery number only looks at what was practiced, so "strong" areas do not show a tiny bar.
            let overall = skillInsights.map(\.mastery).reduce(0, +) / Double(skillInsights.count)
            let recent = recentAll.isEmpty ? 0 : Double(recentAll.filter { $0 }.count) / Double(recentAll.count)
            let touched = skillInsights.filter { $0.attempts > 0 }
            let touchedMastery = touched.isEmpty ? 0 : touched.map(\.mastery).reduce(0, +) / Double(touched.count)
            let practiced = skillInsights.filter { $0.attempts >= 3 }
            let practicedMastery = practiced.isEmpty ? 0 : practiced.map(\.mastery).reduce(0, +) / Double(practiced.count)
            areas.append(AreaInsight(
                area: area, attempts: attempts, correct: correct, mastery: touchedMastery,
                coverage: Double(touched.count) / Double(skillInsights.count), overallMastery: overall,
                recentAccuracy: recent,
                level: StrengthLevel.classify(attempts: attempts, mastery: practicedMastery, recentAccuracy: recent),
                skills: skillInsights.sorted { $0.skill.id < $1.skill.id }))
        }

        let modalities: [(Modality, SkillStat)] = Modality.allCases.map { ($0, progress.modalities[$0.rawValue] ?? SkillStat()) }

        // Most-missed items: more misses first, then worse accuracy.
        var missed: [MissedItem] = []
        for (id, stat) in progress.items where stat.wrong > 0 && stat.box < 4 {
            guard let ex = content.exercise(id) else { continue }
            missed.append(MissedItem(id: id, label: ex.shortLabel, skill: ex.skill, wrong: stat.wrong, seen: stat.seen))
        }
        missed.sort { ($0.wrong, -$0.seen, $0.id) > ($1.wrong, -$1.seen, $1.id) }

        // Readiness: half roadmap completion, half average mastery across areas.
        let done = content.orderedLessons.filter { (progress.lessons[$0.id]?.completions ?? 0) > 0 }.count
        let completion = content.totalLessons == 0 ? 0 : Double(done) / Double(content.totalLessons)
        let avgMastery = areas.isEmpty ? 0 : areas.map(\.overallMastery).reduce(0, +) / Double(areas.count)
        let readiness = min(1, 0.5 * completion + 0.5 * avgMastery)

        return Insights(areas: areas, modalities: modalities.map { (modality: $0.0, stat: $0.1) }, missed: missed, readiness: readiness)
    }
}

extension ContentStore {
    /// Looks up an exercise, also resolving derived ids such as "abc#listen".
    func exercise(_ id: String) -> Exercise? {
        if let ex = exerciseIndex[id] { return ex }
        if let base = id.split(separator: "#").first { return exerciseIndex[String(base)] }
        return nil
    }
}

extension Exercise {
    /// Short Romanian label for lists ("most missed", teacher report).
    var shortLabel: String {
        switch type {
        case .cloze, .type:
            if let ro, let answer, ro.contains("___") { return ro.replacingOccurrences(of: "___", with: answer) }
            return answer ?? ro ?? id
        case .build:
            return answer ?? id
        case .choice:
            if let ro, !ro.isEmpty { return ro }
            return answer ?? id
        case .listen, .speak:
            return ro ?? id
        case .match:
            return (pairs ?? []).prefix(3).map(\.ro).joined(separator: ", ")
        }
    }
}

// MARK: - Achievements

struct Achievement: Identifiable, Hashable {
    var id: String
    var icon: String
    var title: LText
    var detail: LText

    static let all: [Achievement] = [
        Achievement(id: "first-lesson", icon: "🎉", title: LText(he: "צעד ראשון", en: "First step"), detail: LText(he: "סיימת שיעור ראשון", en: "Finish your first lesson")),
        Achievement(id: "lessons-10", icon: "📗", title: LText(he: "עשרה שיעורים", en: "Ten lessons"), detail: LText(he: "סיימת 10 שיעורים", en: "Finish 10 lessons")),
        Achievement(id: "lessons-30", icon: "📚", title: LText(he: "תולעת ספרים", en: "Bookworm"), detail: LText(he: "סיימת 30 שיעורים", en: "Finish 30 lessons")),
        Achievement(id: "lessons-60", icon: "🎓", title: LText(he: "מלומד/ת", en: "Scholar"), detail: LText(he: "סיימת 60 שיעורים", en: "Finish 60 lessons")),
        Achievement(id: "perfect", icon: "💎", title: LText(he: "מושלם!", en: "Flawless"), detail: LText(he: "שיעור בלי אף טעות", en: "Finish a lesson with no mistakes")),
        Achievement(id: "streak-3", icon: "🔥", title: LText(he: "שלושה ימים ברצף", en: "3-day streak"), detail: LText(he: "למדת 3 ימים ברצף", en: "Study 3 days in a row")),
        Achievement(id: "streak-7", icon: "🔥", title: LText(he: "שבוע שלם", en: "Full week"), detail: LText(he: "למדת 7 ימים ברצף", en: "Study 7 days in a row")),
        Achievement(id: "streak-30", icon: "🌋", title: LText(he: "חודש של התמדה", en: "Unstoppable"), detail: LText(he: "למדת 30 ימים ברצף", en: "Study 30 days in a row")),
        Achievement(id: "stamp-1", icon: "🛂", title: LText(he: "חותמת ראשונה", en: "First stamp"), detail: LText(he: "השלמת יחידה שלמה", en: "Complete a whole unit")),
        Achievement(id: "stamp-5", icon: "🧳", title: LText(he: "מטייל/ת", en: "Traveller"), detail: LText(he: "5 חותמות בדרכון", en: "Collect 5 passport stamps")),
        Achievement(id: "stamp-all", icon: "🇷🇴", title: LText(he: "הדרכון מלא", en: "Passport complete"), detail: LText(he: "כל החותמות נאספו", en: "Collect every stamp")),
        Achievement(id: "xp-500", icon: "⭐️", title: LText(he: "500 נקודות", en: "500 XP"), detail: LText(he: "צברת 500 נקודות ניסיון", en: "Earn 500 XP")),
        Achievement(id: "xp-2000", icon: "🌟", title: LText(he: "2000 נקודות", en: "2000 XP"), detail: LText(he: "צברת 2000 נקודות ניסיון", en: "Earn 2000 XP")),
        Achievement(id: "answers-100", icon: "✅", title: LText(he: "100 תשובות נכונות", en: "100 correct answers"), detail: LText(he: "ענית נכון 100 פעמים", en: "Answer correctly 100 times")),
        Achievement(id: "answers-1000", icon: "🏆", title: LText(he: "1000 תשובות נכונות", en: "1000 correct answers"), detail: LText(he: "ענית נכון 1000 פעמים", en: "Answer correctly 1000 times")),
        Achievement(id: "tutor-1", icon: "🧑‍🏫", title: LText(he: "שיחה עם המורה", en: "Tutor time"), detail: LText(he: "סיימת שיחה עם המורה הפרטי", en: "Finish a chat with the tutor")),
        Achievement(id: "mock-1", icon: "🎤", title: LText(he: "ראיון ראשון", en: "First interview"), detail: LText(he: "סיימת סימולציית ראיון", en: "Finish a mock interview")),
        Achievement(id: "mock-5", icon: "🎙️", title: LText(he: "מוכנ/ה לראיון", en: "Interview pro"), detail: LText(he: "5 סימולציות ראיון", en: "Finish 5 mock interviews")),
    ]

    static func isEarned(_ id: String, state: AppState) -> Bool {
        let p = state.progress
        let lessons = p.lessons.values.filter { $0.completions > 0 }.count
        switch id {
        case "first-lesson": return lessons >= 1
        case "lessons-10": return lessons >= 10
        case "lessons-30": return lessons >= 30
        case "lessons-60": return lessons >= 60
        case "perfect": return p.lessons.values.contains { $0.bestAccuracy >= 0.999 }
        case "streak-3": return p.streak() >= 3
        case "streak-7": return p.streak() >= 7
        case "streak-30": return p.streak() >= 30
        case "stamp-1": return state.stampsEarned.count >= 1
        case "stamp-5": return state.stampsEarned.count >= 5
        case "stamp-all":
            let units = state.content.course.allUnits
            return !units.isEmpty && state.stampsEarned.count == units.count
        case "xp-500": return p.xp >= 500
        case "xp-2000": return p.xp >= 2000
        case "answers-100": return p.totalCorrect >= 100
        case "answers-1000": return p.totalCorrect >= 1000
        case "tutor-1": return p.tutorChats >= 1
        case "mock-1": return p.mockInterviews >= 1
        case "mock-5": return p.mockInterviews >= 5
        default: return false
        }
    }
}

extension AppState {
    /// Marks newly earned achievements and returns them.
    @discardableResult
    func refreshAchievements(now: Date = Date()) -> [Achievement] {
        var fresh: [Achievement] = []
        for a in Achievement.all where progress.achievements[a.id] == nil {
            if Achievement.isEarned(a.id, state: self) {
                progress.achievements[a.id] = now
                fresh.append(a)
            }
        }
        if !fresh.isEmpty { save() }
        return fresh
    }

    var insights: Insights { Insights.compute(progress: progress, content: content) }
}
