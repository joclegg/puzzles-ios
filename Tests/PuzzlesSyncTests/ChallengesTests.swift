import Foundation
import Testing

@testable import PuzzlesSync

struct ChallengesTests {
    @Test("given a result when its link is made then it matches the web link") func linkMatchesTheWebLink() {
        // Act
        let link = Challenges.link(
            game: "codeBreaker", play: "easy", date: "2026-12-12", score: Score(ms: 167000, moves: 5), friendCode: "JO7K2Q")

        // Assert
        #expect(link == "https://joclegg.github.io/puzzles-web/#/code-breaker/play/easy?d=2026-12-12&t=167000&m=5&f=JO7K2Q")
    }

    @Test(
        "given a daily id when it is read then the date and play match the web",
        arguments: [
            ("daily_classic_easy:2026-12-12", DailyPlay(date: "2026-12-12", play: "classic_easy")),
            ("daily_2026-12-12_8", DailyPlay(date: "2026-12-12", play: "8")),
            ("daily_2026-12-12_EASY", DailyPlay(date: "2026-12-12", play: "easy")),
            ("daily_2026-12-12", DailyPlay(date: "2026-12-12", play: "today")),
        ])
    func dailyPlayMatchesTheWeb(id: String, expected: DailyPlay) {
        // Act
        let play = Challenges.dailyPlay(id)

        // Assert
        #expect(play == expected)
    }

    @Test("given an id that is not a daily when it is read then there is no play") func notADailyHasNoPlay() {
        #expect(Challenges.dailyPlay("random_1") == nil)
        #expect(Challenges.dailyPlay("daily2_2026-12-12") == nil)
    }

    @Test("given a Five Letters win when dailies are found then it scores by guesses") func fiveLettersScoresByGuesses() {
        // Arrange
        let save: [String: Any] = [
            "wordId": "daily_2026-12-12", "status": "won", "guesses": ["a", "b", "c"], "startedAt": 1000, "finishedAt": 61000,
        ]

        // Act
        let dailies = Challenges.finishedDailies(game: "fiveLetters", saves: [save])

        // Assert
        #expect(
            dailies == [
                FinishedDaily(
                    game: "fiveLetters", puzzleId: "daily_2026-12-12", date: "2026-12-12", play: "today",
                    score: Score(ms: 60000, moves: 3), finishedAt: 61000)
            ])
    }

    @Test("given the last game was not a daily when the last daily is found then there is none")
    func noLastDailyWhenTheLastGameWasNotADaily() {
        // Arrange
        let daily: [String: Any] = ["puzzleId": "daily_2026-12-12_8", "status": "solved", "elapsedMs": 5000, "finishedAt": 10]
        let other: [String: Any] = ["puzzleId": "p1", "status": "solved", "elapsedMs": 5000, "finishedAt": 20]

        // Act
        let last = Challenges.lastGameDaily(game: "kakuro", saves: [daily, other])

        // Assert
        #expect(last == nil)
    }

    @Test("given two results when they are compared then moves count first only where moves score")
    func fewerMovesWinsWhereMovesScoreFirst() {
        #expect(Challenges.compare(game: "fiveLetters", mine: Score(ms: 300000, moves: 3), theirs: Score(ms: 60000, moves: 4)) < 0)
        #expect(Challenges.compare(game: "sudoku", mine: Score(ms: 300000, moves: 3), theirs: Score(ms: 60000, moves: 4)) > 0)
    }
}
