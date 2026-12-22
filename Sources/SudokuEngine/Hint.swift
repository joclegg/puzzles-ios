public struct Hint: Sendable, Equatable {
    public let cell: Int
    public let digit: Int
    public let message: String

    public init(cell: Int, digit: Int, message: String) {
        self.cell = cell
        self.digit = digit
        self.message = message
    }
}

extension GameState {
    public func findHint() -> Hint? {
        let grid = puzzle.grid
        let solution = puzzle.solution
        if let solution, let wrong = values.indices.first(where: { values[$0] != 0 && values[$0] != solution[$0] }) {
            return Hint(cell: wrong, digit: solution[wrong], message: "This cell is wrong.")
        }
        let candidates = values.indices.map { cell -> Int in
            if values[cell] != 0 {
                return 0
            }
            return grid.peers[cell].reduce(grid.allDigits) { $0 & ~digitBit(values[$1]) }
        }
        if let single = candidates.firstIndex(where: { $0.nonzeroBitCount == 1 }) {
            let digit = singleDigit(candidates[single])
            return Hint(cell: single, digit: digit, message: "Only \(digit) fits here.")
        }
        let named =
            grid.isHex
            ? [("line", grid.rows), ("line", grid.cols), ("flower", grid.boxes)]
            : [("row", grid.rows), ("column", grid.cols), ("box", grid.boxes)]
        for (name, houses) in named {
            for house in houses where house.count == grid.size {
                for digit in 1...grid.size {
                    let places = house.filter { candidates[$0] & digitBit(digit) != 0 }
                    if places.count == 1 {
                        return Hint(cell: places[0], digit: digit, message: "\(digit) can only go here in this \(name).")
                    }
                }
            }
        }
        guard let solution, let first = values.firstIndex(of: 0) else {
            return nil
        }
        let open = values.indices.filter { values[$0] == 0 && candidates[$0] != 0 }
        let fewest: (Int, Int) -> Bool = { candidates[$0].nonzeroBitCount < candidates[$1].nonzeroBitCount }
        let useful = open.filter { notes[$0] == 0 || notes[$0] & ~candidates[$0] != 0 }
        if useful.isEmpty, let cell = open.min(by: fewest) {
            return Hint(cell: cell, digit: solution[cell], message: "This one is the \(solution[cell]).")
        }
        let cell = useful.min(by: fewest) ?? first
        let allowed = (1...grid.size).filter { candidates[cell] & digitBit($0) != 0 }.map(String.init)
        let list =
            allowed.count > 1 ? allowed.dropLast().joined(separator: ", ") + " or " + allowed[allowed.count - 1] : allowed.first ?? ""
        return Hint(
            cell: cell,
            digit: solution[cell],
            message: "This cell can only be \(list): everything else is in its \(grid.isHex ? "lines or flower" : "row, column or box")."
        )
    }
}
