import PuzzlesCore
import Testing

@testable import CodeBreakerEngine

struct CodeBreakerTests {
    private let puzzle = Puzzle(pegs: 4, colours: 6, repeats: true, code: [0, 1, 2, 3])

    private func guess(_ state: GameState, _ colours: [Int]) -> GameState {
        colours.reduce(state) { $0.placePeg($1) }.submit()
    }

    @Test("given a solved code when shared then the score and feedback are included")
    func sharedResult() {
        let state = guess(guess(GameState(puzzle: puzzle), [0, 2, 4, 5]), puzzle.code)

        #expect(state.shareText(title: "Easy", duration: "0:42") == "Easy 2/10 · 0:42\n🟩🟨⬛⬛\n🟩🟩🟩🟩")
    }

    @Test(
        "given a code and a guess when scored then the pegs count right places and wrong places",
        arguments: [
            ([0, 1, 2, 3], [0, 1, 2, 3], 4, 0), ([0, 1, 2, 3], [3, 2, 1, 0], 0, 4), ([0, 0, 1, 1], [0, 1, 0, 5], 1, 2),
            ([0, 1, 2, 3], [4, 4, 4, 4], 0, 0), ([1, 1, 2, 2], [1, 1, 1, 1], 2, 0),
        ]
    )
    func scored(code: [Int], guess: [Int], exact: Int, partial: Int) {
        // Act
        let result = feedback(code: code, guess: guess)

        // Assert
        #expect(result == Feedback(exact: exact, partial: partial))
    }

    @Test(
        "given the daily seed for 29 November 2026 when generated then it matches the web app",
        arguments: [(Level.easy, "4 6 0 3251"), (.medium, "5 7 1 54114"), (.hard, "6 8 1 536421")]
    )
    func daily(level: Level, expected: String) {
        // Act
        let ref = PuzzleRef.daily(date: CalendarDay(year: 2026, month: 11, day: 29), level: level)

        // Assert
        #expect(ref.puzzle.encode() == expected)
        #expect(ref.id == "daily_2026-11-29_\(level.id)")
    }

    @Test("given easy codes when generated then no colour repeats")
    func noRepeats() {
        // Act
        let codes = (0..<50).map { Generator.generate(level: .easy, seed: Int64($0)).code }

        // Assert
        #expect(codes.allSatisfy { Set($0).count == $0.count })
    }

    @Test("given an empty guess when the third slot is chosen then only that slot fills")
    func placeInThirdSlot() {
        let state = GameState(puzzle: puzzle).placePeg(2, at: 2)

        #expect(state.draft == [nil, nil, 2, nil])
        #expect(state.placePeg(3, at: 2) == state)
        #expect(state.placePeg(3).draft == [3, nil, 2, nil])
    }

    @Test("given two pegs placed when one is cleared then only that slot empties")
    func clear() {
        // Act
        let state = GameState(puzzle: puzzle).placePeg(4).placePeg(5).clearPeg(0)

        // Assert
        #expect(state.draft == [nil, 5, nil, nil])
    }

    @Test("given the code when guessed then the game is solved")
    func solved() {
        // Act
        let state = guess(GameState(puzzle: puzzle), [0, 1, 2, 3])

        // Assert
        #expect(state.isSolved)
    }

    @Test("given every guess missed when the last is used then the game is lost")
    func lost() {
        // Act
        let state = (0..<maxGuesses).reduce(GameState(puzzle: puzzle)) { state, _ in guess(state, [5, 5, 5, 5]) }

        // Assert
        #expect(state.isLost)
        #expect(guess(state, [0, 1, 2, 3]).guesses.count == maxGuesses)
    }

    @Test("given an extra guess when the usual guesses miss then one more guess can solve it")
    func extraGuess() {
        // Arrange
        let missed = (0..<maxGuesses).reduce(GameState(puzzle: puzzle, extraGuesses: 1)) { state, _ in guess(state, [5, 5, 5, 5]) }

        // Act
        let after = guess(missed, puzzle.code)

        // Assert
        #expect(!missed.isLost)
        #expect(after.isSolved)
    }

    @Test("given an extra guess when restarted then only the usual guesses are left")
    func restartDropsExtraGuesses() {
        // Arrange
        let retried = guess(GameState(puzzle: puzzle, extraGuesses: 1), [5, 5, 5, 5])

        // Act
        let restarted = retried.restart()

        // Assert
        #expect(restarted.extraGuesses == 0)
        #expect(restarted.guesses.isEmpty)
    }

    @Test("given a hint when shown then the first wrong peg is revealed and kept")
    func hint() {
        // Act
        let state = GameState(puzzle: puzzle).placePeg(0).withHint()

        // Assert
        #expect(state.revealed == [1])
        #expect(state.draft == [0, 1, nil, nil])
        #expect(state.clearPeg(1).draft[1] == 1)
    }

    @Test("given progress when encoded and replayed then the game is restored")
    func replay() {
        // Arrange
        let state = guess(GameState(puzzle: puzzle), [5, 4, 3, 2]).withHint()

        // Act
        let text = ProgressCodec.encode(state.progress)

        // Assert
        #expect(text == "5432;0")
        #expect(GameState.replay(puzzle: puzzle, progress: ProgressCodec.decode(text)) == state)
    }
}
