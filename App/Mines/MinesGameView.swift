import PuzzlesCore
import SwiftUI
import MinesEngine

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

private func rules(hex: Bool) -> [String] {
    [
        "Open every cell that is not a mine.",
        "A number tells you how many of the \(hex ? "six" : "eight") cells around it hide a mine. Flag the cells you know are mines.",
        "Every board can be cleared by reasoning alone, starting from the open area. You never have to guess.",
    ]
}

private func tutorial(hex: Bool) -> [TourStep] {
    [
        TourStep(
            target: "board",
            text: "Tap a cell to open it. Each number counts the mines in the \(hex ? "six" : "eight") cells around it. "
                + "Long press to flag a mine, or tap a number and then a \(hex ? "cell" : "square") next to it."
        ),
        TourStep(target: "flag_mode", text: "Or turn on flag mode, and taps place flags instead."),
        TourStep(target: "menu", text: "Restart, a new board and settings live in this menu."),
    ]
}

struct MinesGameView: View {
    let gameId: Int64
    let onOpen: (Int64) -> Void
    let onHome: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var store = MinesStore.shared
    @State private var model: MinesGameModel?
    @State private var revealing = false
    @State private var minesShown = false
    @State private var rulesOpen = false
    @State private var tourStep: Int?
    @State private var settingsOpen = false

    @AppStorage(MinesSettingKey.showTimer) private var showTimer = true
    @AppStorage(MinesSettingKey.chordOpen) private var chordOpen = true
    @AppStorage(MinesSettingKey.showFlagButton) private var showFlagButton = true
    @AppStorage(MinesSettingKey.holdToFlag) private var holdToFlag = true
    @AppStorage(MinesSettingKey.flagFromNumber) private var flagFromNumber = true
    @AppStorage(MinesSettingKey.tapToFlag) private var tapToFlag = false
    @AppStorage(MinesSettingKey.flagHighlight) private var flagHighlight = true
    @AppStorage(MinesSettingKey.notes) private var notesOn = false
    @AppStorage(MinesSettingKey.showHints) private var showHints = false
    @AppStorage(MinesSettingKey.showTutorial) private var showTutorial = true
    @AppStorage(MinesSettingKey.allowReveal) private var allowReveal = false
    @AppStorage(AlternativeNames.key) private var alternativeNames = false

    var body: some View {
        Group {
            if let model {
                content(model)
            } else {
                ProgressView()
            }
        }
        .tint(MinesColors.accent)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $settingsOpen) {
            SettingsHubView(initial: .mines)
        }
        .task {
            if model == nil {
                model = MinesGameModel(id: gameId, store: store)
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

    private func content(_ model: MinesGameModel) -> some View {
        VStack(spacing: 0) {
            topBar(model)
            if let message = model.game.hint?.message {
                Text(minesText(message))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
                    .accessibilityIdentifier("hint_message")
            }
            if model.game.isLost {
                lost(model)
            }
            MinesBoardView(
                game: model.game, showMines: model.isOver && !minesHidden(model), zoomed: model.zoomed, canZoom: model.level.zooms,
                focusCell: model.focusCell, flagTargets: flagHighlight ? model.flagTargets : [], selected: model.flagFrom,
                notes: notesOn ? model.notes : Notes(), onZoom: { model.zoomed = $0 },
                onOpen: {
                    model.onCell(
                        $0, chordOpen: chordOpen, flagFromNumber: flagFromNumber, flagButton: showFlagButton, tapToFlag: tapToFlag,
                        notesOn: notesOn)
                },
                onFlag: { model.onHold($0, tapToFlag: tapToFlag, holdToFlag: holdToFlag) }
            )
            .anchorPreference(key: TourAnchors.self, value: .bounds) { ["board": $0] }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            Spacer(minLength: 0)
            if notesOn && !model.isOver {
                notesBar(model)
            }
            if showFlagButton {
                flagModeButton(model)
            }
        }
        .overlayPreferenceValue(TourAnchors.self) { anchors in
            GeometryReader { proxy in
                if let tourStep {
                    let steps = tutorial(hex: model.game.board.hex).filter { showFlagButton || $0.target != "flag_mode" }
                        .map { TourStep(target: $0.target, text: minesText($0.text)) }
                    MinesWalkthrough(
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

    private func topBar(_ model: MinesGameModel) -> some View {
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
                    Label("\(model.game.flagsLeft)", systemImage: "flag.fill")
                        .labelStyle(.titleAndIcon)
                        .accessibilityLabel(minesText(model.game.flagsLeft == 1 ? "1 mine left" : "\(model.game.flagsLeft) mines left"))
                        .accessibilityIdentifier("flags_left")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 16)
            HStack(spacing: 0) {
                tool("arrow.uturn.backward", "Undo the last move", "undo", enabled: model.canUndo) { model.onUndo() }
                if showFlagButton {
                    tool(model.flagMode ? "flag.fill" : "flag", minesText("Flag mode"), "flag_mode") { model.flagMode.toggle() }
                        .accessibilityAddTraits(model.flagMode ? .isSelected : [])
                        .anchorPreference(key: TourAnchors.self, value: .bounds) { ["flag_mode": $0] }
                }
                if model.level.zooms {
                    tool(
                        model.zoomed ? "minus.magnifyingglass" : "plus.magnifyingglass", model.zoomed ? "Zoom out" : "Zoom in", "zoom"
                    ) {
                        model.zoomed.toggle()
                    }
                }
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

    private func menu(_ model: MinesGameModel) -> some View {
        GameMenu(key: ObjectIdentifier(model), items: menuItems(model), width: 38, height: 44, tinted: true)
            .equatable()
    }

    private func menuItems(_ model: MinesGameModel) -> [GameMenuItem] {
        var items = [
            GameMenuItem(title: "Restart this board", id: "restart", disabled: model.isOver) { model.onRestart() },
            GameMenuItem(title: "New board", id: "new_puzzle") { newPuzzle(model) },
        ]
        if allowReveal && !model.isOver {
            items.append(GameMenuItem(title: minesText("Show the mines"), id: "menu_solution") { revealing = true })
        }
        items.append(GameMenuItem(title: "Settings", id: "menu_settings") { settingsOpen = true })
        return items
    }

    private func minesText(_ text: String) -> String {
        AlternativeNames.minesText(text, enabled: alternativeNames)
    }

    @ViewBuilder
    private func flagModeButton(_ model: MinesGameModel) -> some View {
        let button = Button {
            model.flagMode.toggle()
        } label: {
            HStack(spacing: 8) {
                PuzzleIcon.image(model.flagMode ? "flag.fill" : "flag")
                Text(tapToFlag ? "Open mode" : minesText("Flag mode"))
            }
        }
        .accessibilityIdentifier("flag_mode_bottom")
        .accessibilityAddTraits(model.flagMode ? .isSelected : [])
        .padding(.vertical, 8)
        if model.flagMode {
            button.buttonStyle(.borderedProminent)
        } else {
            button.buttonStyle(.bordered)
        }
    }

    private func notesBar(_ model: MinesGameModel) -> some View {
        HStack(spacing: 8) {
            Button {
                model.noting.toggle()
            } label: {
                Text("Notes")
            }
            .buttonStyle(.bordered)
            .tint(model.noting ? MinesColors.accent : .secondary)
            .accessibilityIdentifier("notes_toggle")
            .accessibilityAddTraits(model.noting ? .isSelected : [])
            ForEach(MinesColors.notes.indices, id: \.self) { index in
                let selected = model.noting && model.noteColour == index
                Button {
                    model.onNoteColour(index)
                } label: {
                    Circle()
                        .fill(MinesColors.notes[index].opacity(selected ? 1 : 0.6))
                        .frame(width: 32, height: 32)
                        .overlay { Circle().stroke(selected ? Color.primary : .clear, lineWidth: 3) }
                }
                .accessibilityLabel("\(MinesColors.noteNames[index]) notes")
                .accessibilityIdentifier("note_colour_\(index)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Button("Clear") {
                model.notes = Notes()
            }
            .accessibilityIdentifier("notes_clear")
        }
        .padding(.top, 8)
        .accessibilityIdentifier("notes_bar")
    }

    @ViewBuilder
    private func lostButtons(_ model: MinesGameModel) -> some View {
        if minesHidden(model) {
            Button(minesText("Show mines")) { minesShown = true }.accessibilityIdentifier("lost_show_mines")
        }
        Button(minesText("Try again")) { retry(model) }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("lost_try_again")
        Button(minesText("New board")) { newPuzzle(model) }.buttonStyle(.borderedProminent).accessibilityIdentifier("lost_new_board")
        Button(minesText("Home"), action: onHome).accessibilityIdentifier("lost_home")
    }

    private func lost(_ model: MinesGameModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(minesText("Boom! That was a mine.")).font(.subheadline.weight(.semibold))
            ViewThatFits {
                HStack(spacing: 12) { lostButtons(model) }
                VStack(alignment: .leading, spacing: 8) { lostButtons(model) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .overlay { RoundedRectangle(cornerRadius: 12).stroke(.secondary.opacity(0.4)) }
        .padding(.horizontal, 16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lost")
    }

    private func minesHidden(_ model: MinesGameModel) -> Bool {
        model.game.isLost && !minesShown
    }

    private func retry(_ model: MinesGameModel) {
        minesShown = false
        if let id = model.retry() {
            onOpen(id)
        }
    }

    private func newPuzzle(_ model: MinesGameModel) {
        let level = model.level
        let seed = Int64.random(in: .min ... .max)
        Task {
            onOpen(await store.start { PuzzleRef.random(seed: seed, level: level) })
        }
    }

    @ViewBuilder
    private func dialogs(_ model: MinesGameModel) -> some View {
        if revealing {
            MinesDialog(title: "Show the solution?", onDismiss: { revealing = false }) {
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
            MinesDialog(title: "How to play", onDismiss: { rulesOpen = false }) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(rules(hex: model.game.board.hex), id: \.self) { Text(minesText($0)) }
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
                title: "Cleared!",
                accent: MinesColors.accent,
                dailyGroup: "MINES",
                newBest: model.newBest,
                stats: solvedStats(model),
                tag: "solved_dialog",
                newLabel: model.level.label,
                newTag: "solved_new_puzzle",
                shareText: SettingsTab.mines.winShareText(puzzleId: model.puzzleId),
                onNew: { newPuzzle(model) }
            ) {
                Button("Home", action: onHome).accessibilityIdentifier("solved_home")
            }
        }
    }

    private func solvedStats(_ model: MinesGameModel) -> [WinStat] {
        var stats = [WinStat(label: "Time", value: formatDuration(model.elapsedMs), tag: "solved_time")]
        if model.hints > 0 {
            stats.append(WinStat(label: "Hints", value: "\(model.hints)"))
        }
        return stats
    }
}

private struct MinesWalkthrough: View {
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
