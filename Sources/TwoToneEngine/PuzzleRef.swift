import PuzzlesCore

public typealias GameStatus = PuzzleStatus

public struct PuzzleRef: Sendable, Equatable {
    public static let dailyPrefix = DailyId.prefix

    public let id: String
    public let puzzle: Puzzle

    public init(id: String, puzzle: Puzzle) {
        self.id = id
        self.puzzle = puzzle
    }

    public var size: Int {
        puzzle.size
    }

    public var isDaily: Bool {
        PuzzleRef.isDaily(id: id)
    }

    public var slot: String {
        PuzzleRef.slot(id: id, size: size)
    }

    public var title: String {
        PuzzleRef.title(id: id, size: size)
    }

    public static func isDaily(id: String) -> Bool {
        DailyId.isDaily(id)
    }

    public static func slot(id: String, size: Int) -> String {
        isDaily(id: id) ? id : "size_\(size)"
    }

    public static func title(id: String, size: Int) -> String {
        guard isDaily(id: id) else {
            return twoToneLabel(size)
        }
        let date = DailyId.isoDate(of: id)
        return "Daily · \(dayMonthLabel(iso: String(date))) · \(twoToneLabel(size))"
    }

    public static func random(seed: Int64, size: Int) -> PuzzleRef {
        PuzzleRef(id: "random_\(seed)", puzzle: Generator.generate(size: size, seed: seed))
    }

    public static func dailyId(date: CalendarDay, size: Int) -> String {
        DailyId.make(date: date, suffix: "\(size)")
    }

    public static func daily(date: CalendarDay, size: Int) -> PuzzleRef {
        PuzzleRef(id: dailyId(date: date, size: size), puzzle: Generator.daily(date: date, size: size))
    }
}

public struct SizeStats: Sendable, Equatable {
    public let size: Int
    public let played: Int
    public let solved: Int
    public let bestMs: Int64?
    public let averageMs: Int64?

    public init(size: Int, played: Int, solved: Int, bestMs: Int64?, averageMs: Int64?) {
        self.size = size
        self.played = played
        self.solved = solved
        self.bestMs = bestMs
        self.averageMs = averageMs
    }

    public static func of(size: Int, games: [(size: Int, status: GameStatus, elapsedMs: Int64)]) -> SizeStats {
        let finished = games.filter { $0.size == size && $0.status != .inProgress }
        let times = finished.filter { $0.status == .solved }.map(\.elapsedMs)
        return SizeStats(
            size: size,
            played: finished.count,
            solved: times.count,
            bestMs: times.min(),
            averageMs: times.isEmpty ? nil : times.reduce(0, +) / Int64(times.count)
        )
    }
}

public enum MistakeCheck: Sendable, CaseIterable {
    case off
    case brokenRules
    case afterNextMove

    public init(markBrokenRules: Bool, checkLastMove: Bool) {
        self = checkLastMove ? .afterNextMove : markBrokenRules ? .brokenRules : .off
    }
}

public struct BoardMarks: Sendable, Equatable {
    public let givens: Set<Int>
    public let broken: Set<Int>
    public let wrong: Set<Int>
    public let hintLine: Set<Int>
    public let hintTargets: Set<Int>
    public let hintTwin: Set<Int>
}

extension GameState {
    public func message(mistakeCheck: MistakeCheck) -> String? {
        if let hint {
            return hint.message
        }
        let mistakes = mistakeCheck == .afterNextMove ? settledMistakes : []
        return mistakes.isEmpty ? nil : Hint.mistake(cells: mistakes).message
    }

    public func boardMarks(mistakeCheck: MistakeCheck) -> BoardMarks {
        var line = Set<Int>()
        var targets = Set<Int>()
        var twin = Set<Int>()
        switch hint {
        case .mistake(let cells):
            targets = Set(cells)
        case .next(let deduction, let cells):
            line = Set(cells)
            targets = Set(deduction.cells)
            if let twinLine = deduction.twin {
                twin = Set(cells).union(grid.cellsOf(twinLine))
            }
        case nil:
            break
        }
        return BoardMarks(
            givens: Set(grid.tiles.indices.filter(puzzle.isGiven)),
            broken: mistakeCheck == .brokenRules ? brokenCells : [],
            wrong: mistakeCheck == .afterNextMove ? Set(settledMistakes) : [],
            hintLine: line,
            hintTargets: targets,
            hintTwin: twin
        )
    }
}

private func colourName(_ tile: Tile) -> String {
    switch tile {
    case .red: "red"
    case .blue: "blue"
    case .yellow: "yellow"
    case .empty: "empty"
    }
}

private func hexMessage(_ deduction: Deduction) -> String {
    let reasons = deduction.ruledOut.map { out in
        let colour = colourName(out.tile)
        switch out.why {
        case .run: return "\(colour) would make three \(colour)s in a row"
        case .many: return "\(colour) would give a line too many \(colour)s"
        case .room: return "\(colour) would leave a line no room for the other colours"
        }
    }
    return "This tile must be \(colourName(deduction.tile)): \(reasons.joined(separator: ", and "))."
}

extension Hint {
    public var message: String {
        switch self {
        case .mistake(let cells):
            return cells.count == 1 ? "This tile is the wrong colour." : "These \(cells.count) tiles are the wrong colour."
        case .next(let deduction, _):
            let line = deduction.line.isRow ? "row" : "column"
            switch deduction.reason {
            case .pair:
                return "Two tiles of the same colour sit side by side in this \(line), so the tile next to them is the other colour."
            case .gap:
                return "A gap between two tiles of the same colour in this \(line) must be the other colour."
            case .balance:
                return "This \(line) already has half its tiles in one colour, so the rest are the other colour."
            case .hex:
                return hexMessage(deduction)
            case .unique:
                return "Filling this \(line) one way would copy another \(line), so it goes the other way."
            }
        }
    }
}
