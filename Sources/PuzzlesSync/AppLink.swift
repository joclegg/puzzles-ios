import Foundation

public struct LinkChallenge: Codable, Equatable, Sendable {
    public let route: String
    public let play: String
    public let date: String
    public let score: Score?

    public init(route: String, play: String, date: String, score: Score?) {
        self.route = route
        self.play = play
        self.date = date
        self.score = score
    }
}

public enum AppLink: Equatable, Sendable {
    case invite(code: String)
    case puzzle(LinkChallenge, friendCode: String?)

    public static let scheme = "com.joclegg.puzzles"
    public static let host = "open"
    public static let webHost = "puzzles.joclegg.dev"
    public static let webPath = "open"

    public static func parse(_ url: URL) -> AppLink? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }
        var segments = components.path.split(separator: "/").map(String.init)
        if url.scheme == "https", url.host == webHost, segments.first == webPath {
            segments.removeFirst()
        } else if url.scheme != scheme || url.host != host {
            return nil
        }
        var query: [String: String] = [:]
        for item in components.queryItems ?? [] {
            if let value = item.value, query[item.name] == nil {
                query[item.name] = value
            }
        }
        return parse(segments: segments, query: query)
    }

    public static func parse(segments: [String], query: [String: String]) -> AppLink? {
        if segments.count == 2, segments[0] == "friends", Challenges.isFriendCode(segments[1]) {
            return .invite(code: segments[1].uppercased())
        }
        guard segments.count == 3, segments[1] == "play", let date = query["d"], date.count == 10 else {
            return nil
        }
        let score = query["t"].flatMap(Int64.init).map { Score(ms: $0, moves: query["m"].flatMap(Int.init)) }
        let friendCode = query["f"].flatMap { Challenges.isFriendCode($0) ? $0.uppercased() : nil }
        return .puzzle(LinkChallenge(route: segments[0], play: segments[2], date: date, score: score), friendCode: friendCode)
    }
}
