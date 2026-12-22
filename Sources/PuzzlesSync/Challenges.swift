import Foundation

public struct Score: Codable, Equatable, Sendable {
    public let ms: Int64
    public let moves: Int?
    public let hints: Int?
    public let mistakes: Int?
    public let retries: Int?

    public init(ms: Int64, moves: Int?, hints: Int? = nil, mistakes: Int? = nil, retries: Int? = nil) {
        self.ms = ms
        self.moves = moves
        self.hints = hints
        self.mistakes = mistakes
        self.retries = retries
    }
}

public struct DailyPlay: Equatable, Sendable {
    public let date: String
    public let play: String

    public init(date: String, play: String) {
        self.date = date
        self.play = play
    }
}

public struct FinishedDaily: Equatable, Sendable {
    public let game: String
    public let puzzleId: String
    public let date: String
    public let play: String
    public let score: Score
    public let finishedAt: Int64

    public init(game: String, puzzleId: String, date: String, play: String, score: Score, finishedAt: Int64) {
        self.game = game
        self.puzzleId = puzzleId
        self.date = date
        self.play = play
        self.score = score
        self.finishedAt = finishedAt
    }
}

public struct BoardTab: Equatable, Sendable {
    public let play: String
    public let label: String
    public let times: [FriendTime]

    public init(play: String, label: String, times: [FriendTime]) {
        self.play = play
        self.label = label
        self.times = times
    }
}

public enum Challenges {
    public static let linkUrl = "https://puzzles.joclegg.dev/open/"
    public static let todayPlay = "today"
    public static let daily2Play = "daily_2"
    private static let shareLink = "joclegg.github.io/puzzles-web"
    private static let attemptGames: Set<String> = ["codeBreaker", "fiveLetters"]
    private static let movesFirstGames: Set<String> = attemptGames.union(["slideOut", "solitaire"])
    private static let doneStatuses: Set<String> = ["solved", "completed", "won"]
    private static let playOrder = ["today", "fast", "beginner", "easy", "medium", "hard", "expert", "evil", "five", "six", "seven"]
    private static let hexGroupWords: Set<String> = ["classic", "hex"]
    private static let hexPlayLabel: [String: [String: String]] = [
        "crossword": ["4": "Hex easy", "5": "Hex medium", "6": "Hex hard"],
        "kakuro": ["5": "Hex easy", "7": "Hex medium", "9": "Hex hard"],
        "mines": ["hexeasy": "Hex easy", "hex": "Hex medium", "hexhard": "Hex hard"],
        "sightlines": ["11": "Hex easy", "10": "Hex medium", "12": "Hex hard"],
        "twoTone": ["5": "Hex easy", "7": "Hex medium", "9": "Hex hard"],
    ]

    public static func route(_ game: String) -> String {
        var result = ""
        for character in game {
            if character.isUppercase {
                result += "-" + character.lowercased()
            } else {
                result.append(character)
            }
        }
        return result
    }

    private static func codeBreakerGuesses(game: String, changes: Any?) -> Int? {
        guard game == "codeBreaker", let changes = changes as? String, !changes.isEmpty else {
            return nil
        }
        return changes.split(separator: ";", omittingEmptySubsequences: false).first.map {
            $0.split(separator: ",").count
        }
    }

    public static func scoreDetails(game: String, score: Score) -> String {
        [
            movesFirst(game) ? nil : score.moves.map { countText($0, "move") },
            score.hints.flatMap { $0 > 0 ? countText($0, "hint") : nil },
            score.mistakes.flatMap { $0 > 0 ? countText($0, "mistake") : nil },
            score.retries.flatMap { $0 > 0 ? countText($0, "retry", "retries") : nil },
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
    }

    private static func countText(_ count: Int, _ one: String, _ many: String? = nil) -> String {
        count == 1 ? "1 \(one)" : "\(count) \(many ?? one + "s")"
    }

    public static func movesText(game: String, count: Int) -> String {
        countText(count, attemptGames.contains(game) ? "attempt" : "move")
    }

    public static func scoreGap(game: String, mine: Score, theirs: Score) -> (by: Int, text: String)? {
        let keys: [(Int?, Int?, (Int) -> String)] = [
            (mine.retries ?? 0, theirs.retries ?? 0, { countText($0, "retry", "retries") }),
            (movesFirst(game) ? mine.moves : nil, theirs.moves, { movesText(game: game, count: $0) }),
            (mine.hints ?? 0, theirs.hints ?? 0, { countText($0, "hint") }),
            (mine.mistakes ?? 0, theirs.mistakes ?? 0, { countText($0, "mistake") }),
        ]
        for (first, second, text) in keys {
            if let first, let second, first != second {
                return (first - second, text(abs(first - second)))
            }
        }
        return nil
    }

    public static func movesFirst(_ game: String) -> Bool {
        movesFirstGames.contains(game)
    }

    public static func boardTabs(game: String, rows: [(puzzleId: String, time: FriendTime)]) -> [BoardTab] {
        var byPlay: [String: [FriendTime]] = [:]
        for row in rows {
            if let play = dailyPlay(row.puzzleId)?.play {
                byPlay[play, default: []].append(row.time)
            }
        }
        return
            byPlay
            .map { play, times in
                BoardTab(
                    play: play, label: playLabel(game: game, play: play),
                    times: times.sorted { compare(game: game, mine: $0.score, theirs: $1.score) < 0 })
            }
            .sorted { a, b in
                let hexes = (isHexPlay(game: game, play: a.play), isHexPlay(game: game, play: b.play))
                if hexes.0 != hexes.1 {
                    return !hexes.0
                }
                let groups = (playGroup(game: game, play: a.play), playGroup(game: game, play: b.play))
                if groups.0 != groups.1 {
                    return groups.0.compare(groups.1, options: .numeric) == .orderedAscending
                }
                let ranks = (playRank(a.label), playRank(b.label))
                if ranks.0 != ranks.1 {
                    return ranks.0 < ranks.1
                }
                return a.play.compare(b.play, options: .numeric) == .orderedAscending
            }
    }

    public static func playLabel(game: String, play: String) -> String {
        if let hex = hexPlayLabel[game]?[play] {
            return hex
        }
        let words = play.replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    public static func dailyShare(text: String, game: String, play: String, date: String, friendCode: String?) -> String {
        withLink(text, link: link(game: game, play: play, date: date, friendCode: friendCode))
    }

    public static func dailyPlay(_ puzzleId: String) -> DailyPlay? {
        if puzzleId.hasPrefix("daily2_") {
            let date = String(puzzleId.dropFirst("daily2_".count))
            return isDate(date) ? DailyPlay(date: date, play: daily2Play) : nil
        }
        guard puzzleId.hasPrefix("daily_") else {
            return nil
        }
        let rest = String(puzzleId.dropFirst("daily_".count))
        if let colon = rest.firstIndex(of: ":") {
            let play = String(rest[..<colon])
            let date = String(rest[rest.index(after: colon)...])
            guard isDate(date), play.split(separator: "_").count >= 2, play.allSatisfy({ $0.isLowercase || $0 == "_" }) else {
                return nil
            }
            return DailyPlay(date: date, play: play)
        }
        let date = String(rest.prefix(10))
        guard isDate(date) else {
            return nil
        }
        let tail = rest.dropFirst(10)
        if tail.isEmpty {
            return DailyPlay(date: date, play: todayPlay)
        }
        guard tail.first == "_" else {
            return nil
        }
        let play = String(tail.dropFirst())
        guard !play.isEmpty, play.allSatisfy({ $0.isLetter || $0.isNumber }) else {
            return nil
        }
        return DailyPlay(date: date, play: play.lowercased())
    }

    public static func finishedDailies(game: String, saves: [[String: Any]]) -> [FinishedDaily] {
        let losses: [(id: String, at: Int64)] = saves.compactMap { save in
            guard save["status"] as? String == "lost",
                let id = text(save["puzzleId"]) ?? text(save["dealId"]) ?? text(save["wordId"]),
                let at = number(save["finishedAt"])
            else {
                return nil
            }
            return (id.lowercased(), at)
        }
        return saves.compactMap { save in
            guard let puzzleId = text(save["puzzleId"]) ?? text(save["dealId"]) ?? text(save["wordId"]),
                let finishedAt = number(save["finishedAt"]),
                let status = save["status"] as? String, doneStatuses.contains(status),
                let daily = dailyPlay(puzzleId)
            else {
                return nil
            }
            let started = number(save["startedAt"])
            guard let ms = number(save["elapsedMs"]) ?? started.map({ finishedAt - $0 }), ms >= 0 else {
                return nil
            }
            let guesses = (save["guesses"] as? [Any])?.count ?? codeBreakerGuesses(game: game, changes: save["changes"])
            let moves = number(save["moveCount"]).map { Int($0) } ?? guesses
            return FinishedDaily(
                game: game, puzzleId: puzzleId.lowercased(), date: daily.date, play: daily.play,
                score: Score(
                    ms: ms, moves: moves, hints: number(save["hints"]).map { Int($0) },
                    mistakes: number(save["mistakes"]).map { Int($0) },
                    retries: losses.filter { loss in
                        loss.id == puzzleId.lowercased() && loss.at < finishedAt && loss.at >= (started ?? loss.at)
                    }.count),
                finishedAt: finishedAt)
        }
    }

    public static func firstSolves(_ dailies: [FinishedDaily]) -> [FinishedDaily] {
        var first: [String: FinishedDaily] = [:]
        for daily in dailies {
            let key = "\(daily.game)/\(daily.puzzleId)"
            if let seen = first[key], seen.finishedAt <= daily.finishedAt {
                continue
            }
            first[key] = daily
        }
        return first.values.sorted { ($0.game, $0.puzzleId) < ($1.game, $1.puzzleId) }
    }

    public static func lastGameDaily(game: String, saves: [[String: Any]]) -> FinishedDaily? {
        guard let lastFinish = saves.compactMap({ number($0["finishedAt"]) }).max(),
            let daily = finishedDailies(game: game, saves: saves).max(by: { $0.finishedAt < $1.finishedAt }),
            daily.finishedAt == lastFinish
        else {
            return nil
        }
        return daily
    }

    public static func link(game: String, play: String, date: String, score: Score? = nil, friendCode: String? = nil) -> String {
        var params = ["d=\(date)"]
        if let score {
            params.append("t=\(score.ms)")
            if let moves = score.moves {
                params.append("m=\(moves)")
            }
        }
        if let friendCode {
            params.append("f=\(friendCode)")
        }
        return "\(linkUrl)\(route(game))/play/\(play)?\(params.joined(separator: "&"))"
    }

    public static func inviteLink(friendCode: String) -> String {
        "\(linkUrl)friends/\(friendCode)"
    }

    public static func compare(game: String, mine: Score, theirs: Score) -> Int64 {
        guard let gap = scoreGap(game: game, mine: mine, theirs: theirs) else {
            return mine.ms - theirs.ms
        }
        return Int64(gap.by)
    }

    public static func withLink(_ text: String, link: String) -> String {
        text.contains(shareLink) ? text.replacingOccurrences(of: shareLink, with: link) : "\(text)\n\(link)"
    }

    public static func isFriendCode(_ code: String) -> Bool {
        (4...16).contains(code.count) && code.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    private static func isHexPlay(game: String, play: String) -> Bool {
        hexPlayLabel[game]?[play] != nil || play.split(separator: "_").contains("hex")
    }

    private static func playGroup(game: String, play: String) -> String {
        if hexPlayLabel[game]?[play] != nil {
            return ""
        }
        return play.split(separator: "_").map(String.init)
            .filter { !playOrder.contains($0) && !hexGroupWords.contains($0) }
            .joined(separator: "_")
    }

    private static func playRank(_ label: String) -> Int {
        let words = label.lowercased().split(separator: " ").map(String.init)
        return playOrder.firstIndex { words.contains($0) } ?? playOrder.count
    }

    private static func isDate(_ text: String) -> Bool {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        return parts.map(\.count) == [4, 2, 2] && parts.allSatisfy { $0.allSatisfy(\.isNumber) }
    }

    private static func text(_ value: Any?) -> String? {
        guard let string = value as? String, !string.isEmpty else {
            return nil
        }
        return string
    }

    private static func number(_ value: Any?) -> Int64? {
        if let value = value as? Int64 {
            return value
        }
        if let value = value as? Int {
            return Int64(value)
        }
        if let value = value as? Double {
            return Int64(value)
        }
        if let value = value as? NSNumber {
            return value.int64Value
        }
        return nil
    }
}
