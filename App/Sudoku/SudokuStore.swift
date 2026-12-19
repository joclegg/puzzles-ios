import Foundation
import PuzzlesCore
import SudokuEngine
import SwiftData

@MainActor
@Observable
final class SudokuStore {
    static let shared = SudokuStore()

    private static let lowWatermark = 10
    private static let stockTarget = 30

    let context: ModelContext
    private var toppingUp = false
    private(set) var revision = 0

    private init() {
        let folder = URL.applicationSupportDirectory.appending(path: "sudoku")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema([SudokuGameRecord.self, SudokuPastBestRecord.self, SudokuGeneratedRecord.self])
        let configuration = ModelConfiguration(schema: schema, url: folder.appending(path: "sudoku.store"))
        do {
            let container = try ModelContainer(for: schema, configurations: configuration)
            context = ModelContext(container)
            context.autosaveEnabled = false
        } catch {
            fatalError("Could not open the Sudoku store: \(error)")
        }
    }

    private func records(_ predicate: Predicate<SudokuGameRecord>? = nil) -> [SudokuGameRecord] {
        _ = revision
        let descriptor = FetchDescriptor<SudokuGameRecord>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.startedAt, order: .reverse), SortDescriptor(\.id, order: .reverse)])
        return context.fetchOrEmpty(descriptor)
    }

    private func record(_ id: Int) -> SudokuGameRecord? {
        var descriptor = FetchDescriptor<SudokuGameRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return context.fetchOrEmpty(descriptor).first
    }

    private func trimSteps() {
        let trimmer = StepTrimmer(modelContainer: context.container)
        Task.detached {
            await trimmer.trim(
                SudokuGameRecord.self,
                group: { "\($0.custom)_\($0.mode)_\($0.difficulty ?? "")_\($0.puzzleId.hasPrefix("daily_"))" },
                isInProgress: { $0.status == GameStatus.inProgress.rawValue },
                endedAt: { $0.finishedAt ?? $0.startedAt },
                id: { Int64($0.id) },
                hasSteps: { !$0.undoHistory.isEmpty },
                strip: { record, now in
                    record.undoHistory = ""
                    record.updatedAt = now
                }
            )
        }
    }

    private func commit() {
        context.saveOrReport()
        revision += 1
    }

    var history: [SudokuSavedGame] {
        records().compactMap(\.saved)
    }

    var inProgress: [SudokuSavedGame] {
        let status = GameStatus.inProgress.rawValue
        return records(#Predicate { $0.status == status }).compactMap(\.saved)
    }

    var completedDailies: [(id: String, finishedAt: Int64?)] {
        let status = GameStatus.completed.rawValue
        let prefix = PuzzleRef.dailyPrefix
        return records(#Predicate { $0.status == status && $0.puzzleId.starts(with: prefix) })
            .map { ($0.puzzleId, $0.finishedAt) }
    }

    var dailyTimes: [String: Int64] {
        let status = GameStatus.completed.rawValue
        let prefix = PuzzleRef.dailyPrefix
        return records(#Predicate { $0.status == status && $0.puzzleId.starts(with: prefix) })
            .reduce(into: [:]) { times, record in
                times[record.puzzleId] = min(times[record.puzzleId] ?? record.elapsedMs, record.elapsedMs)
            }
    }

    var bests: [BestTime] {
        let finished = records().filter { $0.status == GameStatus.completed.rawValue && !$0.custom }
            .compactMap { record -> FinishedGame? in
                guard let mode = GameMode(rawValue: record.mode),
                    let difficulty = record.difficulty.flatMap(Difficulty.init(name:))
                else {
                    return nil
                }
                return FinishedGame(mode: mode, difficulty: difficulty, elapsedMs: record.elapsedMs)
            }
        return bestTimes(finished: finished, past: pastBests())
    }

    private func pastBests() -> [FinishedGame] {
        let rows = context.fetchOrEmpty(FetchDescriptor<SudokuPastBestRecord>())
        return rows.compactMap { row in
            guard let mode = GameMode(rawValue: row.mode), let difficulty = Difficulty(name: row.difficulty) else {
                return nil
            }
            return FinishedGame(mode: mode, difficulty: difficulty, elapsedMs: row.bestMs)
        }
    }

    func game(_ id: Int) -> SudokuSavedGame? {
        _ = revision
        return record(id)?.saved
    }

    func start(_ ref: PuzzleRef, mistakeCheck: MistakeCheck) -> SudokuSavedGame {
        let now = GameClock.nowMs()
        let status = GameStatus.inProgress.rawValue
        for record in records(#Predicate { $0.status == status }) where record.saved?.ref.slot == ref.slot {
            record.status = GameStatus.abandoned.rawValue
            record.updatedAt = now
        }
        var newest = FetchDescriptor<SudokuGameRecord>(sortBy: [SortDescriptor(\.id, order: .reverse)])
        newest.fetchLimit = 1
        let id = (context.fetchOrEmpty(newest).first?.id ?? 0) + 1
        let game = SudokuSavedGame(
            id: id, ref: ref, values: ref.puzzle.givens, notes: [Int](repeating: 0, count: ref.puzzle.givens.count),
            elapsedMs: 0, mistakes: 0, mistakeCheck: mistakeCheck, status: .inProgress, startedAt: now, finishedAt: nil)
        context.insert(SudokuGameRecord(id: id, game: game, now: now))
        commit()
        return game
    }

    func save(_ game: SudokuSavedGame, notify: Bool = true) {
        record(game.id)?.apply(game, now: GameClock.nowMs())
        if notify {
            commit()
        } else {
            context.saveOrReport()
        }
    }

    func reveal(_ game: SudokuSavedGame) {
        var finished = game
        finished.status = .revealed
        finished.finishedAt = GameClock.nowMs()
        save(finished)
        trimSteps()
    }

    func complete(_ game: SudokuSavedGame) -> Bool {
        var finished = game
        finished.status = .completed
        finished.finishedAt = GameClock.nowMs()
        save(finished)
        trimSteps()
        guard let difficulty = game.ref.difficulty, !game.ref.custom else {
            return false
        }
        let status = GameStatus.completed.rawValue
        let mode = game.ref.mode.rawValue
        let level: String? = difficulty.name
        let id = game.id
        let earlier = records(
            #Predicate {
                $0.status == status && !$0.custom && $0.mode == mode && $0.difficulty == level && $0.id != id
            }
        ).map(\.elapsedMs)
        let past = pastBests().filter { $0.mode == game.ref.mode && $0.difficulty == difficulty }.map(\.elapsedMs)
        guard let previous = (earlier + past).min() else {
            return true
        }
        return game.elapsedMs < previous
    }

    private func lines(_ mode: GameMode, _ difficulty: Difficulty) async throws -> [String] {
        if mode.isHex {
            return [String](repeating: mode.rawValue, count: HexGenerator.bankSize)
        }
        let name = BankPick.fileName(mode: mode, difficulty: difficulty)
        return try await BankStore.shared.lines("sudoku/\(name).txt", retain: true)
    }

    private static func puzzle(_ bank: [String], _ index: Int, _ difficulty: Difficulty) -> Puzzle? {
        if bank.first == GameMode.hex.rawValue {
            return HexGenerator.generate(seed: Int64(index), difficulty: difficulty)
        }
        if bank.first == GameMode.killerHex.rawValue {
            return HexGenerator.generateKiller(seed: Int64(index), difficulty: difficulty)
        }
        return try? PuzzleCodec.decode(bank[index])
    }

    private func linesOrEmpty(_ mode: GameMode, _ difficulty: Difficulty) async -> [String] {
        await attempt("Sudoku bank") { try await lines(mode, difficulty) } ?? []
    }

    func openDaily(mode: GameMode, difficulty: Difficulty, date: CalendarDay) async throws -> Int? {
        let id = DailyIds.of(mode: mode, difficulty: difficulty, date: date)
        if let existing = inProgress.first(where: { $0.ref.id == id }) {
            return existing.id
        }
        let bank = try await lines(mode, difficulty)
        guard !bank.isEmpty else {
            return nil
        }
        let index = BankPick.dailyIndex(mode: mode, difficulty: difficulty, date: date, size: bank.count)
        guard let puzzle = Self.puzzle(bank, index, difficulty) else {
            return nil
        }
        let ref = PuzzleRef(id: id, mode: mode, difficulty: difficulty, puzzle: puzzle)
        return start(ref, mistakeCheck: sudokuModeSettings(mode).mistakeCheck).id
    }

    func openLevel(mode: GameMode, difficulty: Difficulty) async -> Int? {
        let slot = PuzzleRef.levelSlot(mode: mode, difficulty: difficulty)
        if let existing = inProgress.first(where: { $0.ref.slot == slot }) {
            return existing.id
        }
        return await startNew(mode: mode, difficulty: difficulty)
    }

    func startNew(mode: GameMode, difficulty: Difficulty) async -> Int? {
        guard let ref = await nextPuzzle(mode: mode, difficulty: difficulty) else {
            return nil
        }
        let id = start(ref, mistakeCheck: sudokuModeSettings(mode).mistakeCheck).id
        if await stock(mode, difficulty) < Self.lowWatermark {
            topUp()
        }
        return id
    }

    private func nextPuzzle(mode: GameMode, difficulty: Difficulty) async -> PuzzleRef? {
        let bank = await linesOrEmpty(mode, difficulty)
        let unplayed = unplayedIndices(mode, difficulty, count: bank.count)
        if let index = unplayed.randomElement(), let puzzle = Self.puzzle(bank, index, difficulty) {
            let id = "\(BankPick.fileName(mode: mode, difficulty: difficulty)):\(index)"
            return PuzzleRef(id: id, mode: mode, difficulty: difficulty, puzzle: puzzle)
        }
        let rows = generated(mode, difficulty)
        if let row = rows.first(where: { !$0.used }), let puzzle = try? PuzzleCodec.decode(row.puzzle) {
            row.used = true
            commit()
            return PuzzleRef(id: generatedId(mode, difficulty, row.id), mode: mode, difficulty: difficulty, puzzle: puzzle)
        }
        guard let fresh = await Self.generate(mode: mode, difficulty: difficulty) else {
            return nil
        }
        let id = insertGenerated(mode, difficulty, fresh, used: true)
        return PuzzleRef(id: generatedId(mode, difficulty, id), mode: mode, difficulty: difficulty, puzzle: fresh)
    }

    private func unplayedIndices(_ mode: GameMode, _ difficulty: Difficulty, count: Int) -> [Int] {
        let modeName = mode.rawValue
        let prefix = "\(BankPick.fileName(mode: mode, difficulty: difficulty)):"
        var descriptor = FetchDescriptor<SudokuGameRecord>(
            predicate: #Predicate { $0.mode == modeName && $0.puzzleId.starts(with: prefix) })
        descriptor.propertiesToFetch = [\.puzzleId]
        let played = Set(context.fetchOrEmpty(descriptor).compactMap { Int($0.puzzleId.dropFirst(prefix.count)) })
        return (0..<count).filter { !played.contains($0) }
    }

    private func stock(_ mode: GameMode, _ difficulty: Difficulty) async -> Int {
        let bank = await linesOrEmpty(mode, difficulty)
        return unplayedIndices(mode, difficulty, count: bank.count).count
            + generated(mode, difficulty).count { !$0.used }
    }

    private func generated(_ mode: GameMode, _ difficulty: Difficulty) -> [SudokuGeneratedRecord] {
        let modeName = mode.rawValue
        let level = difficulty.name
        let descriptor = FetchDescriptor<SudokuGeneratedRecord>(
            predicate: #Predicate { $0.mode == modeName && $0.difficulty == level },
            sortBy: [SortDescriptor(\.id)])
        return context.fetchOrEmpty(descriptor)
    }

    @discardableResult
    private func insertGenerated(_ mode: GameMode, _ difficulty: Difficulty, _ puzzle: Puzzle, used: Bool) -> Int {
        let all = context.fetchOrEmpty(FetchDescriptor<SudokuGeneratedRecord>())
        let id = (all.map(\.id).max() ?? 0) + 1
        context.insert(
            SudokuGeneratedRecord(
                id: id, mode: mode.rawValue, difficulty: difficulty.name, puzzle: PuzzleCodec.encode(puzzle),
                createdAt: GameClock.nowMs(), used: used))
        commit()
        return id
    }

    private func generatedId(_ mode: GameMode, _ difficulty: Difficulty, _ id: Int) -> String {
        "generated_\(BankPick.fileName(mode: mode, difficulty: difficulty)):\(id)"
    }

    private func topUp() {
        if toppingUp {
            return
        }
        toppingUp = true
        Task {
            for mode in GameMode.square {
                for difficulty in mode.levels {
                    while await stock(mode, difficulty) < Self.stockTarget {
                        guard let fresh = await Self.generate(mode: mode, difficulty: difficulty) else {
                            break
                        }
                        insertGenerated(mode, difficulty, fresh, used: false)
                    }
                }
            }
            toppingUp = false
        }
    }

    private nonisolated static func generate(mode: GameMode, difficulty: Difficulty) async -> Puzzle? {
        await Task.detached(priority: .utility) {
            var random = XorWowRandom(seed: Int64.random(in: Int64.min...Int64.max))
            while !Task.isCancelled {
                let made =
                    mode.isKiller
                    ? Generator.killer(target: difficulty, random: &random)
                    : Generator.classic(target: difficulty, random: &random)
                if let made {
                    return made.puzzle
                }
            }
            return nil
        }.value
    }
}
