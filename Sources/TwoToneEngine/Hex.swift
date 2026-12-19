import PuzzlesCore

public let hexSize = 7
public let hexRows = 12
let hexShape = "h"
public let hexDimensions: [Int: (columns: Int, rows: Int)] = [
    hexEasySize: (5, 8), hexSize: (hexSize, hexRows), hexHardSize: (9, 14),
]

public enum Hex {
    private static let fillBudget = 1_000
    private static let colours: [Tile] = [.red, .blue, .yellow]
    private static let steps = [(0, 1), (1, 0), (1, -1)]

    public static func lines(_ grid: Grid) -> [[Int]] {
        var result: [[Int]] = []
        for (rowStep, axialStep) in steps {
            for cell in grid.tiles.indices {
                let row = cell / grid.size
                let axial = cell % grid.size - floorHalf(row)
                if cellAt(grid, row: row - rowStep, axial: axial - axialStep) != -1 {
                    continue
                }
                var line: [Int] = []
                var next = cell
                while next != -1 {
                    line.append(next)
                    next = cellAt(grid, row: row + line.count * rowStep, axial: axial + line.count * axialStep)
                }
                result.append(line)
            }
        }
        return result
    }

    public static func lineOk(_ tiles: [Tile], _ line: [Int]) -> Bool {
        let cap = (line.count + colours.count - 1) / colours.count
        let floor = line.count / colours.count
        var short = 0
        for colour in colours {
            let count = line.filter { tiles[$0] == colour }.count
            if count > cap {
                return false
            }
            short += max(0, floor - count)
        }
        var empty = 0
        for index in line.indices {
            let tile = tiles[line[index]]
            if tile == .empty {
                empty += 1
            } else if index >= Grid.run - 1 && tiles[line[index - 1]] == tile && tiles[line[index - 2]] == tile {
                return false
            }
        }
        return short <= empty
    }

    public static func broken(_ grid: Grid) -> Set<Int> {
        Set(lines(grid).filter { !lineOk(grid.tiles, $0) }.flatMap { $0 })
    }

    public static func next(_ grid: Grid) -> (cell: Int, tile: Tile)? {
        let linesOf = linesByCell(grid)
        var tiles = grid.tiles
        for cell in tiles.indices where tiles[cell] == .empty {
            let options = optionsAt(&tiles, cell, linesOf)
            if options.count == 1 {
                return (cell, options[0])
            }
        }
        return nil
    }

    public static func ruledOut(_ grid: Grid, cell: Int, answer: Tile) -> [RuledOut] {
        let linesOf = linesByCell(grid)
        var tiles = grid.tiles
        var result: [RuledOut] = []
        for colour in colours where colour != answer {
            tiles[cell] = colour
            if let line = linesOf[cell].first(where: { !lineOk(tiles, $0) }) {
                result.append(RuledOut(tile: colour, why: why(tiles, line, cell, colour), line: line))
            }
        }
        return result
    }

    private static func why(_ tiles: [Tile], _ line: [Int], _ cell: Int, _ colour: Tile) -> Why {
        let at = line.firstIndex(of: cell) ?? 0
        let first = max(0, at - Grid.run + 1)
        let last = min(at, line.count - Grid.run)
        if first <= last, (first...last).contains(where: { start in line[start..<start + Grid.run].allSatisfy { tiles[$0] == colour } }) {
            return .run
        }
        let cap = (line.count + colours.count - 1) / colours.count
        return line.filter { tiles[$0] == colour }.count > cap ? .many : .room
    }

    public static func generate(seed: Int64, size: Int = hexSize) -> Puzzle {
        var random = XorWowRandom(seed: seed)
        let (columns, rows) = hexDimensions[size] ?? (hexSize, hexRows)
        let empty = Grid(size: columns, tiles: [Tile](repeating: .empty, count: columns * rows), hex: true)
        let linesOf = linesByCell(empty)
        var filled: [Tile]?
        while filled == nil {
            var tiles = empty.tiles
            var budget = fillBudget
            filled = fill(&tiles, cell: 0, linesOf: linesOf, random: &random, budget: &budget)
        }
        let solution = filled ?? []
        var givens = solution
        for cell in Array(solution.indices).shuffled(using: &random) {
            var without = givens
            without[cell] = .empty
            if solve(without, linesOf) == solution {
                givens = without
            }
        }
        return Puzzle(
            givens: Grid(size: columns, tiles: givens, hex: true),
            solution: Grid(size: columns, tiles: solution, hex: true)
        )
    }

    private static func floorHalf(_ value: Int) -> Int {
        value >= 0 ? value / 2 : (value - 1) / 2
    }

    private static func cellAt(_ grid: Grid, row: Int, axial: Int) -> Int {
        let col = axial + floorHalf(row)
        let rows = grid.tiles.count / grid.size
        return row < 0 || row >= rows || col < 0 || col >= grid.size ? -1 : row * grid.size + col
    }

    private static func linesByCell(_ grid: Grid) -> [[[Int]]] {
        var result = [[[Int]]](repeating: [], count: grid.tiles.count)
        for line in lines(grid) {
            for cell in line {
                result[cell].append(line)
            }
        }
        return result
    }

    private static func fitsAt(_ tiles: [Tile], _ cell: Int, _ linesOf: [[[Int]]]) -> Bool {
        linesOf[cell].allSatisfy { lineOk(tiles, $0) }
    }

    private static func optionsAt(_ tiles: inout [Tile], _ cell: Int, _ linesOf: [[[Int]]]) -> [Tile] {
        let before = tiles[cell]
        var options: [Tile] = []
        for tile in colours {
            tiles[cell] = tile
            if fitsAt(tiles, cell, linesOf) {
                options.append(tile)
            }
        }
        tiles[cell] = before
        return options
    }

    private static func live(_ tiles: inout [Tile], _ cell: Int, _ linesOf: [[[Int]]]) -> Bool {
        for line in linesOf[cell] {
            for other in line where tiles[other] == .empty && optionsAt(&tiles, other, linesOf).isEmpty {
                return false
            }
        }
        return true
    }

    private static func fill(
        _ tiles: inout [Tile], cell: Int, linesOf: [[[Int]]], random: inout XorWowRandom, budget: inout Int
    ) -> [Tile]? {
        budget -= 1
        if cell == tiles.count {
            return tiles
        }
        for tile in colours.shuffled(using: &random) {
            if budget < 0 {
                return nil
            }
            tiles[cell] = tile
            if fitsAt(tiles, cell, linesOf) && live(&tiles, cell, linesOf),
                let filled = fill(&tiles, cell: cell + 1, linesOf: linesOf, random: &random, budget: &budget)
            {
                return filled
            }
        }
        tiles[cell] = .empty
        return nil
    }

    private static func solve(_ start: [Tile], _ linesOf: [[[Int]]]) -> [Tile]? {
        var tiles = start
        var progress = true
        while progress {
            progress = false
            for cell in tiles.indices where tiles[cell] == .empty {
                let options = optionsAt(&tiles, cell, linesOf)
                if options.isEmpty {
                    return nil
                }
                if options.count == 1 {
                    tiles[cell] = options[0]
                    progress = true
                }
            }
        }
        return tiles.contains(.empty) ? nil : tiles
    }
}
