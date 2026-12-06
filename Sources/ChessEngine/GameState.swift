public enum MoveCodec {
    public static func encode(_ moves: [String]) -> String {
        moves.joined(separator: " ")
    }

    public static func decode(_ text: String) -> [String] {
        text.split(separator: " ").map(String.init)
    }
}

public struct Hint: Hashable, Sendable {
    public let from: Int
    public let to: Int?

    public init(from: Int, to: Int?) {
        self.from = from
        self.to = to
    }
}

public struct Selection: Equatable, Sendable {
    public let selected: Int?
    public let move: Move?

    public init(selected: Int?, move: Move?) {
        self.selected = selected
        self.move = move
    }
}

public struct GameState: Sendable, Equatable {
    public let puzzle: Puzzle
    public let moves: [String]
    public let hint: Hint?
    public let wrong: String?
    public let position: Position

    public init(puzzle: Puzzle, moves: [String] = [], hint: Hint? = nil, wrong: String? = nil) {
        self.puzzle = puzzle
        self.moves = moves
        self.hint = hint
        self.wrong = wrong
        position = moves.reduce(puzzle.start) { position, move in
            Move.parse(move).map { position.play($0) } ?? position
        }
    }

    public var isSolved: Bool {
        moves.count >= puzzle.solution.count || (moves.count % 2 == 1 && position.isCheckmate)
    }

    public var lastMove: String {
        moves.last ?? puzzle.setup
    }

    public func play(_ move: String) -> GameState {
        guard !isSolved, position.legalMoves().contains(where: { $0.uci == move }), let parsed = Move.parse(move) else {
            return self
        }
        let after = position.play(parsed)
        if move != puzzle.solution[moves.count] && !after.isCheckmate {
            return GameState(puzzle: puzzle, moves: moves, wrong: move)
        }
        let replyIndex = moves.count + 1
        if replyIndex >= puzzle.solution.count || after.isCheckmate {
            return GameState(puzzle: puzzle, moves: moves + [move])
        }
        return GameState(puzzle: puzzle, moves: moves + [move, puzzle.solution[replyIndex]])
    }

    public func undo() -> GameState {
        if isSolved || moves.isEmpty {
            return GameState(puzzle: puzzle, moves: moves)
        }
        return GameState(puzzle: puzzle, moves: Array(moves.dropLast(2)))
    }

    public func restart() -> GameState {
        GameState(puzzle: puzzle)
    }

    public func revealSolution() -> GameState {
        GameState(puzzle: puzzle, moves: puzzle.solution)
    }

    public func withHint() -> GameState {
        guard !isSolved, let next = Move.parse(puzzle.solution[moves.count]) else {
            return self
        }
        return GameState(puzzle: puzzle, moves: moves, hint: Hint(from: next.from, to: hint == nil ? nil : next.to))
    }

    public func withoutReply() -> GameState {
        if !moves.isEmpty && moves.count % 2 == 0 && !isSolved {
            return GameState(puzzle: puzzle, moves: Array(moves.dropLast()))
        }
        return self
    }

    public func targets(_ from: Int?) -> [Int] {
        guard let from, !isSolved else {
            return []
        }
        var seen = Set<Int>()
        return position.legalMoves().filter { $0.from == from }.map(\.to).filter { seen.insert($0).inserted }
    }

    public func isPromotion(from: Int, to: Int) -> Bool {
        position.legalMoves().contains { $0.from == from && $0.to == to && $0.promotion != nil }
    }

    public func tap(selected: Int?, square: Int) -> Selection {
        if isSolved {
            return Selection(selected: nil, move: nil)
        }
        if let selected, targets(selected).contains(square) {
            return Selection(selected: nil, move: Move(from: selected, to: square))
        }
        if square == selected || targets(square).isEmpty {
            return Selection(selected: nil, move: nil)
        }
        return Selection(selected: square, move: nil)
    }
}
