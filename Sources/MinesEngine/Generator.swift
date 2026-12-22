import PuzzlesCore

public enum Level: Int, CaseIterable, Sendable {
    case easy
    case medium
    case hard
    case hex
    case hexEasy
    case hexHard

    public var columns: Int {
        switch self {
        case .easy: 9
        case .medium, .hard: 16
        case .hex, .hexEasy: 7
        case .hexHard: 9
        }
    }

    public var rows: Int {
        switch self {
        case .easy: 9
        case .medium: 16
        case .hard: 30
        case .hex: 13
        case .hexEasy: 9
        case .hexHard: 17
        }
    }

    public var mines: Int {
        switch self {
        case .easy: 10
        case .medium: 40
        case .hard: 99
        case .hex: 18
        case .hexEasy: 9
        case .hexHard: 36
        }
    }

    public var id: String {
        String(describing: self)
    }

    public var zooms: Bool {
        self == .medium || self == .hard || self == .hexHard
    }

    public var isHex: Bool {
        self == .hex || self == .hexEasy || self == .hexHard
    }

    public static let square: [Level] = [.easy, .medium, .hard]

    public static let hexLevels: [Level] = [.hexEasy, .hex, .hexHard]

    public static let byDifficulty: [Level] = square + hexLevels

    public var label: String {
        switch self {
        case .hexEasy: "Hex easy"
        case .hex: "Hex medium"
        case .hexHard: "Hex hard"
        default: id.prefix(1).uppercased() + id.dropFirst()
        }
    }

    public var modeLabel: String {
        switch self {
        case .hexEasy: "Easy"
        case .hex: "Medium"
        case .hexHard: "Hard"
        default: label
        }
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
            hex: level.isHex)
        let clear = Set(shape.neighbours(start) + [start])
        let candidates = (0..<cells).filter { !clear.contains($0) }
        while true {
            let placed = Set(candidates.shuffled(using: &random).prefix(level.mines))
            let board = Board(
                columns: level.columns, rows: level.rows, start: start, mines: (0..<cells).map { placed.contains($0) },
                hex: level.isHex)
            if Solver.solves(board) {
                return board
            }
        }
    }
}
