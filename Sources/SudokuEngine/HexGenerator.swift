import PuzzlesCore

public enum HexGenerator {
    public static let bankSize = 10_000
    private static let fillBudget = 2_000
    private static let grid = Grid.hex

    public static let levels: [Difficulty] = [.easy, .medium, .hard]
    private static let extraGivens: [Difficulty: Int] = [.easy: 10, .medium: 4]
    private static let cageSize: [Difficulty: Int] = [.easy: 2, .medium: 3, .hard: 4]

    static let adjacent: [[Int]] = {
        var result = [Set<Int>](repeating: [], count: grid.cells)
        for line in grid.houses where !grid.boxes.contains(line) {
            for index in line.indices.dropFirst() {
                result[line[index]].insert(line[index - 1])
                result[line[index - 1]].insert(line[index])
            }
        }
        return result.map { $0.sorted() }
    }()

    public static func generate(seed: Int64, difficulty: Difficulty = .hard) -> Puzzle {
        var random = XorWowRandom(seed: seed)
        let solution = fill(&random)
        var givens = solution
        for cell in Array(solution.indices).shuffled(using: &random) {
            givens[cell] = 0
            if !solvesBySingles(givens) {
                givens[cell] = solution[cell]
            }
        }
        let empty = givens.indices.filter { givens[$0] == 0 }
        for cell in empty.shuffled(using: &random).prefix(extraGivens[difficulty] ?? 0) {
            givens[cell] = solution[cell]
        }
        return Puzzle(givens: givens, solution: solution)
    }

    public static func generateKiller(seed: Int64, difficulty: Difficulty) -> Puzzle {
        var random = XorWowRandom(seed: seed)
        let solution = fill(&random)
        let cells = Array(solution.indices)
        var cageOf = [Int](repeating: -1, count: cells.count)
        var groups: [[Int]] = []
        let maxSize = cageSize[difficulty] ?? 2
        for start in cells.shuffled(using: &random) where cageOf[start] == -1 {
            var group = [start]
            cageOf[start] = groups.count
            while group.count < maxSize {
                let options = Set(group.flatMap { adjacent[$0] })
                    .filter { cell in cageOf[cell] == -1 && group.allSatisfy { solution[$0] != solution[cell] } }
                    .sorted()
                if options.isEmpty {
                    break
                }
                let pick = options[random.nextInt(below: options.count)]
                group.append(pick)
                cageOf[pick] = groups.count
            }
            groups.append(group)
        }
        let cages = groups.map { group in Cage(cells: group.sorted(), sum: group.reduce(0) { $0 + solution[$1] }) }
        var givens = [Int](repeating: 0, count: cells.count)
        for cell in cells.shuffled(using: &random) {
            if Solver(givens: givens, cages: cages).countSolutions() == 1 {
                break
            }
            givens[cell] = solution[cell]
        }
        return Puzzle(givens: givens, solution: solution, cages: cages)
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
