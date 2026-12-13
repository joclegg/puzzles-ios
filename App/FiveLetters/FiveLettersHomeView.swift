import FiveLettersEngine
import PuzzlesCore
import SwiftUI

struct FiveLettersGameRoute: Hashable, Identifiable {
    let id: String
}

struct FiveLettersHomeView: View {
    @AppStorage(AlternativeNames.key) private var alternativeNames = false
    var fixture: WordRef?

    private let theme = FiveLettersTheme()
    private let store = FiveLettersStore.shared
    @State private var dailyNumber = Words.dayNumber(CalendarDay.today)
    @State private var starting = false
    @State private var daily2Unavailable = false
    @State private var openGame: FiveLettersGameRoute?
    @State private var fixtureStarted = false

    private static var todayLabel: String {
        Date.now.formatted(Date.FormatStyle(locale: Locale(identifier: "en_GB")).day().month(.abbreviated))
    }

    var body: some View {
        GameHomeScaffold(alignment: .leading, chrome: EmptyModifier()) {
        } hero: {
            hero
        } continueCard: {
        } intro: {
        } today: {
            today
        } newPuzzle: {
            practice
        } footer: {
            Text("Everyone with Puzzles gets the same word each day, so you can compare grids.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        } dialog: {
        }
        .fiveLettersHeader(AlternativeNames.name(for: .fiveLetters, enabled: alternativeNames))
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                DailyCalendarButton(tab: .fiveLetters, friends: false)
                NavigationLink {
                    FiveLettersStatsView()
                } label: {
                    Label {
                        Text("Stats")
                    } icon: {
                        PuzzleIcon.image("chart.bar")
                    }
                }
                .accessibilityIdentifier("stats")
                NavigationLink {
                    SettingsHubView(initial: .fiveLetters)
                } label: {
                    Label {
                        Text("Settings")
                    } icon: {
                        PuzzleIcon.image("gearshape")
                    }
                }
                .accessibilityIdentifier("settings")
            }
        }
        .navigationDestination(item: $openGame) { route in
            FiveLettersGameView(uuid: route.id)
        }
        .onAppear {
            dailyNumber = Words.dayNumber(CalendarDay.today)
            if let id = DailyRouter.shared.take(.fiveLetters) {
                openGame = FiveLettersGameRoute(id: id)
            }
            if let fixture, !fixtureStarted {
                fixtureStarted = true
                open(store.start(ref: fixture, hardMode: FiveLettersSetting.hardMode.current))
            }
        }
    }

    private var hero: some View {
        GameHero(
            accent: theme.accent, tagline: "Guess the word in six tries, a new one every day", taglineFillsWidth: true
        ) {
            FiveLettersGameIcon().gameHeroBadge(background: Color(.systemBackground))
        }
    }

    private var today: some View {
        let date = CalendarDay.today
        let daily = store.existing(wordId: WordRef.dailyId(date))?.status
        let daily2 = store.existing(wordId: WordRef.daily2Id(date))?.status
        return section("Today", aside: Self.todayLabel) {
            tile(
                "Today's word · #\(dailyNumber)",
                id: "daily",
                icon: "calendar",
                detail: daily?.homeLabel,
                active: daily == .inProgress,
                done: daily == .won
            ) {
                launch { try await openDaily(date) }
            }
            .dailyShare(game: "fiveLetters", puzzleId: WordRef.dailyId(date))
            tile(
                "Daily puzzle 2",
                id: "daily2",
                icon: "newspaper",
                detail: daily2?.homeLabel,
                active: daily2 == .inProgress,
                done: daily2 == .won
            ) {
                launch { await openDaily2(date) }
            }
            tile(
                "Friends' times",
                id: "friends_times",
                icon: "person.2",
                detail: nil,
                active: false,
                done: false
            ) {
                DailyRouter.shared.openBoard(BoardStart(game: Games.definition(for: .fiveLetters).syncKey, date: date.isoString, play: ""))
            }
            if daily2Unavailable {
                Text("Couldn't load Daily puzzle 2. Check your connection and try again.")
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 4)
                    .accessibilityIdentifier("daily2_unavailable")
            }
        }
    }

    private var practice: some View {
        let current = store.practice
        return section("Practice", aside: nil) {
            HStack(spacing: 8) {
                tile(
                    current == nil ? "Practice" : "Continue practice",
                    id: "practice",
                    icon: "dumbbell",
                    detail: nil,
                    active: current != nil,
                    done: false
                ) {
                    if let current {
                        open(current)
                    } else {
                        launch { try await startPractice() }
                    }
                }
                if current != nil {
                    tile("New word", id: "new_practice", icon: "arrow.clockwise", detail: nil, active: false, done: false) {
                        launch { try await startPractice() }
                    }
                }
            }
        }
    }

    private func section<Content: View>(
        _ title: String,
        aside: String?,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title.uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(1.2)
                Spacer()
                if let aside {
                    Text(aside).font(.caption)
                }
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            content()
        }
    }

    private func tile(
        _ label: String,
        id: String,
        icon: String,
        detail: String?,
        active: Bool,
        done: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                PuzzleIcon.image(icon)
                    .foregroundStyle(theme.accent)
                    .frame(width: 40, height: 40)
                    .background(theme.accent.opacity(0.14), in: .rect(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 6) {
                    Text(label).fontWeight(.semibold)
                    if let detail {
                        HStack(spacing: 6) {
                            if active {
                                Circle().fill(theme.accent).frame(width: 6, height: 6)
                            }
                            Text(detail).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer(minLength: 0)
                if done {
                    PuzzleIcon.image("checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(theme.accent)
                } else {
                    PuzzleIcon.image("chevron.right")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(Color.primary.opacity(0.05), in: .rect(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(active || done ? theme.accent.opacity(0.5) : Color.primary.opacity(0.12))
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func open(_ game: SavedGame) {
        openGame = FiveLettersGameRoute(id: game.uuid)
    }

    private func launch(_ start: @escaping @MainActor () async throws -> Void) {
        guard !starting else {
            return
        }
        starting = true
        Task {
            await attempt("Five Letters start") { try await start() }
            starting = false
        }
    }

    private func openDaily(_ date: CalendarDay) async throws {
        if let existing = store.existing(wordId: WordRef.dailyId(date)) {
            open(existing)
            return
        }
        let words = try await store.words()
        open(store.start(ref: .daily(words: words, date: date), hardMode: FiveLettersSetting.hardMode.current))
    }

    private func openDaily2(_ date: CalendarDay) async {
        if let existing = store.existing(wordId: WordRef.daily2Id(date)) {
            daily2Unavailable = false
            open(existing)
            return
        }
        guard let answer = await FiveLettersDaily2.word(date: date.isoString) else {
            daily2Unavailable = true
            return
        }
        daily2Unavailable = false
        open(store.start(ref: .daily2(date: date, answer: answer), hardMode: FiveLettersSetting.hardMode.current))
    }

    private func startPractice() async throws {
        let words = try await store.words()
        open(
            store.start(
                ref: .practice(words: words, seed: Int64.random(in: .min ... .max)),
                hardMode: FiveLettersSetting.hardMode.current
            )
        )
    }
}

struct FiveLettersGameIcon: View {
    private let theme = FiveLettersTheme()

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                square("W", theme.correct)
                square("O", theme.present)
            }
            HStack(spacing: 4) {
                square("R", theme.absent)
                square("D", theme.correct)
            }
        }
    }

    private func square(_ letter: String, _ colour: Color) -> some View {
        Text(letter)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(theme.markedText)
            .frame(width: 26, height: 26)
            .background(colour, in: .rect(cornerRadius: 4))
    }
}
