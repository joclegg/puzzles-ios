import SwiftUI
import UIKit

enum MinesColors {
    static let hidden = dynamic(0xB9C3D1, 0x3A414C)
    static let hiddenEdge = dynamic(0x9AA5B5, 0x4B5361)
    static let open = dynamic(0xEEF1F5, 0x1B1F25)
    static let line = dynamic(0xD3D9E1, 0x2A3039)
    static let mine = dynamic(0x1B1F25, 0xE9ECF1)
    static let exploded = dynamic(0xE53935, 0xC62828)
    static let flag = dynamic(0xD84315, 0xFF7043)
    static let hint = dynamic(0x8EC0FA, 0x2F5F99)
    static let wrong = dynamic(0xD32F2F, 0xFF6B6B)
    static let numbers = [
        dynamic(0x1E63C4, 0x7DB5FF), dynamic(0x2E7D32, 0x81C784), dynamic(0xC62828, 0xFF8A80), dynamic(0x283593, 0xB39DDB),
        dynamic(0x8D2C0E, 0xFFAB91), dynamic(0x00838F, 0x80DEEA), dynamic(0x1B1F25, 0xE9ECF1), dynamic(0x616161, 0xBDBDBD),
    ]
    static let accent = dynamic(0x5B7083, 0x9FB4C8)
    static let notes = [
        dynamic(0xE53935, 0xFF6B6B), dynamic(0x1E88E5, 0x64B5F6), dynamic(0x43A047, 0x81C784), dynamic(0xFFB300, 0xFFD54F),
        dynamic(0x8E24AA, 0xCE93D8),
    ]
    static let noteNames = ["Red", "Blue", "Green", "Amber", "Purple"]

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(light: light, dark: dark)
    }
}

enum MinesSettingKey {
    static let showTimer = "mines_show_timer"
    static let chordOpen = "mines_chord_open"
    static let showFlagButton = "mines_show_flag_button"
    static let holdToFlag = "mines_hold_to_flag"
    static let flagFromNumber = "mines_flag_from_number"
    static let tapToFlag = "mines_tap_to_flag"
    static let flagHighlight = "mines_flag_highlight"
    static let notes = "mines_notes"
    static let showHints = "mines_show_hints"
    static let showTutorial = "mines_show_tutorial"
    static let allowReveal = "mines_allow_reveal"
}

struct MinesDialog<Content: View, Buttons: View>: View {
    let title: String
    var tag: String?
    let onDismiss: () -> Void
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 16) {
                Text(title).font(.title3.bold())
                content
                HStack(spacing: 16) {
                    Spacer()
                    buttons
                }
            }
            .padding(24)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
            .padding(24)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(tag ?? "dialog")
        }
    }
}
