import PuzzlesCore
import SightlinesEngine
import SwiftUI

private struct TourBounds: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]

    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    fileprivate func tourTarget(_ key: String) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: TourBounds.self, value: [key: proxy.frame(in: .named("sightlines_game"))])
            }
        }
    }
}

struct SightlinesGameView: View {
    let onOpenGame: (Int64) -> Void
    let onHome: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SightlinesSettings.inputMode) private var inputMode = SightlinesSettings.tapToCycle
    @AppStorage(SightlinesSettings.markBrokenRules) private var markBrokenRules = false
    @AppStorage(SightlinesSettings.showTimer) private var showTimer = true
    @AppStorage(SightlinesSettings.showProgress) private var showProgress = false
    @AppStorage(SightlinesSettings.showSeenCount) private var showSeenCount = false
    @AppStorage(SightlinesSettings.showHints) private var showHints = false
    @AppStorage(SightlinesSettings.showTutorial) private var showTutorial = true
    @AppStorage(SightlinesSettings.allowReveal) private var allowReveal = false
    @State private var model: SightlinesGameModel
    @State private var revealing = false
    @State private var rulesOpen = false
    @State private var tourStep: Int?
    @State private var settingsOpen = false
    @State private var bounds: [String: CGRect] = [:]
    @State private var tooltip: String?

    private var pickColour: Bool {
        inputMode == SightlinesSettings.pickColour
    }

    init(id: Int64, onOpenGame: @escaping (Int64) -> Void, onHome: @escaping () -> Void) {
        self.onOpenGame = onOpenGame
        self.onHome = onHome
        _model = State(initialValue: SightlinesGameModel(id: id, store: .shared))
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                header
                if let game = model.game {
                    SightlinesBoardView(state: game, markBroken: markBrokenRules, showSeen: showSeenCount) {
                        model.onDot($0, pickColour: pickColour)
                    }
                    .tourTarget("board")
                    .padding(.horizontal, 12)
                    .padding(.top, 24)
                    if pickColour {
                        SightlinesColourPicker(colour: model.colour) { model.colour = $0 }.padding(.top, 16)
                    }
                    if let message = game.hint?.message {
                        Text(message).padding(.horizontal, 24).padding(.top, 16).accessibilityIdentifier("hint_message")
                    }
                }
                Spacer(minLength: 0)
            }
            if revealing {
                revealDialog
            }
            if model.solved && model.resultSaved {
                solvedDialog
            }
            if rulesOpen {
                rulesDialog
            }
            if let tourStep {
                walkthrough(tourStep)
            }
        }
        .coordinateSpace(name: "sightlines_game")
        .onPreferenceChange(TourBounds.self) { value in
            MainActor.assumeIsolated { bounds = value }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $settingsOpen) { SettingsHubView(initial: .sightlines) }
        .onAppear { model.onVisible() }
        .onDisappear { model.onHidden() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.onVisible()
            } else {
                model.onHidden()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 2) {
            VStack(alignment: .leading) {
                Text(model.title).font(.headline).lineLimit(1).minimumScaleFactor(0.7).accessibilityIdentifier("game_title")
                HStack(spacing: 12) {
                    if showTimer {
                        ElapsedTimeText { model.elapsedMs }.monospacedDigit().accessibilityIdentifier("timer")
                    }
                    if showProgress {
                        Text("\(model.game?.progressPercent ?? 0)%").accessibilityIdentifier("progress")
                    }
                }
            }
            Spacer(minLength: 0)
            tool("arrow.uturn.backward", "Undo the last tap", tag: "undo", enabled: model.canUndo) { model.onUndo() }
            tool("arrow.left.arrow.right", pickColour ? "Pick a colour" : "Tap to cycle", tag: "input_mode") {
                inputMode = pickColour ? SightlinesSettings.tapToCycle : SightlinesSettings.pickColour
            }
            if showHints {
                tool("lightbulb", "Show a hint", tag: "hint", enabled: !model.solved) { model.onHint() }.tourTarget("hint")
            }
            if showTutorial {
                tool("questionmark.circle", "Show the rules", tag: "rules") { rulesOpen = true }
            }
            menu.tourTarget("menu")
        }
        .padding(.horizontal, 12)
        .overlay(alignment: .bottomTrailing) {
            if let tooltip {
                Text(tooltip)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 4))
                    .offset(x: -12, y: 28)
                    .accessibilityIdentifier("tooltip")
            }
        }
        .zIndex(1)
        .task(id: tooltip) {
            guard tooltip != nil else {
                return
            }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                tooltip = nil
            }
        }
    }

    private func tool(
        _ icon: String,
        _ description: String,
        tag: String,
        enabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            PuzzleIcon.image(icon).frame(width: 40, height: 40)
        }
        .disabled(!enabled)
        .simultaneousGesture(LongPressGesture().onEnded { _ in tooltip = description })
        .accessibilityLabel(description)
        .accessibilityIdentifier(tag)
    }

    private var menu: some View {
        GameMenu(key: ObjectIdentifier(model), items: menuItems)
            .equatable()
    }

    private var menuItems: [GameMenuItem] {
        var items = [
            GameMenuItem(title: "Restart this puzzle", id: "restart", disabled: model.solved) { model.onRestart() },
            GameMenuItem(title: "New puzzle", id: "new_puzzle", action: newPuzzle),
        ]
        if allowReveal && !model.solved {
            items.append(GameMenuItem(title: "Show solution", id: "menu_solution") { revealing = true })
        }
        items.append(GameMenuItem(title: "Settings", id: "menu_settings") { settingsOpen = true })
        return items
    }

    private var revealDialog: some View {
        SightlinesDialog(tag: "reveal_dialog", dismiss: { revealing = false }) {
            Text("Show the solution?").font(.title3.weight(.semibold))
            Text("This ends the puzzle. It won't count towards best times.")
            HStack(spacing: 16) {
                Spacer()
                Text("Cancel").sightlinesDialogAction("cancel_reveal") { revealing = false }
                Text("Show solution")
                    .sightlinesDialogAction("confirm_reveal") {
                        revealing = false
                        model.onReveal()
                    }
            }
        }
    }

    private var solvedDialog: some View {
        WinDialog(
            title: "Solved!",
            accent: SightlinesColors.accent,
            dailyGroup: "SIGHTLINES",
            newBest: model.newBest,
            stats: solvedStats,
            tag: "solved_dialog",
            newLabel: model.size.map { sightlinesLabel($0) },
            newTag: "solved_new_puzzle",
            shareText: SettingsTab.sightlines.winShareText(puzzleId: model.puzzleId),
            onNew: newPuzzle
        ) {
            Button("Home", action: onHome).accessibilityIdentifier("solved_home")
        }
    }

    private var solvedStats: [WinStat] {
        var stats = [WinStat(label: "Time", value: formatDuration(model.elapsedMs), tag: "solved_time")]
        if model.hints > 0 {
            stats.append(WinStat(label: "Hints", value: "\(model.hints)"))
        }
        return stats
    }

    private var rules: [String] {
        [
            pickColour
                ? "Fill every dot blue or red. Choose a colour under the board, then tap dots to paint them."
                : "Fill every dot blue or red. Tap a dot to cycle it: blue, red, empty.",
            model.game?.grid.hex == true
                ? "Blue dots can see other blue dots along the three lines through them, in all six directions. Red dots block the view."
                : "Blue dots can see other blue dots in their own row and column. Red dots block the view.",
            "A number says how many blue dots that dot can see.",
            "Every blue dot must see at least one other.",
        ]
    }

    private var tutorial: [(String, String)] {
        [
            (
                "board",
                (pickColour
                    ? "Choose a colour under the board, then tap dots to paint them."
                    : "Tap a dot to cycle it: blue, red, empty.")
                    + " A number says how many blue dots it can see; red dots block the view."
            ),
            ("hint", "Stuck? The bulb points at the next step and explains it."),
            ("menu", "Restart, new puzzle, show the solution and settings live in this menu."),
        ]
    }

    private var rulesDialog: some View {
        SightlinesDialog(tag: "rules_dialog", dismiss: { rulesOpen = false }) {
            Text("How to play").font(.title3.weight(.semibold))
            ForEach(rules, id: \.self) { Text($0) }
            HStack(spacing: 16) {
                Spacer()
                Text("Walk me through it")
                    .sightlinesDialogAction("walkthrough_start") {
                        rulesOpen = false
                        tourStep = 0
                    }
                Text("Got it").sightlinesDialogAction("rules_close") { rulesOpen = false }
            }
        }
    }

    private func walkthrough(_ index: Int) -> some View {
        let steps = tutorial
        let step = steps[index]
        let last = index == steps.count - 1
        return ZStack(alignment: .bottom) {
            Color.black.opacity(0.4).ignoresSafeArea().accessibilityHidden(true)
            if let target = bounds[step.0] {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(SightlinesColors.accent, lineWidth: 4)
                    .frame(width: target.width + 8, height: target.height + 8)
                    .position(x: target.midX, y: target.midY)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Step \(index + 1) of \(steps.count)").font(.caption2)
                Text(step.1).accessibilityIdentifier("walkthrough_text")
                HStack(spacing: 16) {
                    Spacer()
                    Text(last ? "Close" : "Skip").sightlinesDialogAction("walkthrough_close") { tourStep = nil }
                    if index > 0 {
                        Text("Back").sightlinesDialogAction("walkthrough_back") { tourStep = index - 1 }
                    }
                    if !last {
                        Text("Next").sightlinesDialogAction("walkthrough_next") { tourStep = index + 1 }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("walkthrough")
            .padding(16)
        }
    }

    private func newPuzzle() {
        guard let size = model.size else {
            return
        }
        model.closeForNewPuzzle()
        let seed = Int64.random(in: .min ... .max)
        Task {
            onOpenGame(await SightlinesStore.shared.start { PuzzleRef.random(seed: seed, size: size) })
        }
    }
}
