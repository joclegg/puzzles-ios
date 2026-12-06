import ChessEngine
import PuzzlesCore
import SwiftData
import SwiftUI

enum ChessGame: GameDefinition {
    typealias Record = ChessGameRecord

    static let tab = SettingsTab.chess
    static let syncKey = "chess"

    static var context: ModelContext {
        ChessStore.context
    }

    @MainActor
    static let dailies = DailyProvider<Level>(
        tab: .chess, group: { _ in "CHESS" }, options: Level.allCases, label: { $0.label },
        tag: { "daily_play_chess_\($0.name.lowercased())" },
        results: {
            ChessStore.solvedGames().compactMap { dailyResult(id: $0.puzzleId, finishedAt: $0.finishedAt) }
        },
        solved: { date in
            let left = Set(ChessStore.dailiesLeft(today: date))
            return { !left.contains($0) }
        },
        open: { date, level in await openDaily(level, date: date) },
        share: { date, level in
            let solved = ChessStore.solvedGames().filter { $0.level == level.name }
            let id = PuzzleRef.dailyId(date: date, level: level)
            let daily = solved.filter { $0.puzzleId == id }.min { $0.elapsedMs < $1.elapsedMs }
            return DailyShareEntry(label: level.label, timeMs: daily?.elapsedMs, bestMs: solved.map(\.elapsedMs).min())
        }
    )

    @MainActor
    private static func openDaily(_ level: Level, date: CalendarDay) async -> String? {
        if let existing = ChessStore.inProgress(puzzleId: PuzzleRef.dailyId(date: date, level: level)) {
            return String(existing)
        }
        guard let ref = await attempt("Chess bank", { try await ChessBank.shared.daily(level, date: date) }) else {
            return nil
        }
        return String(ChessStore.start(ref))
    }

    @MainActor
    static func home() -> AnyView {
        AnyView(ChessHomeView().modelContainer(ChessStore.container))
    }

    @MainActor
    static func fixtureBank(_ name: String) -> [String: [String]]? {
        #if DEBUG
            return ChessFixtures.bank(name)
        #else
            return nil
        #endif
    }

    @MainActor
    static func fixture(_ name: String) -> AnyView? {
        #if DEBUG
            guard let ref = ChessFixtures.puzzle(name) else {
                return nil
            }
            return AnyView(ChessHomeView(fixture: ref).modelContainer(ChessStore.container))
        #else
            return nil
        #endif
    }
}
