import Foundation

// MARK: - Persisted learner state

struct Profile: Codable, Equatable {
    var id: String = UUID().uuidString
    var name: String = ""
    var avatar: String = "burgundy"
    var lang: AppLang = .he
    /// Daily goal in XP.
    var dailyGoal: Int = 30
    var soundOn: Bool = true
    var hapticsOn: Bool = true
    /// Say a Romanian word, tile or option aloud when the learner taps it.
    var autoSpeak: Bool = true
    /// Say the right answer aloud after "Check". Off unless the learner asks for it: audio that starts by itself is startling.
    var speakAnswers: Bool = false
    /// Slower text-to-speech for beginners.
    var slowSpeech: Bool = false
    /// When true every lesson is open; otherwise lessons unlock in order inside each section.
    var unlockAll: Bool = false
    var isTeacher: Bool = false
    var onboarded: Bool = false
    /// Daily study reminder (local notification).
    var reminderOn: Bool = false
    var reminderHour: Int = 19
    var reminderMinute: Int = 0
}

/// Spaced-repetition state of one exercise (Leitner boxes 0...5).
struct ItemStat: Codable, Equatable {
    var seen: Int = 0
    var correct: Int = 0
    var box: Int = 0
    var lastSeen: Date = .distantPast
    var due: Date = .distantPast

    var accuracy: Double { seen == 0 ? 0 : Double(correct) / Double(seen) }
    var wrong: Int { seen - correct }
}

struct SkillStat: Codable, Equatable {
    var attempts: Int = 0
    var correct: Int = 0
    /// Last answers, newest last (max 20). Drives the "recent form" mastery number.
    var recent: [Bool] = []
    var seconds: Double = 0

    var accuracy: Double { attempts == 0 ? 0 : Double(correct) / Double(attempts) }

    /// 0...1. Recent answers count more than old ones, and a few attempts are needed before trusting it.
    var mastery: Double {
        guard attempts > 0 else { return 0 }
        let recentAcc = recent.isEmpty ? accuracy : Double(recent.filter { $0 }.count) / Double(recent.count)
        let blended = 0.7 * recentAcc + 0.3 * accuracy
        let confidence = min(1.0, Double(attempts) / 8.0)
        return blended * confidence
    }

    mutating func record(correct isCorrect: Bool, seconds s: Double) {
        attempts += 1
        if isCorrect { correct += 1 }
        recent.append(isCorrect)
        if recent.count > 20 { recent.removeFirst(recent.count - 20) }
        seconds += min(max(s, 0), 120)
    }
}

struct LessonResult: Codable, Equatable {
    var completions: Int = 0
    var bestAccuracy: Double = 0
    var lastAccuracy: Double = 0
    var lastDate: Date = .distantPast

    /// 0–3 stars from the best run.
    var stars: Int {
        guard completions > 0 else { return 0 }
        if bestAccuracy >= 0.9 { return 3 }
        if bestAccuracy >= 0.7 { return 2 }
        return 1
    }
}

struct DayLog: Codable, Equatable {
    var xp: Int = 0
    var seconds: Double = 0
    var lessons: Int = 0
    var attempts: Int = 0
    var correct: Int = 0
}

struct MistakeEntry: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    var exerciseId: String
    var given: String
    var date: Date
}

struct Progress: Codable, Equatable {
    var profile = Profile()
    var xp: Int = 0
    var lessons: [String: LessonResult] = [:]
    var items: [String: ItemStat] = [:]
    var skills: [String: SkillStat] = [:]
    var modalities: [String: SkillStat] = [:]
    /// Keyed by "yyyy-MM-dd".
    var days: [String: DayLog] = [:]
    var achievements: [String: Date] = [:]
    var mistakes: [MistakeEntry] = []
    var tutorChats: Int = 0
    var mockInterviews: Int = 0
    var createdAt: Date = Date()
    /// Lessons left in the middle, keyed by lesson id, so each reopens on the question where it was left.
    var bookmarks: [String: LessonBookmark] = [:]
    /// Romanian words (dictionary forms) the learner has already answered a question about.
    /// A word that is not here is "new": its meaning is printed under it.
    var wordsSeen: Set<String> = []
    /// Word notes the learner marked as wrong ("sentence key#word index"), newest last.
    var noteFlags: [String] = []
}

/// Where a lesson was left: the order of its questions (including mistakes waiting to be asked again),
/// the question to continue from, and the score so far.
struct LessonBookmark: Codable, Equatable {
    var lessonId: String
    /// Exercise ids in the order they are asked; re-asked mistakes are at the end.
    var queue: [String]
    /// Index in `queue` of the first question that has not been answered yet.
    var index: Int
    var correctFirstTry: Int
    var combo: Int
    var maxCombo: Int
    /// Exercise ids missed on the first try.
    var mistakes: [String]
    var hintsUsed: Int
    /// How many times each exercise was answered in this run.
    var asked: [String: Int]
    var requeued: [String]
    /// Time already spent in the lesson.
    var seconds: Double
    var savedAt: Date
}

// MARK: - Day helpers

enum DayKey {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func key(_ date: Date = Date()) -> String { formatter.string(from: date) }
    static func date(_ key: String) -> Date? { formatter.date(from: key) }

    /// Keys of the last `n` days, oldest first, ending today.
    static func last(_ n: Int, from date: Date = Date()) -> [String] {
        let cal = Calendar.current
        return (0..<n).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: date).map(key) }
    }
}

extension Progress {
    /// Consecutive days with activity, counting today or (if today is still empty) up to yesterday.
    func streak(today: Date = Date()) -> Int {
        let cal = Calendar.current
        var count = 0
        var day = today
        if (days[DayKey.key(day)]?.xp ?? 0) == 0 {
            guard let y = cal.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = y
        }
        while (days[DayKey.key(day)]?.xp ?? 0) > 0 {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    var todayXP: Int { days[DayKey.key()]?.xp ?? 0 }
    var totalSeconds: Double { days.values.reduce(0) { $0 + $1.seconds } }
    var totalAttempts: Int { days.values.reduce(0) { $0 + $1.attempts } }
    var totalCorrect: Int { days.values.reduce(0) { $0 + $1.correct } }
    var activeDays: Int { days.values.filter { $0.xp > 0 }.count }

    /// Level curve: each level needs a little more XP than the last.
    var level: Int { Progress.level(forXP: xp) }

    static func level(forXP xp: Int) -> Int {
        var level = 1
        var need = 60
        var left = xp
        while left >= need {
            left -= need
            level += 1
            need += 30
        }
        return level
    }

    /// (xp into current level, xp needed for next level)
    var levelProgress: (into: Int, need: Int) {
        var need = 60
        var left = xp
        while left >= need {
            left -= need
            need += 30
        }
        return (left, need)
    }
}

// MARK: - Tolerant decoding

// Saved progress must survive app updates: every field is optional on disk and falls back to its default,
// so adding a field in a later version never wipes a learner's history.

extension KeyedDecodingContainer {
    func value<T: Decodable>(_ key: Key, default fallback: @autoclosure () -> T) -> T {
        ((try? decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback()
    }
}

extension Profile {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Profile()
        id = c.value(.id, default: d.id)
        name = c.value(.name, default: d.name)
        avatar = c.value(.avatar, default: d.avatar)
        lang = c.value(.lang, default: d.lang)
        dailyGoal = c.value(.dailyGoal, default: d.dailyGoal)
        soundOn = c.value(.soundOn, default: d.soundOn)
        hapticsOn = c.value(.hapticsOn, default: d.hapticsOn)
        autoSpeak = c.value(.autoSpeak, default: d.autoSpeak)
        speakAnswers = c.value(.speakAnswers, default: d.speakAnswers)
        slowSpeech = c.value(.slowSpeech, default: d.slowSpeech)
        unlockAll = c.value(.unlockAll, default: d.unlockAll)
        isTeacher = c.value(.isTeacher, default: d.isTeacher)
        onboarded = c.value(.onboarded, default: d.onboarded)
        reminderOn = c.value(.reminderOn, default: d.reminderOn)
        reminderHour = c.value(.reminderHour, default: d.reminderHour)
        reminderMinute = c.value(.reminderMinute, default: d.reminderMinute)
    }
}

extension ItemStat {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        seen = c.value(.seen, default: 0)
        correct = c.value(.correct, default: 0)
        box = c.value(.box, default: 0)
        lastSeen = c.value(.lastSeen, default: .distantPast)
        due = c.value(.due, default: .distantPast)
    }
}

extension SkillStat {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        attempts = c.value(.attempts, default: 0)
        correct = c.value(.correct, default: 0)
        recent = c.value(.recent, default: [])
        seconds = c.value(.seconds, default: 0)
    }
}

extension LessonResult {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        completions = c.value(.completions, default: 0)
        bestAccuracy = c.value(.bestAccuracy, default: 0)
        lastAccuracy = c.value(.lastAccuracy, default: 0)
        lastDate = c.value(.lastDate, default: .distantPast)
    }
}

extension DayLog {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        xp = c.value(.xp, default: 0)
        seconds = c.value(.seconds, default: 0)
        lessons = c.value(.lessons, default: 0)
        attempts = c.value(.attempts, default: 0)
        correct = c.value(.correct, default: 0)
    }
}

extension Progress {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        profile = c.value(.profile, default: Profile())
        xp = c.value(.xp, default: 0)
        lessons = c.value(.lessons, default: [:])
        items = c.value(.items, default: [:])
        skills = c.value(.skills, default: [:])
        modalities = c.value(.modalities, default: [:])
        days = c.value(.days, default: [:])
        achievements = c.value(.achievements, default: [:])
        mistakes = c.value(.mistakes, default: [])
        tutorChats = c.value(.tutorChats, default: 0)
        mockInterviews = c.value(.mockInterviews, default: 0)
        createdAt = c.value(.createdAt, default: Date())
        bookmarks = c.value(.bookmarks, default: [:])
        wordsSeen = c.value(.wordsSeen, default: [])
        noteFlags = c.value(.noteFlags, default: [])
    }
}
