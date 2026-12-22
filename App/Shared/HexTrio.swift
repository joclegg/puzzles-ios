import SwiftUI

struct HexTrio: View {
    struct Cell {
        let fill: Color
        var label = ""
    }

    let cells: [Cell]
    var tiles = false
    var line = Color.clear
    var outline = Color.clear
    var slashed = false
    var labelColour = Color.primary
    var labelFont = Font.system(size: 15, weight: .bold)

    private static let radius: CGFloat = 17
    private static let tileRadius: CGFloat = 13.8
    private static let centres = [CGPoint(x: 28, y: 15.25), CGPoint(x: 13.28, y: 40.75), CGPoint(x: 42.72, y: 40.75)]

    var body: some View {
        ZStack {
            ForEach(cells.indices, id: \.self) { index in
                let shape = Self.path(Self.corners(index, radius: tiles ? Self.tileRadius : Self.radius))
                shape.fill(cells[index].fill)
                shape.stroke(tiles ? cells[index].fill : line, style: StrokeStyle(lineWidth: tiles ? 3.2 : 1, lineJoin: .round))
            }
            if slashed {
                let top = Self.corners(0, radius: Self.radius)
                Path { path in
                    path.move(to: top[5])
                    path.addLine(to: top[2])
                }
                .stroke(line, lineWidth: 1)
            }
            Self.path(Self.edge).stroke(outline, style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
            ForEach(cells.indices, id: \.self) { index in
                Text(cells[index].label).font(labelFont).foregroundStyle(labelColour).position(Self.centres[index])
            }
        }
        .frame(width: 56, height: 56)
        .accessibilityHidden(true)
    }

    private static var edge: [CGPoint] {
        let top = corners(0, radius: radius)
        let left = corners(1, radius: radius)
        let right = corners(2, radius: radius)
        return [top[4], top[5], top[0], top[1], top[2]] + right[1...4] + left[3...5]
    }

    private static func corners(_ index: Int, radius: CGFloat) -> [CGPoint] {
        (0..<6).map { corner in
            let angle = CGFloat(corner) * .pi / 3 - .pi / 2
            return CGPoint(x: centres[index].x + radius * cos(angle), y: centres[index].y + radius * sin(angle))
        }
    }

    private static func path(_ corners: [CGPoint]) -> Path {
        Path { path in
            path.addLines(corners)
            path.closeSubpath()
        }
    }
}
