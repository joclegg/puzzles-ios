import SwiftUI

struct MinesSettingsView: View {
    @AppStorage(MinesSettingKey.chordOpen) private var chordOpen = true
    @AppStorage(MinesSettingKey.showFlagButton) private var showFlagButton = true
    @AppStorage(MinesSettingKey.holdToFlag) private var holdToFlag = true
    @AppStorage(MinesSettingKey.flagFromNumber) private var flagFromNumber = true
    @AppStorage(MinesSettingKey.tapToFlag) private var tapToFlag = false
    @AppStorage(MinesSettingKey.notes) private var notes = false
    @AppStorage(MinesSettingKey.showTimer) private var showTimer = true
    @AppStorage(MinesSettingKey.showHints) private var showHints = false
    @AppStorage(MinesSettingKey.showTutorial) private var showTutorial = true
    @AppStorage(MinesSettingKey.allowReveal) private var allowReveal = false
    @AppStorage(AlternativeNames.key) private var alternativeNames = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    toggle("Flag button", flagButtonDetail, "setting_show_flag_button", $showFlagButton)
                    toggle("Tap to flag", "Tap a cell to flag it, and long press to open it.", "setting_tap_to_flag", $tapToFlag)
                    toggle("Hold to flag", "Long press a cell to place a flag.", "setting_hold_to_flag", $holdToFlag)
                    toggle("Tap a number to flag", minesText(flagFromNumberDetail), "setting_flag_from_number", $flagFromNumber)
                    toggle("Open around a number", minesText(chordOpenDetail), "setting_chord_open", $chordOpen)
                    toggle("Notes", minesText(notesDetail), "setting_notes", $notes)
                    toggle("Show the timer", nil, "setting_show_timer", $showTimer)
                    toggle("Hints", "Show the hint button.", "setting_show_hints", $showHints)
                    toggle("How to play", "Show the ? button with the rules and a walkthrough.", "setting_show_tutorial", $showTutorial)
                    toggle(minesText("Show the mines"), minesText(allowRevealDetail), "setting_allow_reveal", $allowReveal)
                }
                .padding(16)
                .overlay { RoundedRectangle(cornerRadius: 12).stroke(.secondary.opacity(0.4)) }
            }
            .padding(16)
        }
        .tint(MinesColors.accent)
        .navigationBarTitleDisplayMode(.inline)
    }

    private let chordOpenDetail = "Tap a number whose mines are all flagged to open the cells around it."
    private let flagButtonDetail = "Show the flag mode button at the top and under the board."
    private let flagFromNumberDetail = "Tap a number whose mines are not all flagged, then a cell next to it, to place a flag."
    private let notesDetail =
        "Show a notes button. Mark a number in a colour, then draw a cage in that colour around the cells it could mean. Cages can overlap."
    private let allowRevealDetail = "Offer Show the mines in the game menu."

    private func minesText(_ text: String) -> String {
        AlternativeNames.minesText(text, enabled: alternativeNames)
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
