import PuzzlesCore
import SwiftData
import SwiftUI
import MinesEngine

enum MinesGame: GameDefinition {
    typealias Record = MinesGameRecord

    static let tab = SettingsTab.mines
    static let syncKey = "mines"

    static var context: ModelContext {
        MinesStore.shared.context
    }

    @MainActor
    static let dailies = DailyProvider<Level>(
        tab: .mines, group: { _ in "MINES" }, options: Level.byDifficulty, label: \.label, tag: { "daily_play_mines_\($0.id)" },
        results: {
            MinesStore.shared.history.filter { $0.gameStatus == .solved }.compactMap {
                dailyResult(id: $0.puzzleId, finishedAt: $0.finishedAt)
            }
        },
        solved: { date in
            let solved = MinesStore.shared.dailySolved(date: date)
            return { solved.contains($0) }
        },
        open: { date, level in
            String(await MinesStore.shared.openDaily(date: date, level: level))
        },
        share: { date, level in
            let store = MinesStore.shared
            let id = PuzzleRef.dailyId(date: date, level: level)
            let attempts = store.history.filter { $0.puzzleId == id }
            let time = attempts.filter { $0.gameStatus == .solved }.map(\.elapsedMs).min()
            let failedLine = time == nil ? lostShareLine(attempts, label: level.label) : nil
            return DailyShareEntry(
                label: level.label,
                timeMs: time,
                bestMs: store.stats.first { $0.level == level }?.bestMs,
                failedLine: failedLine,
                retries: retries(attempts)
            )
        }
    )

    private static func retries(_ attempts: [MinesGameRecord]) -> Int {
        let losses = attempts.filter { $0.gameStatus == .lost }
        guard let shown = attempts.first(where: { $0.gameStatus == .solved }) ?? losses.first else {
            return 0
        }
        return losses.filter { ($0.finishedAt ?? 0) >= shown.startedAt }.count
    }

    @MainActor
    private static func lostShareLine(_ attempts: [MinesGameRecord], label: String) -> String? {
        guard let loss = attempts.first(where: { $0.gameStatus == .lost }), let ref = loss.ref else {
            return nil
        }
        let game = GameState.replay(board: ref.puzzle, moves: MoveCodec.decode(loss.changes))
        guard game.isLost else {
            return nil
        }
        let opened = game.opened.filter { $0 }.count
        let safe = game.board.cells - game.board.mineTotal
        return "\(label) \(opened)/\(safe)"
    }

    @MainActor
    static func home() -> AnyView {
        AnyView(MinesHomeView())
    }

    @MainActor
    static func fixtureBank(_ name: String) -> [String: [String]]? {
        #if DEBUG
            ["mines_small", "mines_home"].contains(name) ? [:] : nil
        #else
            nil
        #endif
    }

    @MainActor
    static func fixture(_ name: String) -> AnyView? {
        #if DEBUG
            guard name == "mines_small", let board = Board.decode("4 3 0 3.11") else {
                return nil
            }
            return AnyView(MinesHomeView(fixture: PuzzleRef(id: "fixture_mines_small", level: .easy, puzzle: board)))
        #else
            return nil
        #endif
    }
}
