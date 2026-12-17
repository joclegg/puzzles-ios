import PuzzlesCore
import SwiftData
import SwiftUI
import CodeBreakerEngine

enum CodeBreakerGame: GameDefinition {
    typealias Record = CodeBreakerGameRecord

    static let tab = SettingsTab.codeBreaker
    static let syncKey = "codeBreaker"

    static var context: ModelContext {
        CodeBreakerStore.shared.context
    }

    @MainActor
    static let dailies = DailyProvider<Level>(
        tab: .codeBreaker, group: { _ in "CODE_BREAKER" }, options: Level.allCases, label: \.label,
        tag: { "daily_play_code_breaker_\($0.id)" },
        results: {
            CodeBreakerStore.shared.history.filter { $0.gameStatus == .solved }.compactMap {
                dailyResult(id: $0.puzzleId, finishedAt: $0.finishedAt)
            }
        },
        solved: { date in
            let solved = CodeBreakerStore.shared.dailySolved(date: date)
            return { solved.contains($0) }
        },
        open: { date, level in
            String(await CodeBreakerStore.shared.openDaily(date: date, level: level))
        },
        shareBody: { date in
            let history = CodeBreakerStore.shared.history
            return Level.allCases.map { level in
                let id = PuzzleRef.dailyId(date: date, level: level)
                let attempts = history.filter { $0.puzzleId == id }
                let saved =
                    attempts.first { $0.gameStatus == .solved } ?? attempts.first { $0.gameStatus == .lost }
                guard let saved, let ref = saved.ref else {
                    return dailyShareLine(DailyShareEntry(label: level.label, timeMs: nil))
                }
                let text = GameState.replay(puzzle: ref.puzzle, progress: ProgressCodec.decode(saved.changes))
                    .shareText(title: level.label, duration: formatDuration(saved.elapsedMs))
                let retries = attempts.filter {
                    $0.gameStatus == .lost && $0.id != saved.id && ($0.finishedAt ?? 0) >= saved.startedAt
                }.count
                return withRetries(text, retries: retries)
            }
        }
    )

    @MainActor
    static func home() -> AnyView {
        AnyView(CodeBreakerHomeView())
    }

    @MainActor
    static func fixtureBank(_ name: String) -> [String: [String]]? {
        #if DEBUG
            ["code_breaker_known", "code_breaker_home"].contains(name) ? [:] : nil
        #else
            nil
        #endif
    }

    @MainActor
    static func fixture(_ name: String) -> AnyView? {
        #if DEBUG
            guard name == "code_breaker_known" else {
                return nil
            }
            let ref = PuzzleRef(
                id: "fixture_code_breaker_known", level: .easy, puzzle: Puzzle(pegs: 4, colours: 6, repeats: false, code: [0, 1, 2, 3]))
            return AnyView(CodeBreakerHomeView(fixture: ref))
        #else
            return nil
        #endif
    }
}
