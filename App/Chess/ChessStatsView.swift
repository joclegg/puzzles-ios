import ChessEngine
import PuzzlesCore
import SwiftData
import SwiftUI

struct ChessStatsView: View {
    let onBack: () -> Void

    @Query private var games: [ChessGameRecord]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 0) {
                    ChessBackButton(action: onBack)
                    Text("Stats").font(.title)
                    Spacer()
                    ShareTextButton(text: recordsText, tag: "share_records", label: "Share records")
                }
                ChessPanel {
                    row("Level", "Solved", "First try", "Best", tag: nil).fontWeight(.semibold)
                    ForEach(LevelStats.of(games.map(\.finishedGame)), id: \.level) { stats in
                        row(
                            stats.level.label,
                            "\(stats.solved)/\(stats.played)",
                            "\(stats.firstTry)",
                            stats.bestMs.map(formatDuration) ?? "–",
                            tag: "level_\(stats.level.name.lowercased())"
                        )
                    }
                }
                Text("Solved out of played. First try means solved with no mistakes and no hints.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
        }
        .chessScreen()
    }

    private var recordsText: String {
        let solved = games.filter { $0.status == GameStatus.solved.rawValue }
        let lines = Level.allCases.compactMap { level -> String? in
            let atLevel = solved.filter { $0.level == level.name }
            guard let best = atLevel.map(\.elapsedMs).min() else {
                return nil
            }
            return recordLine(label: level.label, bestMs: best)
        }
        return recordsShareText(
            game: SettingsTab.chess.displayName, lines: lines,
            summary: solvedSummary(count: solved.count, streak: SettingsTab.chess.dailyStreak))
    }

    private func row(_ level: String, _ solved: String, _ firstTry: String, _ best: String, tag: String?) -> some View {
        HStack {
            Text(level).frame(maxWidth: .infinity, alignment: .leading)
            Text(solved)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(tag.map { "\($0)_solved" } ?? "")
            Text(firstTry)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(tag.map { "\($0)_best" } ?? "")
            Text(best).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ChessHistoryView: View {
    let onOpenGame: (Int64) -> Void
    let onBack: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Query(sort: [SortDescriptor(\ChessGameRecord.startedAt, order: .reverse), SortDescriptor(\.id, order: .reverse)])
    private var games: [ChessGameRecord]

    var body: some View {
        GameHistoryView(
            filters: Level.allCases,
            label: { String($0.label.prefix(1)) },
            games: { filter in games.filter { filter == nil || $0.level == filter?.name } },
            header: {
                HStack(spacing: 0) {
                    ChessBackButton(action: onBack)
                    Text("History").font(.title)
                }
            },
            chip: chip,
            empty: {
                HistoryEmptyState(accent: ChessColors.of(scheme).accent)
                Spacer(minLength: 0)
            },
            rows: { shown in
                ScrollView {
                    ChessPanel {
                        ForEach(shown) { game in
                            item(game)
                            Divider()
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        )
        .padding(16)
        .chessScreen()
    }

    private func chip(_ chip: HistoryFilterChip<Level>) -> some View {
        let accent = ChessColors.of(scheme).accent
        let selected = chip.isSelected
        return Button(action: chip.select) {
            Text(chip.label)
                .fontWeight(.medium)
                .foregroundStyle(selected ? Color(uiColor: .systemBackground) : Color.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(selected ? accent : Color.primary.opacity(0.05), in: Capsule())
                .overlay(Capsule().stroke(selected ? accent : Color.primary.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(chip.value.map { "filter_\($0.name.lowercased())" } ?? "")
    }

    private func item(_ game: ChessGameRecord) -> some View {
        HistoryItemButton {
            open(game)
        } label: {
            HistoryRowLabel(
                title: game.title,
                date: Date(timeIntervalSince1970: Double(game.startedAt) / 1000).formatted(dateStyle),
                elapsedMs: game.elapsedMs,
                detail: "\(game.gameStatus.label) · \(mistakesText(game.mistakes))"
            )
        }
    }

    private var dateStyle: Date.FormatStyle {
        Date.FormatStyle()
            .day()
            .month(.abbreviated)
            .year()
            .hour(.twoDigits(amPM: .omitted))
            .minute()
    }

    private func open(_ game: ChessGameRecord) {
        if game.gameStatus == .inProgress {
            onOpenGame(game.id)
        } else if let ref = game.ref {
            onOpenGame(ChessStore.start(ref))
        }
    }
}
