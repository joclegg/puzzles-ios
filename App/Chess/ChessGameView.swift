import ChessEngine
import PuzzlesCore
import SwiftUI

struct ChessGameView: View {
    let gameId: Int64
    let onOpenGame: (Int64) -> Void
    let onHome: () -> Void

    var body: some View {
        ChessGameContent(model: ChessGameModel(gameId: gameId), onOpenGame: onOpenGame, onHome: onHome)
            .id(gameId)
    }
}

private struct ChessTourTargets: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    fileprivate func tourTarget(_ key: String) -> some View {
        anchorPreference(key: ChessTourTargets.self, value: .bounds) { [key: $0] }
    }
}

private let chessRules = [
    "Each puzzle is a position from a real game. Your opponent has just moved: find the best reply.",
    "Tap a piece, then the square to move it to. When you find the right move, your opponent answers, until the line is done.",
    "A wrong move is taken back and counted as a mistake. Any move that gives checkmate solves the puzzle.",
]

private let chessTour = [
    ("board", "Tap one of your pieces, then the square to move it to. Find the best move each turn."),
    ("hint", "Stuck? The bulb shows the piece to move, then where it goes."),
    ("menu", "Restart, show the solution and settings live in this menu."),
]

private struct ChessGameContent: View {
    @State var model: ChessGameModel
    let onOpenGame: (Int64) -> Void
    let onHome: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(ChessSettingKey.showTimer) private var showTimer = true
    @AppStorage(ChessSettingKey.showCoordinates) private var showCoordinates = true
    @AppStorage(ChessSettingKey.showHints) private var showHints = false
    @AppStorage(ChessSettingKey.showTutorial) private var showTutorial = true
    @AppStorage(ChessSettingKey.allowReveal) private var allowReveal = false
    @State private var showSettings = false
    @State private var revealing = false
    @State private var rulesOpen = false
    @State private var tourStep: Int?
    @State private var failed = false

    private var colors: ChessColors { ChessColors.of(scheme) }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 0) {
                header
                HelpersButton { showSettings = true }
            }
            statusLine
            if let board = model.board(showCoordinates: showCoordinates) {
                ChessBoardView(board: board) { model.tap($0) }
                    .tourTarget("board")
                    .padding(.horizontal, 16)
            }
            Spacer()
        }
        .chessScreen()
        .overlayPreferenceValue(ChessTourTargets.self) { targets in
            GeometryReader { proxy in
                if let tourStep, let rect = targets[chessTour[tourStep].0].map({ proxy[$0] }) {
                    tourOverlay(step: tourStep, rect: rect)
                } else if let tourStep {
                    tourOverlay(step: tourStep, rect: nil)
                }
            }
        }
        .overlay { dialogs }
        .navigationDestination(isPresented: $showSettings) {
            SettingsHubView(initial: .chess) { showSettings = false }
        }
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
        HStack(spacing: 0) {
            ChessBackButton(action: onHome)
            VStack(alignment: .leading) {
                Text(model.ref?.title ?? "")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("game_title")
                HStack(spacing: 12) {
                    if showTimer {
                        ElapsedTimeText { model.elapsedMs }.monospacedDigit().accessibilityIdentifier("timer")
                    }
                    Text("Rated \(model.ref?.puzzle.rating ?? 0)").accessibilityIdentifier("rating")
                }
                .font(.footnote)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            ChessIconButton(
                systemName: "arrow.uturn.backward",
                label: "Undo the last move",
                id: "undo",
                enabled: model.canUndo
            ) { model.undo() }
            if showHints {
                ChessIconButton(systemName: "lightbulb", label: "Show a hint", id: "hint", enabled: model.canHint) {
                    model.hint()
                }
                .tourTarget("hint")
            }
            if showTutorial {
                ChessIconButton(systemName: "questionmark.circle", label: "Show the rules", id: "rules") {
                    rulesOpen = true
                }
            }
            menu.tourTarget("menu")
        }
        .padding(.horizontal, 4)
    }

    private var menu: some View {
        GameMenu(key: ObjectIdentifier(model), items: menuItems, height: 44)
            .equatable()
    }

    private var menuItems: [GameMenuItem] {
        var items = [
            GameMenuItem(title: "Restart this puzzle", id: "restart", disabled: model.isSolved) { model.restart() },
            GameMenuItem(title: "New puzzle", id: "new_puzzle", action: newPuzzle),
        ]
        if allowReveal && !model.isSolved {
            items.append(GameMenuItem(title: "Show solution", id: "menu_solution") { revealing = true })
        }
        items.append(GameMenuItem(title: "Settings", id: "menu_settings") { showSettings = true })
        return items
    }

    @ViewBuilder
    private var dialogs: some View {
        if revealing {
            ChessDialog(id: "reveal_dialog", onDismiss: { revealing = false }) {
                Text("Show the solution?").font(.title2)
                Text("This ends the puzzle. It won't count towards best times.")
            } buttons: {
                Button("Cancel") { revealing = false }
                Button("Show solution") {
                    revealing = false
                    model.revealSolution()
                }
                .accessibilityIdentifier("confirm_reveal")
            }
        } else if rulesOpen {
            ChessDialog(id: "rules_dialog", onDismiss: { rulesOpen = false }) {
                Text("How to play").font(.title2)
                ForEach(chessRules, id: \.self) { Text($0) }
            } buttons: {
                Button("Walk me through it") {
                    rulesOpen = false
                    tourStep = 0
                }
                .accessibilityIdentifier("walkthrough_start")
                Button("Got it") { rulesOpen = false }
                    .accessibilityIdentifier("rules_close")
            }
        } else if model.promoting != nil {
            promotionDialog
        } else if failed {
            ChessDialog(id: "load_failed_dialog", onDismiss: { failed = false }) {
                Text("Couldn't load that puzzle.")
            } buttons: {
                Button("OK") { failed = false }
            }
        } else if model.showSolvedDialog {
            solvedDialog
        }
    }

    private var solvedDialog: some View {
        WinDialog(
            title: "Solved!",
            accent: colors.accent,
            dailyGroup: "CHESS",
            newBest: model.newBest,
            stats: solvedStats,
            tag: "solved_dialog",
            newLabel: model.ref?.level.label,
            newTag: "solved_new_puzzle",
            shareText: SettingsTab.chess.winShareText(puzzleId: model.ref?.id),
            onNew: newPuzzle
        ) {
            Button("Home", action: onHome).accessibilityIdentifier("solved_home")
        }
    }

    private var statusLine: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(model.ref?.puzzle.player == .black ? Color.black : Color.white)
                .overlay(Circle().stroke(Color.primary.opacity(0.4)))
                .frame(width: 14, height: 14)
                .accessibilityHidden(true)
            Text(model.status)
                .font(.body.weight(.medium))
                .accessibilityIdentifier("chess_status")
        }
    }

    private var promotionDialog: some View {
        let player = model.ref?.puzzle.player ?? .white
        return ChessDialog(id: "promotion_dialog", onDismiss: { model.cancelPromotion() }) {
            Text("Promote to").font(.title2)
            HStack(spacing: 12) {
                ForEach(Array("qrbn"), id: \.self) { piece in
                    let shown: Character = player == .white ? Character(piece.uppercased()) : piece
                    Button {
                        model.promote(piece)
                    } label: {
                        ChessPieceImage(piece: shown)
                            .frame(width: 56, height: 56)
                            .background(colors.light, in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(ChessPieceImage.name(shown))
                    .accessibilityIdentifier("promote_\(piece)")
                }
            }
        } buttons: {
            Button("Cancel") { model.cancelPromotion() }
        }
    }

    private var solvedStats: [WinStat] {
        var stats = [
            WinStat(
                label: "Mistakes", value: model.mistakes == 0 ? "None, first try!" : "\(model.mistakes)", tag: "solved_mistakes"),
            WinStat(label: "Time", value: formatDuration(model.elapsedMs), tag: "solved_time"),
        ]
        if model.hints > 0 {
            stats.append(WinStat(label: "Hints", value: "\(model.hints)"))
        }
        return stats
    }

    private func tourOverlay(step: Int, rect: CGRect?) -> some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.4).ignoresSafeArea().onTapGesture { tourStep = nil }
            if let rect {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.accentColor, lineWidth: 4)
                    .frame(width: rect.width + 8, height: rect.height + 8)
                    .position(x: rect.midX, y: rect.midY)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Step \(step + 1) of \(chessTour.count)").font(.caption2)
                Text(chessTour[step].1).accessibilityIdentifier("walkthrough_text")
                HStack(spacing: 16) {
                    Spacer()
                    Button(step == chessTour.count - 1 ? "Close" : "Skip") { tourStep = nil }
                        .accessibilityIdentifier("walkthrough_close")
                    if step > 0 {
                        Button("Back") { tourStep = step - 1 }
                            .accessibilityIdentifier("walkthrough_back")
                    }
                    if step < chessTour.count - 1 {
                        Button("Next") { tourStep = step + 1 }
                            .accessibilityIdentifier("walkthrough_next")
                    }
                }
            }
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            .padding(16)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("walkthrough")
        }
    }

    private func newPuzzle() {
        Task {
            do {
                onOpenGame(try await model.newPuzzle())
            } catch {
                failed = true
            }
        }
    }
}
