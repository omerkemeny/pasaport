import Foundation

/// Loads the bundled course. Content lives in `Resources/content/`:
/// `skills.json` (array of `Skill`) and one `section-*.json` per `CourseSection`, ordered by file name.
final class ContentStore {
    static let shared = ContentStore()

    let course: Course
    let skills: [String: Skill]
    let loadErrors: [String]
    /// Word notes and lesson word lists (empty when the notes file is missing).
    let glosses: GlossStore

    private(set) var exerciseIndex: [String: Exercise] = [:]
    private(set) var lessonIndex: [String: Lesson] = [:]
    private(set) var unitOfLesson: [String: CourseUnit] = [:]
    private(set) var sectionOfUnit: [String: CourseSection] = [:]
    private(set) var lessonOfExercise: [String: String] = [:]

    init(bundle: Bundle? = nil, directory: URL? = nil) {
        var errors: [String] = []
        var sections: [CourseSection] = []
        var skillList: [Skill] = []
        let decoder = JSONDecoder()

        let urls = ContentStore.contentURLs(bundle: bundle, directory: directory)
        glosses = GlossStore(url: urls.first { $0.lastPathComponent == "glosses.json" })
        for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let name = url.lastPathComponent
            do {
                let data = try Data(contentsOf: url)
                if name == "skills.json" {
                    skillList = try decoder.decode([Skill].self, from: data)
                } else if name.hasPrefix("section-") {
                    sections.append(try decoder.decode(CourseSection.self, from: data))
                }
            } catch {
                errors.append("\(name): \(error)")
            }
        }

        course = Course(sections: sections)
        var skillMap: [String: Skill] = [:]
        for s in skillList { skillMap[s.id] = s }
        skills = skillMap
        loadErrors = errors

        for section in sections {
            for unit in section.units {
                sectionOfUnit[unit.id] = section
                for lesson in unit.lessons {
                    lessonIndex[lesson.id] = lesson
                    unitOfLesson[lesson.id] = unit
                    for ex in lesson.exercises {
                        exerciseIndex[ex.id] = ex
                        lessonOfExercise[ex.id] = lesson.id
                    }
                }
            }
        }
    }

    private static func contentURLs(bundle: Bundle?, directory: URL?) -> [URL] {
        let fm = FileManager.default
        if let directory {
            return (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil))?.filter { $0.pathExtension == "json" } ?? []
        }
        // Dev override so the macOS preview harness can point at the source folder.
        if let env = ProcessInfo.processInfo.environment["PASAPORT_CONTENT_DIR"] {
            let dir = URL(fileURLWithPath: env)
            return (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil))?.filter { $0.pathExtension == "json" } ?? []
        }
        let b = bundle ?? Bundle.main
        var found = b.urls(forResourcesWithExtension: "json", subdirectory: "content") ?? []
        if found.isEmpty { found = b.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [] }
        return found
    }

    // MARK: Lookups

    func skill(_ id: String) -> Skill {
        if let s = skills[id] { return s }
        // Unknown skill ids still get a sensible area from their prefix ("verbs.x" → verbs).
        let prefix = id.split(separator: ".").first.map(String.init) ?? id
        let area = SkillArea(rawValue: prefix) ?? .vocab
        return Skill(id: id, area: area, title: LText(id))
    }

    func area(ofSkill id: String) -> SkillArea { skill(id).area }

    func exercises(inArea area: SkillArea) -> [Exercise] {
        exerciseIndex.values.filter { self.area(ofSkill: $0.skill) == area }
    }

    func exercises(withSkill skill: String) -> [Exercise] {
        exerciseIndex.values.filter { $0.skill == skill }
    }

    var totalLessons: Int { lessonIndex.count }
    var totalExercises: Int { exerciseIndex.count }

    /// Lessons in roadmap order.
    var orderedLessons: [Lesson] { course.allLessons }
}

// MARK: - Validation (used by the content linter and by tests)

extension ContentStore {
    /// Returns human-readable problems found in the content. Empty means the content is well formed.
    func validate() -> [String] {
        var problems = loadErrors
        var seenExercise = Set<String>()
        var seenLesson = Set<String>()
        for section in course.sections {
            if section.units.isEmpty { problems.append("section \(section.id): no units") }
            for unit in section.units {
                if unit.lessons.isEmpty { problems.append("unit \(unit.id): no lessons") }
                for lesson in unit.lessons {
                    if !seenLesson.insert(lesson.id).inserted { problems.append("duplicate lesson id \(lesson.id)") }
                    if lesson.exercises.count < 4 { problems.append("lesson \(lesson.id): only \(lesson.exercises.count) exercises") }
                    for ex in lesson.exercises {
                        if !seenExercise.insert(ex.id).inserted { problems.append("duplicate exercise id \(ex.id)") }
                        if skills[ex.skill] == nil { problems.append("\(ex.id): unknown skill '\(ex.skill)'") }
                        problems.append(contentsOf: ContentStore.problems(in: ex))
                    }
                }
            }
        }
        return problems
    }

    static func problems(in ex: Exercise) -> [String] {
        var p: [String] = []
        func need(_ cond: Bool, _ msg: String) { if !cond { p.append("\(ex.id) [\(ex.type.rawValue)]: \(msg)") } }
        let answer = ex.answer ?? ""
        switch ex.type {
        case .choice:
            need(ex.prompt != nil, "missing prompt")
            need((ex.options?.count ?? 0) >= 2, "needs at least 2 options")
            need(!answer.isEmpty, "missing answer")
            if let opts = ex.options, !answer.isEmpty {
                let hits = opts.filter { AnswerChecker.sameOption($0.en, answer) || AnswerChecker.sameOption($0.he, answer) }
                need(hits.count == 1, "answer must match exactly one option (matched \(hits.count))")
            }
        case .cloze:
            need(ex.ro?.contains("___") == true, "ro must contain ___")
            need((ex.options?.count ?? 0) >= 2, "needs at least 2 options")
            need(!answer.isEmpty, "missing answer")
            if let opts = ex.options, !answer.isEmpty {
                need(opts.filter { AnswerChecker.sameOption($0.en, answer) }.count == 1, "answer must match exactly one option")
            }
            need(ex.tr != nil, "missing tr")
        case .build:
            need(ex.tr != nil, "missing tr")
            need(AnswerChecker.tiles(for: answer).count >= 2, "answer needs at least 2 words")
            need(AnswerChecker.tiles(for: answer).count <= 9, "answer too long for tiles (max 9 words)")
        case .type:
            need(!answer.isEmpty, "missing answer")
            need(ex.tr != nil || ex.ro != nil || ex.prompt != nil, "needs tr, ro or prompt")
            if let ro = ex.ro { need(ro.contains("___"), "type with ro must contain ___") }
        case .match:
            need((ex.pairs?.count ?? 0) >= 3, "needs at least 3 pairs")
            need((ex.pairs?.count ?? 0) <= 6, "max 6 pairs")
            if let pairs = ex.pairs {
                need(Set(pairs.map(\.ro)).count == pairs.count, "duplicate ro in pairs")
                need(Set(pairs.map(\.tr.he)).count == pairs.count, "duplicate he meaning in pairs")
                need(Set(pairs.map(\.tr.en)).count == pairs.count, "duplicate en meaning in pairs")
            }
        case .listen:
            need(!(ex.ro ?? "").isEmpty, "missing ro")
            if let opts = ex.options {
                need(opts.count >= 2, "needs at least 2 options")
                need(!answer.isEmpty, "missing answer")
                if !answer.isEmpty {
                    let hits = opts.filter { AnswerChecker.sameOption($0.en, answer) || AnswerChecker.sameOption($0.he, answer) }
                    need(hits.count == 1, "answer must match exactly one option (matched \(hits.count))")
                }
            }
        case .speak:
            need(!(ex.ro ?? "").isEmpty, "missing ro question")
            need(!(ex.model ?? "").isEmpty, "missing model answer")
            need(ex.tr != nil, "missing tr of the question")
            if let kw = ex.keywords, let model = ex.model {
                need(AnswerChecker.checkOpen(model, keywords: kw).missingGroups.isEmpty, "model answer does not satisfy its own keywords")
            }
        }
        if ex.type != .match && ex.type != .speak {
            need(ex.explain != nil, "missing explain")
        }
        return p
    }
}
