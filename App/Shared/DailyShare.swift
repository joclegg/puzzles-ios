import PuzzlesCore
import PuzzlesSync
import SwiftUI

struct DailyShareButton: ViewModifier {
    let game: String
    let puzzleId: String

    func body(content: Content) -> some View {
        content.overlay(alignment: .topTrailing) {
            if let text = FriendTimes.dailyShare(game: game, puzzleId: puzzleId) {
                ShareLink(item: text) {
                    PuzzleIcon.image("square.and.arrow.up")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 14, height: 14)
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Share today's puzzle")
                .accessibilityIdentifier("share_daily")
            }
        }
    }
}

extension View {
    func dailyShare(game: String, puzzleId: String) -> some View {
        modifier(DailyShareButton(game: game, puzzleId: puzzleId))
    }
}
