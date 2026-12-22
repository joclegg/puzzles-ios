import PuzzlesCore
import Testing

@testable import MinesEngine

struct MinesTests {
    private let board = Board.decode("4 3 0 3.11")!

    @Test("given the levels when they are listed by difficulty then hex goes easiest first and the saved order stays")
    func levelOrder() {
        // Assert
        #expect(Level.byDifficulty == [.easy, .medium, .hard, .hexEasy, .hex, .hexHard])
        #expect(Level.allCases == [.easy, .medium, .hard, .hex, .hexEasy, .hexHard])
    }

    @Test(
        "given the daily seed for 29 November 2026 when generated then it matches the web app",
        arguments: [
            (Level.easy, "9 9 46 9.12.16.20.25.51.64.67.70.72"),
            (
                .medium,
                "16 16 200 3.11.17.31.45.54.66.67.68.70.71.72.74.75.90.95.97.104.116.135.143.152.157.158.163.164.166.167.174.179.194.207.210.213.220.224.232.233.249.251"
            ),
            (
                .hard,
                "16 30 222 12.28.33.37.45.47.53.58.59.60.69.71.72.74.79.82.85.86.102.105.113.118.120.121.124.125.130.131.134.139.146.155.176.186.188.197.210.211.214.219.231.233.236.242.246.251.252.253.254.255.256.265.269.281.285.287.291.292.293.295.303.305.314.315.316.317.320.326.330.331.343.349.357.358.364.371.378.383.392.397.398.405.406.407.409.416.419.422.424.428.431.440.445.449.454.463.469.471.474"
            ),
            (.hex, "7 13 84 2.5.6.15.35.44.45.47.49.51.59.63.65.66.70.76.82.88 h"),
        ]
    )
    func daily(level: Level, expected: String) {
        // Act
        let ref = PuzzleRef.daily(date: CalendarDay(year: 2026, month: 11, day: 29), level: level)

        // Assert
        #expect(ref.puzzle.encode() == expected)
    }

    @Test("given seed 42 when an easy board is generated then it matches the web app")
    func seeded() {
        // Act
        let board = Generator.generate(level: .easy, seed: 42)

        // Assert
        #expect(board.encode() == "9 9 71 1.8.13.19.20.43.64.73.75.76")
        #expect(Solver.solves(board))
    }

    @Test("given a board that needs a guess when solved then the solver gives up")
    func guessing() {
        // Assert
        #expect(!Solver.solves(Board.decode("2 2 0 1.2")!))
    }

    @Test("given a new game when started then the area around the start is open")
    func start() {
        // Act
        let state = GameState(board: board)

        // Assert
        #expect(state.opened == Array([[true, true, true, false], [true, true, true, false], [true, true, true, false]].joined()))
    }

    @Test("given a mine when opened then the game is lost")
    func lost() {
        // Act
        let state = GameState(board: board).open(3)

        // Assert
        #expect(state.isLost)
    }

    @Test("given a lost board when retried then only the mine is undone")
    func retry() {
        // Arrange
        let lost = GameState(board: board).flag(7).open(3)

        // Act
        let state = lost.retry()

        // Assert
        #expect(!state.isLost)
        #expect(state.moves == [Move(kind: .flag, cell: 7)])
    }

    @Test("given the last safe cell when opened then the game is solved")
    func solved() {
        // Assert
        #expect(GameState(board: board).open(7).isSolved)
    }

    @Test("given a number with its mines flagged when tapped then the cells around it open")
    func chord() {
        // Act
        let state = GameState(board: board).flag(3).flag(11).open(6)

        // Assert
        #expect(state.opened[7])
    }

    @Test("given hints when shown then wrong flags come first, then deduced mines, then safe cells")
    func hints() {
        // Assert
        #expect(GameState(board: board).flag(7).withHint().hint == .wrongFlags([7]))
        #expect(GameState(board: board).withHint().hint == .mine(3))
        #expect(GameState(board: board).flag(3).flag(11).withHint().hint == .safe(7))
    }

    @Test("given moves when encoded and replayed then the game is restored")
    func replay() {
        // Arrange
        let state = GameState(board: board).flag(3).flag(11).open(6)

        // Act
        let text = MoveCodec.encode(state.moves)

        // Assert
        #expect(text == "f3,f11,o6")
        #expect(GameState.replay(board: board, moves: MoveCodec.decode(text)) == state)
    }

    @Test("given a number missing flags when asked for flag targets then its hidden neighbours are offered")
    func flagTargetsOffered() {
        // Act
        let targets = GameState(board: board).flagTargets(2)

        // Assert
        #expect(targets == [3, 7])
    }

    @Test("given a number with all its flags when asked for flag targets then nothing is offered")
    func flagTargetsComplete() {
        // Act
        let targets = GameState(board: board).flag(3).flagTargets(2)

        // Assert
        #expect(targets.isEmpty)
    }

    @Test("given an empty or hidden cell when asked for flag targets then nothing is offered")
    func flagTargetsNone() {
        // Act
        let state = GameState(board: board)

        // Assert
        #expect(state.flagTargets(0).isEmpty)
        #expect(state.flagTargets(3).isEmpty)
    }
}
