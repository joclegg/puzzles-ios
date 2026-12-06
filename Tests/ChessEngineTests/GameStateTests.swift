import Testing

@testable import ChessEngine

private let mateInOne =
    "0000H|r4rk1/pp3ppp/8/2bqp2b/3N4/P2Bn2P/1PPN1P2/R1BQ1RK1 w - - 1 15|d1h5 d5g2|916|mate mateIn1 middlegame oneMove|"
private let tactic = "000o3|8/2p1k3/6p1/1p1P1p2/1P3P2/3K2Pp/7P/8 b - - 1 43|e7d6 d3d4 g6g5 f4g5|959|crushing endgame|"
private let twoMates = "two|6k1/5ppp/8/8/8/8/1Q6/R3K3 b - - 0 1|g8h8 a1a8|900|mate mateIn1|"
private let promotion = "p|4k3/1P6/8/8/8/8/8/4K2r b - - 0 1|h1h2 b7b8q|900|mate|"

private func at(_ name: String) -> Int {
    square(named: name) ?? -1
}

private func game(_ line: String) -> GameState {
    GameState(puzzle: try! Puzzle.decode(line))
}

struct GameStateTests {
    @Test("given a puzzle line when it is read then the setup move is played and the solver has the other side")
    func decodes() throws {
        // Act
        let puzzle = try Puzzle.decode(mateInOne)

        // Assert
        #expect(puzzle.setup == "d1h5")
        #expect(puzzle.solution == ["d5g2"])
        #expect(puzzle.player == .black)
        #expect(puzzle.rating == 916)
        #expect(puzzle.mateIn == 1)
        #expect(try Puzzle.decode(tactic).mateIn == nil)
    }

    @Test("given a line with no moves when it is read then it is rejected")
    func rejectsMalformed() {
        // Assert
        #expect(throws: DecodeError.self) { try Puzzle.decode("bad|8/8/8/8/8/8/8/8 w - - 0 1||900") }
    }

    @Test("given a right move when it is played then the opponent replies")
    func replies() {
        // Act
        let played = game(tactic).play("d3d4")

        // Assert
        #expect(played.moves == ["d3d4", "g6g5"])
        #expect(played.wrong == nil)
    }

    @Test("given a legal wrong move when it is played then it is marked and not kept")
    func wrongMove() {
        // Act
        let played = game(tactic).play("d3e3")

        // Assert
        #expect(played.moves.isEmpty)
        #expect(played.wrong == "d3e3")
    }

    @Test("given an illegal move when it is played then nothing changes")
    func illegalMove() {
        // Arrange
        let start = game(tactic)

        // Act
        let played = start.play("d3d6")

        // Assert
        #expect(played == start)
    }

    @Test("given the last move when it is played then the puzzle is solved")
    func solves() {
        // Act
        let played = game(tactic).play("d3d4").play("f4g5")

        // Assert
        #expect(played.isSolved)
    }

    @Test("given another mating move when it is played then it solves the puzzle")
    func otherMate() {
        // Act
        let played = game(twoMates).play("b2b8")

        // Assert
        #expect(played.isSolved)
    }

    @Test("given a hint when it is asked for twice then it shows the piece then the square")
    func hints() {
        // Act
        let once = game(tactic).withHint()
        let twice = once.withHint()

        // Assert
        #expect(once.hint == Hint(from: at("d3"), to: nil))
        #expect(twice.hint == Hint(from: at("d3"), to: at("d4")))
    }

    @Test("given a right move and its reply when undone then both are taken back")
    func undoes() {
        // Act
        let undone = game(tactic).play("d3d4").undo()

        // Assert
        #expect(undone.moves.isEmpty)
    }

    @Test("given a puzzle when the solution is shown then the whole line is played")
    func reveals() {
        // Act
        let shown = game(tactic).revealSolution()

        // Assert
        #expect(shown.moves == ["d3d4", "g6g5", "f4g5"])
        #expect(shown.isSolved)
    }

    @Test("given taps on the player's piece and a legal square when read then they make a move")
    func taps() {
        // Arrange
        let start = game(tactic)

        // Act
        let first = start.tap(selected: nil, square: at("d3"))
        let second = start.tap(selected: at("d3"), square: at("d4"))

        // Assert
        #expect(first == Selection(selected: at("d3"), move: nil))
        #expect(second == Selection(selected: nil, move: Move(from: at("d3"), to: at("d4"))))
    }

    @Test("given a tap on an opponent's piece when read then nothing is selected")
    func tapOpponent() {
        // Act
        let selection = game(tactic).tap(selected: nil, square: at("d6"))

        // Assert
        #expect(selection == Selection(selected: nil, move: nil))
    }

    @Test("given a pawn reaching the last rank when checked then it is a promotion")
    func promotes() {
        // Act
        let start = game(promotion)

        // Assert
        #expect(start.isPromotion(from: at("b7"), to: at("b8")))
        #expect(start.play("b7b8q").isSolved)
    }

    @Test("given a right move when the reply is held back then only the player's move shows")
    func holdsReply() {
        // Act
        let held = game(tactic).play("d3d4").withoutReply()

        // Assert
        #expect(held.moves == ["d3d4"])
        #expect(held.lastMove == "d3d4")
    }
}
