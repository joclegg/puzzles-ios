import PuzzlesCore

public enum Level: Int, CaseIterable, Sendable {
    case easy
    case medium
    case hard
    case hex

    public var columns: Int {
        switch self {
        case .easy: 9
        case .medium, .hard: 16
        case .hex: 7
        }
    }

    public var rows: Int {
        switch self {
        case .easy: 9
        case .medium: 16
        case .hard: 30
        case .hex: 13
        }
    }

    public var mines: Int {
        switch self {
        case .easy: 10
        case .medium: 40
        case .hard: 99
        case .hex: 18
        }
    }

    public var id: String {
        String(describing: self)
    }

    public var zooms: Bool {
        self == .medium || self == .hard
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
        let shape = Board(
            columns: level.columns, rows: level.rows, start: start, mines: Array(repeating: false, count: cells),
            hex: level == .hex)
        let clear = Set(shape.neighbours(start) + [start])
        let candidates = (0..<cells).filter { !clear.contains($0) }
        while true {
            let placed = Set(candidates.shuffled(using: &random).prefix(level.mines))
            let board = Board(
                columns: level.columns, rows: level.rows, start: start, mines: (0..<cells).map { placed.contains($0) },
                hex: level == .hex)
            if Solver.solves(board) {
                return board
            }
        }
    }
}
