import PuzzlesSync
import Foundation
import Observation
import PuzzlesCore
import SwiftData
import CodeBreakerEngine

@Model
final class CodeBreakerGameRecord {
    @Attribute(.unique) var uuid: String
    var id: Int64
    var updatedAt: Int64
    var puzzleId: String
    var size: Int
    var puzzle: String
    var changes: String
    var elapsedMs: Int64
    var hints: Int
    var status: String
    var startedAt: Int64
    var finishedAt: Int64?

    init?(sync fields: SyncFields, id: Int64, uuid: String, updatedAt: Int64) {
        guard let puzzleId = fields.string("puzzleId"), let size = fields.int("size"), let puzzle = fields.string("puzzle"),
            let changes = fields.string("changes"), let elapsedMs = fields.long("elapsedMs"),
            let status = fields.enumValue("status"), let startedAt = fields.long("startedAt")
        else {
            return nil
        }
        self.id = id
        self.uuid = uuid
        self.updatedAt = updatedAt
        self.puzzleId = puzzleId
        self.size = size
        self.puzzle = puzzle
        self.changes = changes
        self.elapsedMs = elapsedMs
        hints = fields.int("hints") ?? 0
        self.status = status
        self.startedAt = startedAt
        finishedAt = fields.long("finishedAt")
    }

    var syncJSON: [String: Any] {
        [
            "id": uuid, "puzzleId": puzzleId, "size": size, "puzzle": puzzle, "changes": changes, "hints": hints,
            "mistakes": 0, "elapsedMs": elapsedMs, "status": jsonName(fromEnum: status), "startedAt": startedAt,
            "finishedAt": nullable(finishedAt),
        ]
    }

    init(id: Int64, ref: PuzzleRef, now: Int64) {
        uuid = UUID().uuidString.lowercased()
        self.id = id
        updatedAt = now
        puzzleId = ref.id
        size = ref.size
        puzzle = ref.puzzle.encode()
        changes = ""
        elapsedMs = 0
        hints = 0
        status = GameStatus.inProgress.rawValue
        startedAt = now
        finishedAt = nil
    }

    var gameStatus: GameStatus {
        GameStatus(rawValue: status) ?? .abandoned
    }

    var title: String {
        PuzzleRef.title(id: puzzleId, level: level)
    }

    var level: Level {
        Level.at(size)
    }

    var ref: PuzzleRef? {
        Puzzle.decode(puzzle).map { PuzzleRef(id: puzzleId, level: level, puzzle: $0) }
    }
}

@MainActor
@Observable
final class CodeBreakerStore {
    static let shared = CodeBreakerStore()

    let context: ModelContext
    private(set) var revision = 0

    private init() {
        let folder = URL.applicationSupportDirectory.appending(path: "CodeBreaker")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(url: folder.appending(path: "code_breaker.store"))
        do {
            let container = try ModelContainer(for: CodeBreakerGameRecord.self, configurations: configuration)
            context = ModelContext(container)
        } catch {
            preconditionFailure("The Code Breaker store could not be opened: \(error)")
        }
    }

    static func nowMs() -> Int64 {
        GameClock.nowMs()
    }

    var history: [CodeBreakerGameRecord] {
        _ = revision
        let order = [
            SortDescriptor(\CodeBreakerGameRecord.startedAt, order: .reverse), SortDescriptor(\CodeBreakerGameRecord.id, order: .reverse),
        ]
        return context.fetchOrEmpty(FetchDescriptor(sortBy: order))
    }

    var inProgress: [CodeBreakerGameRecord] {
        history.filter { $0.gameStatus == .inProgress }
    }

    var stats: [LevelStats] {
        let games = history.map { (size: $0.size, status: $0.gameStatus, elapsedMs: $0.elapsedMs) }
        return Level.allCases.map { LevelStats.of(level: $0, games: games) }
    }

    func dailySolved(date: CalendarDay) -> Set<Level> {
        let games = history
        return Set(
            Level.allCases.filter { level in
                let id = PuzzleRef.dailyId(date: date, level: level)
                return games.contains { $0.puzzleId == id && $0.gameStatus == .solved }
            })
    }

    func game(id: Int64) -> CodeBreakerGameRecord? {
        history.first { $0.id == id }
    }

    func start(_ makeRef: @escaping @Sendable () -> PuzzleRef) async -> Int64 {
        let ref = await Task.detached(operation: makeRef).value
        return insert(ref)
    }

    func openDaily(date: CalendarDay, level: Level) async -> Int64 {
        let id = PuzzleRef.dailyId(date: date, level: level)
        if let existing = history.first(where: { $0.puzzleId == id }) {
            return existing.id
        }
        return await start { PuzzleRef.daily(date: date, level: level) }
    }

    func replay(_ record: CodeBreakerGameRecord) -> Int64? {
        record.ref.map(insert)
    }

    func lossesBefore(_ record: CodeBreakerGameRecord) -> Int {
        history.filter {
            $0.puzzleId == record.puzzleId && $0.id != record.id && $0.gameStatus == .lost
                && ($0.finishedAt ?? 0) >= record.startedAt
        }.count
    }

    func retry(_ record: CodeBreakerGameRecord, changes: String, elapsedMs: Int64) -> Int64? {
        guard let ref = record.ref else {
            return nil
        }
        let id = insert(ref)
        if let game = game(id: id) {
            game.changes = changes
            game.hints = record.hints
            game.elapsedMs = elapsedMs
            game.startedAt = record.startedAt
            commit()
        }
        return id
    }

    func restart(_ record: CodeBreakerGameRecord) {
        record.startedAt = Self.nowMs()
    }

    func save(_ record: CodeBreakerGameRecord, changes: String, hints: Int, elapsedMs: Int64) {
        record.changes = changes
        record.hints = hints
        record.elapsedMs = elapsedMs
        record.updatedAt = Self.nowMs()
        commit()
    }

    func finish(_ record: CodeBreakerGameRecord, status: GameStatus) {
        let now = Self.nowMs()
        record.status = status.rawValue
        record.finishedAt = now
        record.updatedAt = now
        commit()
        trimSteps()
    }

    func isNewBest(_ record: CodeBreakerGameRecord) -> Bool {
        let previous = history.filter { $0.gameStatus == .solved && $0.size == record.size && $0.id != record.id }.map(\.elapsedMs).min()
        guard let previous else {
            return true
        }
        return record.elapsedMs < previous
    }

    private func insert(_ ref: PuzzleRef) -> Int64 {
        let games = history
        let now = Self.nowMs()
        for game in games where game.gameStatus == .inProgress && PuzzleRef.slot(id: game.puzzleId, size: game.size) == ref.slot {
            game.status = GameStatus.abandoned.rawValue
            game.updatedAt = now
        }
        let id = (games.map(\.id).max() ?? 0) + 1
        context.insert(CodeBreakerGameRecord(id: id, ref: ref, now: now))
        commit()
        return id
    }

    private func trimSteps() {
        let trimmer = StepTrimmer(modelContainer: context.container)
        Task.detached {
            await trimmer.trim(
                CodeBreakerGameRecord.self,
                group: { "\($0.size)_\($0.puzzleId.hasPrefix("daily_"))" },
                isInProgress: { $0.status == GameStatus.inProgress.rawValue },
                endedAt: { $0.finishedAt ?? $0.startedAt },
                id: { Int64($0.id) },
                hasSteps: { !$0.changes.isEmpty },
                strip: { record, now in
                    record.changes = ""
                    record.updatedAt = now
                }
            )
        }
    }

    private func commit() {
        context.saveOrReport()
        revision += 1
    }
}

extension CodeBreakerGameRecord: SyncedRecord {
    static func fromSync(_ fields: SyncFields, uuid: String, updatedAt: Int64, existing: [CodeBreakerGameRecord]) -> CodeBreakerGameRecord?
    {
        CodeBreakerGameRecord(sync: fields, id: (existing.map(\.id).max() ?? 0) + 1, uuid: uuid, updatedAt: updatedAt)
    }
}
