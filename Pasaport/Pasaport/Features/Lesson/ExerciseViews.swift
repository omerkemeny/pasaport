import SwiftUI

/// Renders the body of one exercise (everything between the progress bar and the Check button).
struct ExerciseBody: View {
    @Environment(AppState.self) private var state
    @Bindable var answer: AnswerState
    /// True once the answer was checked: inputs lock and the right answer is highlighted.
    var locked: Bool
    /// Called by exercises that finish by themselves (matching pairs).
    var onAutoSubmit: () -> Void

    private var ex: Exercise { answer.exercise }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            switch ex.type {
            case .choice: ChoiceBody(answer: answer, locked: locked)
            case .cloze: ClozeBody(answer: answer, locked: locked)
            case .build: BuildBody(answer: answer, locked: locked)
            case .type: TypeBody(answer: answer, locked: locked)
            case .match: MatchBody(answer: answer, locked: locked, onDone: onAutoSubmit)
            case .listen: ListenBody(answer: answer, locked: locked)
            case .speak: SpeakBody(answer: answer, locked: locked)
            }
            if answer.hintShown, !locked, let hint = answer.hintText(lang: state.lang) {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lightbulb.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.gold.main)
                    Text(state.lang == .he ? AppState.rtl(hint) : hint)
                        .font(.fun(16, .semibold))
                        .foregroundStyle(Theme.yellow.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.gold.soft))
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(instruction)
                .font(.fun(21, .heavy))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if answer.hasHint, !locked, !answer.hintShown {
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { answer.revealHint() }
                    Feedback.tap()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lightbulb").font(.system(size: 14, weight: .semibold))
                        Text(state.t("רמז", "Hint")).font(.fun(15, .semibold))
                    }
                    .foregroundStyle(Theme.gold.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.gold.soft))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.gold.main.opacity(0.7), lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(SquishStyle())
                .accessibilityLabel(state.t("רמז", "Hint"))
            }
        }
    }

    private var instruction: String {
        if let p = ex.prompt, ex.type != .speak { return state.t(p) }
        switch ex.type {
        case .choice: return state.t("בחרו את התשובה הנכונה", "Choose the right answer")
        case .cloze: return state.t("השלימו את המשפט", "Complete the sentence")
        case .build: return state.t("תרגמו לרומנית", "Translate into Romanian")
        case .type: return ex.ro != nil ? state.t("השלימו את החסר", "Fill in the blank") : state.t("כתבו ברומנית", "Write in Romanian")
        case .match: return state.t("התאימו את הזוגות", "Match the pairs")
        case .listen: return answer.usesOptions ? state.t("מה שמעתם?", "What did you hear?") : state.t("כתבו מה ששמעתם", "Type what you hear")
        case .speak: return state.t("ענו על שאלת המראיין", "Answer the interviewer")
        }
    }
}

// MARK: - Shared pieces

/// Big Romanian text in a card with a speaker button.
struct RomanianCard: View {
    @Environment(AppState.self) private var state
    var text: String
    var translation: String? = nil
    var big: Bool = true
    /// Word notes on the sentence. Off where they would answer the question for the learner.
    var notes: Bool = true

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            SpeakerButton(text: text, size: 46)
            VStack(alignment: .leading, spacing: 4) {
                GlossedText(text, store: state.content.glosses, font: .fun(big ? 22 : 18, .bold), notes: notes)
                if let translation, !translation.isEmpty {
                    Text(translation)
                        .font(.fun(15, .medium))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .romanian()
        .card(padding: 14)
    }
}

/// One answer on the form: a slip of paper with its number; it takes ink when chosen and when marked.
struct OptionButton: View {
    enum Mark { case idle, selected, right, wrong, dimmed }

    var text: String
    var index: Int
    var mark: Mark
    var isRomanian: Bool
    var struck: Bool = false
    /// Set the answer in the Romanian print face.
    var serif: Bool = false
    var action: () -> Void

    private var accent: Accent {
        switch mark {
        case .idle, .dimmed, .selected: return Theme.blue
        case .right: return Theme.green
        case .wrong: return Theme.red
        }
    }

    private var inked: Bool { mark == .selected || mark == .right || mark == .wrong }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radiusSmall + 2, style: .continuous)
        Button(action: action) {
            HStack(spacing: 14) {
                Text("\(index + 1)")
                    .font(.print(15, .bold))
                    .foregroundStyle(inked ? accent.onMain : Theme.textSoft)
                    .frame(width: 30, height: 30)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(inked ? accent.main : Theme.cardAlt))
                Text(text)
                    .font(serif ? .print(20, .semibold) : .fun(19, .semibold))
                    .foregroundStyle(inked ? accent.ink : Theme.text)
                    .strikethrough(struck, color: Theme.textSoft)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.layoutDirection, isRomanian ? .leftToRight : .rightToLeft)
                Spacer(minLength: 0)
                if mark == .right { Image(systemName: "checkmark").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.green.main) }
                if mark == .wrong { Image(systemName: "xmark").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.red.main) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(inked ? accent.soft : Theme.card)
                .shadow(color: Theme.text.opacity(inked ? 0 : 0.05), radius: 3, x: 0, y: 1))
            .overlay(shape.strokeBorder(inked ? accent.main : Theme.line, lineWidth: inked ? 2 : 1))
            .opacity(mark == .dimmed ? 0.5 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(SquishStyle())
    }
}

/// Light press animation for cards that manage their own look.
struct SquishStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .offset(y: configuration.isPressed ? 2 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// The option list used by choice, cloze and listen exercises.
struct OptionList: View {
    @Environment(AppState.self) private var state
    @Bindable var answer: AnswerState
    var locked: Bool
    var speakOnTap: Bool

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(answer.options.enumerated()), id: \.offset) { index, option in
                let text = option(state.lang)
                let isRomanian = option.he == option.en
                OptionButton(text: text, index: index, mark: mark(index, option), isRomanian: isRomanian || state.lang == .en,
                             struck: !locked && answer.eliminated.contains(index), serif: isRomanian) {
                    guard !locked, !answer.eliminated.contains(index) else { return }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { answer.selected = index }
                    Feedback.select()
                    if speakOnTap, isRomanian, state.profile.autoSpeak { Speech.shared.speak(text) }
                }
                .disabled(locked)
            }
        }
    }

    private func mark(_ index: Int, _ option: LText) -> OptionButton.Mark {
        if !locked, answer.eliminated.contains(index) { return .dimmed }
        if locked {
            if answer.isCorrectOption(option) { return .right }
            if answer.selected == index { return .wrong }
            return .dimmed
        }
        return answer.selected == index ? .selected : .idle
    }
}

/// Text field for Romanian with a row of diacritic keys (ă â î ș ț), since learners type on Hebrew / English keyboards.
struct RomanianField: View {
    @Environment(AppState.self) private var state
    @Binding var text: String
    var placeholder: String
    var locked: Bool
    var multiline: Bool = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 10) {
            Group {
                if multiline {
                    TextField(placeholder, text: $text, axis: .vertical).lineLimit(3...6)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .textFieldStyle(.plain)
            .font(.fun(20, .semibold))
            .foregroundStyle(Theme.text)
            .focused($focused)
            .disabled(locked)
            .autocorrectionDisabled()
            #if os(iOS)
            .textInputAutocapitalization(.never)
            .keyboardType(.asciiCapable)
            .submitLabel(.done)
            #endif
            .multilineTextAlignment(.leading)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: Theme.radiusSmall + 2, style: .continuous).fill(Theme.card))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall + 2, style: .continuous)
                    .strokeBorder(focused ? Theme.blue.main : Theme.lineStrong, lineWidth: focused ? 2 : 1)
            )

            if !locked {
                HStack(spacing: 8) {
                    ForEach(["ă", "â", "î", "ș", "ț"], id: \.self) { ch in
                        Button {
                            text.append(ch)
                            Feedback.tap()
                        } label: {
                            Text(ch)
                                .font(.fun(20, .bold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                        }
                        .buttonStyle(PressableStyle(accent: Theme.blue, radius: 8, filled: false))
                        .accessibilityLabel(ch)
                    }
                }
            }
        }
        .romanian()
        .onAppear {
            // Give the transition a beat, then bring up the keyboard.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { if !locked { focused = true } }
        }
        .onChange(of: locked) { _, isLocked in if isLocked { focused = false } }
    }
}

// MARK: - Choice

struct ChoiceBody: View {
    @Environment(AppState.self) private var state
    @Bindable var answer: AnswerState
    var locked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let ro = answer.exercise.ro, !ro.isEmpty {
                // Nothing is said when the exercise opens; the speaker on the card plays the sentence.
                // When the question is "what does this mean?", the notes wait until it is answered.
                RomanianCard(text: ro, notes: answer.allowsHints && (locked || answer.options.allSatisfy { $0.he == $0.en }))
            }
            OptionList(answer: answer, locked: locked, speakOnTap: true)
        }
    }
}

// MARK: - Cloze

struct ClozeBody: View {
    @Environment(AppState.self) private var state
    @Bindable var answer: AnswerState
    var locked: Bool

    private var filled: String {
        guard let i = answer.selected else { return "_____" }
        return answer.options[i].en
    }

    var body: some View {
        let ro = answer.exercise.ro ?? ""
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                GlossedText(ro, fill: answer.exercise.answer, store: state.content.glosses, font: .fun(23, .bold),
                            notes: answer.allowsHints, blank: blankStyle)
                    .romanian()
                if let tr = answer.exercise.tr {
                    Text(state.t(tr))
                        .font(.fun(15, .medium))
                        .foregroundStyle(Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .card(padding: 16)
            OptionList(answer: answer, locked: locked, speakOnTap: false)
        }
    }

    /// The gap shows the chosen word: blue while choosing, green or red once checked.
    private var blankStyle: BlankStyle {
        let chosen = answer.selected != nil
        let color = chosen ? (locked ? (answer.grade().verdict.isCorrect ? Theme.green.ink : Theme.red.ink) : Theme.blue.main) : Theme.lineStrong
        return BlankStyle(text: filled, color: color, underlined: chosen && !locked)
    }
}

// MARK: - Build (word tiles)

struct TileView: View {
    var text: String
    var ghost: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Text(text)
            .font(.print(18, .semibold))
            .foregroundStyle(ghost ? Color.clear : Theme.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(shape.fill(ghost ? Theme.line.opacity(0.6) : Theme.card)
                .shadow(color: Theme.text.opacity(ghost ? 0 : 0.1), radius: 0, x: 0, y: 2))
            .overlay(shape.strokeBorder(ghost ? Color.clear : Theme.lineStrong, lineWidth: 1))
            .padding(.bottom, 2)
    }
}

struct BuildBody: View {
    @Environment(AppState.self) private var state
    @Bindable var answer: AnswerState
    var locked: Bool
    @Namespace private var tiles

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let tr = answer.exercise.tr {
                HStack(alignment: .top, spacing: 10) {
                    Mascot(mood: .thinking, size: 56)
                    Text(state.t(tr))
                        .font(.fun(19, .bold))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
                }
            }

            // Answer area
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<2, id: \.self) { _ in
                        Color.clear.frame(height: 52)
                        Rectangle().fill(Theme.lineStrong).frame(height: 1)
                    }
                }
                FlowLayout(spacing: 8, lineSpacing: 8, alignment: .leading) {
                    ForEach(answer.placed) { tile in
                        Button {
                            guard !locked else { return }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                answer.placed.removeAll { $0.id == tile.id }
                            }
                            Feedback.tap()
                        } label: {
                            TileView(text: tile.text)
                        }
                        .buttonStyle(SquishStyle())
                        .matchedGeometryEffect(id: tile.id, in: tiles)
                        .disabled(locked)
                    }
                }
                .padding(.top, 4)
            }
            .frame(minHeight: 110, alignment: .topLeading)
            .romanian()

            // Word bank
            FlowLayout(spacing: 8, lineSpacing: 10, alignment: .center) {
                ForEach(answer.bank) { tile in
                    let used = answer.placed.contains { $0.id == tile.id }
                    if used {
                        TileView(text: tile.text, ghost: true)
                    } else {
                        Button {
                            guard !locked else { return }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                answer.placed.append(tile)
                            }
                            Feedback.pop()
                            if state.profile.autoSpeak { Speech.shared.speak(tile.text) }
                        } label: {
                            TileView(text: tile.text)
                        }
                        .buttonStyle(SquishStyle())
                        .matchedGeometryEffect(id: tile.id, in: tiles)
                        .disabled(locked)
                    }
                }
            }
            .romanian()
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Type

struct TypeBody: View {
    @Environment(AppState.self) private var state
    @Bindable var answer: AnswerState
    var locked: Bool

    var body: some View {
        let ex = answer.exercise
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                if let ro = ex.ro {
                    GlossedText(ro, fill: ex.answer, store: state.content.glosses, font: .fun(22, .bold), notes: answer.allowsHints)
                        .romanian()
                }
                if let tr = ex.tr {
                    Text(state.t(tr))
                        .font(.fun(ex.ro == nil ? 22 : 15, ex.ro == nil ? .bold : .medium))
                        .foregroundStyle(ex.ro == nil ? Theme.text : Theme.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .card(padding: 16)
            RomanianField(text: $answer.text, placeholder: state.t("כתבו ברומנית…", "Type in Romanian…"), locked: locked)
        }
    }
}

// MARK: - Match

struct MatchBody: View {
    @Environment(AppState.self) private var state
    @Bindable var answer: AnswerState
    var locked: Bool
    var onDone: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 10) {
                ForEach(answer.leftCards) { card in
                    cardButton(card, text: card.text, picked: answer.pickedLeft == card.id)
                }
            }
            VStack(spacing: 10) {
                ForEach(answer.rightCards) { card in
                    let text = answer.exercise.pairs.map { state.t($0[card.pair].tr) } ?? ""
                    cardButton(card, text: text, picked: answer.pickedRight == card.id)
                }
            }
        }
        // Keep Romanian on the left in both interface directions.
        .environment(\.layoutDirection, .leftToRight)
    }

    private func cardButton(_ card: MatchCard, text: String, picked: Bool) -> some View {
        let matched = answer.matchedPairs.contains(card.pair)
        let wrong = answer.wrongFlash.contains(card.id)
        let accent: Accent = wrong ? Theme.red : (matched ? Theme.green : Theme.blue)
        let active = picked || matched || wrong
        return Button {
            tap(card)
        } label: {
            Text(text)
                .font(card.isRomanian ? .print(18, .semibold) : .fun(17, .semibold))
                .foregroundStyle(active ? accent.ink : Theme.text)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 58)
                .padding(.horizontal, 8)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(active ? accent.soft : Theme.card)
                    .shadow(color: Theme.text.opacity(active ? 0 : 0.05), radius: 3, x: 0, y: 1))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(active ? accent.main : Theme.line, lineWidth: active ? 2 : 1))
                .opacity(matched ? 0.6 : 1)
                .modifier(Shake(animatableData: wrong ? 1 : 0))
        }
        .buttonStyle(SquishStyle())
        .disabled(matched || locked)
    }

    private func tap(_ card: MatchCard) {
        Feedback.select()
        if card.isRomanian {
            answer.pickedLeft = answer.pickedLeft == card.id ? nil : card.id
            if state.profile.autoSpeak { Speech.shared.speak(card.text) }
        } else {
            answer.pickedRight = answer.pickedRight == card.id ? nil : card.id
        }
        guard let l = answer.pickedLeft, let r = answer.pickedRight,
              let left = answer.leftCards.first(where: { $0.id == l }),
              let right = answer.rightCards.first(where: { $0.id == r }) else { return }
        if left.pair == right.pair {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                _ = answer.matchedPairs.insert(left.pair)
            }
            answer.pickedLeft = nil
            answer.pickedRight = nil
            Feedback.pair()
            if answer.matchedPairs.count == answer.leftCards.count {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onDone() }
            }
        } else {
            answer.matchMistakes += 1
            Haptics.error()
            withAnimation(.linear(duration: 0.4)) { answer.wrongFlash = [l, r] }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                answer.wrongFlash = []
                answer.pickedLeft = nil
                answer.pickedRight = nil
            }
        }
    }
}

// MARK: - Listen

struct ListenBody: View {
    @Environment(AppState.self) private var state
    @Bindable var answer: AnswerState
    var locked: Bool

    var body: some View {
        let ro = answer.exercise.ro ?? ""
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Spacer()
                // The recording starts only when the learner asks for it; the ring invites the first tap.
                SpeakerButton(text: ro, size: 92, accent: Theme.blue, invite: !locked)
                SpeakerButton(text: ro, size: 56, accent: Theme.teal, slow: true)
                Spacer()
            }
            .environment(\.layoutDirection, .leftToRight)
            .padding(.vertical, 6)
            if !locked {
                Text(state.t("הקישו על הרמקול כדי להאזין", "Tap the speaker to listen"))
                    .font(.fun(14, .medium))
                    .foregroundStyle(Theme.textSoft)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            if !Speech.shared.hasRomanianVoice {
                Text(state.t("לא נמצא קול רומני במכשיר. הורידו: הגדרות ← נגישות ← תוכן מוקרא ← קולות ← רומנית.",
                             "No Romanian voice found. Add one in Settings → Accessibility → Spoken Content → Voices → Romanian."))
                    .font(.fun(13, .medium))
                    .foregroundStyle(Theme.textSoft)
            }
            if locked {
                RomanianCard(text: ro, translation: state.t(answer.exercise.tr), big: false)
            }
            if answer.usesOptions {
                OptionList(answer: answer, locked: locked, speakOnTap: false)
            } else {
                RomanianField(text: $answer.text, placeholder: state.t("מה שמעתם?", "What did you hear?"), locked: locked)
            }
        }
    }
}

// MARK: - Speak (interview question)

struct SpeakBody: View {
    @Environment(AppState.self) private var state
    @Bindable var answer: AnswerState
    var locked: Bool
    @State private var dictation = Dictation()

    var body: some View {
        let ex = answer.exercise
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 10) {
                GlyphTile(icon: "building.columns.fill", accent: Theme.burgundy, size: 44, filled: true)
                VStack(alignment: .leading, spacing: 6) {
                    GlossedText(ex.ro ?? "", store: state.content.glosses, font: .fun(21, .bold), notes: answer.allowsHints)
                        .romanian()
                    if let tr = ex.tr {
                        Text(state.t(tr))
                            .font(.fun(14, .medium))
                            .foregroundStyle(Theme.textSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    SpeakerButton(text: ex.ro ?? "", size: 40, accent: Theme.burgundy)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.burgundy.main.opacity(0.45), lineWidth: 1))
            }
            .environment(\.layoutDirection, .leftToRight)

            if answer.revealedModel {
                VStack(alignment: .leading, spacing: 10) {
                    Text(state.t("תשובה לדוגמה", "Sample answer"))
                        .font(.fun(14, .heavy))
                        .foregroundStyle(Theme.textSoft)
                    RomanianCard(text: ex.model ?? "", translation: state.t(ex.modelTr), big: false)
                    if !locked {
                        Text(state.t("אמרו את התשובה שלכם בקול. הצלחתם?", "Say your own answer out loud. Did you manage?"))
                            .font(.fun(16, .semibold))
                            .foregroundStyle(Theme.text)
                        HStack(spacing: 10) {
                            rateButton(title: state.t("עוד לא", "Not yet"), value: false, accent: Theme.orange)
                            rateButton(title: state.t("כן!", "Yes!"), value: true, accent: Theme.green)
                        }
                    }
                }
            } else {
                RomanianField(text: $answer.text, placeholder: state.t("התשובה שלכם ברומנית…", "Your answer in Romanian…"), locked: locked, multiline: true)
                if !locked, dictation.isSupported {
                    micRow
                }
                if !locked {
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { answer.revealedModel = true }
                        Feedback.tap()
                    } label: {
                        Label(state.t("להציג תשובה לדוגמה ולענות בעל-פה", "Show a sample answer and say mine out loud"), systemImage: "eye.fill")
                            .font(.fun(15, .bold))
                            .foregroundStyle(Theme.blue.main)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Speak the answer: live Romanian speech-to-text that fills the answer field.
    private var micRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    Feedback.tap()
                    dictation.toggle { spoken in
                        let joined = (answer.text + " " + spoken).trimmingCharacters(in: .whitespaces)
                        if !spoken.isEmpty { answer.text = joined }
                    }
                } label: {
                    Image(systemName: dictation.isListening ? "stop.fill" : "mic.fill")
                        .font(.system(size: 22, weight: .bold))
                        .frame(width: 58, height: 52)
                        .symbolEffect(.pulse, isActive: dictation.isListening)
                }
                .buttonStyle(PressableStyle(accent: dictation.isListening ? Theme.red : Theme.purple, radius: 16, ledge: 4))
                .accessibilityLabel(state.t("לענות בדיבור", "Answer by speaking"))
                Text(dictation.isListening
                     ? (dictation.transcript.isEmpty ? state.t("מקשיב… דברו ברומנית", "Listening… speak Romanian") : dictation.transcript)
                     : state.t("לחצו ודברו ברומנית", "Tap and say it in Romanian"))
                    .font(.fun(15, .semibold))
                    .foregroundStyle(dictation.isListening ? Theme.text : Theme.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            switch dictation.status {
            case .denied:
                micNote(state.t("אין הרשאה למיקרופון או לזיהוי דיבור. אפשר לאשר בהגדרות האייפון ← Pașaport.",
                                "Microphone or speech recognition is not allowed. Enable it in iPhone Settings → Pașaport."))
            case .unavailable:
                micNote(state.t("זיהוי דיבור ברומנית לא זמין כרגע (נדרש חיבור לאינטרנט).",
                                "Romanian speech recognition is not available right now (it needs an internet connection)."))
            case .failed:
                micNote(state.t("ההקלטה לא הצליחה. נסו שוב או הקלידו.", "Recording failed. Try again or type."))
            case .idle, .requesting, .listening, .finishing:
                EmptyView()
            }
        }
        .onDisappear { dictation.stop() }
        .onChange(of: locked) { _, isLocked in if isLocked { dictation.stop() } }
    }

    private func micNote(_ text: String) -> some View {
        Text(text)
            .font(.fun(13, .medium))
            .foregroundStyle(Theme.orange.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func rateButton(title: String, value: Bool, accent: Accent) -> some View {
        Button {
            answer.selfRated = value
            Feedback.tap()
        } label: {
            Text(title)
                .font(.fun(17, .heavy))
                .frame(maxWidth: .infinity)
                .frame(height: 48)
        }
        .buttonStyle(PressableStyle(accent: accent, filled: answer.selfRated == value))
    }
}
