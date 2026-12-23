import PuzzlesCore

public struct Change: Sendable, Equatable {
    public let cell: Int
    public let from: Tile
    public let to: Tile

    public init(cell: Int, from: Tile, to: Tile) {
        self.cell = cell
        self.from = from
        self.to = to
    }
}

public enum ChangeCodec {
    public static func encode(_ changes: [Change]) -> String {
        CellChangeCodec.encode(changes.map { (cell: $0.cell, from: $0.from, to: $0.to) })
    }

    public static func decode(_ text: String) -> [Change]? {
        CellChangeCodec.decode(text, as: Tile.self)?.map { Change(cell: $0.cell, from: $0.from, to: $0.to) }
    }
}

public enum Hint: Sendable, Equatable {
    case mistake(cells: [Int])
    case next(deduction: Deduction, cells: [Int])

    public var cells: [Int] {
        switch self {
        case .mistake(let cells):
            cells
        case .next(_, let cells):
            cells
        }
    }
}

public struct GameState: Sendable, Equatable {
    private static let percent = 100

    public var puzzle: Puzzle
    public var grid: Grid
    public var changes: [Change]
    public var hint: Hint?

    public init(puzzle: Puzzle, grid: Grid? = nil, changes: [Change] = [], hint: Hint? = nil) {
        self.puzzle = puzzle
        self.grid = grid ?? puzzle.givens
        self.changes = changes
        self.hint = hint
    }

    public static func replay(puzzle: Puzzle, changes: [Change]) -> GameState {
        let grid = changes.reduce(puzzle.givens) { $0.with(cell: $1.cell, tile: $1.to) }
        return GameState(puzzle: puzzle, grid: grid, changes: changes)
    }

    public var isSolved: Bool {
        grid == puzzle.solution
    }

    public var progressPercent: Int {
        let open = puzzle.givens.tiles.count { $0 == .empty }
        let filled = grid.tiles.indices.count { !puzzle.isGiven($0) && grid.tiles[$0] != .empty }
        return open == 0 ? GameState.percent : filled * GameState.percent / open
    }

    public var brokenCells: Set<Int> {
        grid.brokenCells()
    }

    public var settledMistakes: [Int] {
        let current = grid.tiles.contains(.empty) ? changes.last?.cell : nil
        return wrongCells.filter { $0 != current }
    }

    private var wrongCells: [Int] {
        grid.tiles.indices.filter { grid.tiles[$0] != .empty && grid.tiles[$0] != puzzle.solution.tiles[$0] }
    }

    public func tap(_ cell: Int) -> GameState {
        changing(cell) { grid.hex ? $0.hexNext : $0.next }
    }

    public func paint(_ cell: Int, colour: Tile) -> GameState {
        changing(cell) { $0 == colour ? .empty : colour }
    }

    public func undo() -> GameState {
        var next = self
        next.hint = nil
        guard !isSolved, let last = changes.last else {
            return next
        }
        next.grid = grid.with(cell: last.cell, tile: last.from)
        next.changes.removeLast()
        return next
    }

    public func restart() -> GameState {
        GameState(puzzle: puzzle)
    }

    public func revealSolution() -> GameState {
        var next = self
        next.grid = puzzle.solution
        next.hint = nil
        return next
    }

    public func withHint() -> GameState {
        if isSolved {
            return self
        }
        var next = self
        let mistakes = wrongCells
        if !mistakes.isEmpty {
            next.hint = .mistake(cells: mistakes)
        } else if grid.hex {
            next.hint = Hex.next(grid).map { found in
                let ruledOut = Hex.ruledOut(grid, cell: found.cell, answer: found.tile)
                var cells: [Int] = []
                for cell in ruledOut.flatMap(\.line) + [found.cell] where !cells.contains(cell) {
                    cells.append(cell)
                }
                return Hint.next(
                    deduction: Deduction(
                        cells: [found.cell], tile: found.tile, reason: .hex, line: Line(isRow: true, index: 0), ruledOut: ruledOut),
                    cells: cells
                )
            }
        } else if let deduction = Solver.next(grid) {
            next.hint = .next(deduction: deduction, cells: grid.cellsOf(deduction.line))
        } else {
            next.hint = nil
        }
        return next
    }

    private func changing(_ cell: Int, to change: (Tile) -> Tile) -> GameState {
        var next = self
        next.hint = nil
        if isSolved || puzzle.isGiven(cell) {
            return next
        }
        let from = grid.tiles[cell]
        let to = change(from)
        if to == from {
            return next
        }
        next.grid = grid.with(cell: cell, tile: to)
        next.changes.append(Change(cell: cell, from: from, to: to))
        return next
    }
}
