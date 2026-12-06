import ChessEngine
import PuzzlesCore
import SwiftData
import SwiftUI

struct ChessSettingsView: View {
    let onBack: () -> Void

    @AppStorage(ChessSettingKey.showTimer) private var showTimer = true
    @AppStorage(ChessSettingKey.showCoordinates) private var showCoordinates = true
    @AppStorage(ChessSettingKey.showHints) private var showHints = false
    @AppStorage(ChessSettingKey.showTutorial) private var showTutorial = true
    @AppStorage(ChessSettingKey.allowReveal) private var allowReveal = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(spacing: 12) {
                    row("Show the timer", nil, $showTimer, "setting_show_timer")
                    row("Show coordinates", "Files and ranks along the edge of the board.", $showCoordinates, "setting_show_coordinates")
                    row("Hints", "Show the hint button.", $showHints, "setting_show_hints")
                    row(
                        "How to play",
                        "Show the ? button with the rules and a walkthrough.",
                        $showTutorial,
                        "setting_show_tutorial"
                    )
                    row("Show solution", "Offer Show solution in the game menu.", $allowReveal, "setting_allow_reveal")
                }
                .padding(16)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.2)))
            }
            .padding(16)
        }
        .chessScreen()
    }

    private func row(_ title: String, _ detail: String?, _ value: Binding<Bool>, _ id: String) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Toggle(title, isOn: value).labelsHidden().accessibilityIdentifier(id)
        }
    }
}
