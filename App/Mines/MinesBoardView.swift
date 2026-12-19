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
    var flagTargets: Set<Int> = []
    var selected: Int?
    var notes = Notes()
    let onZoom: (Bool) -> Void
    let onOpen: (Int) -> Void
    let onFlag: (Int) -> Void

    var body: some View {
        GeometryReader { proxy in
            let columns = CGFloat(game.board.columns)
            let across = game.board.hex ? columns + 0.5 : columns
            let fitted = min((proxy.size.width - Self.gap * (columns + 1)) / across, Self.maxCell)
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
        VStack(spacing: game.board.hex ? Self.gap - size * 0.2887 : Self.gap) {
            ForEach(0..<game.board.rows, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(0..<game.board.columns, id: \.self) { column in
                        cellView(row * game.board.columns + column, row: row, column: column, size: size).id(
                            row * game.board.columns + column)
                    }
                }
                .padding(.leading, game.board.hex && row % 2 == 1 ? size / 2 : 0)
                .padding(.trailing, game.board.hex && row % 2 == 0 ? size / 2 : 0)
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
        let shape = game.board.hex ? AnyShape(HexagonShape()) : AnyShape(RoundedRectangle(cornerRadius: 3))
        return ZStack {
            shape.fill(background(cell, opened: opened, flagged: flagged, mine: mine))
            if hinted {
                shape.stroke(MinesColors.hint, lineWidth: 3)
            } else if selected == cell {
                shape.stroke(Color.primary, lineWidth: 3)
            }
            if opened && number > 0 {
                Text("\(number)").font(.system(size: size * 0.55, weight: .bold)).foregroundStyle(MinesColors.numbers[number - 1])
            } else if !opened && flagged {
                PuzzleIcon.image("flag.fill").resizable().frame(width: size * 0.6, height: size * 0.6).foregroundStyle(MinesColors.flag)
            } else if !opened && (showMines || cell == game.exploded) && mine {
                Circle().fill(MinesColors.mine).frame(width: size * 0.45, height: size * 0.45)
            }
            noteMarks(cell, column: column)
        }
        .frame(width: size, height: game.board.hex ? size * 1.1547 : size)
        .contentShape(shape)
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

    @ViewBuilder
    private func noteMarks(_ cell: Int, column: Int) -> some View {
        if notes.marks.contains(where: { $0.cell == cell }) || notes.cages.contains(where: { $0.cell == cell }) {
            let present = MinesColors.notes.indices.filter {
                notes.marks.contains(Note(colour: $0, cell: cell)) || notes.cages.contains(Note(colour: $0, cell: cell))
            }
            let hex = game.board.hex
            ZStack {
                if let first = MinesColors.notes.indices.first(where: { notes.marks.contains(Note(colour: $0, cell: cell)) }) {
                    if hex {
                        HexagonShape().fill(MinesColors.notes[first].opacity(0.35))
                    } else {
                        RoundedRectangle(cornerRadius: 3).fill(MinesColors.notes[first].opacity(0.35))
                    }
                }
                ForEach(present, id: \.self) { colour in
                    let depth = CGFloat(present.firstIndex(of: colour) ?? 0)
                    let inset = depth * 3 + 1.5
                    let marked = notes.marks.contains(Note(colour: colour, cell: cell))
                    if hex {
                        HexNoteEdges(edges: marked ? Array(repeating: true, count: 6) : hexCageEdges(cell, colour: colour))
                            .stroke(MinesColors.notes[colour], style: StrokeStyle(lineWidth: 3, dash: marked ? [] : [4.5, 3]))
                            .padding(inset)
                    } else if marked {
                        Rectangle().stroke(MinesColors.notes[colour], lineWidth: 3).padding(inset)
                    } else {
                        CageEdges(edges: cageEdges(cell, column: column, colour: colour))
                            .stroke(MinesColors.notes[colour], style: StrokeStyle(lineWidth: 3, dash: [4.5, 3]))
                            .padding(inset)
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func hexCageEdges(_ cell: Int, colour: Int) -> [Bool] {
        let columns = game.board.columns
        let rows = game.board.rows
        let row = cell / columns
        let column = cell % columns
        let shift = row % 2
        let neighbours = [
            (row - 1, column + shift), (row, column + 1), (row + 1, column + shift),
            (row + 1, column + shift - 1), (row, column - 1), (row - 1, column + shift - 1),
        ]
        return neighbours.map { r, c in
            r < 0 || r >= rows || c < 0 || c >= columns || !notes.cages.contains(Note(colour: colour, cell: r * columns + c))
        }
    }

    private func cageEdges(_ cell: Int, column: Int, colour: Int) -> Edge.Set {
        let columns = game.board.columns
        func caged(_ other: Int) -> Bool {
            notes.cages.contains(Note(colour: colour, cell: other))
        }
        var edges: Edge.Set = []
        if !caged(cell - columns) {
            edges.insert(.top)
        }
        if !caged(cell + columns) {
            edges.insert(.bottom)
        }
        if column == 0 || !caged(cell - 1) {
            edges.insert(.leading)
        }
        if column == columns - 1 || !caged(cell + 1) {
            edges.insert(.trailing)
        }
        return edges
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

struct HexNoteEdges: Shape {
    let edges: [Bool]

    func path(in rect: CGRect) -> Path {
        let points = [
            CGPoint(x: rect.midX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY + rect.height / 4),
            CGPoint(x: rect.maxX, y: rect.minY + rect.height * 3 / 4),
            CGPoint(x: rect.midX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.minY + rect.height * 3 / 4),
            CGPoint(x: rect.minX, y: rect.minY + rect.height / 4),
        ]
        var path = Path()
        for (index, edge) in edges.enumerated() where edge {
            path.move(to: points[index])
            path.addLine(to: points[(index + 1) % 6])
        }
        return path
    }
}

struct CageEdges: Shape {
    let edges: Edge.Set

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if edges.contains(.top) {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        }
        if edges.contains(.bottom) {
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        }
        if edges.contains(.leading) {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
        if edges.contains(.trailing) {
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        }
        return path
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

struct HexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height / 4))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 3 / 4))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 3 / 4))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height / 4))
        path.closeSubpath()
        return path
    }
}
