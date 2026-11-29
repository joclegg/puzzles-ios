import Foundation
import Observation
import CodeBreakerEngine
import PuzzlesCore

@MainActor
@Observable
final class CodeBreakerGameModel {
    private static let tick = Duration.milliseconds(500)

    private let store: CodeBreakerStore
    private let record: CodeBreakerGameRecord
    private(set) var game: GameState
    private(set) var hints: Int
    private(set) var newBest = false
    private(set) var resultSaved = false
    private(set) var elapsedMs: Int64

    private var timer: GameTimer
    private var ticker: Task<Void, Never>?

    init?(id: Int64, store: CodeBreakerStore) {
        guard let record = store.game(id: id), let ref = record.ref else {
            return nil
        }
        self.store = store
        self.record = record
        game = GameState.replay(puzzle: ref.puzzle, progress: ProgressCodec.decode(record.changes))
        hints = record.hints
        elapsedMs = record.elapsedMs
        timer = GameTimer(accumulatedMs: record.elapsedMs)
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

    func onColour(_ colour: Int) {
        move { $0.placePeg(colour) }
    }

    func onSlot(_ slot: Int) {
        move { $0.clearPeg(slot) }
    }

    func onCheck() {
        move { $0.submit() }
    }

    func onHint() {
        guard !isOver else {
            return
        }
        let next = game.withHint()
        guard next != game else {
            return
        }
        game = next
        hints += 1
        persist()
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
            if E2E.freezeClock {
                return
            }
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
        } else if after.guesses != before.guesses || after.revealed != before.revealed {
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
        store.save(
            record, changes: ProgressCodec.encode(game.progress), hints: hints, elapsedMs: timer.elapsedMs(nowMs: Self.monotonicMs()))
    }
}
