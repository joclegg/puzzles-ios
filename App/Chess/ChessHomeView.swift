import ChessEngine
import PuzzlesCore
import SwiftData
import SwiftUI

enum ChessRoute: Hashable {
    case game(Int64)
    case stats
    case history
    case settings
}

struct ChessHomeView: View {
    @AppStorage(AlternativeNames.key) private var alternativeNames = false
    var fixture: PuzzleRef?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Query(sort: [SortDescriptor(\ChessGameRecord.startedAt, order: .reverse), SortDescriptor(\.id, order: .reverse)])
    private var games: [ChessGameRecord]
    @State private var route: ChessRoute?
    @State private var resumeChoice: ChessGameRecord?
    @State private var starting = false
    @State private var failed = false
    @State private var fixtureStarted = false

    private var colors: ChessColors { ChessColors.of(scheme) }

    private var inProgress: [ChessGameRecord] {
        games.filter { $0.gameStatus == .inProgress }
    }

    var body: some View {
        GameHomeScaffold(alignment: .leading, chrome: ChessScreenChrome()) {
            header
        } hero: {
            ChessHero(accent: colors.accent)
        } continueCard: {
            if let latest = inProgress.first {
                continueCard(latest)
            }
        } intro: {
        } today: {
            dailySection
        } newPuzzle: {
            levelSection
        } footer: {
        } dialog: {
            dialogs
        }
        .navigationDestination(item: $route) { route in
            destination(route).modelContainer(ChessStore.container)
        }
        .task {
            if let id = DailyRouter.shared.take(.chess).flatMap(Int64.init) {
                route = .game(id)
            }
            if let fixture, !fixtureStarted {
                fixtureStarted = true
                route = .game(ChessStore.start(fixture))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            ChessBackButton { dismiss() }
            Text(AlternativeNames.name(for: .chess, enabled: alternativeNames))
                .font(.largeTitle).lineLimit(1).minimumScaleFactor(0.5)
            Spacer()
            DailyCalendarButton(tab: .chess).id(games.count { $0.gameStatus == .solved })
            ChessIconButton(systemName: "chart.bar", label: "Stats", id: "stats") { route = .stats }
            ChessIconButton(systemName: "clock.arrow.circlepath", label: "History", id: "history") {
                route = .history
            }
            ChessIconButton(systemName: "gearshape", label: "Settings", id: "settings") { route = .settings }
        }
    }

    private func continueCard(_ game: ChessGameRecord) -> some View {
        Button {
            route = .game(game.id)
        } label: {
            HStack(spacing: 16) {
                PuzzleIcon.image("play.fill")
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .frame(width: 48, height: 48)
                    .background(colors.accent, in: Circle())
                VStack(alignment: .leading) {
                    Text("Continue").font(.headline)
                    Text("\(game.title) · \(formatDuration(game.elapsedMs))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                PuzzleIcon.image("chevron.right").foregroundStyle(.secondary)
            }
            .padding(16)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(colors.accent.opacity(0.5)))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("continue")
    }

    private var dailySection: some View {
        let today = CalendarDay.today
        let left = Set(ChessStore.dailiesLeft(today: today))
        return ChessSection(title: "Today", aside: today.chessDayMonth) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                ForEach(Level.allCases, id: \.self) { level in
                    dailyTile(level, done: !left.contains(level), today: today)
                }
            }
        }
    }

    private func dailyTile(_ level: Level, done: Bool, today: CalendarDay) -> some View {
        Button {
            openDaily(level, today: today)
        } label: {
            VStack(spacing: 4) {
                Text(level.label).font(.subheadline).fontWeight(.semibold).lineLimit(1)
                if done {
                    PuzzleIcon.image("checkmark.circle.fill").foregroundStyle(colors.accent)
                } else {
                    Text("Play").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(done ? colors.accent.opacity(0.16) : Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16).stroke(done ? colors.accent.opacity(0.5) : Color.primary.opacity(0.12))
            )
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("daily_\(level.name.lowercased())")
        .dailyShare(game: "chess", puzzleId: PuzzleRef.dailyId(date: today, level: level))
    }

    private var levelSection: some View {
        ChessSection(title: "New puzzle") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                ForEach(Array(Level.allCases.enumerated()), id: \.element) { rank, level in
                    levelTile(level, rank: rank)
                }
            }
        }
    }

    private func levelTile(_ level: Level, rank: Int) -> some View {
        let saved = inProgress.first { $0.ref?.isDaily == false && $0.level == level.name }
        return Button {
            if let saved {
                resumeChoice = saved
            } else {
                begin { try await ChessBank.shared.random(level) }
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(level.label).font(.headline)
                    HStack(spacing: 4) {
                        ForEach(0..<Level.allCases.count, id: \.self) { index in
                            Capsule()
                                .fill(index <= rank ? colors.accent : Color.primary.opacity(0.14))
                                .frame(width: 12, height: 6)
                        }
                    }
                    if let saved {
                        HStack(spacing: 6) {
                            Circle().fill(colors.accent).frame(width: 6, height: 6)
                            Text("In progress · \(formatDuration(saved.elapsedMs))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer(minLength: 0)
                PuzzleIcon.image("chevron.right").foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16).stroke(
                    saved == nil ? Color.primary.opacity(0.12) : colors.accent.opacity(0.5)
                )
            )
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("level_\(level.name.lowercased())")
    }

    @ViewBuilder
    private var dialogs: some View {
        if let saved = resumeChoice {
            ChessDialog(id: "resume_dialog", onDismiss: { resumeChoice = nil }) {
                Text(saved.title).font(.title2)
                Text("You have a puzzle in progress (\(formatDuration(saved.elapsedMs))).")
            } buttons: {
                Button("New puzzle") {
                    let level = Level.named(saved.level)
                    resumeChoice = nil
                    begin { try await ChessBank.shared.random(level) }
                }
                .accessibilityIdentifier("new_game")
                Button("Resume") {
                    resumeChoice = nil
                    route = .game(saved.id)
                }
                .accessibilityIdentifier("resume_game")
            }
        } else if failed {
            ChessDialog(id: "load_failed_dialog", onDismiss: { failed = false }) {
                Text("Couldn't load that puzzle.")
            } buttons: {
                Button("OK") { failed = false }
            }
        }
    }

    @ViewBuilder
    private func destination(_ target: ChessRoute) -> some View {
        switch target {
        case .game(let id):
            ChessGameView(gameId: id, onOpenGame: { route = .game($0) }, onHome: { route = nil })
        case .stats:
            ChessStatsView { route = nil }
        case .history:
            ChessHistoryView(onOpenGame: { route = .game($0) }, onBack: { route = nil })
        case .settings:
            SettingsHubView(initial: .chess) { route = nil }
        }
    }

    private func openDaily(_ level: Level, today: CalendarDay) {
        let id = PuzzleRef.dailyId(date: today, level: level)
        if let open = inProgress.first(where: { $0.puzzleId == id }) {
            route = .game(open.id)
        } else {
            begin { try await ChessBank.shared.daily(level, date: today) }
        }
    }

    private func begin(_ make: @escaping () async throws -> PuzzleRef) {
        guard !starting else {
            return
        }
        starting = true
        Task {
            defer { starting = false }
            do {
                route = .game(ChessStore.start(try await make()))
            } catch {
                failed = true
            }
        }
    }
}
