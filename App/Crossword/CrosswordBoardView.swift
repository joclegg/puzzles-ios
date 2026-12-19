import CrosswordEngine
import SwiftUI

struct CrosswordBoardView: View {
    let game: GameState
    let onCell: (Int) -> Void

    @Environment(\.colorScheme) private var scheme

    private var colors: CrosswordColors {
        CrosswordColors.of(scheme)
    }

    var body: some View {
        let size = game.puzzle.size
        let wrong = game.shownWrongCells
        let word = game.highlightedCells
        GeometryReader { proxy in
            let side = (proxy.size.width - 1) / CGFloat(size)
            VStack(spacing: 0) {
                ForEach(0..<size, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<size, id: \.self) { col in
                            let cell = row * size + col
                            Group {
                                if game.puzzle.isWhite[cell] {
                                    whiteCell(cell, row: row, col: col, side: side, wrong: wrong, word: word)
                                } else {
                                    colors.blockMark
                                }
                            }
                            .padding(0.5)
                            .frame(width: side, height: side)
                        }
                    }
                }
            }
            .padding(0.5)
            .background(colors.line)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func whiteCell(_ cell: Int, row: Int, col: Int, side: CGFloat, wrong: Set<Int>, word: Set<Int>) -> some View {
        let entry = game.entries[cell]
        let letter = entry == emptyMark ? "" : String(entry)
        let isWrong = wrong.contains(cell)
        let isSelected = cell == game.selected
        let background = isSelected ? colors.selected : word.contains(cell) ? colors.word : colors.background
        return Button {
            onCell(cell)
        } label: {
            ZStack(alignment: .topLeading) {
                background
                if let number = game.puzzle.numbers[cell] {
                    Text("\(number)")
                        .font(.system(size: side * 0.28))
                        .foregroundStyle(colors.number)
                        .padding(.leading, side * 0.06)
                }
                Text(letter)
                    .font(.system(size: side * 0.6, weight: .medium))
                    .foregroundStyle(isWrong ? colors.wrong : colors.letter)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .offset(y: side * 0.05)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(letter)
        .accessibilityValue(isWrong ? "wrong" : "")
        .accessibilityIdentifier("cell_r\(row + 1)c\(col + 1)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct CrosswordHexBoardView: View {
    let game: GameState
    let onCell: (Int) -> Void

    @Environment(\.colorScheme) private var scheme

    private var colors: CrosswordColors {
        CrosswordColors.of(scheme)
    }

    var body: some View {
        let radius = CGFloat(game.puzzle.size)
        let wrong = game.shownWrongCells
        let word = game.highlightedCells
        let ratio = (2 * radius + 1) * sqrt(3) / (3 * radius + 2)
        GeometryReader { proxy in
            let width = proxy.size.width / (2 * radius + 1)
            let side = width / sqrt(3)
            ZStack(alignment: .topLeading) {
                ForEach(game.puzzle.coords.indices, id: \.self) { cell in
                    if game.puzzle.isWhite[cell] {
                        let coord = game.puzzle.coords[cell]
                        hexCell(cell, coord: coord, width: width, side: side, wrong: wrong, word: word)
                            .frame(width: width, height: side * 2)
                            .position(
                                x: width * CGFloat(coord.column + 1) / 2,
                                y: side + side * 1.5 * CGFloat(coord.row))
                    }
                }
            }
        }
        .aspectRatio(ratio, contentMode: .fit)
    }

    private func hexCell(
        _ cell: Int, coord: Coord, width: CGFloat, side: CGFloat, wrong: Set<Int>, word: Set<Int>
    ) -> some View {
        let entry = game.entries[cell]
        let letter = entry == emptyMark ? "" : String(entry)
        let isWrong = wrong.contains(cell)
        let isSelected = cell == game.selected
        let background = isSelected ? colors.selected : word.contains(cell) ? colors.word : colors.background
        return Button {
            onCell(cell)
        } label: {
            ZStack(alignment: .top) {
                CrosswordHexagon().fill(background)
                CrosswordHexagon().stroke(colors.line, lineWidth: 1)
                if let number = game.puzzle.numbers[cell] {
                    Text("\(number)")
                        .font(.system(size: width * 0.22))
                        .foregroundStyle(colors.number)
                        .padding(.top, side * 0.3)
                }
                Text(letter)
                    .font(.system(size: width * 0.5, weight: .medium))
                    .foregroundStyle(isWrong ? colors.wrong : colors.letter)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .offset(y: side * 0.1)
            }
            .contentShape(CrosswordHexagon())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(letter)
        .accessibilityValue(isWrong ? "wrong" : "")
        .accessibilityIdentifier("cell_r\(coord.row + 1)c\(coord.column + 1)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct CrosswordHexagon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height / 4))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - rect.height / 4))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - rect.height / 4))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height / 4))
        path.closeSubpath()
        return path
    }
}
