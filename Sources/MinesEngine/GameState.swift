public enum MoveKind: Character, Sendable {
    case open = "o"
    case flag = "f"
}

public struct Move: Sendable, Equatable {
    public let kind: MoveKind
    public let cell: Int

    public init(kind: MoveKind, cell: Int) {
        self.kind = kind
        self.cell = cell
    }
}

public enum MoveCodec {
    public static func encode(_ moves: [Move]) -> String {
        moves.map { "\($0.kind.rawValue)\($0.cell)" }.joined(separator: ",")
    }

    public static func decode(_ text: String) -> [Move] {
        text.split(separator: ",").compactMap { part in
            guard let first = part.first, let kind = MoveKind(rawValue: first), let cell = Int(part.dropFirst()) else {
                return nil
            }
            return Move(kind: kind, cell: cell)
        }
    }
}

public enum Hint: Sendable, Equatable {
    case wrongFlags([Int])
    case safe(Int)
    case mine(Int)

    public var cells: [Int] {
        switch self {
        case .wrongFlags(let cells): cells
        case .safe(let cell), .mine(let cell): [cell]
        }
    }

    public var message: String {
        switch self {
        case .wrongFlags(let cells):
            cells.count == 1 ? "This flag is not on a mine." : "These \(cells.count) flags are not on mines."
        case .safe:
            "The numbers around this cell show it is safe to open."
        case .mine:
            "The numbers around this cell show it hides a mine."
        }
    }
}

public struct GameState: Sendable, Equatable {
    public let board: Board
    public private(set) var opened: [Bool]
    public private(set) var flagged: [Bool]
    public private(set) var moves: [Move] = []
    public private(set) var exploded: Int?
    public var hint: Hint?

    public init(board: Board) {
        self.board = board
        let none = Array(repeating: false, count: board.cells)
        opened = board.openFrom(opened: none, flagged: none, cell: board.start)
        flagged = none
    }

    public static func replay(board: Board, moves: [Move]) -> GameState {
        moves.reduce(GameState(board: board)) { state, move in
            move.kind == .flag ? state.flag(move.cell) : state.open(move.cell)
        }
    }

    public var isLost: Bool {
        exploded != nil
    }

    public var isSolved: Bool {
        exploded == nil && board.mines.indices.allSatisfy { board.mines[$0] || opened[$0] }
    }

    public var isOver: Bool {
        isLost || isSolved
    }

    public var flagsLeft: Int {
        board.mineTotal - flagged.filter { $0 }.count
    }

    public func flag(_ cell: Int) -> GameState {
        var next = self
        next.hint = nil
        guard !isOver, !opened[cell] else {
            return next
        }
        next.flagged[cell].toggle()
        next.moves.append(Move(kind: .flag, cell: cell))
        return next
    }

    public func open(_ cell: Int) -> GameState {
        var next = self
        next.hint = nil
        guard !isOver, !flagged[cell] else {
            return next
        }
        let targets = opened[cell] ? chordTargets(cell) : [cell]
        guard !targets.isEmpty else {
            return next
        }
        for target in targets {
            next.opened = board.openFrom(opened: next.opened, flagged: flagged, cell: target)
        }
        next.exploded = targets.first { board.mines[$0] }
        next.moves.append(Move(kind: .open, cell: cell))
        return next
    }

    public func undo() -> GameState {
        guard !isOver, !moves.isEmpty else {
            var next = self
            next.hint = nil
            return next
        }
        return GameState.replay(board: board, moves: moves.dropLast())
    }

    public func restart() -> GameState {
        GameState(board: board)
    }

    public func retry() -> GameState {
        guard isLost else {
            return self
        }
        return GameState.replay(board: board, moves: moves.dropLast())
    }

    public func withHint() -> GameState {
        guard !isOver else {
            return self
        }
        var next = self
        let wrong = flagged.indices.filter { flagged[$0] && !board.mines[$0] }
        if !wrong.isEmpty {
            next.hint = .wrongFlags(wrong)
            return next
        }
        let round = Solver.rounds(board: board, opened: opened)
            .map { Deductions(safe: $0.safe.filter { !opened[$0] }, mines: $0.mines.filter { !flagged[$0] }) }
            .first { !$0.safe.isEmpty || !$0.mines.isEmpty }
        if let safe = round?.safe.first {
            next.hint = .safe(safe)
        } else if let mine = round?.mines.first {
            next.hint = .mine(mine)
        } else {
            next.hint = nil
        }
        return next
    }

    public func flagTargets(_ cell: Int) -> [Int] {
        guard !isOver, opened[cell] else {
            return []
        }
        let around = board.neighbours(cell)
        guard around.filter({ flagged[$0] }).count < board.mineCount(cell) else {
            return []
        }
        return around.filter { !opened[$0] && !flagged[$0] }
    }

    private func chordTargets(_ cell: Int) -> [Int] {
        let around = board.neighbours(cell)
        guard around.filter({ flagged[$0] }).count == board.mineCount(cell) else {
            return []
        }
        return around.filter { !opened[$0] && !flagged[$0] }
    }
}
