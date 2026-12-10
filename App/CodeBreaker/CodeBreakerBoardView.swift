import CodeBreakerEngine
import SwiftUI

func guessesLeftLabel(_ left: Int) -> String {
    left == 1 ? "1 guess left" : "\(left) guesses left"
}

struct CodeBreakerPeg: View {
    let colour: Int?
    let showNumber: Bool
    var size: CGFloat = 34
    var highlighted = false

    var body: some View {
        Circle()
            .fill(colour.map { CodeBreakerColors.pegs[$0] } ?? CodeBreakerColors.slot)
            .frame(width: size, height: size)
            .overlay {
                Circle().stroke(.primary.opacity(0.18), lineWidth: 1)
                if highlighted {
                    Circle().stroke(CodeBreakerColors.hint, lineWidth: 2)
                }
                if showNumber, let colour {
                    Text("\(colour + 1)").font(.subheadline.bold()).foregroundStyle(.black.opacity(0.7))
                }
            }
            .accessibilityLabel(colour.map { CodeBreakerColors.names[$0] } ?? "Empty")
    }
}

struct CodeBreakerBoardView: View {
    let game: GameState
    let over: Bool
    let showNumbers: Bool
    let selectedSlot: Int?
    let onSlot: (Int) -> Void

    private var pegSize: CGFloat {
        game.puzzle.pegs > 5 ? 32 : game.puzzle.pegs > 4 ? 36 : 40
    }

    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<game.guessLimit, id: \.self) { row in
                rowView(row)
            }
        }
        .padding(10)
        .background(CodeBreakerColors.board, in: .rect(cornerRadius: 12))
    }

    @ViewBuilder
    private func rowView(_ row: Int) -> some View {
        let current = !over && row == game.guesses.count
        let guess = row < game.guesses.count ? game.guesses[row] : nil
        let score = guess.map { feedback(code: game.puzzle.code, guess: $0) }
        HStack(spacing: 6) {
            Text("\(row + 1)").font(.caption2).foregroundStyle(.secondary).frame(width: 18)
            ForEach(0..<game.puzzle.pegs, id: \.self) { slot in
                if let guess {
                    CodeBreakerPeg(colour: guess[slot], showNumber: showNumbers, size: pegSize)
                } else if current {
                    Button {
                        onSlot(slot)
                    } label: {
                        CodeBreakerPeg(
                            colour: game.draft[slot], showNumber: showNumbers, size: pegSize, highlighted: game.revealed.contains(slot))
                    }
                    .buttonStyle(.plain)
                    .overlay {
                        if slot == selectedSlot {
                            Circle().strokeBorder(CodeBreakerColors.accent, lineWidth: 2).allowsHitTesting(false)
                        }
                    }
                    .disabled(game.revealed.contains(slot))
                    .accessibilityAddTraits(slot == selectedSlot ? .isSelected : [])
                    .accessibilityIdentifier("peg_slot_\(slot + 1)")
                } else {
                    CodeBreakerPeg(colour: nil, showNumber: false, size: pegSize)
                }
            }
            scoreView(score ?? Feedback(exact: 0, partial: 0))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .overlay {
            if current {
                RoundedRectangle(cornerRadius: 10).stroke(CodeBreakerColors.accent, lineWidth: 2)
            }
        }
        .accessibilityElement(children: guess == nil ? .contain : .ignore)
        .accessibilityLabel(score.map { "Guess \(row + 1): \($0.exact) right, \($0.partial) wrong place" } ?? "")
        .accessibilityIdentifier("guess_\(row + 1)")
    }

    private func scoreView(_ score: Feedback) -> some View {
        let columns = game.puzzle.pegs > 4 ? 3 : 2
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(12), spacing: 4), count: columns), spacing: 4) {
            ForEach(0..<game.puzzle.pegs, id: \.self) { index in
                if index < score.exact {
                    Circle().fill(CodeBreakerColors.exact).frame(width: 12, height: 12)
                } else if index < score.exact + score.partial {
                    Circle().strokeBorder(CodeBreakerColors.partial, lineWidth: 2).frame(width: 12, height: 12)
                } else {
                    Circle().fill(CodeBreakerColors.slot).frame(width: 12, height: 12)
                }
            }
        }
        .frame(width: CGFloat(columns * 16))
        .accessibilityHidden(true)
    }
}

struct CodeBreakerPalette: View {
    let colours: Int
    let showNumbers: Bool
    let enabled: Bool
    let selectedColour: Int?
    let onColour: (Int) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<colours, id: \.self) { colour in
                Button {
                    onColour(colour)
                } label: {
                    CodeBreakerPeg(colour: colour, showNumber: showNumbers, size: colours > 7 ? 38 : 42)
                }
                .buttonStyle(.plain)
                .overlay {
                    if colour == selectedColour {
                        Circle().strokeBorder(CodeBreakerColors.accent, lineWidth: 2).allowsHitTesting(false)
                    }
                }
                .accessibilityAddTraits(colour == selectedColour ? .isSelected : [])
                .disabled(!enabled)
                .accessibilityIdentifier("colour_\(CodeBreakerColors.names[colour].lowercased())")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Colours")
    }
}

struct CodeBreakerGameIcon: View {
    var body: some View {
        SwiftUI.Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                Circle().fill(CodeBreakerColors.pegs[0]).frame(width: 26, height: 26)
                Circle().fill(CodeBreakerColors.pegs[2]).frame(width: 26, height: 26)
            }
            GridRow {
                Circle().fill(CodeBreakerColors.pegs[4]).frame(width: 26, height: 26)
                Circle().fill(CodeBreakerColors.pegs[3]).frame(width: 26, height: 26)
            }
        }
        .accessibilityHidden(true)
    }
}
