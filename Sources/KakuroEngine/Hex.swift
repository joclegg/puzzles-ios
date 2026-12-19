import PuzzlesCore

public let hexSize = 7
public let hexColumns = 8
let hexShape = "h"

public enum RunDirection: String, Sendable, Equatable {
    case across
    case down
    case downRight = "down right"
    case downLeft = "down left"
}

public let hexEasySize = 5
public let hexHardSize = 9
public let hexSizes = [hexEasySize, hexSize, hexHardSize]

public func kakuroLabel(_ size: Int) -> String {
    switch size {
    case hexEasySize: "Hex easy"
    case hexSize: "Hex medium"
    case hexHardSize: "Hex hard"
    default: "\(size) x \(size)"
    }
}

public func kakuroModeLabel(_ size: Int) -> String {
    switch size {
    case hexEasySize: "Easy"
    case hexSize: "Medium"
    case hexHardSize: "Hard"
    default: "\(size) x \(size)"
    }
}

let hexExtraGivens: [Int: Int] = [hexEasySize: 12, hexSize: 5, hexHardSize: 0]

public enum Hex {
    private static let fillBudget = 2_000
    private static let dailySeedSpread: Int64 = 7_919
    private static let layout =
        "00000000011111000111111001111110011111100111111001100110011011100111111001111110011111100111110000000000"
    private static let steps = [(0, 1), (1, 0), (1, -1)]
    private static let directions: [RunDirection] = [.across, .downRight, .downLeft]
    private static let digits = Array(1...maxDigit)

    public static func dailySeed(date: CalendarDay, size: Int = hexSize) -> Int64 {
        Int64(date.daysSinceEpoch) * dailySeedSpread + Int64(size)
    }

    static func runs(size: Int, solution: [Int]) -> [Run] {
        let isWhite = solution.map { $0 != 0 }
        var result: [Run] = []
        for (index, (rowStep, axialStep)) in steps.enumerated() {
            for cell in isWhite.indices {
                let row = cell / size
                let axial = cell % size - floorHalf(row)
                let before = cellAt(size: size, count: isWhite.count, row: row - rowStep, axial: axial - axialStep)
                if !isWhite[cell] || (before != -1 && isWhite[before]) {
                    continue
                }
                var cells: [Int] = []
                var next = cell
                while next != -1 && isWhite[next] {
                    cells.append(next)
                    next = cellAt(
                        size: size, count: isWhite.count, row: row + cells.count * rowStep, axial: axial + cells.count * axialStep)
                }
                if cells.count > 1 {
                    result.append(
                        Run(
                            cells: cells, sum: cells.reduce(0) { $0 + solution[$1] }, isAcross: index == 0, clueCell: before,
                            direction: directions[index]))
                }
            }
        }
        return result
    }

    public static func generate(seed: Int64, size: Int = hexHardSize) -> Puzzle {
        var random = XorWowRandom(seed: seed)
        let isWhite = layout.map { $0 == "1" }
        let runs = runs(size: hexColumns, solution: isWhite.map { $0 ? 1 : 0 })
        let runsOf = isWhite.indices.map { cell in runs.filter { $0.cells.contains(cell) }.map(\.cells) }
        let whites = isWhite.indices.filter { isWhite[$0] }
        var solution: [Int]?
        while solution == nil {
            var values = [Int](repeating: 0, count: isWhite.count)
            var budget = fillBudget
            solution = fill(&values, index: 0, whites: whites, runsOf: runsOf, random: &random, budget: &budget)
        }
        let filled = solution ?? []
        var sums: [[Int]: Int] = [:]
        for run in runs {
            sums[run.cells] = run.cells.reduce(0) { $0 + filled[$1] }
        }
        var givens = Set(whites)
        for cell in whites.shuffled(using: &random) {
            var fewer = givens
            fewer.remove(cell)
            let start = isWhite.indices.map { fewer.contains($0) ? filled[$0] : 0 }
            if solve(start, whites: whites, sums: sums, runsOf: runsOf) == filled {
                givens = fewer
            }
        }
        let hidden = whites.filter { !givens.contains($0) }
        givens.formUnion(hidden.shuffled(using: &random).prefix(hexExtraGivens[size] ?? 0))
        return Puzzle(size: hexColumns, solution: filled, givens: givens, hex: true)
    }

    private static func floorHalf(_ value: Int) -> Int {
        value >= 0 ? value / 2 : (value - 1) / 2
    }

    private static func cellAt(size: Int, count: Int, row: Int, axial: Int) -> Int {
        let col = axial + floorHalf(row)
        return row < 0 || row >= count / size || col < 0 || col >= size ? -1 : row * size + col
    }

    private static func fill(
        _ values: inout [Int], index: Int, whites: [Int], runsOf: [[[Int]]], random: inout XorWowRandom, budget: inout Int
    ) -> [Int]? {
        budget -= 1
        if index == whites.count {
            return values
        }
        let cell = whites[index]
        for digit in digits.shuffled(using: &random) {
            if budget < 0 {
                return nil
            }
            let current = values
            if runsOf[cell].allSatisfy({ cells in !cells.contains { current[$0] == digit } }) {
                values[cell] = digit
                if let filled = fill(&values, index: index + 1, whites: whites, runsOf: runsOf, random: &random, budget: &budget) {
                    return filled
                }
                values[cell] = 0
            }
        }
        return nil
    }

    private static func fits(_ values: [Int], cells: [Int], sum: Int, cell: Int, digit: Int) -> Bool {
        var total = digit
        var used: Set<Int> = [digit]
        var missing = 0
        for other in cells where other != cell {
            if values[other] == 0 {
                missing += 1
            } else if used.contains(values[other]) {
                return false
            } else {
                used.insert(values[other])
                total += values[other]
            }
        }
        let free = digits.filter { !used.contains($0) }
        let low = free.prefix(missing).reduce(0, +)
        let high = free.suffix(missing).reduce(0, +)
        return total + low <= sum && total + high >= sum
    }

    private static func solve(_ start: [Int], whites: [Int], sums: [[Int]: Int], runsOf: [[[Int]]]) -> [Int]? {
        var values = start
        var progress = true
        while progress {
            progress = false
            for cell in whites where values[cell] == 0 {
                let current = values
                let options = digits.filter { digit in
                    runsOf[cell].allSatisfy { fits(current, cells: $0, sum: sums[$0] ?? 0, cell: cell, digit: digit) }
                }
                if options.isEmpty {
                    return nil
                }
                if options.count == 1 {
                    values[cell] = options[0]
                    progress = true
                }
            }
        }
        return whites.allSatisfy { values[$0] != 0 } ? values : nil
    }
}
