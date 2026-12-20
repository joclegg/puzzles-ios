import Foundation

public struct FriendTime: Equatable, Sendable {
    public let userId: String
    public let name: String?
    public let score: Score
    public let isMe: Bool

    public init(userId: String, name: String?, score: Score, isMe: Bool) {
        self.userId = userId
        self.name = name
        self.score = score
        self.isMe = isMe
    }
}

public struct FriendProfile: Equatable, Sendable {
    public let name: String
    public let friendCode: String
}

public struct Friend: Equatable, Sendable, Identifiable {
    public let userId: String
    public let name: String

    public var id: String {
        userId
    }
}

@MainActor
public protocol FriendsStoring: AnyObject {
    var pendingFriendCode: String? { get set }
    var myFriendCode: String? { get set }
    var friendCount: Int { get set }
    var uploadedResults: Set<String> { get set }
    var filledResults: Set<String> { get set }
}

@MainActor
public final class Friends {
    private let auth: SupabaseAuth
    private let store: any FriendsStoring
    private let http: any Http

    public init(auth: SupabaseAuth, store: any FriendsStoring, http: any Http) {
        self.auth = auth
        self.store = store
        self.http = http
    }

    public var myFriendCode: String? {
        store.myFriendCode
    }

    public var friendCount: Int {
        store.friendCount
    }

    @discardableResult
    public func pushResults(sources: [any SyncSource]) async -> Bool {
        guard let token = await auth.accessToken() else {
            return false
        }
        let uploaded = store.uploadedResults
        let dailies = sources.flatMap { source in
            Challenges.finishedDailies(game: source.game, saves: source.changed(since: 0).map(\.data))
        }
        let solves = Challenges.firstSolves(dailies)
        let rows = solves.filter { !uploaded.contains("\($0.game)/\($0.puzzleId)") }
        if !rows.isEmpty {
            let body = resultsJson(rows)
            var headers = json(token)
            headers["Prefer"] = "resolution=ignore-duplicates"
            guard let data = jsonData(body),
                let response = try? await http.send(
                    method: "POST", url: "\(SupabaseConfig.url)/rest/v1/results?on_conflict=user_id,game,puzzle_id",
                    headers: headers, body: String(decoding: data, as: UTF8.self)),
                response.ok
            else {
                return false
            }
            store.uploadedResults = uploaded.union(rows.map { "\($0.game)/\($0.puzzleId)" })
        }
        let filled = store.filledResults
        let fills = solves.filter { !filled.contains("\($0.game)/\($0.puzzleId)") }
        if !fills.isEmpty {
            guard await rpc("fill_results", ["rows": resultsJson(fills)]) else {
                return false
            }
            store.filledResults = filled.union(fills.map { "\($0.game)/\($0.puzzleId)" })
        }
        return await addPendingFriend(token: token)
    }

    @discardableResult
    public func addFriend(code: String) async -> Bool {
        guard Challenges.isFriendCode(code) else {
            return false
        }
        store.pendingFriendCode = code.uppercased()
        guard let token = await auth.accessToken() else {
            return true
        }
        return await addPendingFriend(token: token)
    }

    public func profile() async -> FriendProfile? {
        guard let token = await auth.accessToken(), let me = await userId(token: token),
            let rows = await select("profiles?select=display_name,friend_code&user_id=eq.\(me)", token: token)
        else {
            return nil
        }
        let profile = rows.first.flatMap { row -> FriendProfile? in
            guard let name = row["display_name"] as? String, let code = row["friend_code"] as? String else {
                return nil
            }
            return FriendProfile(name: name, friendCode: code)
        }
        store.myFriendCode = profile?.friendCode
        return profile
    }

    public func saveName(_ name: String) async -> Bool {
        guard let token = await auth.accessToken(), let me = await userId(token: token),
            let existing = await select("profiles?select=user_id&user_id=eq.\(me)", token: token),
            let data = jsonData(["display_name": name.trimmingCharacters(in: .whitespaces)])
        else {
            return false
        }
        let body = String(decoding: data, as: UTF8.self)
        let response =
            existing.isEmpty
            ? try? await http.send(method: "POST", url: "\(SupabaseConfig.url)/rest/v1/profiles", headers: json(token), body: body)
            : try? await http.send(
                method: "PATCH", url: "\(SupabaseConfig.url)/rest/v1/profiles?user_id=eq.\(me)", headers: json(token), body: body)
        guard response?.ok == true else {
            return false
        }
        return await addPendingFriend(token: token)
    }

    public func friends() async -> [Friend] {
        guard let token = await auth.accessToken(),
            let links = await select("friendships?select=friend_id", token: token)
        else {
            return []
        }
        let ids = links.compactMap { $0["friend_id"] as? String }
        store.friendCount = ids.count
        guard !ids.isEmpty,
            let rows = await select("profiles?select=user_id,display_name&user_id=in.(\(ids.joined(separator: ",")))", token: token)
        else {
            return []
        }
        return
            rows
            .compactMap { row in
                guard let id = row["user_id"] as? String, let name = row["display_name"] as? String else {
                    return nil
                }
                return Friend(userId: id, name: name)
            }
            .sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    @discardableResult
    public func removeFriend(userId: String) async -> Bool {
        await rpc("remove_friend", ["friend": userId])
    }

    @discardableResult
    public func newFriendCode() async -> Bool {
        await rpc("new_friend_code", [:])
    }

    public func times(game: String, puzzleId: String) async -> [FriendTime] {
        guard let token = await auth.accessToken(), let me = await userId(token: token) else {
            return []
        }
        let id = puzzleId.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? puzzleId
        guard
            let rows = await select(
                "results?select=user_id,time_ms,moves,hints,mistakes,retries&game=eq.\(game)&puzzle_id=eq.\(id)", token: token)
        else {
            return []
        }
        let ids = rows.compactMap { $0["user_id"] as? String }
        let profiles =
            ids.isEmpty
            ? []
            : await select("profiles?select=user_id,display_name&user_id=in.(\(ids.joined(separator: ",")))", token: token) ?? []
        var names: [String: String] = [:]
        for row in profiles {
            if let id = row["user_id"] as? String, let name = row["display_name"] as? String {
                names[id] = name
            }
        }
        return
            rows
            .compactMap { row -> FriendTime? in
                guard let user = row["user_id"] as? String, let ms = (row["time_ms"] as? NSNumber)?.int64Value else {
                    return nil
                }
                return FriendTime(userId: user, name: names[user], score: score(row, ms: ms), isMe: user == me)
            }
            .sorted { Challenges.compare(game: game, mine: $0.score, theirs: $1.score) < 0 }
    }

    public func waiting(times: [FriendTime]) async -> [String] {
        let played = Set(times.map(\.userId))
        return await friends().filter { !played.contains($0.userId) }.map(\.name)
    }

    public func board(game: String, date: String) async -> [(puzzleId: String, time: FriendTime)] {
        guard let token = await auth.accessToken(), let me = await userId(token: token),
            let rows = await select(
                "results?select=user_id,puzzle_id,time_ms,moves,hints,mistakes,retries&game=eq.\(game)&puzzle_id=like.daily*\(date)*",
                token: token)
        else {
            return []
        }
        var names: [String: String] = [:]
        for row in await select("profiles?select=user_id,display_name", token: token) ?? [] {
            if let id = row["user_id"] as? String, let name = row["display_name"] as? String {
                names[id] = name
            }
        }
        return rows.compactMap { row -> (puzzleId: String, time: FriendTime)? in
            guard let user = row["user_id"] as? String, let puzzleId = row["puzzle_id"] as? String,
                let ms = (row["time_ms"] as? NSNumber)?.int64Value
            else {
                return nil
            }
            return (puzzleId, FriendTime(userId: user, name: names[user], score: score(row, ms: ms), isMe: user == me))
        }
    }

    private func addPendingFriend(token: String) async -> Bool {
        guard let code = store.pendingFriendCode else {
            return true
        }
        guard let data = jsonData(["code": code]),
            let response = try? await http.send(
                method: "POST", url: "\(SupabaseConfig.url)/rest/v1/rpc/add_friend", headers: json(token),
                body: String(decoding: data, as: UTF8.self)),
            response.ok
        else {
            return false
        }
        store.pendingFriendCode = nil
        return true
    }

    private func resultsJson(_ dailies: [FinishedDaily]) -> [[String: Any]] {
        dailies.map { daily in
            [
                "game": daily.game, "puzzle_id": daily.puzzleId, "time_ms": max(1, daily.score.ms),
                "moves": daily.score.moves.map { $0 as Any } ?? NSNull(),
                "hints": daily.score.hints.map { $0 as Any } ?? NSNull(),
                "mistakes": daily.score.mistakes.map { $0 as Any } ?? NSNull(),
                "retries": daily.score.retries.map { $0 as Any } ?? NSNull(),
            ]
        }
    }

    private func score(_ row: [String: Any], ms: Int64) -> Score {
        Score(
            ms: ms, moves: (row["moves"] as? NSNumber)?.intValue, hints: (row["hints"] as? NSNumber)?.intValue,
            mistakes: (row["mistakes"] as? NSNumber)?.intValue, retries: (row["retries"] as? NSNumber)?.intValue)
    }

    private func jsonData(_ object: Any) -> Data? {
        guard JSONSerialization.isValidJSONObject(object) else {
            return nil
        }
        return try? JSONSerialization.data(withJSONObject: object)
    }

    private func rpc(_ name: String, _ body: [String: Any]) async -> Bool {
        guard let token = await auth.accessToken(), let data = jsonData(body),
            let response = try? await http.send(
                method: "POST", url: "\(SupabaseConfig.url)/rest/v1/rpc/\(name)", headers: json(token),
                body: String(decoding: data, as: UTF8.self))
        else {
            return false
        }
        return response.ok
    }

    private func select(_ path: String, token: String) async -> [[String: Any]]? {
        guard
            let response = try? await http.send(
                method: "GET", url: "\(SupabaseConfig.url)/rest/v1/\(path)", headers: headers(token), body: nil),
            response.ok
        else {
            return nil
        }
        return (try? JSONSerialization.jsonObject(with: Data(response.body.utf8))) as? [[String: Any]]
    }

    private func userId(token: String) async -> String? {
        guard
            let response = try? await http.send(
                method: "GET", url: "\(SupabaseConfig.url)/auth/v1/user", headers: headers(token), body: nil),
            response.ok,
            let user = (try? JSONSerialization.jsonObject(with: Data(response.body.utf8))) as? [String: Any]
        else {
            return nil
        }
        return user["id"] as? String
    }

    private func headers(_ token: String) -> [String: String] {
        ["apikey": SupabaseConfig.key, "Authorization": "Bearer \(token)"]
    }

    private func json(_ token: String) -> [String: String] {
        var all = headers(token)
        all["Content-Type"] = "application/json"
        return all
    }
}
