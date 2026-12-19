import PuzzlesCore
import SwiftUI
import MinesEngine

enum MinesRoute: Hashable {
    case game(Int64)
    case stats
    case history
    case settings
}

struct MinesHomeView: View {
    @AppStorage(AlternativeNames.key) private var alternativeNames = false
    var fixture: PuzzleRef?

    @State private var store = MinesStore.shared
    @State private var route: MinesRoute?
    @State private var starting = false
    @State private var fixtureOpened = false
    @State private var resumeChoice: MinesGameRecord?
    @AppStorage("mines.homeMode") private var mode = "Classic"

    private var levels: [Level] {
        mode == "Hex" ? Level.hexLevels : Level.square
    }

    var body: some View {
        let today = CalendarDay.today
        let inProgress = store.inProgress
        let solved = store.dailySolved(date: today)
        GameHomeScaffold(alignment: .leading, chrome: MinesHomeChrome()) {
            header
        } hero: {
            hero
        } continueCard: {
            if let latest = inProgress.first {
                continueCard(latest)
            }
        } intro: {
            HomeModePicker(modes: ["Classic", "Hex"], selection: $mode)
        } today: {
            section("Today", aside: dayMonthLabel(iso: today.isoString)) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 12) {
                    ForEach(levels, id: \.self) { level in
                        dailyTile(level, done: solved.contains(level), today: today)
                    }
                }
            }
        } newPuzzle: {
            section("New puzzle", aside: nil) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 12) {
                    ForEach(levels, id: \.self) { level in
                        levelTile(level, saved: inProgress.first { !PuzzleRef.isDaily(id: $0.puzzleId) && $0.size == level.rawValue })
                    }
                }
            }
        } footer: {
        } dialog: {
            if let saved = resumeChoice {
                resumeDialog(saved)
            }
        }
        .navigationDestination(item: $route) { destination in
            switch destination {
            case .game(let id):
                MinesGameView(gameId: id, onOpen: open, onHome: { route = nil }).id(id)
            case .stats:
                MinesStatsView(store: store)
            case .history:
                MinesHistoryView(store: store, onOpen: open)
            case .settings:
                SettingsHubView(initial: .mines)
            }
        }
        .task {
            if let id = DailyRouter.shared.take(.mines).flatMap(Int64.init) {
                open(id)
            }
            guard let fixture, !fixtureOpened else {
                return
            }
            fixtureOpened = true
            open(await store.start { fixture })
        }
    }

    private func open(_ id: Int64) {
        route = .game(id)
    }

    private func launch(_ work: @escaping @MainActor () async -> Int64) {
        guard !starting else {
            return
        }
        starting = true
        Task {
            open(await work())
            starting = false
        }
    }

    private func startNew(level: Level) {
        let seed = Int64.random(in: .min ... .max)
        launch { await store.start { PuzzleRef.random(seed: seed, level: level) } }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Text(AlternativeNames.homeName(for: .mines, enabled: alternativeNames, hex: mode == "Hex"))
                .font(.largeTitle).lineLimit(1).minimumScaleFactor(0.5)
            Spacer()
            DailyCalendarButton(tab: .mines)
            headerButton("chart.bar", "Stats", "stats") { route = .stats }
            headerButton("clock.arrow.circlepath", "History", "history") { route = .history }
            headerButton("gearshape", "Settings", "settings") { route = .settings }
        }
    }

    private func headerButton(_ icon: String, _ label: String, _ tag: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PuzzleIcon.image(icon).frame(width: 40, height: 40)
        }
        .tint(.primary)
        .accessibilityLabel(label)
        .accessibilityIdentifier(tag)
    }

    private var hero: some View {
        let tagline = AlternativeNames.minesText(
            "Clear the board without touching a mine, no guessing needed", enabled: alternativeNames)
        return GameHero(accent: MinesColors.accent, tagline: tagline) {
            MinesGameIcon().gameHeroBadge(background: Color(uiColor: .systemBackground))
        }
    }

    private func continueCard(_ game: MinesGameRecord) -> some View {
        Button {
            open(game.id)
        } label: {
            HStack(spacing: 16) {
                Circle()
                    .fill(MinesColors.accent)
                    .frame(width: 48, height: 48)
                    .overlay { PuzzleIcon.image("play.fill").foregroundStyle(.background) }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Continue").font(.headline)
                    Text("\(game.title) · \(formatDuration(game.elapsedMs))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                PuzzleIcon.image("chevron.right").foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
                    .overlay { RoundedRectangle(cornerRadius: 24).stroke(MinesColors.accent, lineWidth: 2) }
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("continue")
    }

    private func section<Content: View>(_ title: String, aside: String?, @ViewBuilder content: () -> Content) -> some View {
        HomeSection(title, aside: aside, style: .headline(spacing: 12), content: content)
    }

    private func tileBackground(highlighted: Bool) -> some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(Color(uiColor: .secondarySystemGroupedBackground))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(MinesColors.accent.opacity(highlighted ? 1 : 0.25), lineWidth: highlighted ? 2 : 1)
            }
    }

    private func dailyTile(_ level: Level, done: Bool, today: CalendarDay) -> some View {
        Button {
            launch { await store.openDaily(date: today, level: level) }
        } label: {
            VStack(spacing: 4) {
                Text(level.modeLabel).font(.subheadline.weight(.semibold)).lineLimit(1)
                if done {
                    PuzzleIcon.image("checkmark.circle.fill").foregroundStyle(MinesColors.accent)
                } else {
                    Text("Play").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(tileBackground(highlighted: done))
            .background(done ? MinesColors.accent.opacity(0.16) : .clear, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("daily_\(level.id)")
        .dailyShare(game: "mines", puzzleId: PuzzleRef.dailyId(date: today, level: level))
    }

    private func levelTile(_ level: Level, saved: MinesGameRecord?) -> some View {
        Button {
            if let saved {
                resumeChoice = saved
            } else {
                startNew(level: level)
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(level.modeLabel).font(.headline)
                HStack(spacing: 3) {
                    ForEach(levels.indices, id: \.self) { step in
                        Capsule()
                            .fill(MinesColors.accent.opacity(step <= (levels.firstIndex(of: level) ?? 0) ? 1 : 0.2))
                            .frame(height: 4)
                    }
                }
                if let saved {
                    HStack(spacing: 6) {
                        Circle().fill(MinesColors.accent).frame(width: 6, height: 6)
                        Text("In progress · \(formatDuration(saved.elapsedMs))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(tileBackground(highlighted: saved != nil))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("level_\(level.id)")
    }

    private func resumeDialog(_ saved: MinesGameRecord) -> some View {
        MinesDialog(title: saved.title, tag: "resume_dialog", onDismiss: { resumeChoice = nil }) {
            Text("You have a puzzle in progress (\(formatDuration(saved.elapsedMs))).")
        } buttons: {
            Button("New puzzle") {
                resumeChoice = nil
                startNew(level: saved.level)
            }
            .accessibilityIdentifier("new_game")
            Button("Resume") {
                resumeChoice = nil
                open(saved.id)
            }
            .accessibilityIdentifier("resume_game")
        }
    }
}

private struct MinesHomeChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .tint(MinesColors.accent)
            .navigationBarTitleDisplayMode(.inline)
    }
}
