import CoreImage.CIFilterBuiltins
import PuzzlesSync
import SwiftUI
import UIKit

@MainActor
@Observable
final class FriendsModel {
    private(set) var loaded = false
    private(set) var profile: FriendProfile?
    private(set) var friends: [Friend] = []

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

    @State private var model = FriendsModel()
    @State private var name = ""
    @State private var code = ""
    @State private var showingQr = false
    @State private var signingIn = false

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
            await model.refresh()
            name = model.profile?.name ?? ""
        }
    }

    @ViewBuilder
    private var signedIn: some View {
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
            if model.friends.isEmpty {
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
