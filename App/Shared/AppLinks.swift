import Foundation
import PuzzlesCore
import PuzzlesSync

@MainActor
enum AppLinks {
    private static let challengeKey = "friends.challenge"

    static func handle(_ url: URL) -> Bool {
        guard let link = AppLink.parse(url) else {
            return false
        }
        switch link {
        case .invite(let code):
            Task { _ = await SyncCenter.shared.friends.addFriend(code: code) }
            DailyRouter.shared.openFriends()
        case .puzzle(let challenge, let friendCode):
            if let friendCode {
                Task { _ = await SyncCenter.shared.friends.addFriend(code: friendCode) }
            }
            if challenge.score != nil, let data = try? JSONEncoder().encode(challenge) {
                UserDefaults.standard.set(data, forKey: challengeKey)
            }
            if let daily = daily(for: challenge) {
                DailyRouter.shared.open(daily)
            }
        }
        return true
    }

    static func challengeText(group: String) -> String? {
        guard let data = UserDefaults.standard.data(forKey: challengeKey),
            let challenge = try? JSONDecoder().decode(LinkChallenge.self, from: data),
            let theirs = challenge.score,
            let daily = FriendTimes.lastDaily(group: group),
            Challenges.route(daily.game) == challenge.route, daily.play == challenge.play, daily.date == challenge.date
        else {
            return nil
        }
        return "Time to beat: \(FriendTimes.scoreText(game: daily.game, score: theirs)) · "
            + comparison(game: daily.game, mine: daily.score, theirs: theirs)
    }

    private static func comparison(game: String, mine: Score, theirs: Score) -> String {
        let order = Challenges.compare(game: game, mine: mine, theirs: theirs)
        if order == 0 {
            return "It's a tie!"
        }
        let gap: String
        if Challenges.movesFirst(game), let mineMoves = mine.moves, let theirMoves = theirs.moves, mineMoves != theirMoves {
            let moves = abs(mineMoves - theirMoves)
            gap = "\(moves) \(moves == 1 ? "attempt" : "attempts")"
        } else {
            gap = formatDuration(abs(mine.ms - theirs.ms))
        }
        return order < 0 ? "You won by \(gap)" : "\(gap) behind"
    }

    private static func daily(for challenge: LinkChallenge) -> GameDaily? {
        guard let date = parseCalendarDay(challenge.date),
            let tab = SettingsTab.games.first(where: {
                Challenges.route(Games.definition(for: $0).syncSource.game) == challenge.route
            })
        else {
            return nil
        }
        let dailies = tab.dailies(on: date)
        if challenge.play == Challenges.todayPlay {
            return dailies.first
        }
        return dailies.first { $0.tag.hasSuffix("_\(challenge.play)") }
    }
}
