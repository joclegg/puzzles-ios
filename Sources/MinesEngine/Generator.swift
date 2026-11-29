import PuzzlesCore

public enum Level: Int, CaseIterable, Sendable {
    case easy
    case medium
    case hard

    public var columns: Int {
        self == .easy ? 9 : 16
    }

    public var rows: Int {
        switch self {
        case .easy: 9
        case .medium: 16
        case .hard: 30
        }
    }

    public var mines: Int {
        switch self {
        case .easy: 10
        case .medium: 40
        case .hard: 99
        }
    }

    public var id: String {
        String(describing: self)
    }

    public var label: String {
        id.prefix(1).uppercased() + id.dropFirst()
    }

    public static func at(_ index: Int) -> Level {
        Level(rawValue: min(max(index, 0), allCases.count - 1)) ?? .easy
    }
}

public enum Generator {
    private static let dailySeedSpread: Int64 = 7_919

    public static func dailySeed(date: CalendarDay, level: Level) -> Int64 {
        Int64(date.daysSinceEpoch) * dailySeedSpread + Int64(level.rawValue)
    }

    public static func generate(level: Level, seed: Int64) -> Board {
        var random = XorWowRandom(seed: seed)
        let cells = level.columns * level.rows
        let start = random.nextInt(below: cells)
        let shape = Board(columns: level.columns, rows: level.rows, start: start, mines: Array(repeating: false, count: cells))
        let clear = Set(shape.neighbours(start) + [start])
        let candidates = (0..<cells).filter { !clear.contains($0) }
        while true {
            let placed = Set(candidates.shuffled(using: &random).prefix(level.mines))
            let board = Board(columns: level.columns, rows: level.rows, start: start, mines: (0..<cells).map { placed.contains($0) })
            if Solver.solves(board) {
                return board
            }
        }
    }
}
