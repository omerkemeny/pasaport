import SwiftUI

/// How the gap of a fill-in sentence is drawn: the chosen answer (or a rule to write on) in its own colour.
struct BlankStyle {
    var text: String
    var color: Color
    var underlined: Bool = false
}

/// A Romanian sentence whose words can be asked about.
///
/// - A word the learner has never met has its meaning printed under it.
/// - Every other word with a note has a dotted underline; tapping it shows the note above the word.
///
/// Notes come from `GlossStore`: the meaning the word has in this very sentence.
struct GlossedText: View {
    @Environment(AppState.self) private var state

    let words: [GlossedWord]
    var font: Font = .fun(22, .bold)
    var color: Color = Theme.text
    /// Off where a note would give the answer away (the question asks what the word means, a test…).
    var notes: Bool = true
    /// Print the meaning under words met for the first time.
    var firstTime: Bool = true
    var blank: BlankStyle? = nil
    /// Show the note under the word instead of over it (where there is no room above, e.g. at the top of a panel).
    var noteBelow: Bool = false

    @State private var open: Int?

    init(_ text: String, fill: String? = nil, store: GlossStore, font: Font = .fun(22, .bold), color: Color = Theme.text,
         notes: Bool = true, firstTime: Bool = true, blank: BlankStyle? = nil, noteBelow: Bool = false, openWord: Int? = nil) {
        // `openWord` starts with one note already showing (screenshots).
        _open = State(initialValue: openWord)
        self.words = store.words(in: text, fill: fill)
        self.font = font
        self.color = color
        self.notes = notes
        self.firstTime = firstTime
        self.blank = blank
        self.noteBelow = noteBelow
    }

    private func isNew(_ word: GlossedWord) -> Bool {
        guard notes, firstTime, let note = word.helpfulNote else { return false }
        return state.isNewWord(note)
    }

    var body: some View {
        // Every word of a sentence that prints a meaning underneath keeps room for one, so the line stays level.
        let anyNew = words.contains(where: isNew)
        FlowLayout(spacing: 6, lineSpacing: anyNew ? 8 : 5, alignment: .leading) {
            ForEach(words) { word in
                wordView(word, reserve: anyNew)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { open = nil } }
        .overlayPreferenceValue(WordBounds.self) { anchors in
            GeometryReader { geo in
                if let open, let anchor = anchors[open], let word = words.first(where: { $0.id == open }), let note = word.helpfulNote {
                    let rect = geo[anchor]
                    NoteSlip(word: word, note: note, lang: state.lang, flagged: word.source.map(state.isNoteFlagged) ?? false) {
                        if let source = word.source { state.flagNote(source) }
                    }
                    .fixedSize()
                    // Centred over the word, but never past the edges of the sentence.
                    .alignmentGuide(.leading) { d in
                        -min(max(rect.midX - d.width / 2, 0), max(geo.size.width - d.width, 0))
                    }
                    .alignmentGuide(.top) { d in noteBelow ? -(rect.maxY + 6) : d.height + 5 - rect.minY }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .transition(.scale(scale: 0.9, anchor: noteBelow ? .top : .bottom).combined(with: .opacity))
                    .id(open)
                }
            }
        }
        // The sentence is Romanian: left to right, whatever the interface language.
        .environment(\.layoutDirection, .leftToRight)
        .task(id: open) {
            // A note that was left open closes by itself.
            guard open != nil else { return }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.2)) { open = nil } }
        }
    }

    @ViewBuilder
    private func wordView(_ word: GlossedWord, reserve: Bool) -> some View {
        if word.isBlank {
            VStack(spacing: 1) {
                Text(blank?.text ?? "_____")
                    .font(font)
                    .foregroundStyle(blank?.color ?? Theme.lineStrong)
                    .underline(blank?.underlined ?? false, color: (blank?.color ?? Theme.lineStrong).opacity(0.6))
                    + Text(trailing(of: word)).font(font).foregroundColor(color)
                if reserve { underLine(" ") }
            }
        } else if notes, let note = word.helpfulNote {
            let fresh = isNew(word)
            Button {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { open = open == word.id ? nil : word.id }
                Haptics.tap()
            } label: {
                VStack(spacing: 1) {
                    Text(word.chunk)
                        .font(font)
                        .foregroundStyle(color)
                        .overlay(alignment: .bottom) {
                            // Dotted rule: "there is a note behind this word".
                            DottedRule()
                                .stroke(open == word.id ? Theme.blue.main : Theme.lineStrong,
                                        style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [0.5, 3.5]))
                                .frame(height: 1.5)
                                .offset(y: 2)
                        }
                    if reserve { underLine(fresh ? note.text(state.lang) : " ") }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .anchorPreference(key: WordBounds.self, value: .bounds) { [word.id: $0] }
            .accessibilityLabel("\(word.core): \(note.text(state.lang))")
        } else {
            VStack(spacing: 1) {
                Text(word.chunk).font(font).foregroundStyle(color)
                if reserve { underLine(" ") }
            }
        }
    }

    /// Punctuation that follows the gap ("___." → ".").
    private func trailing(of word: GlossedWord) -> String {
        word.chunk.replacingOccurrences(of: "___", with: "")
    }

    /// The first-time meaning printed under a word.
    private func underLine(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .fontDesign(.default)
            .foregroundStyle(Theme.blue.ink)
            .lineLimit(1)
            .fixedSize()
            .environment(\.layoutDirection, state.lang.isRTL ? .rightToLeft : .leftToRight)
    }
}

/// Where each word sits, so the note can be placed over the right one.
private struct WordBounds: PreferenceKey {
    static var defaultValue: [Int: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

private struct DottedRule: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + 1, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX - 1, y: rect.midY))
        return p
    }
}

/// The note itself: a small slip of paper with the word's meaning, the phrase it belongs to and its dictionary form.
private struct NoteSlip: View {
    let word: GlossedWord
    let note: WordNote
    let lang: AppLang
    let flagged: Bool
    var onFlag: () -> Void

    private var showsBase: Bool {
        GlossStore.norm(note.b) != GlossStore.norm(word.core) && !note.b.isEmpty
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(note.text(lang))
                    .font(.fun(15, .bold))
                    .foregroundStyle(Theme.text)
                if let phrase = word.phrase {
                    (Text(phrase.words).font(.print(12, .semibold)) + Text("  ") + Text(phrase.note.text(lang)).font(.fun(12, .medium)))
                        .foregroundStyle(Theme.blue.ink)
                }
                if showsBase {
                    Text(note.b)
                        .font(.print(12, .medium))
                        .italic()
                        .foregroundStyle(Theme.textSoft)
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
            .environment(\.layoutDirection, lang.isRTL ? .rightToLeft : .leftToRight)
            if word.source != nil {
                // "This meaning is wrong": collected on the device and sent along with the learner's report.
                Button(action: onFlag) {
                    Image(systemName: flagged ? "flag.fill" : "flag")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(flagged ? Theme.orange.main : Theme.textSoft.opacity(0.7))
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang == .he ? "הפירוש שגוי" : "This meaning is wrong")
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, word.source != nil ? 2 : 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.card)
                .shadow(color: Theme.text.opacity(0.18), radius: 6, x: 0, y: 3)
        )
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.blue.main.opacity(0.55), lineWidth: 1))
        .frame(maxWidth: 260, alignment: .leading)
    }
}
