import PuzzlesCore
import Testing

@testable import TwoToneEngine

struct GeneratorTests {
    @Test("given the hex size and a seed when a puzzle is generated then it matches the web board and breaks no rule")
    func hexMatchesWeb() {
        // Act
        let puzzle = Generator.generate(size: hexSize, seed: 1)

        // Assert
        #expect(puzzle.givens.encode() == "..YRRB..YY..B....BBY..R....RB.R.BY....R.B.....R....R.........Y.Y..B......B.Y.B....Y.")
        #expect(puzzle.solution.brokenCells().isEmpty)
        #expect(Puzzle.decode(puzzle.encode()) == puzzle)
    }

    @Test(
        "given a size when a puzzle is generated then its solution follows every rule and logic alone solves it",
        arguments: [4, 6, 8, 10, 12]
    )
    func generated(size: Int) {
        // Act
        let puzzle = Generator.generate(size: size, seed: Int64(size))

        // Assert
        #expect(puzzle.solution.brokenCells().isEmpty)
        #expect(puzzle.solution.isFull)
        #expect(Solver.solveLogically(puzzle.givens) == puzzle.solution)
    }

    @Test("given a seed when two puzzles are generated then they match", arguments: [Int64(1), 2, 3])
    func repeatable(seed: Int64) {
        // Act
        let puzzles = [Generator.generate(size: 6, seed: seed), Generator.generate(size: 6, seed: seed)]

        // Assert
        #expect(puzzles[0] == puzzles[1])
    }

    @Test(
        "given a date and size when the daily puzzle is generated then it matches Android",
        arguments: [
            (4, "4;...B..RB.B....R.;RRBBBRRBRBBRBBRR"),
            (6, "6;...R....B....R.........BBR.....R..RR;RBRRBBRBBRBRBRRBRBRBRBRBBRBRBRBRBBRR"),
            (
                8,
                "8;..B.BB..B.......B.B.......B.BB.B............R.R.B.B.B...R.......;RBBRBBRRBBRBRRBRBRBRRBRBRRBRBBRBRBRBBRBRBRRBRBRBBRBRBRBRRBRBRRBB"
            ),
        ]
    )
    func dailyMatchesAndroid(size: Int, encoded: String) {
        // Act
        let puzzle = Generator.daily(date: CalendarDay(year: 2026, month: 10, day: 25), size: size)

        // Assert
        #expect(puzzle.encode() == encoded)
    }

    @Test(
        "given a date from the new fill when the daily puzzle is generated then it matches Android"
    )
    func newDailyMatchesAndroid() {
        // Act
        let puzzle = Generator.daily(date: CalendarDay(year: 2026, month: 12, day: 12), size: 12)

        // Assert
        #expect(
            puzzle.encode()
                == "12;.BB..BB.....RB.....R.R.......B...R...B..R...............R.B....R.B.....R..R.B...B.B..B...R.....R.....R.R.....BB.......BB..............R....RR.B.;RBBRRBBRBBRRRBRBRRBRBRBBBRBRBBRBRRBRRBRBRBRRBBRBRRBBRRBBRRBBBRBRBBRBRBRRRBRRBBRRBRBBBBRBRRBBRBRRBRBRBRBRBBRRRBBRRBRBRRBBBRRBBRRBBRRBBRRBBRBRRBBR"
        )
    }

    @Test(
        "given a size when a puzzle is generated from its seed then it matches Android",
        arguments: [
            (
                4,
                "4;B.........BB.R.B;BBRRRBBRRRBBBRRB"
            ),
            (
                6,
                "6;B...RRB.R......R....B..R....BB......;BBRBRRBBRRBRRRBRBBBRBBRRRBRRBBRRBBRB"
            ),
            (
                8,
                "8;...RR....R..B.RRB.....R..............B...R....R......BB.R.R.....;RBBRRBBRBRBRBBRRBRRBBRRBRBRBRRBBBRBRRBBRBRBRBRRBRBRBRBBRRBRBBRRB"
            ),
            (
                10,
                "10;..........RR....B..B...B....R.B...B.R....R.R..B........R.......B.R..RR..R.R....R..R.....R.........R.;RBBRBBRRBRRRBRBRBRBBBBRBRBRBRRBRRBBRRBBRRRBRRBBRBBBBRRBRRBRBBRBBRRBBRRRBRBRBBRBRRBRRBBRBRBBRBBRRBRRB"
            ),
            (
                12,
                "12;..........R.R...R.R.......B.R..B......R....RR.R.....B......B.....R.....BBB........B.B..R.B.B.....B..BB....R..B......B.........R..R....R.B..BB.R.;BBRRBRBRRBRBRRBRRBRBBRBBRRBBRRBBRBBRBBRBBRBRRBRRRRBRBBRRBRBBRRBBRRBBRBRBBBRBRRBRBRBRBRBRBBRBRRBRRBRRBBRRBBRBBBRBRRBRBBRRBRBBRBRBRRBRRBRRBBRBBRRB"
            ),
        ]
    )
    func seededMatchesAndroid(size: Int, encoded: String) {
        // Act
        let puzzle = Generator.generate(size: size, seed: Int64(size))

        // Assert
        #expect(puzzle.encode() == encoded)
    }

    @Test(
        "given a size when a legacy puzzle is generated from its seed then it matches Android",
        arguments: [
            (
                4,
                "4;B.........BB.R.B;BBRRRBBRRRBBBRRB"
            ),
            (
                6,
                "6;B...RRB.R......R....B..R....BB......;BBRBRRBBRRBRRRBRBBBRBBRRRBRRBBRRBBRB"
            ),
            (
                8,
                "8;....R..RBR......B..B..R....BR..........BR.B.R.......R.R...R...B.;RBBRRBBRBRBRBBRRBRRBBRRBRBRBRBBRBRBRBRRBRRBBRRBBBBRBRBRRRBRRBRBB"
            ),
            (
                10,
                "10;.BB....R.R...R......BB....RR......B.......R.B...R.B.....R.R....RR.R...R..R...R.R.B.......R....R.....;RBBRBBRRBRRRBRBRBBRBBBRBRBRRBRRRBRBRBRBBRBRBBRBBRRBRRBRBRBRBBRBRRBRRBBRBBRBRBRBRBBRBRBRBRRBRRBRRBBRB"
            ),
            (
                12,
                "12;...........B...RR..B..B.........RB.R....B..RR..R..B.B.....B......R......B........B..B.R....B.B.B....R...........R...B.R..BB..B......R.BB.B.B.R.R;BBRRBRBRRBRBRRBRRBRBBRBBBRRBRRBBRBBRBBRBBRBRRBRRRRBRBBRRBRBBRRBBRRBBRRBBBBRRBBRRBBRRBBRRBRRBRBRBRRBBRBBRBRBRBBRBRRBRBRRBRBBRBBRBRBRRRRBBRBRBBRBR"
            ),
        ]
    )
    func legacySeededMatchesAndroid(size: Int, encoded: String) {
        // Act
        let puzzle = Generator.generate(size: size, seed: Int64(size), legacy: true)

        // Assert
        #expect(puzzle.encode() == encoded)
    }

    @Test("given a negative seed when a puzzle is generated then it matches Android")
    func negativeSeedMatchesAndroid() {
        // Act
        let puzzle = Generator.generate(size: 6, seed: -1)

        // Assert
        #expect(puzzle.encode() == "6;..BB...R...R........B....R......B...;RRBBRBBRRBBRBBRRBRRBBRRBBRRBRBRBBRBR")
    }

    @Test("given a puzzle when it is encoded and decoded then it is unchanged")
    func codecRoundTrip() {
        // Arrange
        let puzzle = Generator.generate(size: 6, seed: 1)

        // Act
        let decoded = Puzzle.decode(puzzle.encode())

        // Assert
        #expect(decoded == puzzle)
    }
}
