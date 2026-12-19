import Foundation
import Observation
import MinesEngine
import PuzzlesCore

@MainActor
@Observable
final class MinesGameModel {
    private static let tick = Duration.milliseconds(500)

    private let store: MinesStore
    private let record: MinesGameRecord
    private(set) var game: GameState
    private(set) var hints: Int
    private(set) var newBest = false
    private(set) var resultSaved = false
    private(set) var elapsedMs: Int64

    private var timer: GameTimer
    private var ticker: Task<Void, Never>?

    init?(id: Int64, store: MinesStore) {
        guard let record = store.game(id: id), let ref = record.ref else {
            return nil
        }
        self.store = store
        self.record = record
        game = GameState.replay(board: ref.puzzle, moves: MoveCodec.decode(record.changes))
        hints = record.hints
        elapsedMs = record.elapsedMs
        timer = GameTimer(accumulatedMs: record.elapsedMs)
    }

    func retry() -> Int64? {
        store.retry(record, changes: MoveCodec.encode(game.retry().moves), elapsedMs: elapsedMs)
    }

    var title: String {
        record.title
    }

    var level: Level {
        record.level
    }

    var puzzleId: String {
        record.puzzleId
    }

    var revealed: Bool {
        record.gameStatus == .revealed
    }

    var isOver: Bool {
        game.isOver || revealed
    }

    private static func monotonicMs() -> Int64 {
        Int64(ProcessInfo.processInfo.systemUptime * 1000)
    }

    var flagMode = false
    var flagFrom: Int?
    var zoomed = false

    var focusCell: Int {
        game.moves.last?.cell ?? game.board.start
    }

    var canUndo: Bool {
        !game.moves.isEmpty && !isOver
    }

    var notes = Notes()

    var flagTargets: Set<Int> {
        flagFrom.map { Set(game.flagTargets($0)) } ?? []
    }
    var noting = false
    var noteColour = 0

    func onNoteColour(_ colour: Int) {
        noting = !(noting && noteColour == colour)
        noteColour = colour
    }

    func onCell(_ cell: Int, chordOpen: Bool, flagFromNumber: Bool, flagButton: Bool, tapToFlag: Bool, notesOn: Bool) {
        if notesOn && noting {
            notes = notes.toggled(game, colour: noteColour, cell: cell)
            return
        }
        if let from = flagFrom {
            flagFrom = nil
            if game.flagTargets(from).contains(cell) {
                move { $0.flag(cell) }
            }
            return
        }
        if game.flagged[cell] {
            move { $0.flag(cell) }
        } else if flagFromNumber, !game.flagTargets(cell).isEmpty {
            flagFrom = cell
        } else if tapToFlag != (flagMode && flagButton), !game.opened[cell] {
            move { $0.flag(cell) }
        } else if !game.opened[cell] || chordOpen {
            move { $0.open(cell) }
        }
    }

    func onHold(_ cell: Int, tapToFlag: Bool, holdToFlag: Bool) {
        if tapToFlag && !game.flagged[cell] {
            if !game.opened[cell] {
                move { $0.open(cell) }
            }
        } else if holdToFlag {
            move { $0.flag(cell) }
        }
    }

    func onUndo() {
        move { $0.undo() }
    }

    func onHint() {
        guard !isOver else {
            return
        }
        if game.hint != nil {
            game.hint = nil
        } else {
            game = game.withHint()
            hints += 1
            persist()
        }
    }

    func onReveal() {
        guard !isOver else {
            return
        }
        stopTimer()
        writeProgress()
        store.finish(record, status: .revealed)
    }

    func onRestart() {
        guard !isOver else {
            return
        }
        game = game.restart()
        timer = GameTimer()
        hints = 0
        elapsedMs = 0
        store.restart(record)
        persist()
        if ticker != nil {
            onVisible()
        }
    }

    func onVisible() {
        guard !isOver else {
            return
        }
        timer = timer.start(nowMs: Self.monotonicMs())
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                self?.refreshElapsed()
                try? await Task.sleep(for: Self.tick)
            }
        }
    }

    func onHidden() {
        stopTimer()
        persist()
    }

    private func refreshElapsed() {
        elapsedMs = timer.elapsedMs(nowMs: Self.monotonicMs())
    }

    private func stopTimer() {
        timer = timer.pause(nowMs: Self.monotonicMs())
        ticker?.cancel()
        ticker = nil
        refreshElapsed()
    }

    private func move(_ change: (GameState) -> GameState) {
        guard !revealed else {
            return
        }
        let before = game
        let after = change(before)
        guard after != before else {
            return
        }
        game = after
        if !before.isSolved && after.isSolved {
            stopTimer()
            writeProgress()
            store.finish(record, status: .solved)
            newBest = store.isNewBest(record)
            resultSaved = true
        } else if !before.isLost && after.isLost {
            stopTimer()
            writeProgress()
            store.finish(record, status: .lost)
        } else if after.moves != before.moves {
            persist()
        }
    }

    private func persist() {
        guard !game.isOver, record.gameStatus == .inProgress else {
            return
        }
        writeProgress()
    }

    private func writeProgress() {
        store.save(record, changes: MoveCodec.encode(game.moves), hints: hints, elapsedMs: timer.elapsedMs(nowMs: Self.monotonicMs()))
    }
}
