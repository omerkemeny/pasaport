import SwiftUI

// The tutor tab, staged as the consulate desk inside a passport:
//  • the officer's questions arrive as typed slips torn from a pad (perforated stub, serif Romanian),
//  • the learner's answers are written on tinted strips on the trailing side,
//  • a graded answer gets an ink-stamp verdict ("CORECT" / "ÎNCĂ O DATĂ"),
//  • Râsu's coaching sits in the margin beside his face,
//  • explanations are passport pages with ruled examples and ledgers.

/// Root of the "Tutor" tab: a scripted private tutor with Râsu.
struct TutorView: View {
    @Environment(AppState.self) private var state
    @Environment(Router.self) private var router
    @State private var engine: TutorEngine?

    init() {
        _engine = State(initialValue: nil)
    }

    /// Opens on a prepared conversation (screenshots and previews).
    init(engine prepared: TutorEngine) {
        _engine = State(initialValue: prepared)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let engine {
                    TutorChatScreen(engine: engine)
                } else {
                    Color.clear
                }
            }
            .screenBackground()
            .navigationTitle("Râsu")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Feedback.tap()
                        Speech.shared.stop()
                        engine?.reset()
                    } label: {
                        Label(state.t("שיחה חדשה", "New chat"), systemImage: "square.and.pencil")
                    }
                    .disabled(engine?.isEmpty ?? true)
                }
            }
        }
        .onAppear {
            if engine == nil { engine = TutorEngine(state: state) }
            consumeRequest()
        }
        .onChange(of: router.tutorRequest) { _, _ in consumeRequest() }
    }

    private func consumeRequest() {
        guard let request = router.tutorRequest else { return }
        if engine == nil { engine = TutorEngine(state: state) }
        router.tutorRequest = nil
        engine?.handle(request)
    }
}

// MARK: - Layout vocabulary

/// How a message is set on the page.
private enum TutorForm: Equatable {
    /// A new round begins: a chapter heading.
    case chapter
    /// The learner's answer or action.
    case reply
    /// A question slip (the officer's, or a quiz question).
    case slip
    /// An explanation page.
    case page
    /// The end-of-round page.
    case summary
    /// Râsu's margin note.
    case note

    init(_ m: TutorMessage) {
        if m.isChapter {
            self = .chapter
        } else if !m.isTutor {
            self = .reply
        } else {
            switch m.tone {
            case .question: self = .slip
            case .card: self = .page
            case .summary: self = .summary
            case .plain, .praise, .nudge, .reveal: self = .note
            }
        }
    }
}

private enum Ink {
    /// Hebrew from `state.t` keeps every Romanian run inside a left-to-right isolate (U+2066 … U+2069);
    /// tinting those runs gives the same result as `AppState.rich` for text that is already localized.
    static func tinted(_ s: String, tint: Color = Theme.blue.ink) -> AttributedString {
        guard s.unicodeScalars.contains("\u{2066}") else { return AttributedString(s) }
        var out = AttributedString()
        var run = String.UnicodeScalarView()
        var latin = false
        func flush() {
            guard !run.isEmpty else { return }
            var part = AttributedString(String(run))
            if latin { part.foregroundColor = tint }
            out += part
            run = String.UnicodeScalarView()
        }
        for u in s.unicodeScalars {
            if u == "\u{2066}" {
                flush()
                latin = true
                run.append(u)
            } else if u == "\u{2069}" {
                run.append(u)
                flush()
                latin = false
            } else {
                run.append(u)
            }
        }
        flush()
        return out
    }

    /// The learner's writing strip: ink-blue wash on the paper, a warmer wash on the burgundy cover.
    static let strip = Color(light: 0xE3EAF5, dark: 0x3A2027)

    /// Symbols for the few pictogram cells in guide tables (the content stores emoji).
    static func tableSymbol(_ cell: String) -> String {
        let key = String(String.UnicodeScalarView(cell.unicodeScalars.filter { $0.value != 0xFE0F })).trimmingCharacters(in: .whitespaces)
        switch key {
        case "\u{2600}": return "sun.max.fill"
        case "\u{1F306}": return "sunset.fill"
        case "\u{1F319}": return "moon.fill"
        default: return Glyphs.symbol(for: key)
        }
    }

    static func isPictogram(_ cell: String) -> Bool {
        // Variation selectors and joiners are "marks", which `alphanumerics` counts; look at the rest.
        let scalars = cell.unicodeScalars.filter { $0.value != 0xFE0F && $0.value != 0x200D && !CharacterSet.whitespaces.contains($0) }
        return !scalars.isEmpty && !scalars.contains { CharacterSet.alphanumerics.contains($0) }
    }
}

// MARK: - Chat screen

private struct TutorChatScreen: View {
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable var engine: TutorEngine
    @State private var draft = ""
    @State private var dictation = Dictation()
    @FocusState private var focused: Bool

    private let bottomID = "tutor-bottom"

    var body: some View {
        ZStack {
            if engine.isEmpty {
                TutorStartScreen(engine: engine)
                    .transition(.opacity)
            } else {
                VStack(spacing: 0) {
                    transcript
                    TutorReplyTags(engine: engine)
                    composer
                }
                .transition(reduceMotion ? .opacity : .pageTurn)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.42), value: engine.isEmpty)
        .onDisappear { dictation.stop() }
        .onChange(of: engine.expectsRomanian) { _, romanian in if !romanian { dictation.stop() } }
        .onChange(of: engine.isEmpty) { _, empty in if empty { dictation.stop() } }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.32, dampingFraction: 0.88), value: engine.quickReplies)
        .sheet(isPresented: $engine.showUnitPicker) {
            TutorUnitPicker { unit in
                engine.start(.explain(unitId: unit.id))
            }
            .environment(state)
            .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        }
    }

    // MARK: Transcript

    /// Each message arrives once: a short rise out of the page and a fade, because it answers the learner.
    private var arrival: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .offset(y: 14).combined(with: .opacity), removal: .opacity)
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                let messages = engine.messages
                let verdicts = TutorChatScreen.verdicts(messages)
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                        TutorRow(message: message, verdict: verdicts[message.id], showFace: showsFace(at: index, in: messages))
                            .padding(.top, gap(above: index, in: messages))
                            .id(message.id)
                            .transition(arrival)
                    }
                    if engine.isTyping {
                        TutorTypingRow()
                            .padding(.top, 14)
                            .transition(.opacity)
                    }
                    Color.clear.frame(height: 1).id(bottomID)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 10)
                .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 0.88), value: messages.count)
                .animation(.easeInOut(duration: 0.2), value: engine.isTyping)
            }
            #if os(iOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .onAppear { proxy.scrollTo(bottomID, anchor: .bottom) }
            .onChange(of: engine.messages.count) { old, new in
                scrollToBottom(proxy)
                announce(from: old, to: new)
            }
            .onChange(of: engine.isTyping) { _, _ in scrollToBottom(proxy) }
            .onChange(of: engine.quickReplies) { _, _ in scrollToBottom(proxy) }
            .onChange(of: focused) { _, isFocused in if isFocused { scrollToBottom(proxy, delay: 0.3) } }
        }
    }

    /// The verdict for each learner reply: the cue of the first tutor message that answers it.
    /// It only exists once that message has been delivered, so the stamp lands together with the sound.
    static func verdicts(_ messages: [TutorMessage]) -> [Int: TutorMessage.Cue] {
        var out: [Int: TutorMessage.Cue] = [:]
        var open: Int?
        for m in messages {
            if m.isChapter {
                open = nil
            } else if !m.isTutor {
                open = m.id
            } else if let cue = m.cue, let id = open {
                out[id] = cue
                open = nil
            }
        }
        return out
    }

    /// Râsu's face opens each run of margin notes.
    private func showsFace(at index: Int, in msgs: [TutorMessage]) -> Bool {
        guard TutorForm(msgs[index]) == .note else { return false }
        return index == 0 || TutorForm(msgs[index - 1]) != .note
    }

    private func gap(above index: Int, in msgs: [TutorMessage]) -> CGFloat {
        guard index > 0 else { return 0 }
        let prev = TutorForm(msgs[index - 1]), cur = TutorForm(msgs[index])
        switch (prev, cur) {
        case (_, .chapter): return 30
        case (.chapter, _): return 16
        case (.note, .note): return 10
        case (_, .reply): return 18
        case (.reply, _): return 18
        default: return 14
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, delay: Double = 0.05) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(bottomID, anchor: .bottom) }
        }
    }

    /// Sound / haptics and auto-speech for messages that just appeared.
    private func announce(from old: Int, to new: Int) {
        guard new > old, old >= 0, new <= engine.messages.count else { return }
        let fresh = engine.messages[old..<new]
        if fresh.contains(where: { $0.cue == .correct }) {
            Feedback.correct()
        } else if fresh.contains(where: { $0.cue == .wrong }) {
            Feedback.wrong()
        }
        guard let last = fresh.last(where: { $0.speechText != nil }), let text = last.speechText else { return }
        if last.listenOnly || state.profile.autoSpeak {
            Speech.shared.speak(text, after: 0.2)
        }
    }

    // MARK: Composer

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var composer: some View {
        VStack(spacing: 8) {
            if engine.expectsRomanian, focused {
                diacriticKeys
            }
            if dictation.isListening {
                Text(dictation.transcript.isEmpty ? state.t("מקשיב… דברו ברומנית", "Listening… speak Romanian") : dictation.transcript)
                    .font(.fun(14, .semibold))
                    .foregroundStyle(Theme.purple.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if dictation.status == .denied || dictation.status == .unavailable {
                Text(dictation.status == .denied
                     ? state.t("אין הרשאה למיקרופון. אפשר לאשר בהגדרות האייפון ← Pașaport.", "No microphone permission. Enable it in iPhone Settings → Pașaport.")
                     : state.t("זיהוי דיבור ברומנית לא זמין כרגע (נדרש אינטרנט).", "Romanian speech recognition is unavailable right now (needs internet)."))
                    .font(.fun(12, .medium))
                    .foregroundStyle(Theme.orange.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                if engine.expectsRomanian, dictation.isSupported {
                    // Answer by voice: Romanian speech-to-text fills the message box.
                    Button {
                        Feedback.tap()
                        dictation.toggle { spoken in
                            guard !spoken.isEmpty else { return }
                            draft = (draft + " " + spoken).trimmingCharacters(in: .whitespaces)
                        }
                    } label: {
                        Image(systemName: dictation.isListening ? "stop.fill" : "mic.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .symbolEffect(.pulse, isActive: dictation.isListening && !reduceMotion)
                    }
                    .buttonStyle(PressableStyle(accent: dictation.isListening ? Theme.red : Theme.purple, radius: 22, filled: dictation.isListening))
                    .accessibilityLabel(state.t("לענות בדיבור", "Answer by speaking"))
                }
                field
                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .bold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(PressableStyle(accent: Theme.blue, radius: 22, enabled: canSend))
                .disabled(!canSend)
                .accessibilityLabel(state.t("שליחה", "Send"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .background(Theme.card.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    /// The message box: writing on a ruled line rather than inside a pill.
    private var field: some View {
        TextField(engine.inputPlaceholder, text: $draft)
            .textFieldStyle(.plain)
            .font(engine.expectsRomanian ? .print(18, .regular) : .fun(17, .regular))
            .foregroundStyle(Theme.text)
            .focused($focused)
            .autocorrectionDisabled()
            #if os(iOS)
            .textInputAutocapitalization(.never)
            .keyboardType(engine.expectsRomanian ? .asciiCapable : .default)
            .submitLabel(.send)
            #endif
            .onSubmit(send)
            .padding(.horizontal, 4)
            .frame(minHeight: 44)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(focused ? Theme.blue.main : Theme.lineStrong)
                    .frame(height: focused ? 1.5 : 1)
                    .padding(.bottom, 4)
            }
            .environment(\.layoutDirection, engine.expectsRomanian ? .leftToRight : (state.lang.isRTL ? .rightToLeft : .leftToRight))
    }

    private var diacriticKeys: some View {
        HStack(spacing: 6) {
            ForEach(["ă", "â", "î", "ș", "ț"], id: \.self) { ch in
                Button {
                    draft.append(ch)
                    Feedback.tap()
                } label: {
                    Text(ch)
                        .font(.print(19, .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(PressableStyle(accent: Theme.blue, radius: Theme.radiusSmall, filled: false))
                .accessibilityLabel(ch)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func send() {
        guard canSend else { return }
        dictation.stop()
        let text = draft
        draft = ""
        Feedback.tap()
        engine.send(text)
        focused = true
    }
}

// MARK: - Rows

private struct TutorRow: View {
    let message: TutorMessage
    let verdict: TutorMessage.Cue?
    let showFace: Bool

    var body: some View {
        switch TutorForm(message) {
        case .chapter: ChapterMark(message: message)
        case .reply: LearnerReply(message: message, verdict: verdict)
        case .slip: QuestionSlip(message: message)
        case .page: GuidePage(message: message)
        case .summary: SummaryPage(message: message)
        case .note: MarginNote(message: message, showFace: showFace)
        }
    }
}

/// A new round: the chosen mode as a stitched chapter heading across the page.
private struct ChapterMark: View {
    let message: TutorMessage

    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Theme.line).frame(height: 1)
            StitchMark(color: Theme.burgundy.main).frame(width: 18, height: 7)
            HStack(spacing: 7) {
                if let icon = message.icon {
                    IconGlyph(icon, size: 14, weight: .semibold)
                        .foregroundStyle(Theme.burgundy.ink)
                }
                if message.isRomanian {
                    Text(message.text).font(.print(16, .semibold)).romanian()
                } else {
                    Text(message.text).font(.fun(15, .semibold))
                }
            }
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .fixedSize()
            StitchMark(color: Theme.burgundy.main).frame(width: 18, height: 7)
            Rectangle().fill(Theme.line).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The learner's words: plain ink on a tinted strip at the trailing side, ruled at the outer edge.
private struct LearnerReply: View {
    let message: TutorMessage
    let verdict: TutorMessage.Cue?

    var body: some View {
        HStack(alignment: .bottom, spacing: -12) {
            Spacer(minLength: 36)
            if let verdict {
                VerdictStamp(verdict: verdict)
                    .padding(.bottom, -8)
                    .zIndex(1)
            }
            strip
                .layoutPriority(1)
        }
        .padding(.bottom, verdict == nil ? 0 : 8)
    }

    private var strip: some View {
        HStack(spacing: 8) {
            if let icon = message.icon {
                IconGlyph(icon, size: 14, weight: .semibold)
                    .foregroundStyle(Theme.blue.ink)
            }
            text
        }
        .padding(.horizontal, 14)
        .padding(.vertical, message.isRomanian ? 9 : 10)
        .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Ink.strip))
        .overlay(alignment: .trailing) {
            Rectangle().fill(Theme.blue.main).frame(width: 3)
        }
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    @ViewBuilder private var text: some View {
        if message.isRomanian {
            Text(message.text)
                .font(.print(19, .regular))
                .italic()
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .romanian()
        } else {
            Text(message.text)
                .font(.fun(message.icon == nil ? 17 : 15, .medium))
                .foregroundStyle(message.icon == nil ? Theme.text : Theme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.layoutDirection, TutorEngine.containsHebrew(message.text) ? .rightToLeft : .leftToRight)
        }
    }
}

/// The verdict on a graded answer, stamped beside it.
private struct VerdictStamp: View {
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let verdict: TutorMessage.Cue

    var body: some View {
        let correct = verdict == .correct
        let stamp = InkStamp(text: correct ? "CORECT" : "ÎNCĂ O DATĂ",
                             accent: correct ? Theme.green : Theme.red,
                             size: correct ? 13 : 11,
                             tilt: correct ? -9 : 7)
            .fixedSize()
            .accessibilityLabel(correct ? state.t("נכון", "Correct") : state.t("עוד פעם", "Try again"))
        if reduceMotion {
            stamp
        } else {
            stamp.stampIn(delay: 0.05)
        }
    }
}

// MARK: - Question slip

/// A slip of paper: a perforated stub on top (who asks, page number), the question beneath.
/// The officer's slips wear the passport-cover burgundy; quiz slips are blue ink.
private struct QuestionSlip: View {
    @Environment(AppState.self) private var state
    let message: TutorMessage
    private let stub: CGFloat = 38

    private var accent: Accent { message.official ? Theme.passport : Theme.blue }

    var body: some View {
        let shape = TicketShape(notchY: stub + 2.5)
        VStack(alignment: .leading, spacing: 0) {
            header
                .frame(height: stub)
            Perforation(color: Theme.lineStrong)
                .padding(.horizontal, 12)
            content
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .top) {
                Theme.card
                accent.soft.frame(height: stub)
            }
            .clipShape(shape)
        }
        .overlay(shape.stroke(Theme.line, lineWidth: 1))
        .shadow(color: Theme.text.opacity(0.06), radius: 6, x: 0, y: 3)
        .padding(.trailing, 18)
        .accessibilityElement(children: .contain)
    }

    private var header: some View {
        HStack(spacing: 8) {
            if message.official {
                // The consulate's seal.
                Rosette(petals: 12, depth: 0.3, strands: 2)
                    .stroke(accent.ink, lineWidth: 0.9)
                    .frame(width: 18, height: 18)
            } else if let icon = message.icon {
                IconGlyph(icon, size: 13, weight: .semibold)
                    .foregroundStyle(accent.ink)
            }
            Text(message.title ?? "")
                .font(.fun(13, .semibold))
                .foregroundStyle(accent.ink)
                .lineLimit(1)
            Spacer(minLength: 8)
            if let folio = message.folio {
                Text(folio)
                    .font(.print(15, .semibold))
                    .italic()
                    .monospacedDigit()
                    .foregroundStyle(accent.ink)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .padding(.horizontal, 16)
    }

    @ViewBuilder private var content: some View {
        let hasRomanian = !(message.ro ?? "").isEmpty
        VStack(alignment: .leading, spacing: 8) {
            if !message.text.isEmpty {
                Text(Ink.tinted(message.text))
                    .font(.fun(hasRomanian ? 15 : 18, hasRomanian ? .medium : .semibold))
                    .foregroundStyle(hasRomanian ? Theme.textSoft : Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let ro = message.ro, hasRomanian {
                if message.listenOnly {
                    ListenRow(ro: ro)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        TutorRomanianLine(ro: ro.replacingOccurrences(of: "___", with: "_____"),
                                     speakable: message.speakable, size: message.official ? 23 : 21,
                                     accent: accent, diameter: 38)
                        if let tr = message.roTr, !tr.isEmpty {
                            Text(tr)
                                .font(.fun(14, .regular))
                                .foregroundStyle(Theme.textSoft)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.leading, message.speakable ? 56 : 0)
                        }
                    }
                }
            }
        }
    }
}

/// A rounded slip with a half-circle notch on each side where the stub tears off.
private struct TicketShape: Shape {
    var notchY: CGFloat
    var radius: CGFloat = Theme.radiusSmall
    var notch: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        let body = Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
        let left = Path(ellipseIn: CGRect(x: rect.minX - notch, y: rect.minY + notchY - notch, width: notch * 2, height: notch * 2))
        let right = Path(ellipseIn: CGRect(x: rect.maxX - notch, y: rect.minY + notchY - notch, width: notch * 2, height: notch * 2))
        return body.subtracting(left).subtracting(right)
    }
}

/// Listening question: the Romanian is played, not printed.
private struct ListenRow: View {
    @Environment(AppState.self) private var state
    let ro: String

    var body: some View {
        HStack(spacing: 10) {
            InkSpeaker(text: ro, accent: Theme.blue, diameter: 52)
            InkSpeaker(text: ro, accent: Theme.teal, slow: true, diameter: 40)
            Text(state.t("הקישו כדי לשמוע שוב", "Tap to hear it again"))
                .font(.fun(13, .medium))
                .foregroundStyle(Theme.textSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Romanian lines

/// A line of Romanian in the print face with its speaker button at the reading-start edge of the interface
/// (left in English, right in Hebrew), so Romanian lines stack in one column under the interface text.
private struct TutorRomanianLine: View {
    @Environment(AppState.self) private var state
    let ro: String
    var speakable: Bool = true
    var size: CGFloat = 19
    var accent: Accent = Theme.blue
    var diameter: CGFloat = 32

    var body: some View {
        let rtl = state.lang.isRTL
        HStack(alignment: .center, spacing: 12) {
            if speakable && !rtl { InkSpeaker(text: ro, accent: accent, diameter: diameter) }
            Text(ro)
                .font(.print(size, .semibold))
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(rtl ? .trailing : .leading)
                .fixedSize(horizontal: false, vertical: true)
            if speakable && rtl { InkSpeaker(text: ro, accent: accent, diameter: diameter) }
        }
        .romanian()
    }
}

/// Reads Romanian aloud: an ink dot with a speaker, inside a 44 pt tap target.
private struct InkSpeaker: View {
    let text: String
    var accent: Accent = Theme.blue
    var slow: Bool = false
    var diameter: CGFloat = 32

    var body: some View {
        Button {
            Speech.shared.speak(text, slow: slow)
        } label: {
            Image(systemName: slow ? "tortoise.fill" : "speaker.wave.2.fill")
                .font(.system(size: diameter * 0.4, weight: .semibold))
                .foregroundStyle(accent.onMain)
                .frame(width: diameter, height: diameter)
                .background(Circle().fill(accent.main))
                .frame(width: max(44, diameter), height: max(44, diameter))
                .contentShape(Rectangle())
        }
        .buttonStyle(InkPressStyle())
        .accessibilityLabel(slow ? "Play slowly" : "Play audio")
    }
}

private struct InkPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Romanian examples on ruled lines, translation beneath each.
private struct RuledExamples: View {
    let examples: [TutorExample]
    var accent: Accent = Theme.blue

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(examples.enumerated()), id: \.offset) { _, example in
                VStack(alignment: .leading, spacing: 2) {
                    TutorRomanianLine(ro: example.ro, size: 18, accent: accent)
                    if !example.tr.isEmpty {
                        Text(example.tr)
                            .font(.fun(14, .regular))
                            .foregroundStyle(Theme.textSoft)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.leading, 56)
                    }
                }
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}

/// A guide table as a ruled ledger: header in small caption type, Romanian in the print face.
private struct LedgerTable: View {
    let rows: [[String]]

    var body: some View {
        let columns = rows.map(\.count).max() ?? 0
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                GridRow {
                    ForEach(0..<columns, id: \.self) { c in
                        cell(c < row.count ? row[c] : "", header: index == 0)
                            .padding(.vertical, 7)
                    }
                }
                if index < rows.count - 1 {
                    Rectangle()
                        .fill(index == 0 ? Theme.lineStrong : Theme.line)
                        .frame(height: 1)
                        .gridCellUnsizedAxes(.horizontal)
                }
            }
        }
        .padding(.vertical, 2)
        .overlay(alignment: .top) { Rectangle().fill(Theme.lineStrong).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.lineStrong).frame(height: 1) }
        .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder private func cell(_ text: String, header: Bool) -> some View {
        if header {
            Text(text)
                .font(.fun(13, .semibold))
                .foregroundStyle(Theme.textSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        } else if Ink.isPictogram(text) {
            IconGlyph(Ink.tableSymbol(text), size: 15, weight: .semibold)
                .foregroundStyle(Theme.burgundy.ink)
        } else if TutorEngine.containsHebrew(text) {
            Text(text)
                .font(.fun(14, .regular))
                .foregroundStyle(Theme.textSoft)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        } else {
            Text(text)
                .font(.print(16, .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
        }
    }
}

// MARK: - Râsu's margin notes

/// Râsu's face, still: in the transcript he listens rather than bobs.
private struct RasuFace: View {
    var mood: Mascot.Mood
    var size: CGFloat = 36

    var body: some View {
        Mascot(mood: mood, size: size)
            .transaction { $0.animation = nil }
            .frame(width: size, height: size)
    }
}

/// Coaching in the margin: Râsu's face, a coloured rule, and his words — never a balloon.
private struct MarginNote: View {
    @Environment(AppState.self) private var state
    let message: TutorMessage
    let showFace: Bool

    private var accent: Accent {
        switch message.tone {
        case .praise: return Theme.green
        case .nudge: return Theme.gold
        case .reveal: return Theme.orange
        case .plain, .question, .card, .summary: return Theme.blue
        }
    }

    private var mood: Mascot.Mood {
        switch message.tone {
        case .praise: return .cheer
        case .nudge: return .thinking
        case .reveal: return .wink
        case .plain, .question, .card, .summary: return .happy
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Group {
                if showFace { RasuFace(mood: mood) } else { Color.clear }
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 8) {
                if let title = message.title {
                    HStack(spacing: 7) {
                        if let icon = message.icon {
                            IconGlyph(icon, size: 14, weight: .semibold).foregroundStyle(accent.ink)
                        }
                        Text(title)
                            .font(.print(18, .bold))
                            .foregroundStyle(Theme.text)
                            .romanian()
                    }
                }
                if !message.text.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if message.title == nil, let icon = message.icon {
                            IconGlyph(icon, size: 14, weight: .semibold).foregroundStyle(accent.ink)
                        }
                        Text(Ink.tinted(message.text))
                            .font(.fun(17, .regular))
                            .foregroundStyle(Theme.text)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let ro = message.ro, !ro.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        TutorRomanianLine(ro: ro, speakable: message.speakable, size: 19, accent: accent == Theme.gold ? Theme.blue : accent)
                        if let tr = message.roTr, !tr.isEmpty {
                            Text(tr)
                                .font(.fun(14, .regular))
                                .foregroundStyle(Theme.textSoft)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.leading, message.speakable ? 56 : 0)
                        }
                    }
                }
                if !message.examples.isEmpty {
                    RuledExamples(examples: message.examples, accent: accent == Theme.gold ? Theme.blue : accent)
                }
                if let table = message.table, !table.isEmpty {
                    LedgerTable(rows: table)
                }
            }
            .padding(.leading, 13)
            .padding(.vertical, 3)
            .overlay(alignment: .leading) {
                Capsule().fill(accent.main).frame(width: 3)
            }
            Spacer(minLength: 16)
        }
    }
}

// MARK: - Pages

/// An explanation page from the passport: stitched heading, folio, rich body, ruled examples, ledger.
private struct GuidePage: View {
    @Environment(AppState.self) private var state
    let message: TutorMessage

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                StitchMark(color: Theme.burgundy.main)
                    .frame(width: 22, height: 9)
                Text(message.title ?? "")
                    .font(.fun(19, .bold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if let folio = message.folio {
                    Text(folio)
                        .font(.print(15, .regular))
                        .italic()
                        .monospacedDigit()
                        .foregroundStyle(Theme.textSoft)
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
            if !message.text.isEmpty {
                Text(message.source.map { state.rich($0) } ?? Ink.tinted(message.text))
                    .font(.fun(17, .regular))
                    .foregroundStyle(Theme.text)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !message.examples.isEmpty {
                RuledExamples(examples: message.examples)
            }
            if let table = message.table, !table.isEmpty {
                LedgerTable(rows: table)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .topTrailing) {
                Theme.card
                // Guilloche medallion printed in the page corner, behind the folio.
                Rosette(petals: 16, depth: 0.32, strands: 5)
                    .stroke(Theme.guilloche.opacity(0.8), lineWidth: 0.6)
                    .frame(width: 96, height: 96)
                    .padding(.trailing, -40)
                    .padding(.top, -44)
            }
            .clipShape(shape)
        }
        .overlay(shape.strokeBorder(Theme.line, lineWidth: 1))
        .shadow(color: Theme.text.opacity(0.06), radius: 6, x: 0, y: 3)
    }
}

/// End of a round: a page under a burgundy cover band, ruled lines, and the XP stamped at the foot.
private struct SummaryPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let message: TutorMessage

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        let lines = message.text.split(separator: "\n").map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                if let icon = message.icon {
                    IconGlyph(icon, size: 15, weight: .semibold)
                }
                Text(message.title ?? "")
                    .font(.fun(17, .bold))
                Spacer(minLength: 0)
                StitchMark(color: Theme.passport.onMain.opacity(0.7))
                    .frame(width: 22, height: 8)
            }
            .foregroundStyle(Theme.passport.onMain)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .background(Theme.passport.main)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    Text(Ink.tinted(line))
                        .font(.fun(16, index == 0 ? .semibold : .regular))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .top) {
                            if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                        }
                }
                if let stamp = message.stamp {
                    HStack {
                        Spacer(minLength: 0)
                        let ink = InkStamp(text: stamp, accent: Theme.gold, size: 16, tilt: -8).fixedSize()
                        if reduceMotion { ink } else { ink.stampIn(delay: 0.25) }
                    }
                    .padding(.top, 4)
                    .padding(.bottom, 2)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.line, lineWidth: 1))
        .shadow(color: Theme.text.opacity(0.06), radius: 6, x: 0, y: 3)
    }
}

// MARK: - Typing

/// Râsu writing: three ink dots put down one after another on a ruled line.
private struct TutorTypingRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            RasuFace(mood: .thinking)
            Group {
                if reduceMotion {
                    dots(written: 3)
                } else {
                    TimelineView(.periodic(from: .now, by: 0.3)) { context in
                        dots(written: Int(context.date.timeIntervalSinceReferenceDate / 0.3) % 4)
                    }
                }
            }
            .padding(.leading, 13)
            .padding(.vertical, 6)
            .overlay(alignment: .leading) { Capsule().fill(Theme.blue.main).frame(width: 3) }
            Spacer(minLength: 0)
        }
        .accessibilityElement()
        .accessibilityLabel(state.t("Râsu כותב…", "Râsu is writing…"))
    }

    private func dots(written: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(Theme.text.opacity(i < written ? 0.85 : 0.14))
                        .frame(width: 7, height: 7)
                }
            }
            Rectangle().fill(Theme.lineStrong).frame(width: 42, height: 1)
        }
        .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
    }
}

// MARK: - Quick replies

/// Suggestions above the message box, as printed tags: answer options first, then the actions.
private struct TutorReplyTags: View {
    @Environment(AppState.self) private var state
    let engine: TutorEngine

    var body: some View {
        let answers = engine.quickReplies.filter { $0.style == .answer }
        let others = engine.quickReplies.filter { $0.style != .answer }
        VStack(alignment: .leading, spacing: 6) {
            if !answers.isEmpty {
                FlowLayout(spacing: 8, lineSpacing: 8, alignment: .leading) {
                    ForEach(answers) { reply in
                        Button {
                            Feedback.tap()
                            engine.tap(reply)
                        } label: {
                            answerLabel(reply)
                        }
                        .buttonStyle(TagStyle(kind: .answer))
                    }
                }
                .padding(.horizontal, 16)
            }
            if !others.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(others) { reply in
                            Button {
                                Feedback.tap()
                                engine.tap(reply)
                            } label: {
                                HStack(spacing: 6) {
                                    if let icon = reply.icon {
                                        IconGlyph(icon, size: 13, weight: .semibold)
                                    }
                                    Text(reply.label)
                                        .font(.fun(15, .semibold))
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(TagStyle(kind: kind(for: reply.style)))
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
        .padding(.top, engine.quickReplies.isEmpty ? 0 : 8)
        .padding(.bottom, engine.quickReplies.isEmpty ? 0 : 4)
    }

    @ViewBuilder private func answerLabel(_ reply: QuickReply) -> some View {
        if reply.isRomanian {
            Text(reply.label)
                .font(.print(18, .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: 330)
                .romanian()
        } else {
            Text(reply.label)
                .font(.fun(16, .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: 330)
                .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
        }
    }

    private func kind(for style: QuickReply.Style) -> TagStyle.Kind {
        switch style {
        case .primary: return .primary
        case .quiet: return .quiet
        case .answer: return .answer
        case .normal: return .normal
        }
    }
}

/// A printed tag. Visually 38–44 pt tall; the tap target always reaches 44 pt.
private struct TagStyle: ButtonStyle {
    enum Kind { case answer, primary, normal, quiet }
    var kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return configuration.label
            .foregroundStyle(foreground)
            .padding(.horizontal, kind == .answer ? 16 : 13)
            .frame(minHeight: kind == .answer ? 44 : 38)
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(stroke, lineWidth: 1))
            .shadow(color: Theme.text.opacity(kind == .answer && !pressed ? 0.12 : 0), radius: 0, x: 0, y: 2)
            .offset(y: pressed && kind == .answer ? 2 : 0)
            .opacity(pressed ? 0.82 : 1)
            .padding(.vertical, kind == .answer ? 0 : 3)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.12), value: pressed)
    }

    private var fill: Color {
        switch kind {
        case .answer: return Theme.card
        case .primary: return Theme.burgundy.main
        case .normal: return Theme.blue.soft
        case .quiet: return .clear
        }
    }

    private var stroke: Color {
        switch kind {
        case .answer: return Theme.lineStrong
        case .primary: return Theme.burgundy.shadow.opacity(0.5)
        case .normal: return Theme.blue.main.opacity(0.18)
        case .quiet: return Theme.lineStrong
        }
    }

    private var foreground: Color {
        switch kind {
        case .answer: return Theme.text
        case .primary: return Theme.burgundy.onMain
        case .normal: return Theme.blue.ink
        case .quiet: return Theme.textSoft
        }
    }
}

// MARK: - Start screen

/// Râsu, one line of greeting, and the four ways to work as one ruled list on a sheet.
/// The interview — the real thing — leads, dressed as the passport cover.
private struct TutorStartScreen: View {
    @Environment(AppState.self) private var state
    let engine: TutorEngine

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                RasuFace(mood: .happy, size: 96)
                    .padding(.top, 22)
                Text(greeting)
                    .font(.print(30, .bold))
                    .foregroundStyle(Theme.text)
                    .romanian()
                    .padding(.top, 8)
                Text(state.t("אני Râsu, המורה הפרטי שלכם. על מה נעבוד היום?", "I'm Râsu, your private tutor. What shall we work on today?"))
                    .font(.fun(17, .regular))
                    .foregroundStyle(Theme.textSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                    .padding(.horizontal, 12)
                sheet
                    .padding(.top, 26)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
    }

    private var greeting: String {
        let name = state.profile.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? "Bună!" : "Bună, \(name)!"
    }

    private var sheet: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        return VStack(spacing: 0) {
            interviewRow
            modeRow(icon: TutorEngine.Icons.weakSpots,
                    title: state.t("חיזוק נקודות חלשות", "Fix my weak spots"),
                    subtitle: state.t("שאלות על מה שעדיין מכשיל, עם רמזים", "Questions on what still trips you up, with hints"),
                    accent: Theme.orange, divider: false) { engine.start(.weakSpots) }
            modeRow(icon: TutorEngine.Icons.explain,
                    title: state.t("הסבר על נושא", "Explain a topic"),
                    subtitle: state.t("בוחרים יחידה, ואני מסביר צעד אחר צעד", "Pick a unit and I'll teach it step by step"),
                    accent: Theme.purple, divider: true) { engine.showUnitPicker = true }
            modeRow(icon: TutorEngine.Icons.dictionary,
                    title: state.t("מה זה אומר…?", "What does … mean?"),
                    subtitle: state.t("מילון קטן מתוך חומרי הקורס", "A mini dictionary built from the course"),
                    accent: Theme.teal, divider: true) { engine.start(.dictionary) }
        }
        .background(Theme.card)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.line, lineWidth: 1))
        .shadow(color: Theme.text.opacity(0.06), radius: 6, x: 0, y: 3)
    }

    private var interviewRow: some View {
        let cover = Theme.passport
        return Button {
            Feedback.tap()
            engine.start(.interview)
        } label: {
            HStack(spacing: 14) {
                GlyphTile(icon: TutorEngine.Icons.interview, accent: Theme.gold, size: 46, filled: true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.t("תרגול ראיון", "Interview practice"))
                        .font(.fun(19, .bold))
                    Text(state.t("אני הפקיד בקונסוליה, ואתם עונים ברומנית", "I play the consulate officer; you answer in Romanian"))
                        .font(.fun(14, .regular))
                        .opacity(0.85)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(cover.onMain)
            .padding(.horizontal, 18)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                cover.main
                    .overlay(alignment: .trailing) {
                        // Gold-foil guilloche medallion, as stamped on the cover.
                        Rosette(petals: 18, depth: 0.3, strands: 4)
                            .stroke(Theme.gold.main.opacity(0.28), lineWidth: 0.8)
                            .frame(width: 150, height: 150)
                            .padding(.trailing, -52)
                    }
                    .overlay {
                        // Foil frame inset from the edge.
                        UnevenRoundedRectangle(topLeadingRadius: Theme.radius - 5, topTrailingRadius: Theme.radius - 5, style: .continuous)
                            .strokeBorder(Theme.gold.main.opacity(0.45), lineWidth: 1)
                            .padding(5)
                    }
                    .clipped()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SheetRowStyle(dark: true))
    }

    private func modeRow(icon: String, title: String, subtitle: String, accent: Accent, divider: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.tap()
            action()
        } label: {
            HStack(spacing: 14) {
                GlyphTile(icon: icon, accent: accent, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.fun(17, .semibold))
                        .foregroundStyle(Theme.text)
                    Text(subtitle)
                        .font(.fun(14, .regular))
                        .foregroundStyle(Theme.textSoft)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textSoft)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) {
                if divider {
                    Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 74)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SheetRowStyle(dark: false))
    }
}

/// Rows on a sheet: pressing darkens the paper a touch, nothing bounces.
private struct SheetRowStyle: ButtonStyle {
    var dark: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay((dark ? Color.black.opacity(0.18) : Theme.text.opacity(0.05)).opacity(configuration.isPressed ? 1 : 0))
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Unit picker

private struct TutorUnitPicker: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    var onPick: (CourseUnit) -> Void
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(state.content.course.sections) { section in
                    let units = filtered(section.units)
                    if !units.isEmpty {
                        Section {
                            ForEach(units) { unit in
                                Button {
                                    Feedback.tap()
                                    onPick(unit)
                                    dismiss()
                                } label: {
                                    row(unit, accent: Theme.accent(named: section.color))
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(Theme.card)
                            }
                        } header: {
                            HStack(spacing: 8) {
                                IconGlyph(section.icon, size: 13, weight: .semibold)
                                    .foregroundStyle(Theme.burgundy.ink)
                                Text(state.t(section.title))
                                    .font(.fun(14, .semibold))
                                    .foregroundStyle(Theme.textSoft)
                                    .textCase(nil)
                            }
                        }
                    }
                }
                if state.content.course.sections.allSatisfy({ filtered($0.units).isEmpty }) {
                    Text(state.t("לא מצאתי נושא כזה. נסו מילה אחרת.", "No topic matches. Try another word."))
                        .font(.fun(15, .medium))
                        .foregroundStyle(Theme.textSoft)
                        .listRowBackground(Theme.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground().ignoresSafeArea())
            .searchable(text: $query, prompt: state.t("חיפוש נושא", "Search topics"))
            .navigationTitle(state.t("על מה להסביר?", "What should I explain?"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(state.t("ביטול", "Cancel")) { dismiss() }
                }
            }
        }
    }

    private func filtered(_ units: [CourseUnit]) -> [CourseUnit] {
        let q = AnswerChecker.fold(query)
        guard !q.isEmpty else { return units }
        return units.filter { u in
            [u.titleRo, u.title.he, u.title.en, u.subtitle.he, u.subtitle.en].contains { AnswerChecker.fold($0).contains(q) }
        }
    }

    private func row(_ unit: CourseUnit, accent: Accent) -> some View {
        HStack(spacing: 12) {
            GlyphTile(icon: unit.icon, accent: accent, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(unit.titleRo)
                    .font(.print(17, .semibold))
                    .foregroundStyle(Theme.text)
                    .romanian()
                Text(state.t(unit.title))
                    .font(.fun(14, .regular))
                    .foregroundStyle(Theme.textSoft)
            }
            Spacer(minLength: 0)
            if state.isUnitDone(unit) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(Theme.green.main)
                    .accessibilityLabel(state.t("הושלם", "Done"))
            }
        }
        .padding(.vertical, 4)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
