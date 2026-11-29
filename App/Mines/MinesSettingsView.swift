import SwiftUI

struct MinesSettingsView: View {
    @AppStorage(MinesSettingKey.chordOpen) private var chordOpen = true
    @AppStorage(MinesSettingKey.showTimer) private var showTimer = true
    @AppStorage(MinesSettingKey.showHints) private var showHints = false
    @AppStorage(MinesSettingKey.showTutorial) private var showTutorial = true
    @AppStorage(MinesSettingKey.allowReveal) private var allowReveal = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    toggle(
                        "Open around a number", "Tap a number whose mines are all flagged to open the cells around it.",
                        "setting_chord_open", $chordOpen)
                    toggle("Show the timer", nil, "setting_show_timer", $showTimer)
                    toggle("Hints", "Show the hint button.", "setting_show_hints", $showHints)
                    toggle("How to play", "Show the ? button with the rules and a walkthrough.", "setting_show_tutorial", $showTutorial)
                    toggle("Show the mines", "Offer Show the mines in the game menu.", "setting_allow_reveal", $allowReveal)
                }
                .padding(16)
                .overlay { RoundedRectangle(cornerRadius: 12).stroke(.secondary.opacity(0.4)) }
            }
            .padding(16)
        }
        .tint(MinesColors.accent)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func toggle(_ title: String, _ detail: String?, _ tag: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading) {
                Text(title)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityIdentifier(tag)
    }
}
