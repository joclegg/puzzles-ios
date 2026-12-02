import SwiftUI
import UIKit

enum CodeBreakerColors {
    static let board = dynamic(0xE8EBF0, 0x1B1F25)
    static let slot = dynamic(0xCFD5DE, 0x2F353E)
    static let exact = dynamic(0x1B1F25, 0xF1F3F6)
    static let partial = dynamic(0x1B1F25, 0xF1F3F6)
    static let hint = dynamic(0xF5D76E, 0x7A6420)
    static let pegs = [
        dynamic(0xE53935, 0xEF5350), dynamic(0xFB8C00, 0xFFA726), dynamic(0xFDD835, 0xFFEE58), dynamic(0x43A047, 0x66BB6A),
        dynamic(0x1E88E5, 0x42A5F5), dynamic(0x8E24AA, 0xAB47BC), dynamic(0xEC6FB0, 0xF48FB1), dynamic(0xF5F5F5, 0xE0E0E0),
    ]
    static let names = ["Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Pink", "White"]
    static let accent = dynamic(0xB8467A, 0xEF8FBB)

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(light: light, dark: dark)
    }
}

enum CodeBreakerSettingKey {
    static let showTimer = "code_breaker_show_timer"
    static let colourFirst = "code_breaker_colour_first"
    static let showColourNumbers = "code_breaker_show_colour_numbers"
    static let showHints = "code_breaker_show_hints"
    static let showTutorial = "code_breaker_show_tutorial"
    static let allowReveal = "code_breaker_allow_reveal"
}

struct CodeBreakerDialog<Content: View, Buttons: View>: View {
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
