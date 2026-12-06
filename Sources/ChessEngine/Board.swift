public enum Side: Sendable, Equatable {
    case white
    case black

    public var opponent: Side {
        self == .white ? .black : .white
    }
}

public struct Move: Hashable, Sendable {
    public let from: Int
    public let to: Int
    public let promotion: Character?

    public init(from: Int, to: Int, promotion: Character? = nil) {
        self.from = from
        self.to = to
        self.promotion = promotion
    }

    public var uci: String {
        squareName(from) + squareName(to) + (promotion.map { String($0) } ?? "")
    }

    public static func parse(_ text: String) -> Move? {
        let characters = Array(text)
        guard characters.count >= 4, let from = square(named: String(characters[0..<2])),
            let to = square(named: String(characters[2..<4]))
        else {
            return nil
        }
        return Move(from: from, to: to, promotion: characters.count > 4 ? characters[4] : nil)
    }
}

private struct Castle {
    let right: Character
    let king: Int
    let to: Int
    let rookFrom: Int
    let rookTo: Int
    let empty: [Int]
    let safe: [Int]
}

private let castles = [
    Castle(right: "K", king: 4, to: 6, rookFrom: 7, rookTo: 5, empty: [5, 6], safe: [4, 5, 6]),
    Castle(right: "Q", king: 4, to: 2, rookFrom: 0, rookTo: 3, empty: [1, 2, 3], safe: [4, 3, 2]),
    Castle(right: "k", king: 60, to: 62, rookFrom: 63, rookTo: 61, empty: [61, 62], safe: [60, 61, 62]),
    Castle(right: "q", king: 60, to: 58, rookFrom: 56, rookTo: 59, empty: [57, 58, 59], safe: [60, 59, 58]),
]

private let knightSteps = [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)]
private let kingSteps = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
private let rookDirections = [(1, 0), (-1, 0), (0, 1), (0, -1)]
private let bishopDirections = [(1, 1), (1, -1), (-1, 1), (-1, -1)]
private let files = Array("abcdefgh")
private let promotions: [Character] = ["q", "r", "b", "n"]

public func squareName(_ square: Int) -> String {
    "\(files[square % 8])\(square / 8 + 1)"
}

public func square(named name: String) -> Int? {
    let characters = Array(name)
    guard characters.count == 2, let file = files.firstIndex(of: characters[0]), let rank = characters[1].wholeNumberValue,
        (1...8).contains(rank)
    else {
        return nil
    }
    return (rank - 1) * 8 + file
}

public func side(of piece: Character) -> Side {
    piece.isUppercase ? .white : .black
}

private func onBoard(file: Int, rank: Int) -> Bool {
    (0..<8).contains(file) && (0..<8).contains(rank)
}

public struct Position: Hashable, Sendable {
    public let board: [Character?]
    public let turn: Side
    public let castling: String
    public let enPassant: Int?

    public init(board: [Character?], turn: Side, castling: String, enPassant: Int?) {
        self.board = board
        self.turn = turn
        self.castling = castling
        self.enPassant = enPassant
    }

    public static func parse(_ fen: String) -> Position {
        let fields = fen.split(whereSeparator: \.isWhitespace).map(String.init)
        var squares = [Character?](repeating: nil, count: 64)
        for (index, row) in (fields.first ?? "").split(separator: "/").enumerated() {
            let rank = 7 - index
            var file = 0
            for character in row {
                if let skip = character.wholeNumberValue {
                    file += skip
                } else if onBoard(file: file, rank: rank) {
                    squares[rank * 8 + file] = character
                    file += 1
                }
            }
        }
        let castling = fields.count > 2 && fields[2] != "-" ? fields[2] : ""
        return Position(
            board: squares,
            turn: fields.count > 1 && fields[1] == "b" ? .black : .white,
            castling: castling,
            enPassant: fields.count > 3 ? square(named: fields[3]) : nil
        )
    }

    public var isCheck: Bool {
        guard let king = kingSquare(turn) else {
            return false
        }
        return isAttacked(king, by: turn.opponent)
    }

    public var isCheckmate: Bool {
        isCheck && legalMoves().isEmpty
    }

    public func legalMoves() -> [Move] {
        pseudoMoves().filter { move in
            let next = play(move)
            guard let king = next.kingSquare(turn) else {
                return false
            }
            return !next.isAttacked(king, by: next.turn)
        }
    }

    public func play(_ move: Move) -> Position {
        guard let piece = board[move.from] else {
            return self
        }
        var squares = board
        let type = Character(piece.lowercased())
        if type == "p" && move.to == enPassant {
            squares[move.to + (turn == .white ? -8 : 8)] = nil
        }
        if type == "k" && abs(move.to - move.from) == 2,
            let castle = castles.first(where: { $0.king == move.from && $0.to == move.to })
        {
            squares[castle.rookTo] = squares[castle.rookFrom]
            squares[castle.rookFrom] = nil
        }
        squares[move.from] = nil
        if let promotion = move.promotion {
            squares[move.to] = turn == .white ? Character(promotion.uppercased()) : promotion
        } else {
            squares[move.to] = piece
        }
        let rights = castling.filter { right in
            guard let castle = castles.first(where: { $0.right == right }) else {
                return false
            }
            return ![castle.king, castle.rookFrom].contains { $0 == move.from || $0 == move.to }
        }
        return Position(
            board: squares,
            turn: turn.opponent,
            castling: String(rights),
            enPassant: type == "p" && abs(move.to - move.from) == 16 ? (move.from + move.to) / 2 : nil
        )
    }

    private func kingSquare(_ side: Side) -> Int? {
        let king: Character = side == .white ? "K" : "k"
        return board.firstIndex(of: king)
    }

    private func isAttacked(_ square: Int, by attacker: Side) -> Bool {
        let file = square % 8
        let rank = square / 8

        func isOwn(_ step: (Int, Int), _ types: String) -> Bool {
            guard onBoard(file: file + step.0, rank: rank + step.1),
                let piece = board[(rank + step.1) * 8 + file + step.0]
            else {
                return false
            }
            return side(of: piece) == attacker && types.contains(Character(piece.lowercased()))
        }

        func slides(_ directions: [(Int, Int)], _ types: String) -> Bool {
            directions.contains { direction in
                var step = 1
                while onBoard(file: file + direction.0 * step, rank: rank + direction.1 * step) {
                    if let piece = board[(rank + direction.1 * step) * 8 + file + direction.0 * step] {
                        return side(of: piece) == attacker && types.contains(Character(piece.lowercased()))
                    }
                    step += 1
                }
                return false
            }
        }

        let pawnRank = attacker == .white ? -1 : 1
        return isOwn((-1, pawnRank), "p") || isOwn((1, pawnRank), "p")
            || knightSteps.contains { isOwn($0, "n") } || kingSteps.contains { isOwn($0, "k") }
            || slides(rookDirections, "rq") || slides(bishopDirections, "bq")
    }

    private func pseudoMoves() -> [Move] {
        var moves: [Move] = []
        for (from, piece) in board.enumerated() {
            guard let piece, side(of: piece) == turn else {
                continue
            }
            let type = Character(piece.lowercased())
            if type == "p" {
                moves += pawnMoves(from)
                continue
            }
            let sliding = "brq".contains(type)
            let directions: [(Int, Int)] =
                switch type {
                case "n":
                    knightSteps
                case "k":
                    kingSteps
                case "b":
                    bishopDirections
                case "r":
                    rookDirections
                default:
                    rookDirections + bishopDirections
                }
            for direction in directions {
                for step in 1..<(sliding ? 8 : 2) {
                    let file = from % 8 + direction.0 * step
                    let rank = from / 8 + direction.1 * step
                    guard onBoard(file: file, rank: rank) else {
                        break
                    }
                    let target = board[rank * 8 + file]
                    if let target, side(of: target) == turn {
                        break
                    }
                    moves.append(Move(from: from, to: rank * 8 + file))
                    if target != nil {
                        break
                    }
                }
            }
        }
        return moves + castlingMoves()
    }

    private func pawnMoves(_ from: Int) -> [Move] {
        let forward = turn == .white ? 8 : -8
        let startRank = turn == .white ? 1 : 6
        let lastRank = turn == .white ? 7 : 0
        var targets: [Int] = []
        let one = from + forward
        guard (0..<64).contains(one) else {
            return []
        }
        if board[one] == nil {
            targets.append(one)
            let two = one + forward
            if from / 8 == startRank && board[two] == nil {
                targets.append(two)
            }
        }
        for offset in [-1, 1] where (0..<8).contains(from % 8 + offset) {
            let to = one + offset
            if let target = board[to], side(of: target) != turn {
                targets.append(to)
            } else if to == enPassant {
                targets.append(to)
            }
        }
        return targets.flatMap { to in
            to / 8 == lastRank ? promotions.map { Move(from: from, to: to, promotion: $0) } : [Move(from: from, to: to)]
        }
    }

    private func castlingMoves() -> [Move] {
        castling.compactMap { right in
            guard let castle = castles.first(where: { $0.right == right }) else {
                return nil
            }
            let own = side(of: right)
            let king: Character = own == .white ? "K" : "k"
            let rook: Character = own == .white ? "R" : "r"
            let allowed =
                own == turn && board[castle.king] == king && board[castle.rookFrom] == rook
                && castle.empty.allSatisfy { board[$0] == nil }
                && !castle.safe.contains { isAttacked($0, by: own.opponent) }
            return allowed ? Move(from: castle.king, to: castle.to) : nil
        }
    }
}
