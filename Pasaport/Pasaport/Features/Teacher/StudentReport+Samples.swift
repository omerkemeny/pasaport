import Foundation

extension StudentReport {
    /// Five varied, realistic fake students for screenshots and previews (never shown in the real UI).
    /// Deterministic: the same content always produces the same reports.
    static func samples(content: ContentStore) -> [StudentReport] {
        let now = Date()
        let skillIds: [String] = {
            let real = content.skills.keys.sorted()
            return real.isEmpty ? SampleData.fallbackSkills : real
        }()
        let totalLessons = content.totalLessons > 0 ? content.totalLessons : 84
        let totalStamps = content.course.allUnits.isEmpty ? 21 : content.course.allUnits.count
        let lessonIds = content.orderedLessons.map(\.id)

        // Exercises available for "missed" items, in a stable order so students share some mistakes.
        let exercisePool: [Exercise] = content.exerciseIndex.values
            .filter { $0.type != .match }
            .sorted { $0.id < $1.id }

        return SampleData.personas.enumerated().map { index, persona in
            var rng = SampleRNG(seed: UInt64(0xC0FFEE + index * 7919))

            // Skills
            var skills: [String: Stat] = [:]
            for id in skillIds {
                let area = content.area(ofSkill: id)
                let basic: Bool = [.vocab, .phrases, .verbs].contains(area)
                guard rng.chance(basic ? min(1, persona.practice + 0.2) : persona.practice) else { continue }
                var acc = persona.ability + rng.uniform(-0.1, 0.1)
                if persona.focus.contains(area) { acc += 0.12 }
                if persona.weak.contains(area) { acc -= 0.27 }
                acc = min(0.98, max(0.2, acc))
                let attempts = Int(rng.uniform(4, persona.practice > 0.6 ? 34 : 14))
                let trend = rng.uniform(-0.08, 0.1)
                let recentCount = min(20, attempts)
                let recentAcc = min(1, max(0, acc + trend))
                let recentCorrect = Int((Double(recentCount) * recentAcc).rounded())
                let recent = Array(repeating: true, count: recentCorrect) + Array(repeating: false, count: recentCount - recentCorrect)
                let stat = SkillStat(attempts: attempts, correct: Int((Double(attempts) * acc).rounded()), recent: recent, seconds: Double(attempts) * rng.uniform(7, 14))
                skills[id] = Stat(stat)
            }

            // Modalities
            let totalAttempts = skills.values.reduce(0) { $0 + $1.attempts }
            let totalCorrect = skills.values.reduce(0) { $0 + $1.correct }
            let baseAcc = totalAttempts == 0 ? 0 : Double(totalCorrect) / Double(totalAttempts)
            let shares: [(Modality, Double, Double)] = [(.recognize, 0.5, 0.08), (.listen, 0.15, -0.08), (.write, 0.2, -0.05), (.compose, 0.15, -0.12)]
            var modalities: [String: Stat] = [:]
            for (m, share, delta) in shares {
                let a = Int(Double(totalAttempts) * share)
                guard a > 0 else { continue }
                let acc = min(0.98, max(0.15, baseAcc + delta + rng.uniform(-0.05, 0.05)))
                let rc = min(20, a)
                let rCorrect = Int((Double(rc) * acc).rounded())
                let stat = SkillStat(attempts: a, correct: Int((Double(a) * acc).rounded()),
                                     recent: Array(repeating: true, count: rCorrect) + Array(repeating: false, count: rc - rCorrect),
                                     seconds: Double(a) * 10)
                modalities[m.rawValue] = Stat(stat)
            }

            // Missed items: from the student's weaker skills; the shared pool order makes some overlap.
            var missed: [MissedItem] = []
            let weakSkillIds = Set(skills.filter { $0.value.recentAccuracy < 0.72 }.map(\.key))
            if exercisePool.isEmpty {
                for (i, item) in SampleData.fallbackMisses.enumerated() where rng.chance(persona.weak.count > 1 ? 0.75 : 0.4) || i == 0 {
                    missed.append(MissedItem(id: "sample-miss-\(i)", label: item.label, skill: item.skill, wrong: 1 + Int(rng.uniform(0, 4)), seen: 3 + Int(rng.uniform(0, 5))))
                }
            } else {
                for ex in exercisePool where weakSkillIds.contains(ex.skill) {
                    guard missed.count < 8 else { break }
                    if rng.chance(0.55) {
                        let wrong = 1 + Int(rng.uniform(0, 4))
                        missed.append(MissedItem(id: ex.id, label: ex.shortLabel, skill: ex.skill, wrong: wrong, seen: wrong + 1 + Int(rng.uniform(0, 4))))
                    }
                }
            }
            missed.sort { ($0.wrong, $0.id) > ($1.wrong, $1.id) }

            // Activity: exactly `activeDays7` active days in the last week, some in the week before.
            var xp14 = [Int](repeating: 0, count: 14)
            for i in 0..<7 where rng.chance(persona.activeDays7 == 0 ? 0.6 : Double(persona.activeDays7) / 7) {
                xp14[i] = Int(rng.uniform(15, 70))
            }
            var lastWeek = Array(7..<14)
            for i in stride(from: lastWeek.count - 1, to: 0, by: -1) {
                lastWeek.swapAt(i, Int(rng.uniform(0, Double(i + 1))))
            }
            // Regular students studied on the report day itself.
            if persona.activeDays7 >= 4, let k = lastWeek.firstIndex(of: 13) { lastWeek.swapAt(0, k) }
            for i in lastWeek.prefix(persona.activeDays7) {
                xp14[i] = Int(rng.uniform(20, 90))
            }
            var streak = 0
            var day = xp14[13] > 0 ? 13 : 12
            while day >= 0 && xp14[day] > 0 { streak += 1; day -= 1 }
            if persona.longStreak > streak && streak >= 6 { streak = persona.longStreak }

            let lessonsDone = Int((Double(totalLessons) * persona.lessons).rounded())
            let xp = xp14.reduce(0, +) + lessonsDone * 16 + persona.mock * 20
            let seconds7d = Double(xp14.suffix(7).reduce(0, +)) * rng.uniform(5.5, 8)

            // Readiness the same way the app computes it: half roadmap, half mean area mastery.
            var areaMastery: [SkillArea: [Double]] = [:]
            for id in skillIds {
                areaMastery[content.area(ofSkill: id), default: []].append(skills[id]?.mastery ?? 0)
            }
            let areaMeans = areaMastery.values.map { $0.reduce(0, +) / Double(max($0.count, 1)) }
            let avgMastery = areaMeans.isEmpty ? 0 : areaMeans.reduce(0, +) / Double(areaMeans.count)
            let readiness = min(1, 0.5 * Double(lessonsDone) / Double(totalLessons) + 0.5 * avgMastery)

            let hoursAgo = Double(persona.daysAgo) * 86_400 + rng.uniform(1, 6) * 3_600
            return StudentReport(
                studentId: "sample-\(index + 1)",
                name: persona.name,
                avatar: persona.avatar,
                date: now.addingTimeInterval(-hoursAgo),
                xp: xp,
                level: Progress.level(forXP: xp),
                streak: streak,
                lessonsDone: lessonsDone,
                totalLessons: totalLessons,
                stamps: min(totalStamps, Int(Double(totalStamps) * persona.lessons * 0.9)),
                totalStamps: totalStamps,
                readiness: (readiness * 1000).rounded() / 1000,
                secondsTotal: (Double(xp) * rng.uniform(6, 8)).rounded(),
                seconds7d: seconds7d.rounded(),
                activeDays7: xp14.suffix(7).filter { $0 > 0 }.count,
                attempts: totalAttempts,
                correct: totalCorrect,
                mockInterviews: persona.mock,
                tutorChats: persona.tutor,
                xp14: xp14,
                skills: skills,
                modalities: modalities,
                missed: missed,
                doneLessons: Array(lessonIds.prefix(lessonsDone)))
        }
    }
}

// MARK: - Sample data

private enum SampleData {
    struct Persona {
        var name: String
        /// Seal colour key (`SealAvatar.colorKeys`).
        var avatar: String
        /// Base accuracy 0...1.
        var ability: Double
        /// Share of skills practiced.
        var practice: Double
        /// Share of the roadmap completed.
        var lessons: Double
        var activeDays7: Int
        var longStreak: Int
        var daysAgo: Int
        var mock: Int
        var tutor: Int
        var focus: Set<SkillArea>
        var weak: Set<SkillArea>
    }

    static let personas: [Persona] = [
        Persona(name: "נועה", avatar: "teal", ability: 0.86, practice: 0.92, lessons: 0.72, activeDays7: 7, longStreak: 23, daysAgo: 0,
                mock: 4, tutor: 6, focus: [.interview, .civics, .phrases], weak: [.articles]),
        Persona(name: "יוסי", avatar: "orange", ability: 0.62, practice: 0.7, lessons: 0.4, activeDays7: 3, longStreak: 0, daysAgo: 1,
                mock: 1, tutor: 2, focus: [.vocab, .numerals], weak: [.verbs, .articles, .pronouns]),
        Persona(name: "מיכל", avatar: "gold", ability: 0.75, practice: 0.8, lessons: 0.55, activeDays7: 5, longStreak: 9, daysAgo: 2,
                mock: 2, tutor: 3, focus: [.civics, .vocab], weak: [.adjectives, .articles]),
        Persona(name: "אבי", avatar: "purple", ability: 0.52, practice: 0.35, lessons: 0.14, activeDays7: 0, longStreak: 0, daysAgo: 9,
                mock: 0, tutor: 0, focus: [.phrases], weak: [.verbs, .nouns, .articles, .interview]),
        Persona(name: "רותם", avatar: "blue", ability: 0.68, practice: 0.6, lessons: 0.3, activeDays7: 4, longStreak: 0, daysAgo: 0,
                mock: 3, tutor: 1, focus: [.interview, .phrases], weak: [.numerals, .articles, .civics]),
    ]

    /// Used only when the skills catalog is empty (e.g. content not bundled in a test target).
    static let fallbackSkills = [
        "vocab.family", "vocab.food", "vocab.home", "verbs.a-fi", "verbs.a-avea", "verbs.present", "nouns.gender", "nouns.plural",
        "articles.definite", "articles.indefinite", "adjectives.agreement", "numerals.cardinal", "numerals.dates",
        "questions.words", "pronouns.personal", "phrases.greetings", "phrases.everyday", "interview.personal",
        "interview.motivation", "civics.symbols", "civics.history", "civics.geography",
    ]

    static let fallbackMisses: [(label: String, skill: String)] = [
        ("Eu am doi copii.", "numerals.cardinal"),
        ("Mama mea este profesoară.", "articles.definite"),
        ("Noi suntem din Israel.", "verbs.a-fi"),
        ("Ziua Națională a României este pe 1 decembrie.", "civics.history"),
        ("Vreau să devin cetățean român.", "interview.motivation"),
        ("O casă frumoasă.", "adjectives.agreement"),
    ]
}

/// SplitMix64: tiny deterministic generator so samples are identical on every run.
private struct SampleRNG {
    var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform Double in [lo, hi).
    mutating func uniform(_ lo: Double, _ hi: Double) -> Double {
        lo + (hi - lo) * (Double(next() >> 11) / Double(1 << 53))
    }

    mutating func chance(_ p: Double) -> Bool { uniform(0, 1) < p }
}
