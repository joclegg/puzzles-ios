import Foundation

public struct Score: Equatable, Sendable {
    public let ms: Int64
    public let moves: Int?

    public init(ms: Int64, moves: Int?) {
        self.ms = ms
        self.moves = moves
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

public enum Challenges {
    public static let siteUrl = "https://joclegg.github.io/puzzles-web/"
    public static let todayPlay = "today"
    private static let shareLink = "joclegg.github.io/puzzles-web"
    private static let movesFirstGames: Set<String> = ["codeBreaker", "fiveLetters"]
    private static let doneStatuses: Set<String> = ["solved", "completed", "won"]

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

    public static func movesFirst(_ game: String) -> Bool {
        movesFirstGames.contains(game)
    }

    public static func dailyPlay(_ puzzleId: String) -> DailyPlay? {
        guard puzzleId.hasPrefix("daily_") else {
            return nil
        }
        let rest = String(puzzleId.dropFirst("daily_".count))
        if let colon = rest.firstIndex(of: ":") {
            let play = String(rest[..<colon])
            let date = String(rest[rest.index(after: colon)...])
            guard isDate(date), play.split(separator: "_").count == 2, play.allSatisfy({ $0.isLowercase || $0 == "_" }) else {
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
        saves.compactMap { save in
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
            let guesses = (save["guesses"] as? [Any])?.count
            let moves = number(save["moveCount"]).map { Int($0) } ?? guesses
            return FinishedDaily(
                game: game, puzzleId: puzzleId.lowercased(), date: daily.date, play: daily.play,
                score: Score(ms: ms, moves: moves), finishedAt: finishedAt)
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
        return "\(siteUrl)#/\(route(game))/play/\(play)?\(params.joined(separator: "&"))"
    }

    public static func inviteLink(friendCode: String) -> String {
        "\(siteUrl)#/friends/\(friendCode)"
    }

    public static func compare(game: String, mine: Score, theirs: Score) -> Int64 {
        if movesFirst(game), let mineMoves = mine.moves, let theirMoves = theirs.moves, mineMoves != theirMoves {
            return Int64(mineMoves - theirMoves)
        }
        return mine.ms - theirs.ms
    }

    public static func withLink(_ text: String, link: String) -> String {
        text.contains(shareLink) ? text.replacingOccurrences(of: shareLink, with: link) : "\(text)\n\(link)"
    }

    public static func isFriendCode(_ code: String) -> Bool {
        (4...16).contains(code.count) && code.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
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
