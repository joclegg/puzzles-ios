import SwiftUI

struct CodeBreakerSettingsView: View {
    @AppStorage(CodeBreakerSettingKey.colourFirst) private var colourFirst = false
    @AppStorage(CodeBreakerSettingKey.showColourNumbers) private var showColourNumbers = false
    @AppStorage(CodeBreakerSettingKey.showTimer) private var showTimer = true
    @AppStorage(CodeBreakerSettingKey.showHints) private var showHints = false
    @AppStorage(CodeBreakerSettingKey.showTutorial) private var showTutorial = true
    @AppStorage(CodeBreakerSettingKey.allowReveal) private var allowReveal = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    toggle(
                        "Number the colours", "Show a number on each peg, so colours are easy to tell apart.",
                        "setting_show_colour_numbers", $showColourNumbers)
                    Text("Entering colours").font(.headline)
                    Picker("Entering colours", selection: $colourFirst) {
                        Text("Fill from left").tag(false)
                        Text("Colour first").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("setting_colour_first")
                    Text(
                        colourFirst
                            ? "Choose a colour, then tap each empty slot where it goes."
                            : "Choose a colour to fill the next empty slot, or tap an empty slot first."
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    toggle("Show the timer", nil, "setting_show_timer", $showTimer)
                    toggle("Hints", "Show the hint button.", "setting_show_hints", $showHints)
                    toggle("How to play", "Show the ? button with the rules and a walkthrough.", "setting_show_tutorial", $showTutorial)
                    toggle("Show the code", "Offer Show the code in the game menu.", "setting_allow_reveal", $allowReveal)
                }
                .padding(16)
                .overlay { RoundedRectangle(cornerRadius: 12).stroke(.secondary.opacity(0.4)) }
            }
            .padding(16)
        }
        .tint(CodeBreakerColors.accent)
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
