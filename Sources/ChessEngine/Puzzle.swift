import PuzzlesCore

public typealias GameStatus = PuzzleStatus

public enum DecodeError: Error, Equatable, Sendable {
    case malformed(String)
}

public enum Level: Int, CaseIterable, Sendable {
    case beginner
    case easy
    case medium
    case hard
    case expert

    public var name: String {
        switch self {
        case .beginner:
            "BEGINNER"
        case .easy:
            "EASY"
        case .medium:
            "MEDIUM"
        case .hard:
            "HARD"
        case .expert:
            "EXPERT"
        }
    }

    public var label: String {
        name.prefix(1) + name.dropFirst().lowercased()
    }

    public static func named(_ name: String) -> Level {
        allCases.first { $0.name == name } ?? .expert
    }

    public static func atSize(_ size: Int) -> Level {
        allCases[max(0, min(size, allCases.count - 1))]
    }
}

public struct Puzzle: Hashable, Sendable {
    public let line: String
    public let id: String
    public let setup: String
    public let solution: [String]
    public let rating: Int
    public let themes: [String]
    public let start: Position

    public init(line: String) throws {
        let fields = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard fields.count >= 3 else {
            throw DecodeError.malformed(line)
        }
        let moves = MoveCodec.decode(fields[2])
        guard let setup = moves.first, let setupMove = Move.parse(setup) else {
            throw DecodeError.malformed(line)
        }
        self.line = line
        id = fields[0]
        self.setup = setup
        solution = Array(moves.dropFirst())
        rating = fields.count > 3 ? Int(fields[3]) ?? 0 : 0
        themes = fields.count > 4 ? MoveCodec.decode(fields[4]) : []
        start = Position.parse(fields[1]).play(setupMove)
    }

    public var player: Side {
        start.turn
    }

    public var mateIn: Int? {
        themes.lazy.compactMap { theme -> Int? in
            guard theme.hasPrefix("mateIn"), theme.count == 7 else {
                return nil
            }
            return theme.last?.wholeNumberValue
        }.first
    }

    public func encode() -> String {
        line
    }

    public static func decode(_ line: String) throws -> Puzzle {
        try Puzzle(line: line)
    }
}

public struct PuzzleRef: Hashable, Sendable {
    public static let dailyPrefix = DailyId.prefix
    private static let firstDay = CalendarDay(year: 2026, month: 12, day: 7)

    public let id: String
    public let level: Level
    public let puzzle: Puzzle

    public init(id: String, level: Level, puzzle: Puzzle) {
        self.id = id
        self.level = level
        self.puzzle = puzzle
    }

    public var isDaily: Bool {
        DailyId.isDaily(id)
    }

    public var slot: String {
        isDaily ? id : level.name
    }

    public var title: String {
        guard isDaily else {
            return level.label
        }
        let parts = DailyId.isoDate(of: id).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else {
            return level.label
        }
        return "Daily · \(dayMonthLabel(month: parts[1], day: parts[2])) · \(level.label)"
    }

    public static func random(puzzles: [Puzzle], level: Level, seed: Int64) -> PuzzleRef {
        var random = XorWowRandom(seed: seed)
        let index = random.nextInt(below: puzzles.count)
        return PuzzleRef(id: "bank_\(level.name)_\(index)", level: level, puzzle: puzzles[index])
    }

    public static func dailyId(date: CalendarDay, level: Level) -> String {
        DailyId.make(date: date, suffix: level.name.lowercased())
    }

    public static func daily(puzzles: [Puzzle], date: CalendarDay, level: Level) -> PuzzleRef {
        var random = XorWowRandom(seed: Int64(level.rawValue))
        let order = Array(puzzles.indices).shuffled(using: &random)
        let day = date.days(since: firstDay)
        let wrapped = ((day % puzzles.count) + puzzles.count) % puzzles.count
        return PuzzleRef(id: dailyId(date: date, level: level), level: level, puzzle: puzzles[order[wrapped]])
    }
}

public struct FinishedGame: Sendable {
    public let level: Level
    public let status: GameStatus
    public let hints: Int
    public let mistakes: Int
    public let elapsedMs: Int64

    public init(level: Level, status: GameStatus, hints: Int, mistakes: Int, elapsedMs: Int64) {
        self.level = level
        self.status = status
        self.hints = hints
        self.mistakes = mistakes
        self.elapsedMs = elapsedMs
    }
}

public struct LevelStats: Equatable, Sendable {
    public let level: Level
    public let played: Int
    public let solved: Int
    public let firstTry: Int
    public let bestMs: Int64?

    public static func of(_ games: [FinishedGame]) -> [LevelStats] {
        Level.allCases.map { level in
            let finished = games.filter { $0.level == level && $0.status != .inProgress }
            let solved = finished.filter { $0.status == .solved }
            return LevelStats(
                level: level,
                played: finished.count,
                solved: solved.count,
                firstTry: solved.count { $0.mistakes == 0 && $0.hints == 0 },
                bestMs: solved.map(\.elapsedMs).min()
            )
        }
    }
}

public func mistakesText(_ mistakes: Int) -> String {
    switch mistakes {
    case 0:
        "no mistakes"
    case 1:
        "1 mistake"
    default:
        "\(mistakes) mistakes"
    }
}

public func isNewBest(elapsedMs: Int64, previousBestMs: Int64?) -> Bool {
    previousBestMs.map { elapsedMs < $0 } ?? true
}
