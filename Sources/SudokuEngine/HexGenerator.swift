import PuzzlesCore

public enum HexGenerator {
    public static let bankSize = 10_000
    private static let fillBudget = 2_000
    private static let grid = Grid.hex

    public static func generate(seed: Int64) -> Puzzle {
        var random = XorWowRandom(seed: seed)
        let solution = fill(&random)
        var givens = solution
        for cell in Array(solution.indices).shuffled(using: &random) {
            givens[cell] = 0
            if !solvesBySingles(givens) {
                givens[cell] = solution[cell]
            }
        }
        return Puzzle(givens: givens, solution: solution)
    }

    public static func solvesBySingles(_ givens: [Int]) -> Bool {
        var values = givens
        var progress = true
        while progress {
            progress = false
            for cell in values.indices where values[cell] == 0 {
                let mask = candidates(values, cell)
                if mask.nonzeroBitCount == 1 {
                    values[cell] = singleDigit(mask)
                    progress = true
                }
            }
            for house in grid.houses {
                for digit in grid.digits where !house.contains(where: { values[$0] == digit }) {
                    let spots = house.filter { values[$0] == 0 && candidates(values, $0) & digitBit(digit) != 0 }
                    if spots.count == 1 && house.count == grid.size {
                        values[spots[0]] = digit
                        progress = true
                    }
                }
            }
        }
        return values.allSatisfy { $0 != 0 }
    }

    private static func candidates(_ values: [Int], _ cell: Int) -> Int {
        var mask = grid.allDigits
        for peer in grid.peers[cell] {
            mask &= ~digitBit(values[peer])
        }
        return mask
    }

    private static func fill(_ random: inout XorWowRandom) -> [Int] {
        while true {
            var values = [Int](repeating: 0, count: grid.cells)
            var budget = fillBudget
            if fillFrom(&values, 0, &random, &budget) {
                return values
            }
        }
    }

    private static func fillFrom(
        _ values: inout [Int],
        _ cell: Int,
        _ random: inout XorWowRandom,
        _ budget: inout Int
    ) -> Bool {
        if cell == values.count {
            return true
        }
        let mask = candidates(values, cell)
        for digit in Array(1...7).shuffled(using: &random) where mask & digitBit(digit) != 0 {
            if budget <= 0 {
                return false
            }
            budget -= 1
            values[cell] = digit
            if fillFrom(&values, cell + 1, &random, &budget) {
                return true
            }
            values[cell] = 0
        }
        return false
    }
}
