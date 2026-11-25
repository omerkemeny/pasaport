import SwiftUI

// MARK: - Shared choices (also used by SettingsView)

/// One daily-goal option: XP target with an approximate time, a pictogram and a label.
struct OnboardingGoal: Identifiable, Hashable {
    let xp: Int
    let minutes: Int
    /// SF Symbol name.
    let icon: String
    let title: LText
    let subtitle: LText
    var id: Int { xp }
}

enum OnboardingChoices {
    /// Wax-seal colours the learner can pick for their avatar.
    static var avatars: [String] { SealAvatar.colorKeys }

    static let goals: [OnboardingGoal] = [
        OnboardingGoal(xp: 10, minutes: 3, icon: "cup.and.saucer.fill",
                       title: LText(he: "בנחת", en: "Casual"),
                       subtitle: LText(he: "כמו הפסקת קפה", en: "A coffee-break habit")),
        OnboardingGoal(xp: 20, minutes: 5, icon: "figure.walk",
                       title: LText(he: "קבוע", en: "Steady"),
                       subtitle: LText(he: "צעד קטן כל יום", en: "A little every day")),
        OnboardingGoal(xp: 30, minutes: 10, icon: "target",
                       title: LText(he: "רציני", en: "Serious"),
                       subtitle: LText(he: "מתכוננים לראיון ברצינות", en: "Getting interview-ready")),
        OnboardingGoal(xp: 50, minutes: 15, icon: "flame.fill",
                       title: LText(he: "על מלא", en: "Intense"),
                       subtitle: LText(he: "הראיון כבר ממש קרוב", en: "The interview is coming up soon")),
    ]

    static let maxNameLength = 24
}

// MARK: - Onboarding

/// First-run flow, told as a passport: the cover (welcome + language), then the pages inside —
/// the holder's page (name + seal), how it works, and the daily goal. Pages turn like a passport's.
struct OnboardingView: View {
    var onDone: () -> Void

    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var scaled: CGFloat = 1

    @State private var page: Int
    @State private var forward = true
    @State private var name = ""
    @State private var avatar = "burgundy"
    @State private var goal = 30
    @State private var isTeacher = false
    @State private var loaded = false
    @State private var finishing = false
    @State private var rosetteDrawn: CGFloat = 0
    @FocusState private var nameFocused: Bool

    private let pageCount = 4
    private var k: CGFloat { min(max(scaled, 0.85), 1.4) }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canContinue: Bool { page != 1 || !trimmedName.isEmpty }

    /// `startStep` lets previews and the screenshot harness open a later page.
    init(onDone: @escaping () -> Void, startStep: Int = 0) {
        self.onDone = onDone
        _page = State(initialValue: min(max(startStep, 0), 3))
    }

    var body: some View {
        ZStack {
            // The open passport: burgundy leather behind the pages.
            Theme.passport.main.ignoresSafeArea()

            ZStack {
                Group {
                    if page == 0 {
                        coverPage
                    } else {
                        insidePage
                    }
                }
                .id(page)
                .transition(pageTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay { if finishing { welcomeStamp } }
        .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        .onAppear(perform: load)
    }

    /// Gold foil as a button ink: pale foil face with burgundy lettering.
    private static let foil = Accent(main: Theme.passport.onMain, shadow: Theme.gold.shadow, soft: Theme.gold.soft,
                                     ink: Theme.gold.ink, onMain: Color(hex: 0x5A1220))

    private var pageTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return forward ? .pageTurn : .pageTurnBack
    }

    // MARK: Cover

    private var coverPage: some View {
        let gold = Theme.passport.onMain
        return VStack(spacing: 0) {
            GeometryReader { geo in
            ScrollView {
                VStack(spacing: 18) {
                    Spacer(minLength: 24)
                    Text("ROMÂNIA")
                        .font(.print(22 * min(k, 1.2), .bold))
                        .tracking(7)
                        .foregroundStyle(gold)

                    ZStack {
                        Rosette(petals: 18, depth: 0.28, strands: 4)
                            .trim(from: 0, to: rosetteDrawn)
                            .stroke(gold.opacity(0.85), lineWidth: 0.9)
                        Rosette(petals: 9, depth: 0.22, strands: 2)
                            .trim(from: 0, to: rosetteDrawn)
                            .stroke(gold.opacity(0.7), lineWidth: 0.8)
                            .padding(34)
                        Circle()
                            .strokeBorder(gold.opacity(0.8), lineWidth: 1.2)
                            .padding(58)
                        RomaniaShape()
                            .stroke(gold, lineWidth: 1.4)
                            .aspectRatio(RomaniaGeo.aspect, contentMode: .fit)
                            .padding(72)
                    }
                    .frame(width: 190 * min(k, 1.15), height: 190 * min(k, 1.15))
                    .accessibilityHidden(true)

                    Text("PAȘAPORT")
                        .font(.print(30 * min(k, 1.2), .bold))
                        .tracking(9)
                        .foregroundStyle(gold)
                        .accessibilityLabel("Pașaport")

                    Text(state.t("לומדים רומנית לראיון האזרחות — צעד אחר צעד, יחד עם ראסו הלינקס.",
                                 "Learn Romanian for the citizenship interview — step by step, with Râsu the lynx."))
                        .font(.fun(17 * k, .medium))
                        .foregroundStyle(gold.opacity(0.82))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 28)
                        .padding(.top, 4)
                    Spacer(minLength: 16)
                }
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            }

            VStack(spacing: 14) {
                languageTabs
                BigButton(title: state.t("פותחים את הדרכון", "Open the passport"),
                          accent: Self.foil, icon: "book.closed.fill") {
                    go(to: 1)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 26)
            .padding(.top, 8)
            // Râsu peeks in from the right-hand edge of the cover, just above the controls.
            .overlay(alignment: .top) {
                HStack {
                    Spacer()
                    Mascot(mood: .wink, size: 96)
                        .rotationEffect(.degrees(-20))
                        .offset(x: 34, y: -78)
                }
                .environment(\.layoutDirection, .leftToRight)
                .allowsHitTesting(false)
            }
        }
        // Gold foil frame stamped into the leather.
        .background(alignment: .center) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(gold.opacity(0.4), lineWidth: 1)
                .padding(12)
                .ignoresSafeArea()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.passport.main.ignoresSafeArea())
        .clipped()
        .onAppear(perform: drawRosette)
    }

    private var languageTabs: some View {
        let gold = Theme.passport.onMain
        return VStack(spacing: 8) {
            Text(state.t("שפת הממשק", "App language"))
                .font(.fun(13, .medium))
                .foregroundStyle(gold.opacity(0.75))
            HStack(spacing: 0) {
                ForEach(AppLang.allCases) { lang in
                    let selected = state.lang == lang
                    Button {
                        guard state.lang != lang else { return }
                        Feedback.tap()
                        withAnimation(.easeInOut(duration: 0.2)) { state.profile.lang = lang }
                    } label: {
                        Text(lang.displayName)
                            .font(.fun(17, selected ? .bold : .medium))
                            .foregroundStyle(selected ? Theme.passport.main : gold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(selected ? gold : Color.clear))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                }
            }
            .padding(3)
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(gold.opacity(0.6), lineWidth: 1))
        }
    }

    // MARK: Inside pages

    private var insidePage: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    go(to: page - 1)
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.blue.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(finishing)
                .accessibilityLabel(state.t("חזרה", "Back"))
                Spacer()
                Text("Pașaport")
                    .font(.print(14, .semibold))
                    .foregroundStyle(Theme.textSoft)
                    .romanian()
                    .accessibilityHidden(true)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)

            ScrollView {
                Group {
                    switch page {
                    case 1: holderPage
                    case 2: howItWorksPage
                    default: goalPage
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            #if os(iOS)
            .scrollDismissesKeyboard(.interactively)
            #endif

            VStack(spacing: 8) {
                if page == 1 && trimmedName.isEmpty {
                    Text(state.t("צריך שם כדי להמשיך", "Add your name to continue"))
                        .font(.fun(13, .medium))
                        .foregroundStyle(Theme.textSoft)
                }
                BigButton(title: primaryTitle,
                          accent: page == pageCount - 1 ? Theme.burgundy : Theme.blue,
                          enabled: canContinue && !finishing) {
                    if page < pageCount - 1 { go(to: page + 1) } else { finish() }
                }
                HStack {
                    Spacer()
                    // Page number in the outer corner, as on a real passport page.
                    Text("\(page + 1) / \(pageCount)")
                        .font(.print(13, .medium))
                        .foregroundStyle(Theme.textSoft)
                        .monospacedDigit()
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityLabel(state.t("עמוד \(page + 1) מתוך \(pageCount)", "Page \(page + 1) of \(pageCount)"))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            PaperBackground()
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.passport.shadow.opacity(0.5), lineWidth: 1))
                .shadow(color: .black.opacity(0.22), radius: 6, x: 0, y: 2)
        )
        .padding(8)
    }

    private var primaryTitle: String {
        switch page {
        case 1: return state.t("ממשיכים", "Continue")
        case 2: return state.t("הבנתי", "Got it")
        default: return state.t("יאללה, מתחילים", "Let's go")
        }
    }

    // MARK: Page 2 · Holder's page

    private var holderPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(state.t("דף בעל הדרכון", "Holder's page"))
                    .font(.fun(28 * k, .heavy))
                    .foregroundStyle(Theme.text)
                Text(state.t("איך לקרוא לך, ובאיזה צבע תהיה החותמת שלך?", "What should we call you, and what colour is your seal?"))
                    .font(.fun(15 * k, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 16) {
                    // The photo slot holds the seal.
                    ZStack {
                        RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.cardAlt)
                        RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Theme.lineStrong, lineWidth: 1)
                        SealAvatar(name: trimmedName, key: avatar, size: 72 * min(k, 1.2))
                    }
                    .frame(width: 96 * min(k, 1.2), height: 120 * min(k, 1.2))
                    .animation(.easeInOut(duration: 0.2), value: avatar)
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 14) {
                        fieldCaption(state.t("שם", "Name"), "Nume")
                        nameField
                        fieldCaption(state.t("סוג", "Type"), "Tip")
                        Text("P")
                            .font(.print(17, .semibold))
                            .foregroundStyle(Theme.text)
                            .padding(.top, -10)
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)

                Rectangle().fill(Theme.line).frame(height: 1)

                VStack(alignment: .leading, spacing: 10) {
                    fieldCaption(state.t("צבע החותם", "Seal colour"), "Sigiliu")
                    SealColorPicker(name: trimmedName, selection: avatar) { pick in
                        avatar = pick
                        Feedback.select()
                    }
                }
                .padding(16)

                mrzLines
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.cardAlt.opacity(0.7))
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .card(padding: 0)
        }
    }

    /// Bilingual field caption, like the printed labels on a passport data page.
    private func fieldCaption(_ text: String, _ romanian: String) -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(.fun(12, .medium))
                .foregroundStyle(Theme.textSoft)
            Text(romanian)
                .font(.print(12, .regular))
                .italic()
                .foregroundStyle(Theme.textSoft.opacity(0.8))
                .romanian()
                .accessibilityHidden(true)
        }
    }

    /// The machine-readable zone at the foot of the data page.
    private var mrzLines: some View {
        let latin = trimmedName.uppercased().unicodeScalars.filter { ("A"..."Z").contains($0) }
        let core = "P<ROU<<" + String(String.UnicodeScalarView(latin))
        let line1 = String((core + String(repeating: "<", count: 30)).prefix(30))
        let line2 = String(("PASAPORT<ROMANA<<" + String(repeating: "<", count: 30)).prefix(30))
        return VStack(alignment: .leading, spacing: 2) {
            Text(line1)
            Text(line2)
        }
        .font(.system(size: 13, weight: .medium, design: .monospaced))
        .foregroundStyle(Theme.textSoft)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .environment(\.layoutDirection, .leftToRight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(state.t("השם שלך", "Your name"), text: $name)
                .font(.fun(22 * k, .bold))
                .foregroundStyle(Theme.text)
                .focused($nameFocused)
                .submitLabel(.done)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.words)
                .textContentType(.givenName)
                #endif
                .textFieldStyle(.plain)
                .frame(minHeight: 36)
                .onSubmit { nameFocused = false }
                .onChange(of: name) { _, newValue in
                    if newValue.count > OnboardingChoices.maxNameLength {
                        name = String(newValue.prefix(OnboardingChoices.maxNameLength))
                    }
                }
            Rectangle()
                .fill(nameFocused ? Theme.blue.main : Theme.lineStrong)
                .frame(height: nameFocused ? 2 : 1)
        }
        .padding(.top, -10)
    }

    // MARK: Page 3 · How it works

    private var howItWorksPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(state.t("ככה זה עובד", "How it works"))
                        .font(.fun(28 * k, .heavy))
                        .foregroundStyle(Theme.text)
                    Text(state.t("שלוש תחנות בדרך לראיון.", "Three stops on the way to the interview."))
                        .font(.fun(15 * k, .medium))
                        .foregroundStyle(Theme.textSoft)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Mascot(mood: .wink, size: 64)
            }

            VStack(alignment: .leading, spacing: 0) {
                RouteStop(symbol: "map.fill", accent: Theme.blue, tilt: -7, isLast: false,
                          title: state.t("מפת דרכים וחותמות בדרכון", "Roadmap & passport stamps"),
                          detail: state.t("מתקדמים שיעור אחרי שיעור לאורך המסלול. על כל יחידה שמסיימים מקבלים חותמת בדרכון.",
                                          "Move along the map lesson by lesson. Finish a unit and earn a stamp in your passport."),
                          k: k)
                RouteStop(symbol: "mic.fill", accent: Theme.burgundy, tilt: 5, isLast: false,
                          title: state.t("מורה פרטי וסימולציית ראיון", "Tutor chat & mock interview"),
                          detail: state.t("מתרגלים שיחה ברומנית עם Râsu, המורה הווירטואלי, ועושים ראיון ניסיון כמו האמיתי.",
                                          "Practise conversation with the tutor and rehearse a full interview, just like the real one."),
                          k: k)
                RouteStop(symbol: "square.and.arrow.up", accent: Theme.green, tilt: -3, isLast: true,
                          title: state.t("משתפים את המורה בכיתה", "Share with your teacher"),
                          detail: state.t("שולחים למורה קוד התקדמות בלחיצה אחת, כדי שהשיעור הבא יתמקד במה שבאמת צריך.",
                                          "Send your teacher a progress code in one tap, so class can focus on what you really need."),
                          k: k)
            }

            HStack(spacing: 10) {
                StitchMark(color: Theme.burgundy.main).frame(width: 22, height: 10)
                Text(state.t("והכול בחינם ובלי הגבלה — מתרגלים כמה שרוצים.", "All free and unlimited — practise as much as you like."))
                    .font(.fun(15 * k, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Page 4 · Goal + teacher

    private var goalPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(state.t("כמה ללמוד ביום?", "How much a day?"))
                    .font(.fun(28 * k, .heavy))
                    .foregroundStyle(Theme.text)
                Text(state.t("אפשר לשנות בכל רגע בהגדרות. ואין תקרה — תמיד אפשר להמשיך לתרגל.",
                             "You can change it anytime in Settings. And there's no cap — you can always keep going."))
                    .font(.fun(15 * k, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 0) {
                ForEach(Array(OnboardingChoices.goals.enumerated()), id: \.element.id) { i, option in
                    if i > 0 { OnboardingRule() }
                    OnboardingGoalRow(option: option, selected: goal == option.xp, k: k) {
                        guard goal != option.xp else { return }
                        Feedback.select()
                        goal = option.xp
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .card(padding: 0)

            HStack(spacing: 14) {
                GlyphTile(icon: "graduationcap.fill", accent: Theme.purple, size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.t("אני המורה", "I am the teacher"))
                        .font(.fun(17 * k, .bold))
                        .foregroundStyle(Theme.text)
                    Text(state.t("מקבלים קודי התקדמות מהתלמידים ורואים איך כל אחד מתקדם.",
                                 "Receive progress codes from your students and see how each one is doing."))
                        .font(.fun(13 * k, .regular))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Toggle(state.t("אני המורה", "I am the teacher"), isOn: $isTeacher)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(Theme.blue.main)
            }
            .frame(maxWidth: .infinity)
            .card(padding: 16)
        }
    }

    // MARK: Finish

    private var welcomeStamp: some View {
        ZStack {
            Theme.bg.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 22) {
                let stamp = InkStamp(text: "BINE AȚI VENIT", accent: Theme.burgundy, size: 26, tilt: -9)
                if reduceMotion {
                    stamp.transition(.opacity)
                } else {
                    stamp.stampIn()
                }
                Text(state.t("ברוכים הבאים, \(trimmedName)", "Welcome, \(trimmedName)"))
                    .font(.fun(20, .bold))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
        }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }

    // MARK: Logic

    private func drawRosette() {
        guard rosetteDrawn < 1 else { return }
        if reduceMotion {
            rosetteDrawn = 1
        } else {
            withAnimation(.easeInOut(duration: 0.8)) { rosetteDrawn = 1 }
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let p = state.profile
        name = p.name
        avatar = SealAvatar.colorKeys.contains(p.avatar) ? p.avatar : "burgundy"
        goal = OnboardingChoices.goals.contains { $0.xp == p.dailyGoal } ? p.dailyGoal : 30
        isTeacher = p.isTeacher
        if page != 0 { rosetteDrawn = 1 }
    }

    private func go(to target: Int) {
        let clamped = min(max(target, 0), pageCount - 1)
        guard clamped != page, !finishing else { return }
        nameFocused = false
        Feedback.tap()
        // Set the direction first so the outgoing page picks up the right transition.
        forward = clamped > page
        DispatchQueue.main.async {
            withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .easeInOut(duration: 0.55)) { page = clamped }
        }
    }

    private func finish() {
        guard !finishing, !trimmedName.isEmpty else {
            if trimmedName.isEmpty { go(to: 1) }
            return
        }
        var p = state.profile
        p.name = trimmedName
        p.avatar = avatar
        p.dailyGoal = goal
        p.isTeacher = isTeacher
        Feedback.apply(profile: p)
        p.onboarded = true
        let finished = p
        withAnimation(.easeOut(duration: 0.15)) { finishing = true }
        // The stamp lands, then into the app (setting `onboarded` swaps the root view).
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { Feedback.stamp() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            state.profile = finished
            onDone()
        }
    }
}

private extension AnyTransition {
    /// Turning back a page: the mirror of `.pageTurn`.
    static var pageTurnBack: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: PageTurn(angle: -38, leading: true), identity: PageTurn(angle: 0, leading: true)),
            removal: .modifier(active: PageTurn(angle: 52, leading: false), identity: PageTurn(angle: 0, leading: false)))
    }
}

// MARK: - Pieces

/// Choice of wax-seal colours for the learner's avatar, each showing their initial. Shared with SettingsView.
struct SealColorPicker: View {
    @Environment(AppState.self) private var state
    var name: String
    var selection: String
    var onPick: (String) -> Void

    private static let names: [String: LText] = [
        "burgundy": LText(he: "בורדו", en: "Burgundy"), "blue": LText(he: "כחול", en: "Blue"),
        "green": LText(he: "ירוק", en: "Green"), "gold": LText(he: "זהב", en: "Gold"),
        "purple": LText(he: "סגול", en: "Purple"), "teal": LText(he: "טורקיז", en: "Teal"),
        "orange": LText(he: "כתום", en: "Orange"), "pink": LText(he: "ורוד", en: "Pink"),
    ]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 8) {
            // Old emoji avatars display as burgundy, so that is the one shown as chosen.
            let current = SealAvatar.colorKeys.contains(selection) ? selection : "burgundy"
            ForEach(SealAvatar.colorKeys, id: \.self) { key in
                let selected = key == current
                Button {
                    guard key != current else { return }
                    onPick(key)
                } label: {
                    SealAvatar(name: name, key: key, size: 42)
                        .padding(5)
                        .overlay(
                            Circle().strokeBorder(selected ? SealAvatar.accent(for: key).ink : Color.clear, lineWidth: 2)
                        )
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.t(Self.names[key] ?? LText(he: key, en: key)))
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            }
        }
    }
}

/// Hairline between rows of a ruled sheet.
private struct OnboardingRule: View {
    var body: some View {
        Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 16 + 40 + 14)
    }
}

/// One daily-goal choice as a row of a ruled sheet; shared with SettingsView.
struct OnboardingGoalRow: View {
    @Environment(AppState.self) private var state
    var option: OnboardingGoal
    var selected: Bool
    var k: CGFloat = 1
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                GlyphTile(icon: option.icon, accent: Theme.blue, size: 40, filled: selected)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.t(option.title))
                        .font(.fun(17 * k, .bold))
                        .foregroundStyle(Theme.text)
                    Text(state.t(option.subtitle))
                        .font(.fun(13 * k, .regular))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(option.xp) XP")
                        .font(.fun(15 * k, .bold))
                        .foregroundStyle(selected ? Theme.blue.ink : Theme.text)
                        .monospacedDigit()
                    Text(state.t("≈ \(option.minutes) דק׳", "≈ \(option.minutes) min"))
                        .font(.fun(12 * k, .medium))
                        .foregroundStyle(Theme.textSoft)
                        .monospacedDigit()
                }
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(selected ? Theme.blue.main : Theme.lineStrong)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 60)
            .background(selected ? Theme.blue.soft.opacity(0.5) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// One stop on the "How it works" route: a hand-stamped postmark joined to the next by a dashed track.
private struct RouteStop: View {
    var symbol: String
    var accent: Accent
    var tilt: Double
    var isLast: Bool
    var title: String
    var detail: String
    var k: CGFloat

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 0) {
                ZStack {
                    Circle().fill(accent.soft.opacity(0.6))
                    Circle().strokeBorder(accent.ink, lineWidth: 2.5)
                    Circle()
                        .strokeBorder(accent.ink.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [2.5, 2.5]))
                        .padding(6)
                    Image(systemName: symbol)
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(accent.ink)
                }
                .frame(width: 62, height: 62)
                .rotationEffect(.degrees(tilt))
                if !isLast {
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: 2)
                        .frame(minHeight: 22, maxHeight: .infinity)
                        .overlay(
                            Line()
                                .stroke(Theme.lineStrong, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 6]))
                        )
                        .padding(.vertical, 4)
                }
            }
            .frame(width: 62)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.fun(17 * k, .bold))
                    .foregroundStyle(Theme.text)
                Text(detail)
                    .font(.fun(14 * k, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 8)
            .padding(.bottom, isLast ? 0 : 18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            return p
        }
    }
}
