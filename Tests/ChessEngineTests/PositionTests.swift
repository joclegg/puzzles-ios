import Testing

@testable import ChessEngine

private func perft(_ position: Position, depth: Int) -> Int {
    if depth == 0 {
        return 1
    }
    return position.legalMoves().reduce(0) { total, move in total + perft(position.play(move), depth: depth - 1) }
}

struct PositionTests {
    @Test(
        "given a well known position when every line is counted to a depth then it matches the published perft",
        arguments: [
            ("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 3, 8902),
            ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 2, 2039),
            ("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 3, 2812),
            ("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 3, 9467),
        ]
    )
    func perftCounts(fen: String, depth: Int, expected: Int) {
        // Act
        let count = perft(Position.parse(fen), depth: depth)

        // Assert
        #expect(count == expected)
    }

    @Test("given a back rank mate when the position is checked then it is checkmate")
    func checkmate() {
        // Act
        let position = Position.parse("R5k1/5ppp/8/8/8/8/8/4K3 b - - 0 1")

        // Assert
        #expect(position.isCheck)
        #expect(position.isCheckmate)
    }

    @Test("given a pawn that just moved two squares when the reply is listed then it can be taken en passant")
    func enPassant() {
        // Arrange
        let position = Position.parse("4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1")

        // Act
        let after = position.play(Move(from: square(named: "e5") ?? 0, to: square(named: "d6") ?? 0))

        // Assert
        #expect(position.legalMoves().map(\.uci).contains("e5d6"))
        #expect(after.board[square(named: "d5") ?? 0] == nil)
    }

    @Test("given a king and rook that have not moved when the king castles then the rook jumps over")
    func castles() {
        // Arrange
        let position = Position.parse("4k3/8/8/8/8/8/8/4K2R w K - 0 1")

        // Act
        let after = position.play(Move(from: 4, to: 6))

        // Assert
        #expect(after.board[5] == "R")
        #expect(after.board[7] == nil)
        #expect(after.castling.isEmpty)
    }

    @Test("given square names when converted then they round trip")
    func squareNames() {
        // Act
        let names = (0..<64).map(squareName)

        // Assert
        #expect(names.first == "a1")
        #expect(names.last == "h8")
        #expect(names.map { square(named: $0) } == (0..<64).map { $0 })
        #expect(square(named: "z9") == nil)
    }
}
