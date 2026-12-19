public enum Tile: Character, Sendable, CaseIterable {
    case empty = "."
    case red = "R"
    case blue = "B"
    case yellow = "Y"

    public var code: Character {
        rawValue
    }

    public var other: Tile {
        switch self {
        case .red:
            .blue
        case .blue:
            .red
        case .yellow:
            .yellow
        case .empty:
            .empty
        }
    }

    public var next: Tile {
        switch self {
        case .empty:
            .red
        case .red:
            .blue
        case .blue, .yellow:
            .empty
        }
    }

    public var hexNext: Tile {
        switch self {
        case .empty:
            .red
        case .red:
            .blue
        case .blue:
            .yellow
        case .yellow:
            .empty
        }
    }
}

public let squareSizes = [4, 6, 8, 10, 12]
public let sizes = squareSizes + [hexSize, hexEasySize, hexHardSize]

public let hexEasySize = 5
public let hexHardSize = 9
public let hexSizes = [hexEasySize, hexSize, hexHardSize]

public func twoToneLabel(_ size: Int) -> String {
    switch size {
    case hexEasySize: "Hex easy"
    case hexSize: "Hex medium"
    case hexHardSize: "Hex hard"
    default: "\(size) x \(size)"
    }
}

public func twoToneModeLabel(_ size: Int) -> String {
    switch size {
    case hexEasySize: "Easy"
    case hexSize: "Medium"
    case hexHardSize: "Hard"
    default: "\(size) x \(size)"
    }
}

public struct Line: Sendable, Hashable {
    public let isRow: Bool
    public let index: Int

    public init(isRow: Bool, index: Int) {
        self.isRow = isRow
        self.index = index
    }
}

public struct Grid: Sendable, Hashable {
    public static let run = 3

    public let size: Int
    public let tiles: [Tile]
    public let hex: Bool

    public init(size: Int, tiles: [Tile], hex: Bool = false) {
        precondition(hex || Grid.isValid(size: size, count: tiles.count), "A grid needs an even size and size x size tiles")
        self.size = size
        self.tiles = tiles
        self.hex = hex
    }

    public static func empty(size: Int) -> Grid {
        Grid(size: size, tiles: [Tile](repeating: .empty, count: size * size))
    }

    public static func parse(size: Int, text: String, hex: Bool = false) -> Grid? {
        var tiles: [Tile] = []
        for character in text where !character.isWhitespace {
            guard let tile = Tile(rawValue: character) else {
                return nil
            }
            tiles.append(tile)
        }
        guard hex ? tiles.count % size == 0 : isValid(size: size, count: tiles.count) else {
            return nil
        }
        return Grid(size: size, tiles: tiles, hex: hex)
    }

    private static func isValid(size: Int, count: Int) -> Bool {
        size % 2 == 0 && count == size * size
    }

    public var lines: [Line] {
        (0..<size).flatMap { [Line(isRow: true, index: $0), Line(isRow: false, index: $0)] }
    }

    public var isFull: Bool {
        !tiles.contains(.empty)
    }

    public func cellsOf(_ line: Line) -> [Int] {
        (0..<size).map { position in
            line.isRow ? line.index * size + position : position * size + line.index
        }
    }

    public func tilesOf(_ line: Line) -> [Tile] {
        cellsOf(line).map { tiles[$0] }
    }

    public func with(cell: Int, tile: Tile) -> Grid {
        var updated = tiles
        updated[cell] = tile
        return Grid(size: size, tiles: updated, hex: hex)
    }

    public func brokenCells() -> Set<Int> {
        if hex {
            return Hex.broken(self)
        }
        var broken = Set<Int>()
        for line in lines {
            let cells = cellsOf(line)
            let lineTiles = tilesOf(line)
            for start in stride(from: 0, through: size - Grid.run, by: 1) {
                let run = lineTiles[start..<(start + Grid.run)]
                if run.first != .empty && run.allSatisfy({ $0 == run.first }) {
                    broken.formUnion(cells[start..<(start + Grid.run)])
                }
            }
            for tile in [Tile.red, Tile.blue] where lineTiles.count(where: { $0 == tile }) > size / 2 {
                broken.formUnion(cells.filter { tiles[$0] == tile })
            }
            if !lineTiles.contains(.empty) && hasTwin(of: line, tiles: lineTiles) {
                broken.formUnion(cells)
            }
        }
        return broken
    }

    public func encode() -> String {
        String(tiles.map(\.code))
    }

    func hasTwin(of line: Line, tiles lineTiles: [Tile]) -> Bool {
        lines.contains { $0 != line && $0.isRow == line.isRow && tilesOf($0) == lineTiles }
    }
}
