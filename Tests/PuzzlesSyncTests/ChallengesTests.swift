import Foundation
import Testing

@testable import PuzzlesSync

struct ChallengesTests {
    @Test("given a friend with only a time when ranked then missing retries, hints and mistakes count as none")
    func missingCountsAreNone() {
        // Arrange
        let timeOnly = Score(ms: 87000, moves: nil)
        let withHint = Score(ms: 71000, moves: nil, hints: 1, mistakes: 0, retries: 0)
        let slower = Score(ms: 90000, moves: nil, hints: 0, mistakes: 0, retries: 0)

        // Act
        let againstHint = Challenges.compare(game: "sudoku", mine: timeOnly, theirs: withHint)
        let againstSlower = Challenges.compare(game: "sudoku", mine: timeOnly, theirs: slower)

        // Assert
        #expect(againstHint < 0)
        #expect(againstSlower < 0)
    }

    @Test("given a result when its link is made then it matches the web link") func linkMatchesTheWebLink() {
        // Act
        let link = Challenges.link(
            game: "codeBreaker", play: "easy", date: "2026-12-12", score: Score(ms: 167000, moves: 5), friendCode: "JO7K2Q")

        // Assert
        #expect(link == "https://puzzles.joclegg.dev/open/code-breaker/play/easy?d=2026-12-12&t=167000&m=5&f=JO7K2Q")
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
        #expect(Challenges.dailyPlay("daily2_2026-12-12") == DailyPlay(date: "2026-12-12", play: "daily_2"))
    }

    @Test("given a Code Breaker win when dailies are found then it scores by guesses") func codeBreakerScoresByGuesses() {
        // Arrange
        let save: [String: Any] = [
            "puzzleId": "daily_2026-12-12_easy", "status": "solved", "changes": "1234,5612,3456;2", "elapsedMs": 90000,
            "startedAt": 1000, "finishedAt": 91000,
        ]

        // Act
        let dailies = Challenges.finishedDailies(game: "codeBreaker", saves: [save])

        // Assert
        #expect(dailies.map(\.score) == [Score(ms: 90000, moves: 3, retries: 0)])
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
                    score: Score(ms: 60000, moves: 3, retries: 0), finishedAt: 61000)
            ])
    }

    @Test("given a Five Letters Daily puzzle 2 win when dailies are found then it is the Daily 2 play for that day")
    func fiveLettersDaily2IsItsOwnPlay() {
        // Arrange
        let save: [String: Any] = [
            "wordId": "daily2_2026-12-12", "status": "won", "guesses": ["a", "b"], "startedAt": 1000, "finishedAt": 31000,
        ]

        // Act
        let dailies = Challenges.finishedDailies(game: "fiveLetters", saves: [save])

        // Assert
        #expect(
            dailies == [
                FinishedDaily(
                    game: "fiveLetters", puzzleId: "daily2_2026-12-12", date: "2026-12-12", play: "daily_2",
                    score: Score(ms: 30000, moves: 2, retries: 0), finishedAt: 31000)
            ])
        #expect(Challenges.playLabel(game: "fiveLetters", play: "daily_2") == "Daily 2")
    }

    @Test(
        "given a hex daily when its board tab is named then it says Hex",
        arguments: [
            ("twoTone", "9", "Hex hard"),
            ("sightlines", "11", "Hex easy"),
            ("kakuro", "7", "Hex medium"),
            ("mines", "hexeasy", "Hex easy"),
            ("crossword", "4", "Hex easy"),
            ("sudoku", "killer_hex_easy", "Killer hex easy"),
            ("twoTone", "8", "8"),
        ])
    func hexPlayLabels(game: String, play: String, label: String) {
        // Act
        let named = Challenges.playLabel(game: game, play: play)

        // Assert
        #expect(named == label)
    }

    @Test("given a Killer hex Sudoku daily when its play is read then it is found")
    func killerHexDailyPlay() {
        // Act
        let play = Challenges.dailyPlay("daily_killer_hex_easy:2026-12-12")

        // Assert
        #expect(play == DailyPlay(date: "2026-12-12", play: "killer_hex_easy"))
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

    @Test("given moves, hints and mistakes when details are written then each is counted") func scoreDetailsCountEach() {
        #expect(
            Challenges.scoreDetails(game: "sudoku", score: Score(ms: 1, moves: 12, hints: 1, mistakes: 2))
                == "12 moves · 1 hint · 2 mistakes")
    }

    @Test("given Code Breaker attempts and no hints when details are written then there are none") func scoreDetailsSkipAttempts() {
        #expect(Challenges.scoreDetails(game: "codeBreaker", score: Score(ms: 1, moves: 4, hints: 0, mistakes: nil)).isEmpty)
    }

    @Test("given Mines losses before the win when dailies are found then they count as retries") func minesRetries() {
        // Arrange
        let saves: [[String: Any]] = [
            ["puzzleId": "daily_2026-12-12_easy", "status": "lost", "finishedAt": 10],
            ["puzzleId": "daily_2026-12-12_easy", "status": "lost", "finishedAt": 20],
            ["puzzleId": "daily_2026-12-12_easy", "status": "solved", "elapsedMs": 5000, "finishedAt": 30],
        ]

        // Act
        let dailies = Challenges.finishedDailies(game: "mines", saves: saves)

        // Assert
        #expect(dailies.map(\.score.retries) == [2])
    }

    @Test("given fewer retries but a slower time when scores are compared then fewer retries rank first") func fewerRetriesFirst() {
        #expect(
            Challenges.compare(
                game: "mines", mine: Score(ms: 90000, moves: nil, retries: 0), theirs: Score(ms: 30000, moves: nil, retries: 1)) < 0)
    }

    @Test("given fewer hints but a slower time when scores are compared then fewer hints rank first") func fewerHintsFirst() {
        #expect(
            Challenges.compare(
                game: "sudoku", mine: Score(ms: 90000, moves: nil, hints: 0, mistakes: 3),
                theirs: Score(ms: 30000, moves: nil, hints: 1, mistakes: 0)) < 0)
    }

    @Test("given Slide Out moves when scores are compared then fewer moves win") func slideOutByMoves() {
        #expect(
            Challenges.scoreGap(game: "slideOut", mine: Score(ms: 90000, moves: 10), theirs: Score(ms: 30000, moves: 12))?.text == "2 moves"
        )
    }

    @Test("given Two Tone board sizes when the board is built then the tabs go by size") func boardTabsOrderSizesByNumber() {
        // Arrange
        let time = FriendTime(userId: "me", name: "me", score: Score(ms: 1000, moves: nil), isMe: true)
        let rows: [(puzzleId: String, time: FriendTime)] = ["10", "6", "14", "8"].map { ("daily_2026-12-12_\($0)", time) }

        // Act
        let tabs = Challenges.boardTabs(game: "twoTone", rows: rows)

        // Assert
        #expect(tabs.map(\.play) == ["6", "8", "10", "14"])
    }

    @Test("given every sudoku mode when the board is built then classic, killer, hex and killer hex go in difficulty order")
    func boardTabsOrderSudokuModes() {
        // Arrange
        let time = FriendTime(userId: "me", name: "me", score: Score(ms: 1000, moves: nil), isMe: true)
        let plays = [
            "killer_hex_easy", "hex_hard", "killer_evil", "classic_expert", "hex_easy",
            "killer_beginner", "classic_fast", "killer_hex_medium", "classic_easy",
        ]
        let rows: [(puzzleId: String, time: FriendTime)] = plays.map { ("daily_\($0):2026-12-12", time) }

        // Act
        let tabs = Challenges.boardTabs(game: "sudoku", rows: rows)

        // Assert
        #expect(
            tabs.map(\.play) == [
                "classic_fast", "classic_easy", "classic_expert", "killer_beginner", "killer_evil",
                "hex_easy", "hex_hard", "killer_hex_easy", "killer_hex_medium",
            ])
    }

    @Test("given square and hex boards when the board is built then hex comes last, each in difficulty order")
    func boardTabsPutHexLast() {
        // Arrange
        let time = FriendTime(userId: "me", name: "me", score: Score(ms: 1000, moves: nil), isMe: true)
        func plays(_ game: String, _ list: [String]) -> [String] {
            Challenges.boardTabs(game: game, rows: list.map { ("daily_2026-12-12_\($0)", time) }).map(\.play)
        }

        // Act
        let twoTone = plays("twoTone", ["9", "6", "5", "10", "7", "4"])
        let sightlines = plays("sightlines", ["12", "7", "10", "11", "5"])
        let mines = plays("mines", ["hexhard", "hard", "hex", "easy", "hexeasy", "medium"])

        // Assert
        #expect(twoTone == ["4", "6", "10", "5", "7", "9"])
        #expect(sightlines == ["5", "7", "11", "10", "12"])
        #expect(mines == ["easy", "medium", "hard", "hexeasy", "hex", "hexhard"])
    }

    @Test("given every level of each game when the board is built then the tabs go in difficulty order")
    func boardTabsOrderEveryGame() {
        // Arrange
        let time = FriendTime(userId: "me", name: "me", score: Score(ms: 1000, moves: nil), isMe: true)
        let levels = [
            "twoTone": ["4", "6", "8", "10", "12", "5", "7", "9"],
            "sightlines": ["4", "5", "6", "7", "8", "9", "11", "10", "12"],
            "kakuro": ["6", "8", "10", "12", "5", "7", "9"],
            "crossword": ["11", "13", "15", "4", "5", "6"],
            "mines": ["easy", "medium", "hard", "hexeasy", "hex", "hexhard"],
            "wordWheel": ["five", "six", "seven"],
            "slideOut": ["beginner", "easy", "medium", "hard", "expert"],
            "chess": ["beginner", "easy", "medium", "hard", "expert"],
            "codeBreaker": ["easy", "medium", "hard"],
        ]

        // Act
        var tabs: [String: [String]] = [:]
        for (game, plays) in levels {
            let rows: [(puzzleId: String, time: FriendTime)] = plays.sorted().map { ("daily_2026-12-12_\($0)", time) }
            tabs[game] = Challenges.boardTabs(game: game, rows: rows).map(\.play)
        }

        // Assert
        #expect(tabs == levels)
    }

    @Test("given a day of friends' sudoku times when the board is built then each difficulty is a tab ranked by time")
    func boardTabsGroupByDifficulty() {
        // Arrange
        func time(_ user: String, _ ms: Int64) -> FriendTime {
            FriendTime(userId: user, name: user, score: Score(ms: ms, moves: nil), isMe: user == "me")
        }
        let rows: [(puzzleId: String, time: FriendTime)] = [
            ("daily_classic_hard:2026-12-12", time("me", 9000)),
            ("daily_classic_easy:2026-12-12", time("me", 5000)),
            ("daily_classic_easy:2026-12-12", time("ann", 4000)),
            ("practice_12", time("bob", 1000)),
        ]

        // Act
        let tabs = Challenges.boardTabs(game: "sudoku", rows: rows)

        // Assert
        #expect(
            tabs == [
                BoardTab(play: "classic_easy", label: "Classic easy", times: [time("ann", 4000), time("me", 5000)]),
                BoardTab(play: "classic_hard", label: "Classic hard", times: [time("me", 9000)]),
            ])
    }

    @Test("given a daily not yet played when it is shared then the link has no time")
    func dailyShareHasNoTime() {
        // Act
        let text = Challenges.dailyShare(
            text: "Can you beat me at this puzzle?", game: "kakuro", play: "8", date: "2026-12-12", friendCode: "JO7K2Q")

        // Assert
        #expect(
            text == "Can you beat me at this puzzle?\nhttps://puzzles.joclegg.dev/open/kakuro/play/8?d=2026-12-12&f=JO7K2Q")
    }
}
