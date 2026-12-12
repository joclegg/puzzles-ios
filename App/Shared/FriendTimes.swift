import PuzzlesCore
import PuzzlesSync

struct WinFriendRow: Identifiable {
    let rank: Int
    let name: String
    let score: String
    let behind: String?
    let isMe: Bool
    let details: String

    var id: Int {
        rank
    }
}

struct WinFriends {
    var rows: [WinFriendRow] = []
    var waiting: [String] = []
    var board: BoardStart?
}

struct BoardStart: Identifiable, Equatable {
    let game: String
    let date: String
    let play: String

    var id: String {
        "\(game)/\(date)/\(play)"
    }
}

@MainActor
enum FriendTimes {

    static func lastDaily(group: String) -> FinishedDaily? {
        let sources = GameSyncSources.all.filter { group.uppercased().hasPrefix(enumName(fromJSON: $0.game)) }
        guard let source = sources.max(by: { $0.game.count < $1.game.count }) else {
            return nil
        }
        return Challenges.lastGameDaily(game: source.game, saves: source.changed(since: 0).map(\.data))
    }

    static func friends(group: String) async -> WinFriends {
        guard SyncCenter.shared.signedIn, let daily = lastDaily(group: group) else {
            return WinFriends()
        }
        await SyncCenter.shared.friends.pushResults(sources: GameSyncSources.all)
        let times = await SyncCenter.shared.friends.times(game: daily.game, puzzleId: daily.puzzleId)
        guard !times.isEmpty else {
            return WinFriends()
        }
        return WinFriends(
            rows: rows(game: daily.game, times: times),
            waiting: await SyncCenter.shared.friends.waiting(times: times),
            board: BoardStart(game: daily.game, date: daily.date, play: daily.play))
    }

    static func dailyShare(game: String, puzzleId: String) -> String? {
        guard let daily = Challenges.dailyPlay(puzzleId) else {
            return nil
        }
        return Challenges.dailyShare(
            text: "Can you beat me at this puzzle?", game: game, play: daily.play, date: daily.date,
            friendCode: SyncCenter.shared.friends.myFriendCode)
    }

    static func rows(game: String, times: [FriendTime]) -> [WinFriendRow] {
        guard let leader = times.first else {
            return []
        }
        return times.enumerated().map { index, time in
            WinFriendRow(
                rank: index + 1,
                name: time.isMe ? "You" : (time.name ?? "Friend"),
                score: scoreText(game: game, score: time.score),
                behind: index == 0 ? nil : "+" + formatDuration(max(0, time.score.ms - leader.score.ms)),
                isMe: time.isMe,
                details: Challenges.scoreDetails(game: game, score: time.score)
            )
        }
    }

    static func scoreText(game: String, score: Score) -> String {
        if Challenges.movesFirst(game), let moves = score.moves {
            return "\(Challenges.movesText(game: game, count: moves)) · \(formatDuration(score.ms))"
        }
        return formatDuration(score.ms)
    }

    static func share(_ text: String, group: String) -> String {
        guard let daily = lastDaily(group: group) else {
            return text
        }
        let link = Challenges.link(
            game: daily.game, play: daily.play, date: daily.date, score: daily.score, friendCode: SyncCenter.shared.friends.myFriendCode)
        return Challenges.withLink(text, link: link)
    }
}
