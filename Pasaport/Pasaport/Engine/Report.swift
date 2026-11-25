import Foundation

/// A compact snapshot of one student's progress that travels to the teacher as a text code
/// (pasted from any messaging app or scanned as a QR code). No server involved.
struct StudentReport: Codable, Identifiable, Hashable {
    struct Stat: Codable, Hashable {
        var attempts: Int
        var correct: Int
        var recentCorrect: Int
        var recentCount: Int
        var seconds: Double

        init(_ s: SkillStat) {
            attempts = s.attempts
            correct = s.correct
            recentCorrect = s.recent.filter { $0 }.count
            recentCount = s.recent.count
            seconds = s.seconds.rounded()
        }

        var accuracy: Double { attempts == 0 ? 0 : Double(correct) / Double(attempts) }
        var recentAccuracy: Double { recentCount == 0 ? accuracy : Double(recentCorrect) / Double(recentCount) }
        var mastery: Double {
            guard attempts > 0 else { return 0 }
            return (0.7 * recentAccuracy + 0.3 * accuracy) * min(1.0, Double(attempts) / 8.0)
        }
        var level: StrengthLevel { StrengthLevel.classify(attempts: attempts, mastery: mastery, recentAccuracy: recentAccuracy) }
    }

    var v: Int = 1
    var studentId: String
    var name: String
    var avatar: String
    var date: Date
    var xp: Int
    var level: Int
    var streak: Int
    var lessonsDone: Int
    var totalLessons: Int
    var stamps: Int
    var totalStamps: Int
    var readiness: Double
    var secondsTotal: Double
    var seconds7d: Double
    var activeDays7: Int
    var attempts: Int
    var correct: Int
    var mockInterviews: Int
    var tutorChats: Int
    /// XP for each of the last 14 days, oldest first.
    var xp14: [Int]
    var skills: [String: Stat]
    var modalities: [String: Stat]
    var missed: [MissedItem]
    /// Ids of finished lessons, so the teacher sees where the student is on the roadmap.
    var doneLessons: [String]
    /// Word notes the student marked as wrong ("sentence key#word index"). Absent in reports from older versions.
    var flaggedNotes: [String]? = nil

    var id: String { studentId }
    var accuracy: Double { attempts == 0 ? 0 : Double(correct) / Double(attempts) }

    // MARK: Build

    static func make(from state: AppState, now: Date = Date()) -> StudentReport {
        let p = state.progress
        let insights = state.insights
        let last7 = DayKey.last(7, from: now)
        let last14 = DayKey.last(14, from: now)
        return StudentReport(
            studentId: p.profile.id,
            name: p.profile.name.isEmpty ? "?" : p.profile.name,
            avatar: p.profile.avatar,
            date: now,
            xp: p.xp,
            level: p.level,
            streak: p.streak(today: now),
            lessonsDone: state.lessonsDone,
            totalLessons: state.content.totalLessons,
            stamps: state.stampsEarned.count,
            totalStamps: state.content.course.allUnits.count,
            readiness: (insights.readiness * 1000).rounded() / 1000,
            secondsTotal: p.totalSeconds.rounded(),
            seconds7d: last7.reduce(0) { $0 + (p.days[$1]?.seconds ?? 0) }.rounded(),
            activeDays7: last7.filter { (p.days[$0]?.xp ?? 0) > 0 }.count,
            attempts: p.skills.values.reduce(0) { $0 + $1.attempts },
            correct: p.skills.values.reduce(0) { $0 + $1.correct },
            mockInterviews: p.mockInterviews,
            tutorChats: p.tutorChats,
            xp14: last14.map { p.days[$0]?.xp ?? 0 },
            skills: p.skills.mapValues(Stat.init),
            modalities: p.modalities.mapValues(Stat.init),
            missed: Array(insights.missed.prefix(12)),
            doneLessons: state.content.orderedLessons.map(\.id).filter { state.isLessonDone($0) },
            flaggedNotes: p.noteFlags.isEmpty ? nil : Array(p.noteFlags.suffix(40)))
    }

    // MARK: Code

    static let prefix = "PSP1."

    /// Text code: prefix + base64url(zlib(JSON)).
    func encode() -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        guard let json = try? encoder.encode(self) else { return "" }
        let packed = (try? (json as NSData).compressed(using: .zlib) as Data) ?? json
        let b64 = packed.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return StudentReport.prefix + b64
    }

    /// Accepts a bare code or any text that contains one (e.g. a whole pasted chat message).
    static func decode(_ text: String) -> StudentReport? {
        guard let range = text.range(of: prefix) else { return nil }
        let tail = text[range.upperBound...]
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")
        var b64 = String(tail.prefix { allowed.contains($0) })
        b64 = b64.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64.append("=") }
        guard let packed = Data(base64Encoded: b64) else { return nil }
        let json = (try? (packed as NSData).decompressed(using: .zlib) as Data) ?? packed
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(StudentReport.self, from: json)
    }

    // MARK: Derived views (used by the teacher dashboard)

    func areaStats(content: ContentStore) -> [(area: SkillArea, stat: AreaSummary)] {
        var byArea: [SkillArea: AreaSummary] = [:]
        for (id, s) in skills {
            var a = byArea[content.area(ofSkill: id)] ?? AreaSummary()
            a.attempts += s.attempts
            a.correct += s.correct
            a.recentCorrect += s.recentCorrect
            a.recentCount += s.recentCount
            byArea[content.area(ofSkill: id)] = a
        }
        return SkillArea.allCases.compactMap { area in byArea[area].map { (area: area, stat: $0) } }
    }

    struct AreaSummary: Hashable {
        var attempts = 0
        var correct = 0
        var recentCorrect = 0
        var recentCount = 0
        var accuracy: Double { attempts == 0 ? 0 : Double(correct) / Double(attempts) }
        var recentAccuracy: Double { recentCount == 0 ? accuracy : Double(recentCorrect) / Double(recentCount) }
        var level: StrengthLevel {
            StrengthLevel.classify(attempts: attempts, mastery: recentAccuracy * min(1, Double(attempts) / 8), recentAccuracy: recentAccuracy)
        }
    }

    func strongSkills(content: ContentStore) -> [(skill: Skill, stat: Stat)] {
        skills.filter { $0.value.level == .strong }
            .map { (skill: content.skill($0.key), stat: $0.value) }
            .sorted { $0.stat.mastery > $1.stat.mastery }
    }

    func weakSkills(content: ContentStore) -> [(skill: Skill, stat: Stat)] {
        skills.filter { $0.value.level == .weak }
            .map { (skill: content.skill($0.key), stat: $0.value) }
            .sorted { $0.stat.recentAccuracy < $1.stat.recentAccuracy }
    }

    /// Human-readable summary placed above the code when sharing, so the message is useful even without the app.
    func summaryText(content: ContentStore, lang: AppLang) -> String {
        let pct = { (d: Double) in "\(Int((d * 100).rounded()))%" }
        let strong = strongSkills(content: content).prefix(4).map { $0.skill.title(lang) }
        let weak = weakSkills(content: content).prefix(4).map { "\($0.skill.title(lang)) (\(pct($0.stat.recentAccuracy)))" }
        let minutes7 = Int((seconds7d / 60).rounded())
        var lines: [String] = []
        if lang == .he {
            lines.append("Pașaport – דוח התקדמות: \(name)")
            lines.append("מוכנות לראיון: \(pct(readiness)) · שיעורים: \(lessonsDone)/\(totalLessons) · רצף: \(streak) ימים")
            lines.append("7 ימים אחרונים: \(minutes7) דק׳, \(activeDays7) ימי לימוד · דיוק כללי: \(pct(accuracy))")
            if !strong.isEmpty { lines.append("חזק: " + strong.joined(separator: ", ")) }
            if !weak.isEmpty { lines.append("לחיזוק: " + weak.joined(separator: ", ")) }
            lines.append("קוד למורה (להדביק באפליקציה):")
        } else {
            lines.append("Pașaport – progress report: \(name)")
            lines.append("Interview readiness: \(pct(readiness)) · Lessons: \(lessonsDone)/\(totalLessons) · Streak: \(streak) days")
            lines.append("Last 7 days: \(minutes7) min, \(activeDays7) study days · Overall accuracy: \(pct(accuracy))")
            if !strong.isEmpty { lines.append("Strong: " + strong.joined(separator: ", ")) }
            if !weak.isEmpty { lines.append("Needs work: " + weak.joined(separator: ", ")) }
            lines.append("Code for the teacher (paste into the app):")
        }
        lines.append(encode())
        return lines.joined(separator: "\n")
    }
}

// MARK: - Group view

struct GroupInsights {
    struct AreaRow: Identifiable {
        var id: String { area.rawValue }
        var area: SkillArea
        /// Mean recent accuracy over students who practiced this area.
        var accuracy: Double
        var students: Int
        var weakStudents: [String]
    }

    struct SkillRow: Identifiable {
        var id: String { skill.id }
        var skill: Skill
        var accuracy: Double
        var students: Int
        var weakStudents: [String]
    }

    var areas: [AreaRow]
    /// Skills where the group struggles most (lowest accuracy first).
    var hardestSkills: [SkillRow]
    var strongestSkills: [SkillRow]
    /// Items missed by the most students.
    var commonMisses: [(item: MissedItem, students: Int)]
    var averageReadiness: Double
    /// Students with no study day in the last week.
    var inactive: [StudentReport]

    static func compute(reports: [StudentReport], content: ContentStore) -> GroupInsights {
        var areaRows: [AreaRow] = []
        for area in SkillArea.allCases {
            var accs: [Double] = []
            var weak: [String] = []
            for r in reports {
                guard let s = r.areaStats(content: content).first(where: { $0.area == area })?.stat, s.attempts >= 3 else { continue }
                accs.append(s.recentAccuracy)
                if s.level == .weak { weak.append(r.name) }
            }
            guard !accs.isEmpty else { continue }
            areaRows.append(AreaRow(area: area, accuracy: accs.reduce(0, +) / Double(accs.count), students: accs.count, weakStudents: weak))
        }

        var perSkill: [String: (accs: [Double], weak: [String])] = [:]
        for r in reports {
            for (id, s) in r.skills where s.attempts >= 3 {
                var entry = perSkill[id] ?? ([], [])
                entry.accs.append(s.recentAccuracy)
                if s.level == .weak { entry.weak.append(r.name) }
                perSkill[id] = entry
            }
        }
        let skillRows = perSkill.map { id, e in
            SkillRow(skill: content.skill(id), accuracy: e.accs.reduce(0, +) / Double(e.accs.count), students: e.accs.count, weakStudents: e.weak)
        }

        var missCount: [String: (item: MissedItem, students: Int)] = [:]
        for r in reports {
            for m in r.missed {
                var e = missCount[m.id] ?? (m, 0)
                e.students += 1
                e.item.wrong = max(e.item.wrong, m.wrong)
                missCount[m.id] = e
            }
        }

        return GroupInsights(
            areas: areaRows,
            hardestSkills: Array(skillRows.sorted { ($0.accuracy, $0.skill.id) < ($1.accuracy, $1.skill.id) }.prefix(8)),
            strongestSkills: Array(skillRows.sorted { ($0.accuracy, $0.skill.id) > ($1.accuracy, $1.skill.id) }.prefix(5)),
            commonMisses: Array(missCount.values.sorted { ($0.students, $0.item.wrong, $0.item.id) > ($1.students, $1.item.wrong, $1.item.id) }.prefix(10)),
            averageReadiness: reports.isEmpty ? 0 : reports.map(\.readiness).reduce(0, +) / Double(reports.count),
            inactive: reports.filter { $0.activeDays7 == 0 })
    }
}

// MARK: - Tolerant decoding (reports travel between app versions)

extension StudentReport {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        v = c.value(.v, default: 1)
        // A report without a student id is not a report.
        studentId = try c.decode(String.self, forKey: .studentId)
        name = c.value(.name, default: "?")
        avatar = c.value(.avatar, default: "🙂")
        date = c.value(.date, default: Date())
        xp = c.value(.xp, default: 0)
        level = c.value(.level, default: 1)
        streak = c.value(.streak, default: 0)
        lessonsDone = c.value(.lessonsDone, default: 0)
        totalLessons = c.value(.totalLessons, default: 0)
        stamps = c.value(.stamps, default: 0)
        totalStamps = c.value(.totalStamps, default: 0)
        readiness = c.value(.readiness, default: 0)
        secondsTotal = c.value(.secondsTotal, default: 0)
        seconds7d = c.value(.seconds7d, default: 0)
        activeDays7 = c.value(.activeDays7, default: 0)
        attempts = c.value(.attempts, default: 0)
        correct = c.value(.correct, default: 0)
        mockInterviews = c.value(.mockInterviews, default: 0)
        tutorChats = c.value(.tutorChats, default: 0)
        xp14 = c.value(.xp14, default: [])
        skills = c.value(.skills, default: [:])
        modalities = c.value(.modalities, default: [:])
        missed = c.value(.missed, default: [])
        doneLessons = c.value(.doneLessons, default: [])
        flaggedNotes = c.value(.flaggedNotes, default: nil)
    }
}
