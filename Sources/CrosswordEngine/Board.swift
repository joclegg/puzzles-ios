public let sizes = [11, 13, 15, 4, 5, 6]

public let squareSizes = [11, 13, 15]

public let hexSizes = [4, 5, 6]

public func modeSizeName(_ size: Int) -> String {
    switch size {
    case 4:
        "Easy"
    case 5:
        "Medium"
    case 6:
        "Hard"
    default:
        sizeName(size)
    }
}

public let blockMark: Character = "#"

public let emptyMark: Character = "."

let hexPrefix = "h"

public func sizeName(_ size: Int) -> String {
    switch size {
    case 11:
        "Small"
    case 13:
        "Medium"
    case 15:
        "Large"
    case 4:
        "Hex easy"
    case 5:
        "Hex medium"
    case 6:
        "Hex hard"
    default:
        "\(size) x \(size)"
    }
}

public enum Direction: Int, Sendable, Equatable, Hashable, CaseIterable {
    case across
    case down
    case downLeft

    public func name(isHex: Bool) -> String {
        switch self {
        case .across: "Across"
        case .down: isHex ? "Down right" : "Down"
        case .downLeft: "Down left"
        }
    }

    public var tag: String {
        switch self {
        case .across: "across"
        case .down: "down"
        case .downLeft: "downleft"
        }
    }
}

public struct Coord: Sendable, Equatable, Hashable {
    public let row: Int
    public let column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

public struct Word: Sendable, Equatable, Hashable {
    public let number: Int
    public let direction: Direction
    public let cells: [Int]

    public init(number: Int, direction: Direction, cells: [Int]) {
        self.number = number
        self.direction = direction
        self.cells = cells
    }

    public init(number: Int, isAcross: Bool, cells: [Int]) {
        self.init(number: number, direction: isAcross ? .across : .down, cells: cells)
    }

    public var isAcross: Bool {
        direction == .across
    }

    public func label(isHex: Bool) -> String {
        "\(number) \(direction.name(isHex: isHex))"
    }

    public var label: String {
        label(isHex: false)
    }
}

public func hexCells(radius: Int) -> [(q: Int, r: Int)] {
    var cells: [(q: Int, r: Int)] = []
    for r in -radius...radius {
        for q in max(-radius, -radius - r)...min(radius, radius - r) {
            cells.append((q, r))
        }
    }
    return cells
}

public struct Puzzle: Sendable, Equatable {
    public let size: Int
    public let isHex: Bool
    public let solution: [Character]
    public let isWhite: [Bool]
    public let numbers: [Int: Int]
    public let words: [Word]
    public let directions: [Direction]
    public let coords: [Coord]
    let next: [Direction: [Int]]
    let previous: [Direction: [Int]]
    let wordIndex: [Direction: [Int: Int]]

    public init(size: Int, solution: [Character], isHex: Bool = false) {
        self.size = size
        self.isHex = isHex
        self.solution = solution
        let isWhite = solution.map { $0 != blockMark }
        self.isWhite = isWhite
        let directions: [Direction] = isHex ? Direction.allCases : [.across, .down]
        self.directions = directions
        let coords: [Coord] =
            isHex
            ? hexCells(radius: size).map { Coord(row: $0.r + size, column: 2 * $0.q + $0.r + 2 * size) }
            : solution.indices.map { Coord(row: $0 / size, column: $0 % size) }
        self.coords = coords
        var index: [Coord: Int] = [:]
        for (cell, coord) in coords.enumerated() {
            index[coord] = cell
        }
        func steps(_ direction: Direction, _ by: Int) -> [Int] {
            let delta: (Int, Int) =
                switch direction {
                case .across: (0, isHex ? 2 : 1)
                case .down: (1, isHex ? 1 : 0)
                case .downLeft: (1, -1)
                }
            return coords.map { coord in
                let target = Coord(row: coord.row + delta.0 * by, column: coord.column + delta.1 * by)
                if !isHex && !((0..<size).contains(target.row) && (0..<size).contains(target.column)) {
                    return -1
                }
                return index[target] ?? -1
            }
        }
        var next: [Direction: [Int]] = [:]
        var previous: [Direction: [Int]] = [:]
        for direction in directions {
            next[direction] = steps(direction, 1)
            previous[direction] = steps(direction, -1)
        }
        self.next = next
        self.previous = previous
        let minimum = isHex ? 3 : 2
        func run(_ start: Int, _ direction: Direction) -> [Int] {
            var cells: [Int] = []
            var cell = start
            let line = next[direction] ?? []
            while cell >= 0 && isWhite[cell] {
                cells.append(cell)
                cell = line[cell]
            }
            return cells
        }
        func starts(_ cell: Int, _ direction: Direction) -> Bool {
            let before = previous[direction]?[cell] ?? -1
            if before >= 0 && isWhite[before] {
                return false
            }
            return run(cell, direction).count >= minimum
        }
        var numbers: [Int: Int] = [:]
        var byDirection: [Direction: [Word]] = [:]
        var number = 1
        for cell in solution.indices where isWhite[cell] {
            let starting = directions.filter { starts(cell, $0) }
            guard !starting.isEmpty else {
                continue
            }
            numbers[cell] = number
            for direction in starting {
                byDirection[direction, default: []].append(
                    Word(number: number, direction: direction, cells: run(cell, direction)))
            }
            number += 1
        }
        self.numbers = numbers
        let words = directions.flatMap { byDirection[$0] ?? [] }
        self.words = words
        var wordIndex: [Direction: [Int: Int]] = [:]
        for (position, word) in words.enumerated() {
            for cell in word.cells {
                wordIndex[word.direction, default: [:]][cell] = position
            }
        }
        self.wordIndex = wordIndex
    }

    public var acrossWord: [Int: Int] {
        wordIndex[.across] ?? [:]
    }

    public var downWord: [Int: Int] {
        wordIndex[.down] ?? [:]
    }

    public func wordIndex(at cell: Int, direction: Direction) -> Int? {
        wordIndex[direction]?[cell]
    }

    public func step(from cell: Int, direction: Direction, by: Int) -> Int? {
        let line = by > 0 ? next[direction] : previous[direction]
        guard let target = line?[cell], target >= 0 else {
            return nil
        }
        return target
    }

    public static func == (lhs: Puzzle, rhs: Puzzle) -> Bool {
        lhs.size == rhs.size && lhs.isHex == rhs.isHex && lhs.solution == rhs.solution
    }

    public func answer(_ word: Word) -> String {
        String(word.cells.map { solution[$0] })
    }

    public func encode() -> String {
        "\(isHex ? hexPrefix : "")\(size);\(String(solution))"
    }

    public static func decode(_ text: String) -> Puzzle? {
        let parts = text.split(separator: ";", omittingEmptySubsequences: false)
        guard parts.count >= 2 else {
            return nil
        }
        let head = String(parts[0])
        let isHex = head.hasPrefix(hexPrefix)
        guard let size = Int(isHex ? String(head.dropFirst(hexPrefix.count)) : head), size > 0 else {
            return nil
        }
        let solution = Array(parts[1])
        let count = isHex ? 3 * size * (size + 1) + 1 : size * size
        guard solution.count == count, solution.allSatisfy({ $0 == blockMark || isLetter($0) }) else {
            return nil
        }
        return Puzzle(size: size, solution: solution, isHex: isHex)
    }
}

public func isLetter(_ character: Character) -> Bool {
    guard let ascii = character.asciiValue else {
        return false
    }
    return (65...90).contains(ascii)
}

public enum ClueBook {
    public static func parse(_ lines: [String]) -> [String: String] {
        var clues: [String: String] = [:]
        for line in lines {
            guard let separator = line.firstIndex(of: ";") else {
                continue
            }
            let word = String(line[..<separator])
            let clue = String(line[line.index(after: separator)...])
            if !word.isEmpty && !clue.isEmpty {
                clues[word] = clue
            }
        }
        return clues
    }

    public static func text(for word: Word, in puzzle: Puzzle, clues: [String: String]) -> String {
        let clue = clues[puzzle.answer(word)] ?? ""
        return "\(clue) (\(word.cells.count))"
    }
}
