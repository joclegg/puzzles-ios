import ChessEngine
import SwiftUI

struct ChessPieceImage: View {
    let piece: Character

    var body: some View {
        Image(Self.assetName(piece)).resizable().scaledToFit()
    }

    static func assetName(_ piece: Character) -> String {
        "chess_\(side(of: piece) == .white ? "w" : "b")\(piece.uppercased())"
    }

    static func name(_ piece: Character) -> String {
        let type =
            switch Character(piece.lowercased()) {
            case "p":
                "pawn"
            case "n":
                "knight"
            case "b":
                "bishop"
            case "r":
                "rook"
            case "q":
                "queen"
            default:
                "king"
            }
        return "\(side(of: piece) == .white ? "white" : "black") \(type)"
    }
}

struct ChessBoardState {
    let position: Position
    let orientation: Side
    var selected: Int?
    var targets: [Int] = []
    var lastMove: String?
    var wrong: String?
    var hint: Hint?
    var showCoordinates = true
    var enabled = true

    static func squares(_ orientation: Side) -> [Int] {
        (0..<64).map { index in
            let row = index / 8
            let column = index % 8
            return orientation == .white ? (7 - row) * 8 + column : row * 8 + (7 - column)
        }
    }

    static func isLight(_ square: Int) -> Bool {
        (square / 8 + square % 8) % 2 == 1
    }

    func label(_ square: Int) -> String {
        var parts = [squareName(square)]
        if let piece = position.board[square] {
            parts.append(ChessPieceImage.name(piece))
        }
        if selected == square {
            parts.append("selected")
        }
        if let hint, hint.from == square || hint.to == square {
            parts.append("hint")
        }
        if targets.contains(square) {
            parts.append("can move here")
        }
        return parts.joined(separator: ", ")
    }
}

struct ChessBoardView: View {
    let board: ChessBoardState
    let onSquare: (Int) -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let squares = ChessBoardState.squares(board.orientation)
        VStack(spacing: 0) {
            ForEach(0..<8, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { column in
                        square(squares[row * 8 + column], rankLabel: column == 0, fileLabel: row == 7)
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("board")
    }

    private func square(_ square: Int, rankLabel: Bool, fileLabel: Bool) -> some View {
        let colors = ChessColors.of(scheme)
        let light = ChessBoardState.isLight(square)
        let ink = light ? colors.dark : colors.light
        let last = board.lastMove.flatMap(Move.parse)
        let wrong = board.wrong.flatMap(Move.parse)
        let isHint = board.hint.map { $0.from == square || $0.to == square } ?? false
        let isTarget = board.targets.contains(square)
        let piece = board.position.board[square]
        return Button {
            onSquare(square)
        } label: {
            ZStack {
                Rectangle().fill(light ? colors.light : colors.dark)
                if let last, last.from == square || last.to == square {
                    Rectangle().fill(colors.last)
                }
                if let wrong, wrong.from == square || wrong.to == square {
                    Rectangle().fill(colors.wrong)
                }
                if board.selected == square {
                    Rectangle().fill(colors.selected)
                }
                if isHint {
                    Rectangle().strokeBorder(colors.hint, lineWidth: 4)
                }
                if let piece {
                    ChessPieceImage(piece: piece).padding(3)
                }
                if isTarget {
                    if piece == nil {
                        Circle().fill(colors.move).scaleEffect(0.3)
                    } else {
                        Circle().strokeBorder(colors.move, lineWidth: 5).padding(2)
                    }
                }
                if board.showCoordinates && rankLabel {
                    Text("\(square / 8 + 1)")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(ink)
                        .padding(.leading, 3)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                if board.showCoordinates && fileLabel {
                    Text(String(squareName(square).prefix(1)))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(ink)
                        .padding(.trailing, 3)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!board.enabled)
        .accessibilityLabel(board.label(square))
        .accessibilityAddTraits(board.selected == square ? .isSelected : [])
        .accessibilityIdentifier("square_\(squareName(square))")
    }
}
