import ChessEngine
import SwiftUI
import UIKit

struct ChessColors {
    let light: Color
    let dark: Color
    let last: Color
    let selected: Color
    let hint: Color
    let wrong: Color
    let move: Color
    let accent: Color

    private static let lightScheme = ChessColors(
        light: Color(hex: 0xEEDCB8),
        dark: Color(hex: 0xB58863),
        last: Color(hex: 0xF2D45C).opacity(0.6),
        selected: Color(hex: 0x8EC0FA).opacity(0.7),
        hint: Color(hex: 0x5AA9F5),
        wrong: Color(hex: 0xE05A4F).opacity(0.7),
        move: Color(hex: 0x1B1F25).opacity(0.4),
        accent: Color(hex: 0x4A7A52)
    )

    private static let darkScheme = ChessColors(
        light: Color(hex: 0xC9B28E),
        dark: Color(hex: 0x8A6648),
        last: Color(hex: 0xC8A93A).opacity(0.6),
        selected: Color(hex: 0x5F95D6).opacity(0.7),
        hint: Color(hex: 0x3F86D6),
        wrong: Color(hex: 0xC94A40).opacity(0.7),
        move: Color(hex: 0x0E1114).opacity(0.6),
        accent: Color(hex: 0x8CC296)
    )

    static func of(_ scheme: ColorScheme) -> ChessColors {
        scheme == .dark ? darkScheme : lightScheme
    }
}

enum ChessSettingKey {
    static let showTimer = "chess_show_timer"
    static let showCoordinates = "chess_show_coordinates"
    static let showHints = "chess_show_hints"
    static let showTutorial = "chess_show_tutorial"
    static let allowReveal = "chess_allow_reveal"
}

private let tileFill = Color.primary.opacity(0.05)
private let tileBorder = Color.primary.opacity(0.12)

struct ChessBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PuzzleIcon.image("chevron.left").frame(width: 44, height: 44)
        }
        .accessibilityLabel("Back")
        .accessibilityIdentifier("back")
    }
}

struct ChessIconButton: View {
    let systemName: String
    let label: String
    let id: String
    var enabled = true
    let action: () -> Void
    @State private var showTip = false

    var body: some View {
        Button(action: action) {
            PuzzleIcon.image(systemName).frame(width: 40, height: 44)
        }
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
        .simultaneousGesture(
            LongPressGesture().onEnded { _ in
                showTip = true
                Task {
                    try? await Task.sleep(for: .seconds(2))
                    showTip = false
                }
            }
        )
        .overlay(alignment: .bottom) {
            if showTip {
                Text(label)
                    .font(.caption)
                    .fixedSize()
                    .padding(6)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
                    .offset(y: 32)
            }
        }
        .zIndex(showTip ? 1 : 0)
    }
}

struct ChessSection<Content: View>: View {
    let title: String
    var aside: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title.uppercased()).fontWeight(.semibold).tracking(1.2)
                Spacer()
                if let aside {
                    Text(aside)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            content
        }
    }
}

struct ChessPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tileFill, in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(tileBorder))
    }
}

struct ChessHero: View {
    let accent: Color

    var body: some View {
        GameHero(accent: accent, tagline: "Find the winning moves") {
            ChessGameIcon().gameHeroBadge(background: Color(uiColor: .systemBackground))
        }
    }
}

struct ChessGameIcon: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let colors = ChessColors.of(scheme)
        VStack(spacing: 0) {
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { column in
                        Rectangle().fill((row + column) % 2 == 0 ? colors.light : colors.dark)
                    }
                }
            }
        }
        .overlay {
            ChessPieceImage(piece: "N").padding(8)
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct ChessDialog<Content: View, Buttons: View>: View {
    let id: String?
    var onDismiss: (() -> Void)?
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    var body: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture { onDismiss?() }
            VStack(alignment: .leading, spacing: 12) {
                content
                HStack(spacing: 16) {
                    Spacer()
                    buttons
                }
            }
            .padding(24)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 28))
            .padding(24)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(id ?? "dialog")
        }
    }
}

extension View {
    func chessScreen() -> some View {
        toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden()
    }
}

struct ChessScreenChrome: ViewModifier {
    func body(content: Content) -> some View {
        content.chessScreen()
    }
}
