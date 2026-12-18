import SightlinesEngine
import SwiftUI

struct SightlinesBoardView: View {
    let state: GameState
    let markBroken: Bool
    let showSeen: Bool
    let onDot: (Int) -> Void

    private let gap: CGFloat = 5

    var body: some View {
        if state.grid.hex {
            hexBoard
        } else {
            squareBoard
        }
    }

    private var hexBoard: some View {
        let columns = state.grid.size
        let rows = state.grid.dots.count / columns
        let broken = markBroken ? state.brokenCells : []
        return GeometryReader { proxy in
            let cell = proxy.size.width / (CGFloat(columns) + 0.5)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<columns, id: \.self) { col in
                            let index = row * columns + col
                            dot(index, broken: broken.contains(index), round: true)
                                .padding(gap / 2)
                                .frame(width: cell, height: cell)
                        }
                    }
                    .padding(.leading, row % 2 == 1 ? cell / 2 : 0)
                }
            }
        }
        .aspectRatio((CGFloat(columns) + 0.5) / CGFloat(rows), contentMode: .fit)
    }

    private var squareBoard: some View {
        let size = state.grid.size
        let broken = markBroken ? state.brokenCells : []
        return VStack(spacing: gap) {
            ForEach(0..<size, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<size, id: \.self) { col in
                        let cell = row * size + col
                        dot(cell, broken: broken.contains(cell))
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func dot(_ cell: Int, broken: Bool, round: Bool = false) -> some View {
        SightlinesDotView(
            dot: state.grid.dots[cell],
            number: state.puzzle.numbers[cell],
            seen: showSeen && state.puzzle.numbers[cell] != nil ? state.grid.seen(cell) : nil,
            given: state.puzzle.isGiven(cell),
            shaded: state.hintSight.contains(cell),
            hinted: state.hintTargets.contains(cell),
            broken: broken,
            round: round,
            tag: dotTag(cell: cell, size: state.grid.size),
            onTap: { onDot(cell) }
        )
    }
}

private struct SightlinesDotView: View {
    let dot: Dot
    let number: Int?
    let seen: Int?
    let given: Bool
    let shaded: Bool
    let hinted: Bool
    let broken: Bool
    let round: Bool
    let tag: String
    let onTap: () -> Void

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: round ? 1_000 : 8)
    }

    private var colours: (face: Color, edge: Color) {
        switch dot {
        case .red:
            (SightlinesColors.red, SightlinesColors.redEdge)
        case .blue:
            (SightlinesColors.blue, SightlinesColors.blueEdge)
        case .empty:
            shaded ? (SightlinesColors.hintLine, SightlinesColors.hintLine) : (SightlinesColors.emptyTile, SightlinesColors.emptyTile)
        }
    }

    private var stateText: String {
        var parts = [dot == .blue ? "blue" : dot == .red ? "red" : "empty"]
        if given {
            parts.append("given")
        }
        if broken {
            parts.append("broken")
        }
        if hinted {
            parts.append("hint")
        }
        return parts.joined(separator: ", ")
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .top) {
                shape.fill(colours.edge)
                shape.fill(colours.face).frame(height: proxy.size.height * 0.9)
                    .overlay {
                        if let number {
                            Text("\(number)")
                                .font(.system(size: width * 0.42, weight: .medium))
                                .foregroundStyle(SightlinesColors.number)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if let seen {
                            Text("\(seen)")
                                .font(.system(size: width * 0.42 * 0.42))
                                .foregroundStyle(SightlinesColors.number)
                                .padding(.trailing, 5)
                                .padding(.top, 2)
                                .accessibilityIdentifier("\(tag)_seen")
                        }
                    }
                if hinted {
                    shape.strokeBorder(SightlinesColors.hintTarget, lineWidth: 3)
                } else if broken {
                    shape.strokeBorder(SightlinesColors.broken, lineWidth: 3)
                }
            }
        }
        .contentShape(shape)
        .onTapGesture(perform: onTap)
        .accessibilityElement(children: seen != nil ? .contain : .ignore)
        .accessibilityLabel(number.map { "\($0), \(stateText)" } ?? stateText)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(tag)
    }
}

struct SightlinesColourPicker: View {
    let colour: Dot
    let onPick: (Dot) -> Void

    var body: some View {
        HStack(spacing: 20) {
            option(.red, "Red", "colour_red", SightlinesColors.red)
            option(.blue, "Blue", "colour_blue", SightlinesColors.blue)
        }
    }

    private func option(_ dot: Dot, _ name: String, _ tag: String, _ fill: Color) -> some View {
        Button {
            onPick(dot)
        } label: {
            RoundedRectangle(cornerRadius: 10)
                .fill(fill)
                .frame(width: 56, height: 56)
                .overlay {
                    if colour == dot {
                        RoundedRectangle(cornerRadius: 10).strokeBorder(SightlinesColors.accent, lineWidth: 3)
                    }
                }
        }
        .accessibilityLabel(name)
        .accessibilityAddTraits(colour == dot ? .isSelected : [])
        .accessibilityIdentifier(tag)
    }
}
