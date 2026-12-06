import PuzzlesCore
import Testing

@testable import ChessEngine

private let lines = [
    "a|8/2p1k3/6p1/1p1P1p2/1P3P2/3K2Pp/7P/8 b - - 1 43|e7d6 d3d4 g6g5 f4g5|959|crushing|",
    "b|6k1/5ppp/8/8/8/8/1Q6/R3K3 b - - 0 1|g8h8 a1a8|900|mate mateIn1|",
    "c|4k3/1P6/8/8/8/8/8/4K2r b - - 0 1|h1h2 b7b8q|900|mate|",
]

struct LevelTests {
    @Test("given a level when named then its size is its position in the list")
    func sizes() {
        // Act
        let names = Level.allCases.map(\.name)

        // Assert
        #expect(names == ["BEGINNER", "EASY", "MEDIUM", "HARD", "EXPERT"])
        #expect(Level.atSize(2) == .medium)
        #expect(Level.atSize(9) == .expert)
        #expect(Level.named("EASY").label == "Easy")
    }

    @Test("given a date and level when the daily is picked then its id and puzzle stay the same")
    func daily() throws {
        // Arrange
        let puzzles = try lines.map(Puzzle.decode)
        let date = CalendarDay(year: 2026, month: 12, day: 8)

        // Act
        let first = PuzzleRef.daily(puzzles: puzzles, date: date, level: .easy)
        let second = PuzzleRef.daily(puzzles: puzzles, date: date, level: .easy)

        // Assert
        #expect(first.id == "daily_2026-12-08_easy")
        #expect(first == second)
        #expect(first.title == "Daily · 8 Dec · Easy")
    }

    @Test("given finished games when stats are counted then first try needs no mistakes and no hints")
    func stats() {
        // Arrange
        let games = [
            FinishedGame(level: .beginner, status: .solved, hints: 0, mistakes: 0, elapsedMs: 9000),
            FinishedGame(level: .beginner, status: .solved, hints: 1, mistakes: 0, elapsedMs: 4000),
            FinishedGame(level: .beginner, status: .solved, hints: 0, mistakes: 2, elapsedMs: 6000),
            FinishedGame(level: .beginner, status: .revealed, hints: 0, mistakes: 0, elapsedMs: 1000),
        ]

        // Act
        let beginner = LevelStats.of(games)[0]

        // Assert
        #expect(beginner.played == 4)
        #expect(beginner.solved == 3)
        #expect(beginner.firstTry == 1)
        #expect(beginner.bestMs == 4000)
        #expect(mistakesText(1) == "1 mistake")
    }
}
