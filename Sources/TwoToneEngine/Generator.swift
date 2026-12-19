import PuzzlesCore

public struct Puzzle: Sendable, Equatable {
    public let givens: Grid
    public let solution: Grid

    public init(givens: Grid, solution: Grid) {
        self.givens = givens
        self.solution = solution
    }

    public var size: Int {
        givens.size
    }

    public func isGiven(_ cell: Int) -> Bool {
        givens.tiles[cell] != .empty
    }

    public func encode() -> String {
        "\(size)\(givens.hex ? hexShape : "");\(givens.encode());\(solution.encode())"
    }

    public static func decode(_ text: String) -> Puzzle? {
        let parts = text.split(separator: ";", omittingEmptySubsequences: false)
        let hex = parts.first?.hasSuffix(hexShape) ?? false
        guard parts.count >= 3,
            let size = Int(hex ? parts[0].dropLast() : parts[0]),
            let givens = Grid.parse(size: size, text: String(parts[1]), hex: hex),
            let solution = Grid.parse(size: size, text: String(parts[2]), hex: hex)
        else {
            return nil
        }
        return Puzzle(givens: givens, solution: solution)
    }
}

public enum Generator {
    private static let dailySeedSpread: Int64 = 7_919
    private static let completableFillFrom = CalendarDay(year: 2026, month: 12, day: 12)

    public static func dailySeed(date: CalendarDay, size: Int) -> Int64 {
        Int64(date.daysSinceEpoch) * dailySeedSpread + Int64(size)
    }

    public static func daily(date: CalendarDay, size: Int) -> Puzzle {
        generate(size: size, seed: dailySeed(date: date, size: size), legacy: date < completableFillFrom)
    }

    public static func generate(size: Int, seed: Int64, legacy: Bool = false) -> Puzzle {
        if hexDimensions[size] != nil {
            return Hex.generate(seed: seed, size: size)
        }
        var random = XorWowRandom(seed: seed)
        guard let solution = fill(Grid.empty(size: size), cell: 0, random: &random, legacy: legacy) else {
            preconditionFailure("No \(size) x \(size) grid could be filled")
        }
        var givens = solution
        for cell in Array(solution.tiles.indices).shuffled(using: &random) {
            let without = givens.with(cell: cell, tile: .empty)
            if Solver.solveLogically(without) == solution {
                givens = without
            }
        }
        return Puzzle(givens: givens, solution: solution)
    }

    private static func fill(_ grid: Grid, cell: Int, random: inout XorWowRandom, legacy: Bool) -> Grid? {
        if cell == grid.tiles.count {
            return grid
        }
        let options = [Tile.red, Tile.blue].shuffled(using: &random)
        for tile in options {
            let next = grid.with(cell: cell, tile: tile)
            if fits(next, cell: cell, legacy: legacy),
                let filled = fill(next, cell: cell + 1, random: &random, legacy: legacy)
            {
                return filled
            }
        }
        return nil
    }

    private static func fits(_ grid: Grid, cell: Int, legacy: Bool) -> Bool {
        let row = Line(isRow: true, index: cell / grid.size)
        let column = Line(isRow: false, index: cell % grid.size)
        return [row, column].allSatisfy { line in
            let tiles = grid.tilesOf(line)
            let noThree = stride(from: 0, through: grid.size - Grid.run, by: 1).allSatisfy { start in
                let run = tiles[start..<(start + Grid.run)]
                return run.first == .empty || !run.allSatisfy { $0 == run.first }
            }
            let balanced = [Tile.red, Tile.blue].allSatisfy { tile in
                tiles.count { $0 == tile } <= grid.size / 2
            }
            let unique = tiles.contains(.empty) || !grid.hasTwin(of: line, tiles: tiles)
            return noThree && balanced && unique && (legacy || canComplete(tiles, size: grid.size))
        }
    }

    private static func canComplete(_ tiles: [Tile], size: Int) -> Bool {
        guard let filled = tiles.firstIndex(of: .empty) else {
            return true
        }
        let prefix = tiles[..<filled]
        let last = prefix.last
        let streak: Int
        if last == nil {
            streak = 0
        } else if prefix.count >= 2 && prefix[prefix.endIndex - 2] == last {
            streak = 2
        } else {
            streak = 1
        }
        return arrangeable(
            reds: size / 2 - prefix.count { $0 == .red },
            blues: size / 2 - prefix.count { $0 == .blue },
            last: last,
            streak: streak
        )
    }

    private static func arrangeable(reds: Int, blues: Int, last: Tile?, streak: Int) -> Bool {
        if reds == 0 && blues == 0 {
            return true
        }
        return [Tile.red, Tile.blue].contains { tile in
            let left = tile == .red ? reds : blues
            let run = tile == last ? streak + 1 : 1
            return left > 0 && run < Grid.run
                && arrangeable(
                    reds: tile == .red ? reds - 1 : reds,
                    blues: tile == .blue ? blues - 1 : blues,
                    last: tile,
                    streak: run
                )
        }
    }
}
