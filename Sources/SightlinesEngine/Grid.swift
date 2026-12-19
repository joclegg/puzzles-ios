public enum Dot: Character, Sendable, CaseIterable {
    case empty = "."
    case blue = "B"
    case red = "R"

    public var code: Character {
        rawValue
    }

    public var next: Dot {
        switch self {
        case .empty:
            .blue
        case .blue:
            .red
        case .red:
            .empty
        }
    }
}

public let hexSize = 10
public let hexColumns = 7
public let hexRows = 12
let hexShape = "h"

public let squareSizes = Array(4...9)
public let sizes = squareSizes + [hexSize, hexEasySize, hexHardSize]
public let hexDimensions: [Int: (columns: Int, rows: Int)] = [
    hexEasySize: (5, 8), hexSize: (hexColumns, hexRows), hexHardSize: (9, 14),
]

public let hexEasySize = 11
public let hexHardSize = 12
public let hexSizes = [hexEasySize, hexSize, hexHardSize]

public func sightlinesLabel(_ size: Int) -> String {
    switch size {
    case hexEasySize: "Hex easy"
    case hexSize: "Hex medium"
    case hexHardSize: "Hex hard"
    default: "\(size) x \(size)"
    }
}

public func sightlinesModeLabel(_ size: Int) -> String {
    switch size {
    case hexEasySize: "Easy"
    case hexSize: "Medium"
    case hexHardSize: "Hard"
    default: "\(size) x \(size)"
    }
}

public enum Direction: Sendable, CaseIterable {
    case up
    case down
    case left
    case right
    case hexEast
    case hexWest
    case hexSouthEast
    case hexNorthWest
    case hexNorthEast
    case hexSouthWest

    public static let square: [Direction] = [.up, .down, .left, .right]
    public static let hex: [Direction] = [.hexEast, .hexWest, .hexSouthEast, .hexNorthWest, .hexNorthEast, .hexSouthWest]

    var index: Int {
        switch self {
        case .up: 0
        case .down: 1
        case .left: 2
        case .right: 3
        case .hexEast: 4
        case .hexWest: 5
        case .hexSouthEast: 6
        case .hexNorthWest: 7
        case .hexNorthEast: 8
        case .hexSouthWest: 9
        }
    }

    public var rowStep: Int {
        switch self {
        case .up, .hexNorthWest, .hexNorthEast:
            -1
        case .down, .hexSouthEast, .hexSouthWest:
            1
        case .left, .right, .hexEast, .hexWest:
            0
        }
    }

    public var colStep: Int {
        switch self {
        case .left, .hexWest, .hexSouthWest:
            -1
        case .right, .hexEast, .hexNorthEast:
            1
        case .up, .down, .hexSouthEast, .hexNorthWest:
            0
        }
    }
}

final class RayTable: Sendable {
    let rays: [[[Int]]]

    init(size: Int, count: Int, hex: Bool) {
        let directions = hex ? Direction.hex : Direction.square
        rays = (0..<count).map { cell in
            Direction.allCases.map { direction in
                directions.contains(direction) ? RayTable.ray(cell, direction: direction, size: size, count: count, hex: hex) : []
            }
        }
    }

    private static func ray(_ cell: Int, direction: Direction, size: Int, count: Int, hex: Bool) -> [Int] {
        if hex {
            return hexRay(cell, direction: direction, size: size, count: count)
        }
        var cells: [Int] = []
        var row = cell / size + direction.rowStep
        var col = cell % size + direction.colStep
        while (0..<size).contains(row) && (0..<size).contains(col) {
            cells.append(row * size + col)
            row += direction.rowStep
            col += direction.colStep
        }
        return cells
    }

    private static func hexRay(_ cell: Int, direction: Direction, size: Int, count: Int) -> [Int] {
        let rows = count / size
        var cells: [Int] = []
        var row = cell / size
        var axial = cell % size - row / 2
        while true {
            row += direction.rowStep
            axial += direction.colStep
            let col = axial + (row < 0 ? -1 : row / 2)
            guard (0..<rows).contains(row), (0..<size).contains(col) else {
                return cells
            }
            cells.append(row * size + col)
        }
    }
}

public struct Grid: Sendable, Hashable {
    public let size: Int
    public let dots: [Dot]
    public let hex: Bool
    private let table: RayTable

    public init(size: Int, dots: [Dot], hex: Bool = false) {
        precondition(hex ? dots.count % size == 0 : dots.count == size * size, "A grid needs size x size dots")
        self.init(size: size, dots: dots, hex: hex, table: RayTable(size: size, count: dots.count, hex: hex))
    }

    private init(size: Int, dots: [Dot], hex: Bool, table: RayTable) {
        self.size = size
        self.dots = dots
        self.hex = hex
        self.table = table
    }

    public static func == (lhs: Grid, rhs: Grid) -> Bool {
        lhs.size == rhs.size && lhs.hex == rhs.hex && lhs.dots == rhs.dots
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(size)
        hasher.combine(dots)
        hasher.combine(hex)
    }

    public var directions: [Direction] {
        hex ? Direction.hex : Direction.square
    }

    public static func empty(size: Int) -> Grid {
        Grid(size: size, dots: [Dot](repeating: .empty, count: size * size))
    }

    public static func parse(size: Int, text: String, hex: Bool = false) -> Grid? {
        var dots: [Dot] = []
        for character in text where !character.isWhitespace {
            guard let dot = Dot(rawValue: character) else {
                return nil
            }
            dots.append(dot)
        }
        guard hex ? dots.count % size == 0 : dots.count == size * size else {
            return nil
        }
        return Grid(size: size, dots: dots, hex: hex)
    }

    public var isFull: Bool {
        !dots.contains(.empty)
    }

    public func with(cell: Int, dot: Dot) -> Grid {
        var updated = dots
        updated[cell] = dot
        return Grid(size: size, dots: updated, hex: hex, table: table)
    }

    public func ray(_ cell: Int, direction: Direction) -> [Int] {
        table.rays[cell][direction.index]
    }

    public func seen(_ cell: Int, direction: Direction) -> Int {
        count(ray(cell, direction: direction)) { $0 == .blue }
    }

    public func seen(_ cell: Int) -> Int {
        directions.reduce(0) { $0 + seen(cell, direction: $1) }
    }

    public func reach(_ cell: Int, direction: Direction) -> Int {
        count(ray(cell, direction: direction)) { $0 != .red }
    }

    private func count(_ ray: [Int], while keep: (Dot) -> Bool) -> Int {
        var count = 0
        while count < ray.count && keep(dots[ray[count]]) {
            count += 1
        }
        return count
    }

    public func encode() -> String {
        String(dots.map(\.code))
    }
}

public struct Puzzle: Sendable, Equatable {
    private static let radix = 36
    private static let wall: Character = "X"

    public let solution: Grid
    public let numbers: [Int: Int]
    public let walls: Set<Int>

    public init(solution: Grid, numbers: [Int: Int], walls: Set<Int>) {
        self.solution = solution
        self.numbers = numbers
        self.walls = walls
    }

    public var size: Int {
        solution.size
    }

    public var givens: Grid {
        Grid(
            size: size,
            dots: solution.dots.indices.map { cell in
                if numbers[cell] != nil {
                    return .blue
                }
                return walls.contains(cell) ? .red : .empty
            },
            hex: solution.hex
        )
    }

    public func isGiven(_ cell: Int) -> Bool {
        numbers[cell] != nil || walls.contains(cell)
    }

    public func brokenCells(_ grid: Grid) -> Set<Int> {
        Set(
            grid.dots.indices.filter { cell in
                let reach = grid.directions.reduce(0) { $0 + grid.reach(cell, direction: $1) }
                if let number = numbers[cell] {
                    return grid.seen(cell) > number || reach < number
                }
                return grid.dots[cell] == .blue && reach == 0
            }
        )
    }

    public func encode() -> String {
        let clues = solution.dots.indices.map { cell -> String in
            if let number = numbers[cell] {
                return String(number, radix: Puzzle.radix)
            }
            return walls.contains(cell) ? String(Puzzle.wall) : "."
        }
        let shape = solution.hex ? hexShape : ""
        return "\(size)\(shape);\(clues.joined());\(solution.encode())"
    }

    public static func decode(_ text: String) -> Puzzle? {
        let parts = text.split(separator: ";", omittingEmptySubsequences: false)
        let hex = parts.first?.hasSuffix(hexShape) ?? false
        guard parts.count >= 3,
            let size = Int(hex ? parts[0].dropLast() : parts[0]),
            let solution = Grid.parse(size: size, text: String(parts[2]), hex: hex)
        else {
            return nil
        }
        var numbers: [Int: Int] = [:]
        var walls = Set<Int>()
        for (cell, code) in parts[1].enumerated() {
            if code == "." {
                continue
            }
            if code == wall {
                walls.insert(cell)
                continue
            }
            guard let number = Int(String(code), radix: radix) else {
                return nil
            }
            numbers[cell] = number
        }
        return Puzzle(solution: solution, numbers: numbers, walls: walls)
    }
}
