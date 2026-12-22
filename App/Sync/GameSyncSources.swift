import PuzzlesCore
import FiveLettersEngine
import Foundation
import PuzzlesSync
import SlideOutEngine
import SudokuEngine
import SwiftData
import WordWheelEngine

struct SyncFields {
    let json: [String: Any]

    func string(_ key: String) -> String? {
        json[key] as? String
    }

    func int(_ key: String) -> Int? {
        (json[key] as? NSNumber)?.intValue
    }

    func long(_ key: String) -> Int64? {
        (json[key] as? NSNumber)?.int64Value
    }

    func bool(_ key: String) -> Bool {
        json[key] as? Bool ?? false
    }

    func enumValue(_ key: String) -> String? {
        string(key).map(enumName(fromJSON:))
    }
}

func nullable(_ value: Int64?) -> Any {
    value.map { $0 as Any } ?? NSNull()
}

@MainActor
final class GameSyncSource<Record: SyncedRecord>: SyncSource {
    let game: String
    private let context: ModelContext
    private let bridge: SettingsBridge
    private let reload: @MainActor () -> Void
    private var pending: Batch?

    private struct Batch {
        var records: [Record]
        var byUUID: [String: Record]

        init(records: [Record]) {
            self.records = records
            byUUID = Dictionary(records.map { ($0.uuid.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        }

        mutating func add(_ record: Record) {
            records.append(record)
            byUUID[record.uuid.lowercased()] = record
        }

        mutating func remove(_ record: Record) {
            byUUID[record.uuid.lowercased()] = nil
        }
    }

    init(game: String, context: ModelContext, bridge: SettingsBridge, reload: @escaping @MainActor () -> Void = {}) {
        self.game = game
        self.context = context
        self.bridge = bridge
        self.reload = reload
    }

    private var all: [Record] {
        context.fetchOrEmpty(FetchDescriptor<Record>())
    }

    func changed(since: Int64) -> [SyncRow] {
        all.filter { $0.updatedAt > since && !isFixture(record: $0.syncJSON) }.map { record in
            SyncRow(id: record.uuid.lowercased(), data: record.syncJSON, updatedAt: record.updatedAt)
        }
    }

    func apply(_ row: SyncRow) {
        var batch = pending ?? Batch(records: all)
        pending = nil
        defer { pending = batch }
        if isFixture(record: row.data) {
            return
        }
        let local = batch.byUUID[row.id.lowercased()]
        if let local, local.updatedAt >= row.updatedAt {
            return
        }
        if row.deleted {
            if let local {
                context.delete(local)
                batch.remove(local)
            }
            return
        }
        guard let record = Record.fromSync(SyncFields(json: row.data), uuid: row.id, updatedAt: row.updatedAt, existing: batch.records)
        else {
            return
        }
        if let local {
            context.delete(local)
            batch.remove(local)
        }
        context.insert(record)
        batch.add(record)
    }

    func settings() -> SyncSettings {
        SettingsStamps.stampChanges()
        return SyncSettings(data: bridge.read(), updatedAt: SettingsStamps.updatedAt(game))
    }

    func applySettings(_ settings: SyncSettings) {
        let center = SyncCenter.shared
        center.applyingRemote = true
        defer { center.applyingRemote = false }
        bridge.write(settings.data)
        SettingsStamps.stamp(game, at: settings.updatedAt)
        SettingsStamps.remember(bridge)
    }

    func pulled() {
        if pending != nil {
            pending = nil
            let center = SyncCenter.shared
            center.applyingRemote = true
            defer { center.applyingRemote = false }
            context.saveOrReport()
        }
        reload()
    }
}

@MainActor
enum GameSyncSources {
    private static func flags(_ pairs: [(String, String, Bool)]) -> [SettingField] {
        pairs.map { SettingField.bool($0.0, $0.1, $0.2) }
    }

    private static func prefixed(_ prefix: String, _ names: [(String, String, Bool)]) -> [SettingField] {
        names.map { SettingField.bool($0.0, prefix + $0.1, $0.2) }
    }

    static let bridges: [SettingsBridge] = [
        sudokuBridge,
        SettingsBridge(
            game: "solitaire",
            fields: prefixed(
                "solitaire_",
                [
                    ("reverse", "reverse", false), ("oneTapMove", "one_tap_move", true), ("winnableOnly", "winnable_only", true),
                    ("warnUnwinnable", "warn_unwinnable", false), ("showTimer", "show_timer", true),
                    ("showMoveCount", "show_move_count", true), ("showHints", "show_hints", false),
                    ("showTutorial", "show_tutorial", true), ("allowReveal", "allow_reveal", false),
                ]) + [.upper("drawMode", "solitaire_draw_mode", "DRAW_ONE"), .hintFill("solitaire_hint_fill")]
        ),
        SettingsBridge(
            game: "codeBreaker",
            fields: prefixed(
                "code_breaker_",
                [
                    ("showTimer", "show_timer", true), ("showColourNumbers", "show_colour_numbers", false),
                    ("colourFirst", "colour_first", false),
                    ("showHints", "show_hints", false), ("showTutorial", "show_tutorial", true), ("allowReveal", "allow_reveal", false),
                ])
        ),
        SettingsBridge(
            game: "mines",
            fields: prefixed(
                "mines_",
                [
                    ("showTimer", "show_timer", true), ("chordOpen", "chord_open", true), ("showHints", "show_hints", false),
                    ("showTutorial", "show_tutorial", true), ("allowReveal", "allow_reveal", false),
                    ("flagFromNumber", "flag_from_number", true), ("showFlagButton", "show_flag_button", true),
                    ("holdToFlag", "hold_to_flag", true), ("tapToFlag", "tap_to_flag", false), ("notes", "notes", false),
                    ("flagHighlight", "flag_highlight", true),
                ])
        ),
        SettingsBridge(
            game: "twoTone",
            fields: prefixed(
                "two_tone_",
                [
                    ("markBrokenRules", "mark_broken_rules", false), ("checkLastMove", "check_last_move", false),
                    ("showTimer", "show_timer", true),
                    ("showProgress", "show_progress", false), ("showHints", "show_hints", false),
                    ("showTutorial", "show_tutorial", true), ("allowReveal", "allow_reveal", false),
                ]) + [.upper("inputMode", "two_tone_input_mode", "TAP_TO_CYCLE")]
        ),
        SettingsBridge(
            game: "sightlines",
            fields: prefixed(
                "sightlines_",
                [
                    ("markBrokenRules", "mark_broken_rules", false), ("showTimer", "show_timer", true),
                    ("showProgress", "show_progress", false), ("showSeen", "show_seen_count", false),
                    ("showHints", "show_hints", false), ("showTutorial", "show_tutorial", true), ("allowReveal", "allow_reveal", false),
                ]) + [.upper("inputMode", "sightlines_input_mode", "TAP_TO_CYCLE")],
            extraWrite: { json in
                if json["showSeen"] == nil, let value = json["showSeenCount"] as? Bool {
                    UserDefaults.standard.set(value, forKey: SightlinesSettings.showSeenCount)
                }
            }
        ),
        SettingsBridge(
            game: "fiveLetters",
            fields: prefixed(
                "fiveLetters.",
                [
                    ("hardMode", "hard_mode", false), ("highContrast", "high_contrast", false), ("letterFirst", "letter_first", false),
                    ("showHints", "show_hints", false),
                    ("showTutorial", "show_tutorial", true), ("allowReveal", "allow_reveal", false),
                ])
        ),
        SettingsBridge(
            game: "kakuro",
            fields: prefixed(
                "kakuro_",
                [
                    ("showMistakeCount", "show_mistake_count", false), ("autoRemoveNotes", "auto_remove_notes", false),
                    ("highlightRuns", "highlight_runs", false), ("showTimer", "show_timer", true),
                    ("showCombinations", "show_combinations", false), ("greyUsedDigits", "grey_used_digits", false),
                    ("showHints", "show_hints", false), ("showTutorial", "show_tutorial", true), ("allowReveal", "allow_reveal", false),
                ]) + [
                    .camel("inputMode", "kakuro_input_mode", "cellFirst"), .camel("mistakeCheck", "kakuro_mistake_check", "off"),
                    .hintFill("kakuro_hint_fill"),
                    .camel("combinationOrder", KakuroKeys.combinationOrder, "increasing"),
                ]
        ),
        SettingsBridge(
            game: "slideOut",
            fields: prefixed(
                "slideout_",
                [
                    ("showTimer", "show_timer", true), ("showPar", "show_par", true), ("showHints", "show_hints", false),
                    ("showTutorial", "show_tutorial", true), ("allowReveal", "allow_reveal", false),
                ])
        ),
        SettingsBridge(
            game: "chess",
            fields: prefixed(
                "chess_",
                [
                    ("showTimer", "show_timer", true), ("showCoordinates", "show_coordinates", true),
                    ("showHints", "show_hints", false), ("showTutorial", "show_tutorial", true),
                    ("allowReveal", "allow_reveal", false),
                ])
        ),
        SettingsBridge(
            game: "wordWheel",
            fields: prefixed(
                "word_wheel_",
                [
                    ("showTimer", "show_timer", true), ("showBonusCount", "show_bonus_count", true), ("showHints", "show_hints", false),
                    ("showTutorial", "show_tutorial", true), ("allowReveal", "allow_reveal", false),
                ])
        ),
        SettingsBridge(
            game: "crossword",
            fields: CrosswordToggle.allCases.map { SettingField.bool($0.jsonName, $0.key, $0.defaultValue) } + [
                .hintFill(CrosswordKeys.hintFill)
            ]
        ),
    ]

    private static var sudokuBridge: SettingsBridge {
        let assists: [SettingToggle] = [.showHints, .showTutorial, .allowReveal]
        func group(_ mode: GameMode) -> [SettingField] {
            let toggles = SettingToggle.allCases.filter { !assists.contains($0) }.map { toggle in
                SettingField.bool(jsonName(fromEnum: toggle.rawValue), toggle.key(mode), toggle.defaultFor(mode))
            }
            let shared = assists.map { SettingField.bool(jsonName(fromEnum: $0.rawValue), $0.key(mode), $0.defaultFor(mode)) }
            return toggles + shared + [
                .upper("hintStyle", SettingKeys.hintStyle(mode), HintStyle.point.rawValue),
                .upper("mistakeCheck", SettingKeys.mistakes(mode), ModeSettings.defaultMistakeCheck.rawValue),
                .upper("sameNumberStyle", SettingKeys.sameNumber(mode), ModeSettings.defaultHighlightStyle.rawValue),
                .upper("notesStyle", SettingKeys.notes(mode), ModeSettings.defaultHighlightStyle.rawValue),
                .upper("digitCounts", SettingKeys.digitCounts(mode), ModeSettings.defaultDigitCounts.rawValue),
                .camel("combinationOrder", SettingKeys.combinationOrder(mode), CombinationOrder.increasing.rawValue),
            ]
        }
        let top: [SettingField] =
            assists.map { .bool(jsonName(fromEnum: $0.rawValue), $0.key(.classic), $0.defaultFor(.classic)) } + [
                .upper("inputMode", SettingKeys.inputMode, InputMode.cellFirst.rawValue),
                .upper("hintStyle", SettingKeys.hintStyle(.classic), HintStyle.point.rawValue),
            ]
        return SettingsBridge(
            game: "sudoku",
            fields: top,
            nested: [("classic", group(.classic)), ("killer", group(.killer))],
            extraRead: { json in
                let context = SudokuStore.shared.context
                let bests = context.fetchOrEmpty(FetchDescriptor<SudokuPastBestRecord>())
                json["pastBests"] = bests.map { best -> [String: Any] in
                    [
                        "mode": jsonName(fromEnum: best.mode), "difficulty": jsonName(fromEnum: best.difficulty),
                        "bestMs": best.bestMs,
                    ]
                }
            },
            extraWrite: { json in
                for mode in GameMode.square {
                    let inner = json[mode == .classic ? "classic" : "killer"] as? [String: Any] ?? [:]
                    for assist in assists {
                        let name = jsonName(fromEnum: assist.rawValue)
                        if inner[name] == nil, let value = json[name] as? Bool {
                            UserDefaults.standard.set(value, forKey: assist.key(mode))
                        }
                    }
                    if inner["hintStyle"] == nil, let value = json["hintStyle"] as? String {
                        UserDefaults.standard.set(enumName(fromJSON: value), forKey: SettingKeys.hintStyle(mode))
                    }
                }
                guard let incoming = json["pastBests"] as? [[String: Any]] else {
                    return
                }
                let context = SudokuStore.shared.context
                let existing = context.fetchOrEmpty(FetchDescriptor<SudokuPastBestRecord>())
                for item in incoming {
                    let fields = SyncFields(json: item)
                    guard let mode = fields.enumValue("mode"), let difficulty = fields.enumValue("difficulty"),
                        let bestMs = fields.long("bestMs")
                    else {
                        continue
                    }
                    if let match = existing.first(where: { $0.mode == mode && $0.difficulty == difficulty }) {
                        match.bestMs = bestMs
                    } else {
                        context.insert(SudokuPastBestRecord(mode: mode, difficulty: difficulty, bestMs: bestMs))
                    }
                }
                context.saveOrReport()
            }
        )
    }

    static func bridge(_ game: String) -> SettingsBridge {
        bridges.first { $0.game == game } ?? SettingsBridge(game: game)
    }

    static let all: [any SyncSource] = Games.all.map { $0.syncSource }
}
