import ChessEngine
import Foundation
import PuzzlesCore
import PuzzlesSync
import SwiftData

@Model
final class ChessGameRecord {
    @Attribute(.unique) var id: Int64
    @Attribute(.unique) var uuid: String
    var updatedAt: Int64
    var puzzleId: String
    var level: String
    var puzzle: String
    var moves: String
    var moveCount: Int
    var elapsedMs: Int64
    var hints: Int
    var mistakes: Int
    var status: String
    var startedAt: Int64
    var finishedAt: Int64?

    init?(sync fields: SyncFields, id: Int64, uuid: String, updatedAt: Int64) {
        guard let puzzleId = fields.string("puzzleId"), let size = fields.int("size"), let level = Level(rawValue: size),
            let puzzle = fields.string("puzzle"), let moves = fields.string("changes"), let elapsedMs = fields.long("elapsedMs"),
            let status = fields.enumValue("status"), let startedAt = fields.long("startedAt")
        else {
            return nil
        }
        self.id = id
        self.uuid = uuid
        self.updatedAt = updatedAt
        self.puzzleId = puzzleId
        self.level = level.name
        self.puzzle = puzzle
        self.moves = moves
        moveCount = fields.int("moveCount") ?? MoveCodec.decode(moves).count
        self.elapsedMs = elapsedMs
        hints = fields.int("hints") ?? 0
        mistakes = fields.int("mistakes") ?? 0
        self.status = status
        self.startedAt = startedAt
        finishedAt = fields.long("finishedAt")
    }

    var syncJSON: [String: Any] {
        [
            "id": uuid, "puzzleId": puzzleId, "size": Level.allCases.first { $0.name == level }?.rawValue ?? 0, "puzzle": puzzle,
            "changes": moves, "moveCount": moveCount, "hints": hints, "mistakes": mistakes, "elapsedMs": elapsedMs,
            "status": jsonName(fromEnum: status),
            "startedAt": startedAt, "finishedAt": nullable(finishedAt),
        ]
    }

    init(id: Int64, ref: PuzzleRef, now: Int64) {
        self.id = id
        uuid = UUID().uuidString.lowercased()
        updatedAt = now
        puzzleId = ref.id
        level = ref.level.name
        puzzle = ref.puzzle.encode()
        moves = ""
        moveCount = 0
        elapsedMs = 0
        hints = 0
        mistakes = 0
        status = GameStatus.inProgress.rawValue
        startedAt = now
        finishedAt = nil
    }

    var ref: PuzzleRef? {
        (try? Puzzle.decode(puzzle)).map { PuzzleRef(id: puzzleId, level: Level.named(level), puzzle: $0) }
    }

    var gameStatus: GameStatus {
        GameStatus(rawValue: status) ?? .abandoned
    }

    var title: String {
        ref?.title ?? Level.named(level).label
    }

    var finishedGame: FinishedGame {
        FinishedGame(level: Level.named(level), status: gameStatus, hints: hints, mistakes: mistakes, elapsedMs: elapsedMs)
    }
}

@MainActor
enum ChessStore {
    static let container: ModelContainer = makeContainer()

    static var context: ModelContext {
        container.mainContext
    }

    private static func makeContainer() -> ModelContainer {
        let folder = URL.applicationSupportDirectory.appending(path: "chess")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let configuration = ModelConfiguration("chess", url: folder.appending(path: "chess.store"))
        if let container = try? ModelContainer(for: ChessGameRecord.self, configurations: configuration) {
            return container
        }
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            return try ModelContainer(for: ChessGameRecord.self, configurations: configuration)
        } catch {
            fatalError("Chess store: \(error)")
        }
    }

    static func nowMs() -> Int64 {
        GameClock.nowMs()
    }

    static func get(_ id: Int64) -> ChessGameRecord? {
        var descriptor = FetchDescriptor<ChessGameRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return context.fetchOrEmpty(descriptor).first
    }

    static func start(_ ref: PuzzleRef) -> Int64 {
        let now = nowMs()
        let inProgress = GameStatus.inProgress.rawValue
        let open = FetchDescriptor<ChessGameRecord>(predicate: #Predicate { $0.status == inProgress })
        for game in context.fetchOrEmpty(open) where game.ref?.slot == ref.slot {
            game.status = GameStatus.abandoned.rawValue
            game.updatedAt = now
        }
        var last = FetchDescriptor<ChessGameRecord>(sortBy: [SortDescriptor(\.id, order: .reverse)])
        last.fetchLimit = 1
        let id = (context.fetchOrEmpty(last).first?.id ?? 0) + 1
        context.insert(ChessGameRecord(id: id, ref: ref, now: now))
        context.saveOrReport()
        return id
    }

    static func save(id: Int64, moves: [String], elapsedMs: Int64, hints: Int, mistakes: Int) {
        guard let game = get(id), game.gameStatus == .inProgress else {
            return
        }
        write(game, moves: moves, elapsedMs: elapsedMs, hints: hints, mistakes: mistakes, status: .inProgress)
    }

    static func reveal(id: Int64, moves: [String], elapsedMs: Int64, hints: Int, mistakes: Int) {
        guard let game = get(id) else {
            return
        }
        write(game, moves: moves, elapsedMs: elapsedMs, hints: hints, mistakes: mistakes, status: .revealed)
        trimSteps()
    }

    static func solve(id: Int64, moves: [String], elapsedMs: Int64, hints: Int, mistakes: Int) -> Bool {
        guard let game = get(id) else {
            return false
        }
        write(game, moves: moves, elapsedMs: elapsedMs, hints: hints, mistakes: mistakes, status: .solved)
        trimSteps()
        let solved = GameStatus.solved.rawValue
        let level = game.level
        let others = FetchDescriptor<ChessGameRecord>(
            predicate: #Predicate { $0.status == solved && $0.level == level && $0.id != id }
        )
        let previous = (context.fetchOrEmpty(others)).map(\.elapsedMs).min()
        return isNewBest(elapsedMs: elapsedMs, previousBestMs: previous)
    }

    static func solvedGames() -> [ChessGameRecord] {
        let solved = GameStatus.solved.rawValue
        return context.fetchOrEmpty(FetchDescriptor<ChessGameRecord>(predicate: #Predicate { $0.status == solved }))
    }

    static func inProgress(puzzleId: String) -> Int64? {
        let status = GameStatus.inProgress.rawValue
        let open = FetchDescriptor<ChessGameRecord>(predicate: #Predicate { $0.status == status && $0.puzzleId == puzzleId })
        return context.fetchOrEmpty(open).first?.id
    }

    static func dailiesLeft(today: CalendarDay) -> [Level] {
        let solved = GameStatus.solved.rawValue
        let finished = FetchDescriptor<ChessGameRecord>(predicate: #Predicate { $0.status == solved })
        let ids = Set((context.fetchOrEmpty(finished)).map(\.puzzleId))
        return Level.allCases.filter { !ids.contains(PuzzleRef.dailyId(date: today, level: $0)) }
    }

    private static func trimSteps() {
        let trimmer = StepTrimmer(modelContainer: context.container)
        Task.detached {
            await trimmer.trim(
                ChessGameRecord.self,
                group: { "\($0.level)_\($0.puzzleId.hasPrefix("daily_"))" },
                isInProgress: { $0.status == GameStatus.inProgress.rawValue },
                endedAt: { $0.finishedAt ?? $0.startedAt },
                id: { Int64($0.id) },
                hasSteps: { !$0.moves.isEmpty },
                strip: { record, now in
                    record.moves = ""
                    record.updatedAt = now
                }
            )
        }
    }

    private static func write(
        _ game: ChessGameRecord,
        moves: [String],
        elapsedMs: Int64,
        hints: Int,
        mistakes: Int,
        status: GameStatus
    ) {
        let now = nowMs()
        game.moves = MoveCodec.encode(moves)
        game.moveCount = moves.count
        game.elapsedMs = elapsedMs
        game.hints = hints
        game.mistakes = mistakes
        game.status = status.rawValue
        game.updatedAt = now
        if status != .inProgress {
            game.finishedAt = now
        }
        context.saveOrReport()
    }
}

actor ChessBank {
    static let shared = ChessBank()

    private var loaded: [Level: [Puzzle]] = [:]

    func puzzles(_ level: Level) async throws -> [Puzzle] {
        if let puzzles = loaded[level] {
            return puzzles
        }
        let lines = try await BankStore.shared.lines("chess/\(level.name.lowercased()).txt")
        let puzzles = try lines.map(Puzzle.decode)
        loaded[level] = puzzles
        return puzzles
    }

    func random(_ level: Level) async throws -> PuzzleRef {
        PuzzleRef.random(puzzles: try await puzzles(level), level: level, seed: Int64.random(in: .min ... .max))
    }

    func daily(_ level: Level, date: CalendarDay) async throws -> PuzzleRef {
        PuzzleRef.daily(puzzles: try await puzzles(level), date: date, level: level)
    }
}

extension CalendarDay {
    var chessDayMonth: String {
        let parts = isoString.split(separator: "-").compactMap { Int($0) }
        return dayMonthLabel(month: parts[1], day: parts[2])
    }
}

extension ChessGameRecord: SyncedRecord {
    static func fromSync(_ fields: SyncFields, uuid: String, updatedAt: Int64, existing: [ChessGameRecord]) -> ChessGameRecord? {
        ChessGameRecord(sync: fields, id: (existing.map(\.id).max() ?? 0) + 1, uuid: uuid, updatedAt: updatedAt)
    }
}
