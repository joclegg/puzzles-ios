public let noCage = -1

private let maxDigit = 9

public func digitBit(_ digit: Int) -> Int {
    1 << digit
}

public func singleDigit(_ mask: Int) -> Int {
    mask.trailingZeroBitCount
}

public func digitsOf(_ mask: Int) -> [Int] {
    (1...maxDigit).filter { mask & digitBit($0) != 0 }
}

func orderedUnique(_ items: [Int]) -> [Int] {
    var seen = Set<Int>()
    return items.filter { seen.insert($0).inserted }
}

public struct Grid: Sendable, Equatable {
    public static let standard = Grid.square(size: 9, boxRows: 3, boxCols: 3)
    public static let fast = Grid.square(size: 6, boxRows: 2, boxCols: 3)
    public static let hex = Grid.makeHex()

    public let size: Int
    public let boxRows: Int
    public let boxCols: Int
    public let cells: Int
    public let digits: ClosedRange<Int>
    public let allDigits: Int
    public let rows: [[Int]]
    public let cols: [[Int]]
    public let boxes: [[Int]]
    public let houses: [[Int]]
    public let housesOf: [[Int]]
    public let peers: [[Int]]
    public let slots: [[Int]]
    private let rowIndex: [Int]
    private let colIndex: [Int]
    private let boxIndex: [Int]

    public var isHex: Bool {
        !slots.isEmpty
    }

    private init(
        size: Int,
        boxRows: Int,
        boxCols: Int,
        lines: (rows: [[Int]], cols: [[Int]], slants: [[Int]]),
        boxes: [[Int]],
        slots: [[Int]]
    ) {
        let cells = lines.rows.reduce(0) { $0 + $1.count }
        let houses = (lines.rows + lines.cols + lines.slants + boxes).filter { $0.count > 1 }
        let housesOf = (0..<cells).map { cell in houses.indices.filter { houses[$0].contains(cell) } }
        self.size = size
        self.boxRows = boxRows
        self.boxCols = boxCols
        self.cells = cells
        digits = 1...size
        allDigits = (1...size).reduce(0) { $0 | digitBit($1) }
        rows = lines.rows
        cols = lines.cols
        self.boxes = boxes
        self.houses = houses
        self.housesOf = housesOf
        self.slots = slots
        peers = (0..<cells).map { cell in
            (0..<cells).filter { other in
                other != cell && housesOf[cell].contains { houses[$0].contains(other) }
            }
        }
        rowIndex = Grid.index(lines.rows, cells: cells)
        colIndex = Grid.index(lines.cols, cells: cells)
        boxIndex = Grid.index(boxes, cells: cells)
    }

    private static func square(size: Int, boxRows: Int, boxCols: Int) -> Grid {
        let cells = size * size
        let boxesPerRow = size / boxCols
        let boxOf = { (cell: Int) in (cell / size / boxRows) * boxesPerRow + (cell % size) / boxCols }
        let rows = (0..<size).map { row in (0..<size).map { col in row * size + col } }
        let cols = (0..<size).map { col in (0..<size).map { row in row * size + col } }
        let boxes = (0..<size).map { box in (0..<cells).filter { boxOf($0) == box } }
        return Grid(
            size: size,
            boxRows: boxRows,
            boxCols: boxCols,
            lines: (rows, cols, []),
            boxes: boxes,
            slots: []
        )
    }

    private struct Hex: Hashable {
        let q: Int
        let r: Int
    }

    private static func makeHex() -> Grid {
        let centres = [(0, 0), (2, 1), (-1, 3), (-3, 2), (-2, -1), (1, -3), (3, -2)]
        let around = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, -1), (-1, 1)]
        let flowers = centres.map { centre in
            [Hex(q: centre.0, r: centre.1)] + around.map { Hex(q: centre.0 + $0.0, r: centre.1 + $0.1) }
        }
        let hexes = flowers.flatMap { $0 }.sorted { ($0.r, $0.q) < ($1.r, $1.q) }
        var cellOf: [Hex: Int] = [:]
        for (cell, hex) in hexes.enumerated() {
            cellOf[hex] = cell
        }
        let top = hexes[0].r
        let offsetCol = hexes.map { $0.q + floorHalf($0.r - top) }
        let left = offsetCol.min() ?? 0
        let columns = (offsetCol.max() ?? 0) - left + 1
        var slots = [[Int]](
            repeating: [Int](repeating: -1, count: columns),
            count: hexes[hexes.count - 1].r - top + 1
        )
        for (cell, hex) in hexes.enumerated() {
            slots[hex.r - top][offsetCol[cell] - left] = cell
        }
        let lines = [(1, 0), (0, 1), (-1, 1)].map { step in
            hexes
                .filter { cellOf[Hex(q: $0.q - step.0, r: $0.r - step.1)] == nil }
                .map { start in
                    var line: [Int] = []
                    var hex = start
                    while let cell = cellOf[hex] {
                        line.append(cell)
                        hex = Hex(q: hex.q + step.0, r: hex.r + step.1)
                    }
                    return line
                }
        }
        return Grid(
            size: 7,
            boxRows: 0,
            boxCols: 0,
            lines: (lines[0], lines[1], lines[2]),
            boxes: flowers.map { flower in flower.compactMap { cellOf[$0] }.sorted() },
            slots: slots
        )
    }

    private static func floorHalf(_ value: Int) -> Int {
        value >= 0 ? value / 2 : (value - 1) / 2
    }

    private static func index(_ lists: [[Int]], cells: Int) -> [Int] {
        var result = [Int](repeating: 0, count: cells)
        for (index, list) in lists.enumerated() {
            for cell in list {
                result[cell] = index
            }
        }
        return result
    }

    public static func forCellCount(_ cells: Int) -> Grid {
        if cells == standard.cells {
            return standard
        }
        if cells == fast.cells {
            return fast
        }
        if cells == hex.cells {
            return hex
        }
        preconditionFailure("No grid has \(cells) cells")
    }

    public static func == (lhs: Grid, rhs: Grid) -> Bool {
        lhs.cells == rhs.cells
    }

    public func rowOf(_ cell: Int) -> Int {
        rowIndex[cell]
    }

    public func colOf(_ cell: Int) -> Int {
        colIndex[cell]
    }

    public func boxOf(_ cell: Int) -> Int {
        boxIndex[cell]
    }

    public func cellAt(row: Int, col: Int) -> Int {
        row * size + col
    }

    public func sharesHouse(_ a: Int, _ b: Int) -> Bool {
        peers[a].contains(b)
    }

    public func neighbours(_ cell: Int) -> [Int] {
        let last = size - 1
        let row = rowOf(cell)
        let col = colOf(cell)
        var result: [Int] = []
        if row > 0 {
            result.append(cell - size)
        }
        if row < last {
            result.append(cell + size)
        }
        if col > 0 {
            result.append(cell - 1)
        }
        if col < last {
            result.append(cell + 1)
        }
        return result
    }

    public func emptyValues() -> [Int] {
        [Int](repeating: 0, count: cells)
    }
}

public struct Cage: Sendable, Equatable {
    public let cells: [Int]
    public let sum: Int

    public init(cells: [Int], sum: Int) {
        self.cells = cells
        self.sum = sum
    }
}

public struct Puzzle: Sendable, Equatable {
    public let givens: [Int]
    public let solution: [Int]?
    public let cages: [Cage]
    public let cageIndexByCell: [Int]

    public init(givens: [Int], solution: [Int]?, cages: [Cage] = []) {
        precondition(solution == nil || solution?.count == givens.count)
        self.givens = givens
        self.solution = solution
        self.cages = cages
        var index = [Int](repeating: noCage, count: givens.count)
        for (cage, item) in cages.enumerated() {
            for cell in item.cells {
                index[cell] = cage
            }
        }
        cageIndexByCell = index
    }

    public var grid: Grid {
        Grid.forCellCount(givens.count)
    }

    public var isKiller: Bool {
        !cages.isEmpty
    }

    public var givenCount: Int {
        givens.count { $0 != 0 }
    }
}

public enum CodecError: Error, Sendable, Equatable {
    case malformed
}

func parts(_ text: some StringProtocol, separator: Character) -> [String] {
    String(text).split(separator: separator, omittingEmptySubsequences: false).map(String.init)
}

func integer(_ text: String) throws -> Int {
    guard let value = Int(text) else {
        throw CodecError.malformed
    }
    return value
}

public enum PuzzleCodec {
    public static func encode(_ puzzle: Puzzle) -> String {
        let givens = joined(puzzle.givens)
        let solution = puzzle.solution.map(joined) ?? ""
        let cages = puzzle.cages.map { cage in
            "\(cage.sum):\(cage.cells.map(String.init).joined(separator: ","))"
        }
        return "\(givens)|\(solution)|\(cages.joined(separator: ";"))"
    }

    public static func decode(_ line: String) throws -> Puzzle {
        let sections = parts(trimmed(line), separator: "|")
        if sections.count > 3 {
            throw CodecError.malformed
        }
        let filled = sections + [String](repeating: "", count: 3 - sections.count)
        let givens = try digits(filled[0])
        let solution = filled[1].isEmpty ? nil : try digits(filled[1])
        if let solution, solution.count != givens.count {
            throw CodecError.malformed
        }
        let cages = try parts(filled[2], separator: ";").filter { !$0.isEmpty }.map(cage)
        if cages.contains(where: { $0.cells.contains { !givens.indices.contains($0) } }) {
            throw CodecError.malformed
        }
        return Puzzle(givens: givens, solution: solution, cages: cages)
    }

    private static func cage(_ text: String) throws -> Cage {
        let fields = parts(text, separator: ":")
        if fields.count < 2 {
            throw CodecError.malformed
        }
        let cells = try parts(fields[1], separator: ",").map(integer)
        return Cage(cells: cells, sum: try integer(fields[0]))
    }

    private static func digits(_ text: String) throws -> [Int] {
        try text.map { character in
            guard character.isASCII, let digit = character.wholeNumberValue else {
                throw CodecError.malformed
            }
            return digit
        }
    }

    private static func joined(_ digits: [Int]) -> String {
        digits.map(String.init).joined()
    }

    private static func trimmed(_ text: String) -> Substring {
        var result = Substring(text)
        while let first = result.first, first.isWhitespace {
            result.removeFirst()
        }
        while let last = result.last, last.isWhitespace {
            result.removeLast()
        }
        return result
    }
}
