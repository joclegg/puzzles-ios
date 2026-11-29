import PuzzlesCore

public typealias GameStatus = PuzzleStatus

public struct PuzzleRef: Sendable, Equatable {
    public let id: String
    public let level: Level
    public let puzzle: Puzzle

    public init(id: String, level: Level, puzzle: Puzzle) {
        self.id = id
        self.level = level
        self.puzzle = puzzle
    }

    public var size: Int {
        level.rawValue
    }

    public var slot: String {
        PuzzleRef.slot(id: id, size: size)
    }

    public static func isDaily(id: String) -> Bool {
        DailyId.isDaily(id)
    }

    public static func slot(id: String, size: Int) -> String {
        isDaily(id: id) ? id : "size_\(size)"
    }

    public static func title(id: String, level: Level) -> String {
        guard isDaily(id: id) else {
            return level.label
        }
        return "Daily · \(dayMonthLabel(iso: String(DailyId.isoDate(of: id)))) · \(level.label)"
    }

    public static func random(seed: Int64, level: Level) -> PuzzleRef {
        PuzzleRef(id: "random_\(seed)", level: level, puzzle: Generator.generate(level: level, seed: seed))
    }

    public static func dailyId(date: CalendarDay, level: Level) -> String {
        DailyId.make(date: date, suffix: level.id)
    }

    public static func daily(date: CalendarDay, level: Level) -> PuzzleRef {
        PuzzleRef(
            id: dailyId(date: date, level: level), level: level,
            puzzle: Generator.generate(level: level, seed: Generator.dailySeed(date: date, level: level)))
    }
}

public struct LevelStats: Sendable, Equatable {
    public let level: Level
    public let played: Int
    public let solved: Int
    public let bestMs: Int64?
    public let averageMs: Int64?

    public static func of(level: Level, games: [(size: Int, status: GameStatus, elapsedMs: Int64)]) -> LevelStats {
        let finished = games.filter { $0.size == level.rawValue && $0.status != .inProgress }
        let times = finished.filter { $0.status == .solved }.map(\.elapsedMs)
        return LevelStats(
            level: level, played: finished.count, solved: times.count, bestMs: times.min(),
            averageMs: times.isEmpty ? nil : times.reduce(0, +) / Int64(times.count))
    }
}
