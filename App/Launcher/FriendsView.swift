import CoreImage.CIFilterBuiltins
import PuzzlesCore
import PuzzlesSync
import SwiftUI
import UIKit

@MainActor
@Observable
final class FriendsModel {
    private(set) var loaded = false
    private(set) var profile: FriendProfile?
    private(set) var friends: [Friend] = []
    var boardGame = Games.all[0].syncSource.game
    var boardDay = CalendarDay.today
    var boardPlay: String?
    private(set) var boardTabs: [BoardTab]?
    private(set) var boardStale = false
    private var boardKey = ""

    private var service: Friends {
        SyncCenter.shared.friends
    }

    func refresh() async {
        guard SyncCenter.shared.signedIn else {
            return
        }
        profile = await service.profile()
        friends = await service.friends()
        loaded = true
        await loadBoard()
    }

    func start(_ start: BoardStart?) {
        guard let start else {
            return
        }
        boardGame = start.game
        boardDay = parseCalendarDay(start.date).map { min($0, .today) } ?? .today
        boardPlay = start.play
    }

    func selectGame(_ game: String) async {
        boardGame = game
        boardPlay = nil
        await loadBoard()
    }

    func moveDay(_ days: Int) async {
        let next = boardDay.adding(days: days)
        guard next <= .today else {
            return
        }
        boardDay = next
        await loadBoard()
    }

    var boardTab: BoardTab? {
        boardTabs?.first { $0.play == boardPlay } ?? boardTabs?.first
    }

    private func loadBoard() async {
        guard SyncCenter.shared.signedIn else {
            return
        }
        let key = "\(boardGame)/\(boardDay.isoString)"
        boardKey = key
        boardStale = true
        let rows = await service.board(game: boardGame, date: boardDay.isoString)
        if boardKey == key {
            boardTabs = Challenges.boardTabs(game: boardGame, rows: rows)
            boardStale = false
        }
    }

    func saveName(_ name: String) async {
        if await service.saveName(name) {
            await refresh()
        }
    }

    func addCode(_ code: String) async {
        await service.addFriend(code: code.trimmingCharacters(in: .whitespaces))
        await refresh()
    }

    func remove(_ friend: Friend) async {
        await service.removeFriend(userId: friend.userId)
        await refresh()
    }

    func newCode() async {
        await service.newFriendCode()
        await refresh()
    }
}

struct FriendsView: View {
    private static let maxNameLength = 30
    private static let maxCodeLength = 16

    let start: BoardStart?

    @State private var model = FriendsModel()
    @State private var name = ""
    @State private var code = ""
    @State private var showingQr = false
    @State private var signingIn = false

    init(start: BoardStart? = nil) {
        self.start = start
    }

    var body: some View {
        Form {
            if SyncCenter.shared.signedIn {
                signedIn
            } else {
                Section {
                    Text(
                        "Compare daily puzzle times with your friends. Sign in to add friends. Only your friends see your name and daily times."
                    )
                    Button("Sign in to sync") { signingIn = true }
                        .accessibilityIdentifier("friends_sign_in")
                }
            }
        }
        .navigationTitle("Friends")
        .sheet(isPresented: $signingIn) { SignInView() }
        .task(id: SyncCenter.shared.signedIn) {
            model.start(start)
            await model.refresh()
            name = model.profile?.name ?? ""
        }
    }

    @ViewBuilder
    private var signedIn: some View {
        leaderboard
        Section {
            HStack {
                TextField("Your name", text: $name)
                    .accessibilityIdentifier("friends_name")
                    .onChange(of: name) { name = String(name.prefix(Self.maxNameLength)) }
                Button("Save") { Task { await model.saveName(name) } }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || name == model.profile?.name)
                    .accessibilityIdentifier("friends_save_name")
            }
        } header: {
            Text("Your name, as friends see it")
        } footer: {
            if model.loaded && model.profile == nil {
                Text("Choose a name to get your invite link.")
            }
        }
        if let profile = model.profile {
            let link = Challenges.inviteLink(friendCode: profile.friendCode)
            Section {
                ShareLink("Share link", item: "Compare puzzle times with me\n\(link)")
                    .accessibilityIdentifier("friends_share")
                Button(showingQr ? "Hide QR code" : "QR code") { showingQr.toggle() }
                    .accessibilityIdentifier("friends_qr")
                if showingQr, let image = Self.qrImage(link) {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 224, height: 224)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Invite QR code")
                }
                Button("New link") { Task { await model.newCode() } }
            } header: {
                Text("Invite friends")
            } footer: {
                Text("Anyone who opens your link and signs in becomes your friend.")
            }
        }
        Section("Add a friend by code") {
            HStack {
                TextField("Friend code", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("friends_code")
                    .onChange(of: code) {
                        code = String(code.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(Self.maxCodeLength))
                    }
                Button("Add") {
                    let entered = code
                    code = ""
                    Task { await model.addCode(entered) }
                }
                .disabled(!Challenges.isFriendCode(code))
                .accessibilityIdentifier("friends_add")
            }
        }
        Section("Your friends") {
            if !model.loaded {
                Text("Loading…").foregroundStyle(.secondary)
            } else if model.friends.isEmpty {
                Text("No friends yet. Share your invite link to add some.").foregroundStyle(.secondary)
            }
            ForEach(model.friends) { friend in
                HStack {
                    Text(friend.name)
                    Spacer()
                    Button("Remove", role: .destructive) { Task { await model.remove(friend) } }
                        .accessibilityLabel("Remove \(friend.name)")
                }
                .accessibilityIdentifier("friend_row")
            }
        }
    }

    @ViewBuilder
    private var leaderboard: some View {
        Section {
            Picker("Game", selection: Binding(get: { model.boardGame }, set: { game in Task { await model.selectGame(game) } })) {
                ForEach(Games.all.map { ($0.syncSource.game, $0.tab.displayName) }, id: \.0) { game, name in
                    Text(name).tag(game)
                }
            }
            .accessibilityIdentifier("board_game")
            HStack {
                Button {
                    Task { await model.moveDay(-1) }
                } label: {
                    PuzzleIcon.image("chevron.left")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Previous day")
                .accessibilityIdentifier("board_previous_day")
                Spacer()
                Text(model.boardDay == .today ? "Today" : model.boardDay.isoString)
                    .monospacedDigit()
                    .accessibilityIdentifier("board_date")
                Spacer()
                Button {
                    Task { await model.moveDay(1) }
                } label: {
                    PuzzleIcon.image("chevron.right")
                }
                .buttonStyle(.borderless)
                .disabled(model.boardDay >= .today)
                .accessibilityLabel("Next day")
                .accessibilityIdentifier("board_next_day")
            }
            if let tabs = model.boardTabs, tabs.count > 1 {
                Picker("Difficulty", selection: Binding(get: { model.boardTab?.play ?? "" }, set: { model.boardPlay = $0 })) {
                    ForEach(tabs, id: \.play) { tab in
                        Text(tab.label).tag(tab.play)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("board_tabs")
                .opacity(model.boardStale ? 0.6 : 1)
            }
            if model.boardTabs == nil {
                Text("Loading…").foregroundStyle(.secondary)
            } else if let tab = model.boardTab {
                if model.boardTabs?.count == 1 {
                    Text(tab.label).foregroundStyle(.secondary)
                }
                ForEach(Array(tab.times.enumerated()), id: \.element.userId) { index, time in
                    HStack(spacing: 8) {
                        Text("\(index + 1)").foregroundStyle(.secondary).monospacedDigit()
                        VStack(alignment: .leading, spacing: 0) {
                            Text(time.isMe ? "You" : (time.name ?? "Friend")).fontWeight(time.isMe ? .semibold : .regular)
                            let details = Challenges.scoreDetails(game: model.boardGame, score: time.score)
                            if !details.isEmpty {
                                Text(details).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Text(FriendTimes.scoreText(game: model.boardGame, score: time.score)).monospacedDigit()
                    }
                    .accessibilityIdentifier("board_row")
                    .opacity(model.boardStale ? 0.6 : 1)
                }
            } else {
                Text("No times yet.").foregroundStyle(.secondary)
            }
        } header: {
            Text("Leaderboard")
        }
    }

    private static func qrImage(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage,
            let cgImage = CIContext().createCGImage(output, from: output.extent)
        else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}
