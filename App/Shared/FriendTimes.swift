import PuzzlesCore
import PuzzlesSync

struct WinFriendRow: Identifiable {
    let rank: Int
    let name: String
    let score: String
    let behind: String?
    let isMe: Bool

    var id: Int {
        rank
    }
}

@MainActor
enum FriendTimes {
    private static let shown = 3

    static func lastDaily(group: String) -> FinishedDaily? {
        let sources = GameSyncSources.all.filter { group.uppercased().hasPrefix(enumName(fromJSON: $0.game)) }
        guard let source = sources.max(by: { $0.game.count < $1.game.count }) else {
            return nil
        }
        return Challenges.lastGameDaily(game: source.game, saves: source.changed(since: 0).map(\.data))
    }

    static func rows(group: String) async -> [WinFriendRow] {
        guard SyncCenter.shared.signedIn, let daily = lastDaily(group: group) else {
            return []
        }
        await SyncCenter.shared.friends.pushResults(sources: GameSyncSources.all)
        let times = await SyncCenter.shared.friends.times(game: daily.game, puzzleId: daily.puzzleId)
        return rows(game: daily.game, times: times)
    }

    static func rows(game: String, times: [FriendTime]) -> [WinFriendRow] {
        guard times.count > 1, let leader = times.first else {
            return []
        }
        return times.enumerated().compactMap { index, time in
            guard index < shown || time.isMe else {
                return nil
            }
            return WinFriendRow(
                rank: index + 1,
                name: time.isMe ? "You" : (time.name ?? "Friend"),
                score: scoreText(game: game, score: time.score),
                behind: index == 0 ? nil : "+" + formatDuration(max(0, time.score.ms - leader.score.ms)),
                isMe: time.isMe
            )
        }
    }

    static func scoreText(game: String, score: Score) -> String {
        if Challenges.movesFirst(game), let moves = score.moves {
            return "\(moves) · \(formatDuration(score.ms))"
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
