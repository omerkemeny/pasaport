import SwiftUI

/// Settings sheet: a ruled form on sheets of paper — profile, language, goal, reminder, sound & voice,
/// lessons, reset and about.
struct SettingsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .body) private var scaled: CGFloat = 1

    @State private var nameDraft = ""
    @State private var confirmReset = false
    @State private var resetDone = false
    @FocusState private var nameFocused: Bool

    private var k: CGFloat { min(max(scaled, 0.85), 1.4) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    profileSection
                    languageSection
                    goalSection
                    reminderSection
                    soundSection
                    lessonsSection
                    resetSection
                    aboutSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 28)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            #if os(iOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .screenBackground()
            .navigationTitle(state.t("הגדרות", "Settings"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        commitName()
                        dismiss()
                    } label: {
                        Text(state.t("סיום", "Done")).font(.fun(17, .bold))
                    }
                }
            }
            .confirmationDialog(state.t("לאפס את כל ההתקדמות?", "Reset all progress?"),
                                isPresented: $confirmReset, titleVisibility: .visible) {
                Button(state.t("כן, לאפס הכול", "Yes, reset everything"), role: .destructive) {
                    state.resetProgress()
                    Feedback.pop()
                    withAnimation(.easeOut(duration: 0.2)) { resetDone = true }
                }
                Button(state.t("ביטול", "Cancel"), role: .cancel) {}
            } message: {
                Text(state.t("הנקודות, השיעורים, החותמות והסטטיסטיקות יימחקו לצמיתות. השם וההגדרות יישארו.",
                             "XP, lessons, stamps and stats will be erased for good. Your name and settings stay."))
            }
        }
        .tint(Theme.blue.main)
        .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        .onAppear { nameDraft = state.profile.name }
        .onDisappear(perform: commitName)
    }

    // MARK: Profile

    private var profileSection: some View {
        FormSection(title: state.t("פרופיל", "Profile")) {
            HStack(alignment: .center, spacing: 16) {
                SealAvatar(name: state.profile.name, key: state.profile.avatar, size: 60 * min(k, 1.2))
                    .animation(.easeInOut(duration: 0.2), value: state.profile.avatar)
                VStack(alignment: .leading, spacing: 4) {
                    FieldCaption(text: state.t("שם", "Name"))
                    TextField(state.t("השם שלך", "Your name"), text: $nameDraft)
                        .font(.fun(19 * k, .semibold))
                        .foregroundStyle(Theme.text)
                        .textFieldStyle(.plain)
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.words)
                        #endif
                        .frame(minHeight: 36)
                        .onSubmit(commitName)
                        .onChange(of: nameDraft) { _, newValue in
                            if newValue.count > OnboardingChoices.maxNameLength {
                                nameDraft = String(newValue.prefix(OnboardingChoices.maxNameLength))
                                return
                            }
                            // Save live, but never an empty name.
                            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !trimmed.isEmpty && trimmed != state.profile.name { state.profile.name = trimmed }
                        }
                    Rectangle()
                        .fill(nameFocused ? Theme.blue.main : Theme.lineStrong)
                        .frame(height: nameFocused ? 2 : 1)
                }
            }
            .rowPadding()

            Rule(inset: 16)

            VStack(alignment: .leading, spacing: 8) {
                FieldCaption(text: state.t("צבע החותם", "Seal colour"))
                SealColorPicker(name: state.profile.name, selection: state.profile.avatar) { pick in
                    state.profile.avatar = pick
                    Feedback.select()
                }
            }
            .rowPadding()
        }
    }

    // MARK: Language

    private var languageSection: some View {
        FormSection(title: state.t("שפה", "Language")) {
            VStack(alignment: .leading, spacing: 12) {
                Text(state.t("שפת הממשק וההסברים. הרומנית תמיד נשארת רומנית.",
                             "Language of the app and explanations. Romanian always stays Romanian."))
                    .font(.fun(14 * k, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 0) {
                    ForEach(AppLang.allCases) { lang in
                        let selected = state.lang == lang
                        Button {
                            guard !selected else { return }
                            Feedback.tap()
                            withAnimation(.easeInOut(duration: 0.2)) { state.profile.lang = lang }
                        } label: {
                            Text(lang.displayName)
                                .font(.fun(17, selected ? .bold : .medium))
                                .foregroundStyle(selected ? Theme.blue.onMain : Theme.blue.ink)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(selected ? Theme.blue.main : Color.clear))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(3)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.cardAlt))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            }
            .rowPadding()
        }
    }

    // MARK: Daily goal

    private var goalSection: some View {
        FormSection(title: state.t("יעד יומי", "Daily goal")) {
            ForEach(Array(OnboardingChoices.goals.enumerated()), id: \.element.id) { i, option in
                if i > 0 { Rule(inset: 16 + 40 + 14) }
                OnboardingGoalRow(option: option, selected: state.profile.dailyGoal == option.xp, k: k) {
                    guard state.profile.dailyGoal != option.xp else { return }
                    Feedback.select()
                    state.profile.dailyGoal = option.xp
                }
            }
        }
    }

    // MARK: Daily reminder

    @State private var reminderDenied = false

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                var c = DateComponents()
                c.hour = state.profile.reminderHour
                c.minute = state.profile.reminderMinute
                return Calendar.current.date(from: c) ?? Date()
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                state.profile.reminderHour = c.hour ?? 19
                state.profile.reminderMinute = c.minute ?? 0
                if state.profile.reminderOn {
                    Reminders.schedule(hour: state.profile.reminderHour, minute: state.profile.reminderMinute, lang: state.lang)
                }
            })
    }

    private var reminderToggle: Binding<Bool> {
        Binding(
            get: { state.profile.reminderOn },
            set: { on in
                if on {
                    Reminders.enable(hour: state.profile.reminderHour, minute: state.profile.reminderMinute, lang: state.lang) { granted in
                        state.profile.reminderOn = granted
                        reminderDenied = !granted
                    }
                } else {
                    state.profile.reminderOn = false
                    Reminders.disable()
                }
                Feedback.tap()
            })
    }

    private var reminderSection: some View {
        FormSection(title: state.t("תזכורת יומית", "Daily reminder")) {
            ToggleRow(symbol: "bell.fill", accent: Theme.orange,
                      title: state.t("להזכיר לי ללמוד", "Remind me to study"),
                      subtitle: state.t("התראה אחת ביום, בשעה שתבחרו. כך שומרים על הרצף.",
                                        "One notification a day at the time you choose. It keeps the streak alive."),
                      isOn: reminderToggle, k: k)
            if state.profile.reminderOn {
                Rule(inset: Rule.tileInset)
                HStack(spacing: 14) {
                    GlyphTile(icon: "clock.fill", accent: Theme.orange, size: 40)
                    DatePicker(state.t("שעה", "Time"), selection: reminderTime, displayedComponents: .hourAndMinute)
                        .font(.fun(17 * k, .semibold))
                        .foregroundStyle(Theme.text)
                }
                .rowPadding()
            }
            if reminderDenied {
                Rule(inset: 16)
                Label(state.t("ההתראות חסומות. אפשר לאשר בהגדרות האייפון ← Pașaport ← התראות.",
                              "Notifications are blocked. Allow them in iPhone Settings → Pașaport → Notifications."),
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.fun(13 * k, .medium))
                    .foregroundStyle(Theme.orange.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .rowPadding()
            }
        }
    }

    // MARK: Sound & voice

    private func profileToggle(_ keyPath: WritableKeyPath<Profile, Bool>) -> Binding<Bool> {
        Binding(
            get: { state.profile[keyPath: keyPath] },
            set: { newValue in
                state.profile[keyPath: keyPath] = newValue
                Feedback.apply(profile: state.profile)
                if newValue { Feedback.tap() }
            })
    }

    private var soundSection: some View {
        FormSection(title: state.t("צלילים וקול", "Sound & voice")) {
            ToggleRow(symbol: "speaker.wave.2.fill", accent: Theme.pink,
                      title: state.t("אפקטים קוליים", "Sound effects"),
                      subtitle: nil, isOn: profileToggle(\.soundOn), k: k)
            Rule(inset: Rule.tileInset)
            ToggleRow(symbol: "iphone.radiowaves.left.and.right", accent: Theme.purple,
                      title: state.t("רטט", "Haptics"),
                      subtitle: nil, isOn: profileToggle(\.hapticsOn), k: k)
            Rule(inset: Rule.tileInset)
            ToggleRow(symbol: "play.fill", accent: Theme.blue,
                      title: state.t("השמעת מילים בלחיצה", "Say words when tapped"),
                      subtitle: state.t("לחיצה על מילה או תשובה ברומנית משמיעה אותה", "Tapping a Romanian word or answer says it aloud"),
                      isOn: profileToggle(\.autoSpeak), k: k)
            Rule(inset: Rule.tileInset)
            ToggleRow(symbol: "checkmark.bubble", accent: Theme.teal,
                      title: state.t("השמעת התשובה אחרי בדיקה", "Say the answer after checking"),
                      subtitle: state.t("כבוי: המשפט מושמע רק בלחיצה על הרמקול", "Off: a sentence plays only when you tap its speaker"),
                      isOn: profileToggle(\.speakAnswers), k: k)
            Rule(inset: Rule.tileInset)
            ToggleRow(symbol: "tortoise.fill", accent: Theme.green,
                      title: state.t("דיבור איטי יותר", "Slower speech"),
                      subtitle: state.t("מומלץ בהתחלה — קל יותר לשמוע כל הברה", "Great for beginners — easier to hear every syllable"),
                      isOn: profileToggle(\.slowSpeech), k: k)

            Perforation().padding(.horizontal, 16).padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        Feedback.apply(profile: state.profile)
                        Feedback.correct()
                    } label: {
                        Label(state.t("בדיקת צליל", "Test sound"), systemImage: "bell.fill")
                            .font(.fun(15 * k, .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 46)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle(accent: Theme.blue, radius: Theme.radiusSmall, filled: false, enabled: state.profile.soundOn))
                    .disabled(!state.profile.soundOn)

                    Button {
                        Feedback.apply(profile: state.profile)
                        Speech.shared.speak("Bună ziua! Bine ați venit.")
                    } label: {
                        Label(state.t("בדיקת קול", "Test voice"), systemImage: "waveform")
                            .font(.fun(15 * k, .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 46)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle(accent: Theme.blue, radius: Theme.radiusSmall, filled: false))
                }
                HStack(spacing: 6) {
                    Text(state.t("הקול יאמר:", "The voice says:"))
                        .font(.fun(13 * k, .regular))
                        .foregroundStyle(Theme.textSoft)
                    Text("„Bună ziua! Bine ați venit.”")
                        .font(.print(15 * k, .medium))
                        .foregroundStyle(Theme.text)
                        .romanian()
                }
            }
            .rowPadding()

            if !Speech.shared.hasRomanianVoice {
                voiceHelp
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
            }
        }
    }

    private var voiceHelp: some View {
        let steps: [String] = [
            state.t("פותחים את אפליקציית ההגדרות של המכשיר.", "Open the device's Settings app."),
            state.t("נגישות (Accessibility) ← תוכן מדובר (Spoken Content) ← קולות (Voices).", "Accessibility → Spoken Content → Voices."),
            state.t("בוחרים רומנית (Română) ומורידים את הקול Ioana — הגרסה המשופרת (Enhanced) נשמעת הכי טוב.",
                    "Choose Romanian (Română) and download the Ioana voice — the Enhanced version sounds best."),
            state.t("חוזרים לכאן, סוגרים את האפליקציה ופותחים אותה מחדש.", "Come back, then close and reopen the app."),
        ]
        return VStack(alignment: .leading, spacing: 10) {
            Label(state.t("לא נמצא קול רומני במכשיר", "No Romanian voice on this device"), systemImage: "exclamationmark.triangle.fill")
                .font(.fun(15 * k, .bold))
                .foregroundStyle(Theme.orange.ink)
            Text(state.t("בלי קול רומני ההשמעה תישמע מוזרה. כך מורידים קול טוב יותר:",
                         "Without a Romanian voice, audio will sound odd. Here's how to get a better one:"))
                .font(.fun(13 * k, .regular))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(i + 1)")
                        .font(.fun(13 * k, .bold))
                        .foregroundStyle(Theme.orange.ink)
                        .monospacedDigit()
                        .frame(width: 22 * k, height: 22 * k)
                        .overlay(Circle().strokeBorder(Theme.orange.ink, lineWidth: 1.2))
                    Text(step)
                        .font(.fun(13 * k, .medium))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous).fill(Theme.orange.soft))
    }

    // MARK: Lessons

    private var lessonsSection: some View {
        FormSection(title: state.t("שיעורים", "Lessons")) {
            ToggleRow(symbol: "lock.open.fill", accent: Theme.green,
                      title: state.t("פתיחת כל השיעורים", "Unlock all lessons"),
                      subtitle: state.t("לומדים בקצב של הכיתה? כך אפשר לקפוץ לכל שיעור, גם לא לפי הסדר.",
                                        "Following the class? Open any lesson, even out of order."),
                      isOn: profileToggle(\.unlockAll), k: k)
            Rule(inset: Rule.tileInset)
            ToggleRow(symbol: "graduationcap.fill", accent: Theme.purple,
                      title: state.t("מצב מורה", "Teacher mode"),
                      subtitle: state.t("כלים לקבלת קודי התקדמות מהתלמידים ולמעקב אחריהם.",
                                        "Tools for receiving your students' progress codes and following along."),
                      isOn: profileToggle(\.isTeacher), k: k)
        }
    }

    // MARK: Reset

    private var resetSection: some View {
        FormSection(title: state.t("איפוס", "Reset")) {
            VStack(alignment: .leading, spacing: 12) {
                Text(state.t("מתחילים מאפס: הנקודות, השיעורים והחותמות יימחקו. השם וההגדרות יישארו.",
                             "Start over: XP, lessons and stamps are erased. Your name and settings stay."))
                    .font(.fun(14 * k, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
                BigButton(title: state.t("איפוס ההתקדמות", "Reset progress"), accent: Theme.red, filled: false, icon: "arrow.counterclockwise") {
                    confirmReset = true
                }
                if resetDone {
                    Label(state.t("ההתקדמות אופסה. מתחילים מחדש.", "Progress reset. Fresh start."), systemImage: "checkmark.circle.fill")
                        .font(.fun(14 * k, .semibold))
                        .foregroundStyle(Theme.green.ink)
                        .transition(.opacity)
                }
            }
            .rowPadding()
        }
    }

    // MARK: About

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        if let build = info?["CFBundleVersion"] as? String, build != version { return "\(version) (\(build))" }
        return version
    }

    private var aboutSection: some View {
        FormSection(title: state.t("אודות", "About")) {
            HStack(spacing: 14) {
                Mascot(mood: .wink, size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pașaport")
                        .font(.print(22 * k, .bold))
                        .foregroundStyle(Theme.text)
                        .romanian()
                    Text(state.t("גרסה \(versionText)", "Version \(versionText)"))
                        .font(.fun(13 * k, .medium))
                        .foregroundStyle(Theme.textSoft)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .rowPadding()

            Rule(inset: 16)

            VStack(alignment: .leading, spacing: 12) {
                aboutLine("backpack.fill", state.t("כלי עזר לא רשמי ללימוד, שנבנה במיוחד עבור הקורס של הקבוצה שלנו.",
                                                   "An unofficial study aid, built especially for our group's course."))
                aboutLine("building.columns.fill", state.t("הראיון עצמו נערך ומוכרע על ידי הרשויות ברומניה בלבד.",
                                                           "The interview itself is run and decided solely by the Romanian authorities."))
                aboutLine("calendar", state.t("העובדות על רומניה נבדקו ב־2026. בעלי תפקידים עשויים להתחלף — כדאי לוודא לפני הראיון.",
                                              "Facts about Romania were checked in 2026. Office-holders can change — double-check before the interview."))
                aboutLine("waveform", state.t("הקול הרומני: Liana עבור Piper, מאת eduardem, ברישיון CC BY-NC 4.0 (שימוש לא מסחרי).",
                                              "Romanian voice: Liana for Piper, by eduardem, licensed CC BY-NC 4.0 (non-commercial use)."))
                aboutLine("character.book.closed", state.t("פירושי המילים נכתבו לכל משפט בנפרד ונבדקו מול ויקימילון (Wiktionary, רישיון CC BY-SA).",
                                                           "Word meanings are written sentence by sentence and cross-checked against Wiktionary (CC BY-SA)."))
                aboutLine("heart.fill", state.t("בחינם ובלי הגבלה.", "Free and unlimited."))
                Text("Mult succes la interviu!")
                    .font(.print(17 * k, .semibold))
                    .italic()
                    .foregroundStyle(Theme.burgundy.ink)
                    .romanian()
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 4)
            }
            .rowPadding()
        }
    }

    private func aboutLine(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.textSoft)
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(text)
                .font(.fun(14 * k, .regular))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Helpers

    private func commitName() {
        let trimmed = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            nameDraft = state.profile.name
        } else {
            if trimmed != state.profile.name { state.profile.name = trimmed }
            nameDraft = trimmed
        }
        nameFocused = false
    }
}

// MARK: - Pieces

/// A section of the form: a stitched heading above one sheet of paper holding ruled rows.
private struct FormSection<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: title)
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .card(padding: 0)
        }
    }
}

/// Small caption above a form value, as on a passport data page.
private struct FieldCaption: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.fun(12, .medium))
            .foregroundStyle(Theme.textSoft)
    }
}

/// Hairline between rows.
private struct Rule: View {
    /// Where text starts in a row that leads with a pictogram tile.
    static let tileInset: CGFloat = 16 + 40 + 14
    var inset: CGFloat
    var body: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: 1)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

private extension View {
    func rowPadding() -> some View {
        padding(.horizontal, 16).padding(.vertical, 14)
    }
}

/// A switch row led by a pictogram tile.
private struct ToggleRow: View {
    var symbol: String
    var accent: Accent
    var title: String
    var subtitle: String?
    @Binding var isOn: Bool
    var k: CGFloat

    var body: some View {
        HStack(spacing: 14) {
            GlyphTile(icon: symbol, accent: accent, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.fun(17 * k, .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .font(.fun(13 * k, .regular))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Theme.blue.main)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 60)
    }
}
