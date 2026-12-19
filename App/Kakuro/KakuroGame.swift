import KakuroEngine
import PuzzlesCore
import SwiftData
import SwiftUI

enum KakuroGame: GameDefinition {
    typealias Record = KakuroGameEntity

    static let tab = SettingsTab.kakuro
    static let syncKey = "kakuro"

    static var context: ModelContext {
        KakuroStore.shared.context
    }

    @MainActor
    static let dailies = DailyProvider<Int>(
        tab: .kakuro, group: { _ in "KAKURO" }, options: sizes, label: kakuroLabel, tag: { "daily_play_kakuro_\($0)" },
        results: {
            KakuroStore.shared.games.filter { $0.status == .solved }.compactMap {
                dailyResult(id: $0.ref.id, finishedAt: $0.finishedAt)
            }
        },
        solved: { date in
            let store = KakuroStore.shared
            return { size in
                let id = PuzzleRef.dailyId(date: date, size: size)
                return store.games.contains { $0.ref.id == id && $0.status == .solved }
            }
        },
        open: { date, size in await openDaily(size: size, date: date) },
        share: { date, size in
            let store = KakuroStore.shared
            let id = PuzzleRef.dailyId(date: date, size: size)
            return DailyShareEntry(
                label: kakuroLabel(size),
                timeMs: store.games.filter { $0.ref.id == id && $0.status == .solved }.map(\.elapsedMs).min(),
                bestMs: store.stats().first { $0.size == size }?.bestMs
            )
        }
    )

    @MainActor
    private static func openDaily(size: Int, date: CalendarDay) async -> String? {
        let store = KakuroStore.shared
        let id = PuzzleRef.dailyId(date: date, size: size)
        if let existing = store.inProgress.first(where: { $0.ref.id == id }) {
            return String(existing.id)
        }
        let puzzles = hexSizes.contains(size) ? [] : await attempt("Kakuro bank") { try await KakuroBank.puzzles(size: size) } ?? []
        guard hexSizes.contains(size) || !puzzles.isEmpty else {
            return nil
        }
        return String(store.start(ref: PuzzleRef.daily(puzzles: puzzles, date: date, size: size)).id)
    }

    @MainActor
    static func home() -> AnyView {
        AnyView(KakuroRootView(fixture: nil))
    }

    static func reloadAfterSync() {
        KakuroStore.shared.reload()
    }

    @MainActor
    static func fixtureBank(_ name: String) -> [String: [String]]? {
        #if DEBUG
            switch name {
            case "kakuro_empty", "kakuro_one_left", "kakuro_home":
                return [:]
            case "kakuro_size_8":
                return ["kakuro/8.txt": ["8;0000000000796000079820000180490000041200000970130000537100003120;"]]
            default:
                return nil
            }
        #else
            return nil
        #endif
    }

    @MainActor
    static func fixture(_ name: String) -> AnyView? {
        #if DEBUG
            guard let ref = fixtureRef(name) else {
                return nil
            }
            return AnyView(KakuroRootView(fixture: ref))
        #else
            return nil
        #endif
    }

    #if DEBUG
        private static func fixtureRef(_ name: String) -> PuzzleRef? {
            let solution = [0, 0, 0, 0, 1, 2, 0, 3, 4]
            switch name {
            case "kakuro_one_left":
                return PuzzleRef(id: "fixture_\(name)", puzzle: Puzzle(size: 3, solution: solution, givens: [4, 5, 7]))
            case "kakuro_empty":
                return PuzzleRef(id: "fixture_\(name)", puzzle: Puzzle(size: 3, solution: solution))
            default:
                return nil
            }
        }
    #endif
}
