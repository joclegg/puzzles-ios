import ChessEngine
import Foundation
import Observation
import PuzzlesCore

@Observable
@MainActor
final class ChessGameModel {
    static let replyDelay = Duration.milliseconds(450)

    let gameId: Int64
    private(set) var ref: PuzzleRef?
    private(set) var game: GameState?
    private(set) var held: GameState?
    private(set) var selected: Int?
    private(set) var promoting: Move?
    private(set) var hints = 0
    private(set) var mistakes = 0
    private(set) var elapsedMs: Int64 = 0
    private(set) var newBest = false
    private(set) var resultSaved = false
    private(set) var revealed = false

    @ObservationIgnored private var timer = GameTimer()
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private var reply: Task<Void, Never>?

    init(gameId: Int64) {
        self.gameId = gameId
        guard let record = ChessStore.get(gameId), let ref = record.ref else {
            return
        }
        self.ref = ref
        game = GameState(puzzle: ref.puzzle, moves: MoveCodec.decode(record.moves))
        hints = record.hints
        mistakes = record.mistakes
        timer = GameTimer(accumulatedMs: record.elapsedMs)
        elapsedMs = record.elapsedMs
    }

    var shown: GameState? {
        held ?? game
    }

    var isSettling: Bool {
        held != nil
    }

    var isSolved: Bool {
        game?.isSolved ?? false
    }

    var canUndo: Bool {
        !(game?.moves.isEmpty ?? true) && !isSolved && !isSettling
    }

    var canHint: Bool {
        !isSolved && !isSettling && game?.hint?.to == nil
    }

    var showSolvedDialog: Bool {
        isSolved && resultSaved && !isSettling
    }

    var status: String {
        guard let game = shown else {
            return ""
        }
        let side = game.puzzle.player == .white ? "White" : "Black"
        if game.isSolved {
            return "Solved"
        }
        if game.wrong != nil {
            return "Not the best move. Try again."
        }
        if isSettling {
            return "Correct"
        }
        if !game.moves.isEmpty {
            return "Correct! Keep going."
        }
        return game.puzzle.mateIn.map { "\(side) to play, mate in \($0)" } ?? "\(side) to play"
    }

    func board(showCoordinates: Bool) -> ChessBoardState? {
        guard let game = shown else {
            return nil
        }
        return ChessBoardState(
            position: game.position,
            orientation: game.puzzle.player,
            selected: selected,
            targets: game.targets(selected),
            lastMove: game.lastMove,
            wrong: game.wrong,
            hint: game.hint,
            showCoordinates: showCoordinates,
            enabled: !game.isSolved && !revealed
        )
    }

    func tap(_ square: Int) {
        guard let current = game, !isSettling, !revealed else {
            return
        }
        let selection = current.tap(selected: selected, square: square)
        if current.wrong != nil || (current.hint != nil && selection.move != nil) {
            game = GameState(
                puzzle: current.puzzle, moves: current.moves, hint: selection.move == nil ? current.hint : nil)
        }
        selected = selection.selected
        guard let move = selection.move else {
            return
        }
        if current.isPromotion(from: move.from, to: move.to) {
            promoting = move
            return
        }
        play(move.uci)
    }

    func promote(_ piece: Character) {
        guard let move = promoting else {
            return
        }
        promoting = nil
        play(Move(from: move.from, to: move.to, promotion: piece).uci)
    }

    func cancelPromotion() {
        promoting = nil
    }

    func undo() {
        guard let current = game, canUndo else {
            return
        }
        selected = nil
        game = current.undo()
        persistSoon()
    }

    func hint() {
        guard let current = game, canHint else {
            return
        }
        selected = nil
        hints += 1
        game = current.withHint()
        persistSoon()
    }

    func revealSolution() {
        guard let current = game, !current.isSolved, !revealed else {
            return
        }
        settle()
        revealed = true
        selected = nil
        pauseTimer()
        pendingSave?.cancel()
        let shown = current.revealSolution()
        game = shown
        ChessStore.reveal(id: gameId, moves: shown.moves, elapsedMs: elapsedMs, hints: hints, mistakes: mistakes)
    }

    func restart() {
        guard let current = game, !current.isSolved, !revealed else {
            return
        }
        settle()
        selected = nil
        game = current.restart()
        timer = GameTimer()
        elapsedMs = 0
        hints = 0
        mistakes = 0
        resumeTimer()
        persistNow()
    }

    func newPuzzle() async throws -> Int64 {
        guard let level = ref?.level else {
            return gameId
        }
        let next = try await ChessBank.shared.random(level)
        persistNow()
        return ChessStore.start(next)
    }

    func onVisible() {
        resumeTimer()
    }

    func onHidden() {
        pauseTimer()
        persistNow()
    }

    private func play(_ move: String) {
        guard let before = game else {
            return
        }
        let after = before.play(move)
        if after == before {
            return
        }
        if after.wrong != nil {
            mistakes += 1
            game = after
            persistSoon()
            return
        }
        game = after
        let withoutReply = after.withoutReply()
        if withoutReply != after {
            held = withoutReply
            reply?.cancel()
            reply = Task { [weak self] in
                try? await Task.sleep(for: Self.replyDelay)
                if !Task.isCancelled {
                    self?.held = nil
                }
            }
        }
        if after.isSolved {
            finish(after)
        } else {
            persistSoon()
        }
    }

    private func settle() {
        reply?.cancel()
        held = nil
    }

    private func finish(_ solved: GameState) {
        pauseTimer()
        pendingSave?.cancel()
        newBest = ChessStore.solve(id: gameId, moves: solved.moves, elapsedMs: elapsedMs, hints: hints, mistakes: mistakes)
        resultSaved = true
    }

    private func resumeTimer() {
        guard game != nil, !isSolved else {
            return
        }
        timer = timer.start(nowMs: Self.monotonicMs())
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    private func pauseTimer() {
        timer = timer.pause(nowMs: Self.monotonicMs())
        elapsedMs = timer.accumulatedMs
        ticker?.cancel()
    }

    private func tick() {
        elapsedMs = timer.elapsedMs(nowMs: Self.monotonicMs())
    }

    private func persistSoon() {
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled {
                self?.persistNow()
            }
        }
    }

    private func persistNow() {
        pendingSave?.cancel()
        guard let game, !game.isSolved else {
            return
        }
        tick()
        ChessStore.save(id: gameId, moves: game.moves, elapsedMs: elapsedMs, hints: hints, mistakes: mistakes)
    }

    private static func monotonicMs() -> Int64 {
        Int64(ProcessInfo.processInfo.systemUptime * 1000)
    }
}
