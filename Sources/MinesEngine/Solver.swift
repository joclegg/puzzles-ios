public struct Deductions: Sendable, Equatable {
    public let safe: [Int]
    public let mines: [Int]
}

public enum Solver {
    public static func rounds(board: Board, opened: [Bool]) -> [Deductions] {
        let none = Array(repeating: false, count: board.cells)
        var open = opened
        var known = none
        var result: [Deductions] = []
        while true {
            let found = deduce(board: board, opened: open, known: known)
            if found.safe.isEmpty && found.mines.isEmpty {
                return result
            }
            result.append(found)
            for cell in found.mines {
                known[cell] = true
            }
            for cell in found.safe {
                open = board.openFrom(opened: open, flagged: none, cell: cell)
            }
        }
    }

    public static func solves(_ board: Board) -> Bool {
        let none = Array(repeating: false, count: board.cells)
        var open = board.openFrom(opened: none, flagged: none, cell: board.start)
        for round in rounds(board: board, opened: open) {
            for cell in round.safe {
                open = board.openFrom(opened: open, flagged: none, cell: cell)
            }
        }
        return board.mines.indices.allSatisfy { board.mines[$0] || open[$0] }
    }

    private static func deduce(board: Board, opened: [Bool], known: [Bool]) -> Deductions {
        var safe = Set<Int>()
        var mines = Set<Int>()
        var constraints: [Int: (cells: [Int], mines: Int)] = [:]
        for cell in opened.indices where opened[cell] {
            let around = board.neighbours(cell)
            let unknown = around.filter { !opened[$0] && !known[$0] }
            if !unknown.isEmpty {
                constraints[cell] = (unknown, board.mineCount(cell) - around.filter { known[$0] }.count)
            }
        }
        for (cells, left) in constraints.values {
            if left == 0 {
                safe.formUnion(cells)
            } else if left == cells.count {
                mines.formUnion(cells)
            }
        }
        for (cell, outer) in constraints {
            let inside = Set(outer.cells)
            for other in board.around(cell, reach: 2) {
                guard let inner = constraints[other], inner.cells.count < outer.cells.count, inner.cells.allSatisfy(inside.contains)
                else {
                    continue
                }
                let rest = outer.cells.filter { !inner.cells.contains($0) }
                let left = outer.mines - inner.mines
                if left == 0 {
                    safe.formUnion(rest)
                } else if left == rest.count {
                    mines.formUnion(rest)
                }
            }
        }
        let unknown = board.mines.indices.filter { !opened[$0] && !known[$0] }
        let left = board.mineTotal - known.filter { $0 }.count
        if !unknown.isEmpty && left == 0 {
            safe.formUnion(unknown)
        } else if !unknown.isEmpty && left == unknown.count {
            mines.formUnion(unknown)
        }
        return Deductions(safe: safe.sorted(), mines: mines.sorted())
    }
}
