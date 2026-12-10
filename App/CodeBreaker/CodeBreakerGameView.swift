import PuzzlesCore
import SwiftUI
import CodeBreakerEngine

private struct TourAnchors: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

private struct TourStep {
    let target: String
    let text: String
}

private let rules = [
    "Find the hidden code of coloured pegs in \(maxGuesses) guesses. Easy codes have 4 pegs, Medium 5 and Hard 6.",
    "After each guess, a solid dot means a peg is the right colour in the right place. A hollow dot means a colour is in the code, but somewhere else.",
    "Easy codes never repeat a colour. Medium and Hard codes can.",
]

private let tutorial = [
    TourStep(target: "palette", text: "Tap an empty slot to choose where the next colour goes. Tap a filled peg to remove it."),
    TourStep(
        target: "board",
        text:
            "After each guess, a solid dot means a peg is the right colour in the right place, and a hollow dot means a right colour in the wrong place."
    ),
    TourStep(target: "menu", text: "Restart, a new code and settings live in this menu."),
]

struct CodeBreakerGameView: View {
    let gameId: Int64
    let onOpen: (Int64) -> Void
    let onHome: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var store = CodeBreakerStore.shared
    @State private var model: CodeBreakerGameModel?
    @State private var revealing = false
    @State private var codeShown = false
    @State private var rulesOpen = false
    @State private var tourStep: Int?
    @State private var settingsOpen = false

    @AppStorage(CodeBreakerSettingKey.showTimer) private var showTimer = true
    @AppStorage(CodeBreakerSettingKey.colourFirst) private var colourFirst = false
    @AppStorage(CodeBreakerSettingKey.showColourNumbers) private var showColourNumbers = false
    @AppStorage(CodeBreakerSettingKey.showHints) private var showHints = false
    @AppStorage(CodeBreakerSettingKey.showTutorial) private var showTutorial = true
    @AppStorage(CodeBreakerSettingKey.allowReveal) private var allowReveal = false

    var body: some View {
        Group {
            if let model {
                content(model)
            } else {
                ProgressView()
            }
        }
        .tint(CodeBreakerColors.accent)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $settingsOpen) {
            SettingsHubView(initial: .codeBreaker)
        }
        .task {
            if model == nil {
                model = CodeBreakerGameModel(id: gameId, store: store)
            }
            model?.onVisible()
        }
        .onAppear { model?.onVisible() }
        .onDisappear { model?.onHidden() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model?.onVisible()
            } else {
                model?.onHidden()
            }
        }
    }

    private func content(_ model: CodeBreakerGameModel) -> some View {
        VStack(spacing: 0) {
            topBar(model)
            HelpersButton { settingsOpen = true }
            ScrollView {
                VStack(spacing: 12) {
                    Text(model.isOver ? model.level.label : guessesLeftLabel(model.game.guessesLeft))
                        .font(.subheadline)
                        .accessibilityIdentifier("guesses_left")
                    CodeBreakerBoardView(
                        game: model.game,
                        over: model.isOver,
                        showNumbers: showColourNumbers,
                        selectedSlot: model.selectedSlot,
                        onSlot: { model.onSlot($0, colourFirst: colourFirst) }
                    )
                    .anchorPreference(key: TourAnchors.self, value: .bounds) { ["board": $0] }
                    if !model.isOver {
                        CodeBreakerPalette(
                            colours: model.game.puzzle.colours, showNumbers: showColourNumbers,
                            enabled: colourFirst || model.game.draft.contains(nil),
                            selectedColour: colourFirst ? model.selectedColour : nil,
                            onColour: { model.onColour($0, colourFirst: colourFirst) }
                        )
                        .anchorPreference(key: TourAnchors.self, value: .bounds) { ["palette": $0] }
                        Button("Check", action: model.onCheck)
                            .buttonStyle(.borderedProminent)
                            .disabled(model.game.draft.contains(nil))
                            .accessibilityIdentifier("check")
                    }
                    if model.game.isLost || model.revealed {
                        answer(model)
                    }
                }
                .padding(.vertical, 12)
            }
            Spacer(minLength: 0)
        }
        .overlayPreferenceValue(TourAnchors.self) { anchors in
            GeometryReader { proxy in
                if let tourStep {
                    let steps = tutorial
                    CodeBreakerWalkthrough(
                        step: steps[tourStep],
                        index: tourStep,
                        count: steps.count,
                        target: anchors[steps[tourStep].target].map { proxy[$0] },
                        onStep: { self.tourStep = $0 },
                        onClose: { self.tourStep = nil }
                    )
                }
            }
        }
        .overlay { dialogs(model) }
    }

    private func topBar(_ model: CodeBreakerGameModel) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityIdentifier("game_title")
                HStack(spacing: 12) {
                    if showTimer {
                        ElapsedTimeText { model.elapsedMs }.monospacedDigit().accessibilityIdentifier("timer")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 16)
            HStack(spacing: 0) {
                if showHints {
                    tool("lightbulb", "Show a hint", "hint", enabled: !model.isOver) { model.onHint() }
                }
                if showTutorial {
                    tool("questionmark.circle", "Show the rules", "rules") { rulesOpen = true }
                }
                menu(model)
                    .anchorPreference(key: TourAnchors.self, value: .bounds) { ["menu": $0] }
            }
            .padding(.horizontal, 4)
        }
    }

    private func tool(_ icon: String, _ label: String, _ tag: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PuzzleIcon.image(icon).frame(width: 38, height: 44)
        }
        .tint(.primary)
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(tag)
    }

    private func menu(_ model: CodeBreakerGameModel) -> some View {
        GameMenu(key: ObjectIdentifier(model), items: menuItems(model), width: 38, height: 44, tinted: true)
            .equatable()
    }

    private func menuItems(_ model: CodeBreakerGameModel) -> [GameMenuItem] {
        var items = [
            GameMenuItem(title: "Restart this code", id: "restart", disabled: model.isOver) { model.onRestart() },
            GameMenuItem(title: "New code", id: "new_puzzle") { newPuzzle(model) },
        ]
        if allowReveal && !model.isOver {
            items.append(GameMenuItem(title: "Show the code", id: "menu_solution") { revealing = true })
        }
        items.append(GameMenuItem(title: "Settings", id: "menu_settings") { settingsOpen = true })
        return items
    }

    private func answer(_ model: CodeBreakerGameModel) -> some View {
        VStack(spacing: 12) {
            Text(model.game.isLost ? "Out of guesses" : "The code").font(.headline)
            if codeHidden(model) {
                Button("Show the code") { codeShown = true }.accessibilityIdentifier("answer_show_code")
            } else {
                HStack(spacing: 8) {
                    ForEach(Array(model.game.puzzle.code.enumerated()), id: \.offset) { _, colour in
                        CodeBreakerPeg(colour: colour, showNumber: showColourNumbers)
                    }
                }
            }
            HStack(spacing: 16) {
                if model.game.isLost, dailyDate(fromId: model.puzzleId) != nil {
                    Button("Try again") { retryDaily(model) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("answer_try_again")
                }
                Button("New code") { newPuzzle(model) }.buttonStyle(.borderedProminent).accessibilityIdentifier("answer_new_code")
                Button("Home", action: onHome).accessibilityIdentifier("answer_home")
            }
        }
        .padding(16)
        .overlay { RoundedRectangle(cornerRadius: 12).stroke(.secondary.opacity(0.4)) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("answer")
    }

    private func codeHidden(_ model: CodeBreakerGameModel) -> Bool {
        model.game.isLost && !codeShown && dailyDate(fromId: model.puzzleId) != nil
    }

    private func retryDaily(_ model: CodeBreakerGameModel) {
        codeShown = false
        if let id = model.retry() {
            onOpen(id)
        }
    }

    private func newPuzzle(_ model: CodeBreakerGameModel) {
        let level = model.level
        let seed = Int64.random(in: .min ... .max)
        Task {
            onOpen(await store.start { PuzzleRef.random(seed: seed, level: level) })
        }
    }

    @ViewBuilder
    private func dialogs(_ model: CodeBreakerGameModel) -> some View {
        if revealing {
            CodeBreakerDialog(title: "Show the solution?", onDismiss: { revealing = false }) {
                Text("This ends the game. It won't count towards best times.")
            } buttons: {
                Button("Cancel") { revealing = false }
                Button("Show solution") {
                    revealing = false
                    model.onReveal()
                }
                .accessibilityIdentifier("confirm_reveal")
            }
        }
        if rulesOpen {
            CodeBreakerDialog(title: "How to play", onDismiss: { rulesOpen = false }) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(rules, id: \.self) { Text($0) }
                }
            } buttons: {
                Button("Walk me through it") {
                    rulesOpen = false
                    tourStep = 0
                }
                .accessibilityIdentifier("walkthrough_start")
                Button("Got it") { rulesOpen = false }
                    .accessibilityIdentifier("rules_close")
            }
        }
        if model.game.isSolved && model.resultSaved {
            WinDialog(
                title: "Cracked it!",
                accent: CodeBreakerColors.accent,
                dailyGroup: "CODE_BREAKER",
                newBest: model.newBest,
                stats: solvedStats(model),
                tag: "solved_dialog",
                newLabel: model.level.label,
                newTag: "solved_new_puzzle",
                shareText: SettingsTab.codeBreaker.winShareText(puzzleId: model.puzzleId),
                onNew: { newPuzzle(model) }
            ) {
                Button("Home", action: onHome).accessibilityIdentifier("solved_home")
            }
        }
    }

    private func solvedStats(_ model: CodeBreakerGameModel) -> [WinStat] {
        var stats = [
            WinStat(label: "Guesses", value: "\(model.game.guesses.count)", tag: "solved_guesses"),
            WinStat(label: "Time", value: formatDuration(model.elapsedMs), tag: "solved_time"),
        ]
        if model.hints > 0 {
            stats.append(WinStat(label: "Hints", value: "\(model.hints)"))
        }
        return stats
    }
}

private struct CodeBreakerWalkthrough: View {
    let step: TourStep
    let index: Int
    let count: Int
    let target: CGRect?
    let onStep: (Int) -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.4).ignoresSafeArea().accessibilityHidden(true)
            if let target {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(.primary, lineWidth: 4)
                    .frame(width: target.width + 12, height: target.height + 12)
                    .position(x: target.midX, y: target.midY)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Step \(index + 1) of \(count)").font(.caption)
                Text(step.text).accessibilityIdentifier("walkthrough_text")
                HStack(spacing: 16) {
                    Spacer()
                    Button(index == count - 1 ? "Close" : "Skip", action: onClose)
                        .accessibilityIdentifier("walkthrough_close")
                    if index > 0 {
                        Button("Back") { onStep(index - 1) }.accessibilityIdentifier("walkthrough_back")
                    }
                    if index < count - 1 {
                        Button("Next") { onStep(index + 1) }.accessibilityIdentifier("walkthrough_next")
                    }
                }
            }
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
            .padding(16)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("walkthrough")
        }
    }
}
