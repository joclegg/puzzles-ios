import PuzzlesCore
import SwiftUI
import CodeBreakerEngine

struct CodeBreakerStatsView: View {
    let store: CodeBreakerStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Stats").font(.largeTitle.bold())
                    Spacer()
                    ShareTextButton(
                        text: SettingsTab.codeBreaker.sizeRecordsText(
                            store.stats.map { (label: $0.level.label, solved: $0.solved, bestMs: $0.bestMs) }),
                        tag: "share_records", label: "Share records")
                }
                StatsTable(
                    header: ["Level", "Solved", "Best", "Average"],
                    rows: store.stats.map {
                        StatsRow.size(
                            $0.level.rawValue, label: $0.level.label, solved: $0.solved, played: $0.played, bestMs: $0.bestMs,
                            averageMs: $0.averageMs, tag: "level_\($0.level.id)")
                    }
                )
                .padding(16)
                .background(CodeBreakerColors.accent.opacity(0.08), in: .rect(cornerRadius: 16))
                Text("Solved out of played. Lost and abandoned games count as played. Daily games count under their level.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CodeBreakerHistoryView: View {
    let store: CodeBreakerStore
    let onOpen: (Int64) -> Void

    var body: some View {
        GameHistoryView(
            filters: Level.allCases.map(\.rawValue),
            label: { Level.at($0).label },
            games: { filter in store.history.filter { filter == nil || $0.size == filter } },
            header: {
                Text("History").font(.largeTitle.bold())
            },
            chip: chip,
            empty: {
                Text("No games yet.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .background(CodeBreakerColors.accent.opacity(0.08), in: .rect(cornerRadius: 16))
                Spacer()
            },
            rows: { games in
                ScrollView {
                    HistoryRows(games, id: \.uuid, row: item)
                        .padding(.horizontal, 16)
                }
                .background(CodeBreakerColors.accent.opacity(0.08), in: .rect(cornerRadius: 16))
            }
        )
        .padding(16)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func chip(_ chip: HistoryFilterChip<Int>) -> some View {
        let selected = chip.isSelected
        return Button(action: chip.select) {
            Text(chip.label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(selected ? Color.white : Color.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(selected ? CodeBreakerColors.accent : CodeBreakerColors.accent.opacity(0.1), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(chip.value.map { "filter_\($0)" } ?? "filter_all")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func item(_ game: CodeBreakerGameRecord) -> some View {
        let status = game.gameStatus
        return HistoryItemButton {
            if status == .inProgress {
                onOpen(game.id)
            } else if let id = store.replay(game) {
                onOpen(id)
            }
        } label: {
            HistoryRowLabel(
                title: game.title,
                date: Theme.historyDate(ms: game.startedAt),
                elapsedMs: game.elapsedMs,
                detail: game.hints > 0 ? "\(status.label) · \(game.hints) hints" : status.label,
                titleFont: .subheadline.weight(.semibold)
            )
        }
    }
}
