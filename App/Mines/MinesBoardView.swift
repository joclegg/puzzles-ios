import MinesEngine
import SwiftUI

struct MinesBoardView: View {
    private static let gap: CGFloat = 1
    private static let zoomedCell: CGFloat = 40
    private static let maxCell: CGFloat = 44

    let game: GameState
    let showMines: Bool
    let zoomed: Bool
    let canZoom: Bool
    let focusCell: Int
    let flagTargets: Set<Int>
    let onZoom: (Bool) -> Void
    let onOpen: (Int) -> Void
    let onFlag: (Int) -> Void

    var body: some View {
        GeometryReader { proxy in
            let columns = CGFloat(game.board.columns)
            let fitted = min((proxy.size.width - Self.gap * (columns + 1)) / columns, Self.maxCell)
            let cell = zoomed ? Self.zoomedCell : fitted
            Group {
                if zoomed {
                    ScrollViewReader { reader in
                        ScrollView([.horizontal, .vertical]) {
                            grid(cell)
                        }
                        .onAppear { reader.scrollTo(focusCell, anchor: .center) }
                    }
                } else {
                    ScrollView(.vertical) {
                        grid(cell).frame(maxWidth: .infinity)
                    }
                }
            }
            .simultaneousGesture(
                MagnifyGesture(minimumScaleDelta: 0.15)
                    .onEnded { value in
                        if value.magnification >= 1.15 {
                            onZoom(true)
                        } else if value.magnification <= 0.85 {
                            onZoom(false)
                        }
                    },
                including: canZoom ? .all : .subviews
            )
        }
    }

    private func grid(_ size: CGFloat) -> some View {
        VStack(spacing: Self.gap) {
            ForEach(0..<game.board.rows, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(0..<game.board.columns, id: \.self) { column in
                        cellView(row * game.board.columns + column, row: row, column: column, size: size).id(
                            row * game.board.columns + column)
                    }
                }
            }
        }
        .padding(Self.gap)
        .background(MinesColors.line, in: .rect(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("board")
    }

    private func cellView(_ cell: Int, row: Int, column: Int, size: CGFloat) -> some View {
        let opened = game.opened[cell]
        let flagged = game.flagged[cell]
        let mine = game.board.mines[cell]
        let number = game.board.mineCount(cell)
        let hinted = (game.hint?.cells.contains(cell) ?? false) || flagTargets.contains(cell)
        return ZStack {
            RoundedRectangle(cornerRadius: 3).fill(background(cell, opened: opened, flagged: flagged, mine: mine))
            if hinted {
                RoundedRectangle(cornerRadius: 3).stroke(MinesColors.hint, lineWidth: 3)
            }
            if opened && number > 0 {
                Text("\(number)").font(.system(size: size * 0.55, weight: .bold)).foregroundStyle(MinesColors.numbers[number - 1])
            } else if !opened && flagged {
                PuzzleIcon.image("flag.fill").resizable().frame(width: size * 0.6, height: size * 0.6).foregroundStyle(MinesColors.flag)
            } else if !opened && (showMines || cell == game.exploded) && mine {
                Circle().fill(MinesColors.mine).frame(width: size * 0.45, height: size * 0.45)
            }
        }
        .frame(width: size, height: size)
        .contentShape(.rect)
        .onTapGesture { onOpen(cell) }
        .onLongPressGesture(minimumDuration: 0.4) { onFlag(cell) }
        .accessibilityElement()
        .accessibilityLabel(
            "Row \(row + 1), column \(column + 1), "
                + state(cell, opened: opened, flagged: flagged, mine: mine, number: number)
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Flag") { onFlag(cell) }
        .accessibilityIdentifier("cell_r\(row + 1)c\(column + 1)")
    }

    private func background(_ cell: Int, opened: Bool, flagged: Bool, mine: Bool) -> Color {
        if cell == game.exploded {
            return MinesColors.exploded
        }
        if opened {
            return MinesColors.open
        }
        if flagged && showMines && !mine {
            return MinesColors.wrong.opacity(0.4)
        }
        return MinesColors.hidden
    }

    private func state(_ cell: Int, opened: Bool, flagged: Bool, mine: Bool, number: Int) -> String {
        if opened {
            return number > 0 ? "\(number)" : "open"
        }
        if flagged {
            return "flagged"
        }
        return (showMines || cell == game.exploded) && mine ? "mine" : "hidden"
    }
}

struct MinesGameIcon: View {
    var body: some View {
        SwiftUI.Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                number(1)
                RoundedRectangle(cornerRadius: 5).fill(MinesColors.hidden).frame(width: 26, height: 26)
                    .overlay { PuzzleIcon.image("flag.fill").resizable().frame(width: 16, height: 16).foregroundStyle(MinesColors.flag) }
            }
            GridRow {
                number(2)
                RoundedRectangle(cornerRadius: 5).fill(MinesColors.hidden).frame(width: 26, height: 26)
            }
        }
        .accessibilityHidden(true)
    }

    private func number(_ value: Int) -> some View {
        RoundedRectangle(cornerRadius: 5).fill(MinesColors.open).frame(width: 26, height: 26)
            .overlay { Text("\(value)").font(.system(size: 14, weight: .bold)).foregroundStyle(MinesColors.numbers[value - 1]) }
    }
}
