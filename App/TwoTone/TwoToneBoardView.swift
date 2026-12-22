import SwiftUI
import TwoToneEngine

struct TwoToneBoardView: View {
    private static let gap: CGFloat = 5

    let grid: TwoToneEngine.Grid
    let marks: BoardMarks
    let showGivens: Bool
    let onTile: (Int) -> Void

    var body: some View {
        if grid.hex {
            hexBoard
        } else {
            squareBoard
        }
    }

    private var hexBoard: some View {
        let columns = grid.size
        let rows = grid.tiles.count / columns
        let across = CGFloat(columns) + 0.5
        let down = CGFloat(rows) * 1.1547 - CGFloat(rows - 1) * 0.2887
        return GeometryReader { proxy in
            let cell = proxy.size.width / across
            VStack(alignment: .leading, spacing: -cell * 0.2887) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<columns, id: \.self) { column in
                            tile(row * columns + column, row: row + 1, column: column + 1, hex: true)
                                .padding(.horizontal, Self.gap / 4)
                                .frame(width: cell, height: cell * 1.1547)
                        }
                    }
                    .padding(.leading, row % 2 == 1 ? cell / 2 : 0)
                }
            }
        }
        .aspectRatio(across / down, contentMode: .fit)
    }

    private var squareBoard: some View {
        VStack(spacing: Self.gap) {
            ForEach(0..<grid.size, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(0..<grid.size, id: \.self) { column in
                        tile(row * grid.size + column, row: row + 1, column: column + 1)
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func tile(_ cell: Int, row: Int, column: Int, hex: Bool = false) -> some View {
        let tile = grid.tiles[cell]
        let given = marks.givens.contains(cell)
        return ZStack {
            Button {
                onTile(cell)
            } label: {
                TwoToneTileFace(face: face(tile, cell), edge: edge(tile, cell), outline: outline(cell), hex: hex)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tile_r\(row)c\(column)")
            .accessibilityLabel("Row \(row), column \(column)")
            .accessibilityValue(describe(tile, cell: cell, given: given))
            if given && showGivens {
                Circle()
                    .fill(.white.opacity(0.6))
                    .frame(width: 6, height: 6)
                    .allowsHitTesting(false)
                    .accessibilityElement()
                    .accessibilityLabel("Starting tile")
                    .accessibilityIdentifier("given_marker")
            }
        }
    }

    private func describe(_ tile: Tile, cell: Int, given: Bool) -> String {
        var parts = [tile == .red ? "Red" : tile == .blue ? "Blue" : tile == .yellow ? "Yellow" : "Empty"]
        if given {
            parts.append("starting tile")
        }
        if marks.broken.contains(cell) {
            parts.append("breaks a rule")
        }
        if marks.wrong.contains(cell) {
            parts.append("wrong colour")
        }
        if marks.hintTargets.contains(cell) {
            parts.append("hinted")
        }
        return parts.joined(separator: ", ")
    }

    private func face(_ tile: Tile, _ cell: Int) -> Color {
        switch tile {
        case .red:
            TwoToneColors.red
        case .blue:
            TwoToneColors.blue
        case .yellow:
            TwoToneColors.yellow
        case .empty:
            marks.hintLine.contains(cell) ? TwoToneColors.hintLine : TwoToneColors.emptyTile
        }
    }

    private func edge(_ tile: Tile, _ cell: Int) -> Color {
        switch tile {
        case .red:
            TwoToneColors.redEdge
        case .blue:
            TwoToneColors.blueEdge
        case .yellow:
            TwoToneColors.yellowEdge
        case .empty:
            face(tile, cell)
        }
    }

    private func outline(_ cell: Int) -> Color? {
        if marks.hintTargets.contains(cell) {
            return TwoToneColors.hintTarget
        }
        if marks.hintTwin.contains(cell) {
            return TwoToneColors.hintTarget
        }
        if marks.broken.contains(cell) || marks.wrong.contains(cell) {
            return TwoToneColors.broken
        }
        return nil
    }
}

private struct TwoToneTileFace: View {
    private static let faceFraction: CGFloat = 0.9

    let face: Color
    let edge: Color
    let outline: Color?
    var hex = false

    private var shape: AnyShape {
        hex ? AnyShape(TwoToneHexagon()) : AnyShape(RoundedRectangle(cornerRadius: 6))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                shape.fill(hex ? face : edge)
                if !hex {
                    shape.fill(face).frame(height: proxy.size.height * Self.faceFraction)
                }
                if let outline {
                    shape.stroke(outline, lineWidth: 3)
                }
            }
        }
        .contentShape(shape)
    }
}

private struct TwoToneHexagon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.25))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.75))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.75))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.25))
        path.closeSubpath()
        return path
    }
}

struct TwoToneColourPicker: View {
    @Binding var colour: Tile
    var hex = false

    var body: some View {
        HStack(spacing: 20) {
            option(.red, TwoToneColors.red, "Red", "colour_red")
            option(.blue, TwoToneColors.blue, "Blue", "colour_blue")
            if hex {
                option(.yellow, TwoToneColors.yellow, "Yellow", "colour_yellow")
            }
        }
    }

    private func option(_ tile: Tile, _ fill: Color, _ name: String, _ tag: String) -> some View {
        Button {
            colour = tile
        } label: {
            RoundedRectangle(cornerRadius: 10)
                .fill(fill)
                .frame(width: 56, height: 56)
                .overlay {
                    if colour == tile {
                        RoundedRectangle(cornerRadius: 10).strokeBorder(.primary, lineWidth: 3)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityIdentifier(tag)
        .accessibilityAddTraits(colour == tile ? .isSelected : [])
    }
}
