public struct Board: Sendable, Equatable {
    public let columns: Int
    public let rows: Int
    public let start: Int
    public let mines: [Bool]
    public let hex: Bool

    public static let hexShape = "h"

    private static let hexSteps = [(-1, -1), (-1, 0), (0, -1), (0, 1), (1, -1), (1, 0)]

    public init(columns: Int, rows: Int, start: Int, mines: [Bool], hex: Bool = false) {
        self.columns = columns
        self.rows = rows
        self.start = start
        self.mines = mines
        self.hex = hex
    }

    public var cells: Int {
        columns * rows
    }

    public var mineTotal: Int {
        mines.filter { $0 }.count
    }

    public func neighbours(_ cell: Int) -> [Int] {
        if hex {
            let row = cell / columns
            let column = cell % columns
            let shift = row % 2
            return Self.hexSteps.compactMap { step in
                let r = row + step.0
                let c = column + step.1 + (step.0 == 0 ? 0 : shift)
                return r >= 0 && r < rows && c >= 0 && c < columns ? r * columns + c : nil
            }
        }
        return around(cell, reach: 1)
    }

    func nearby(_ cell: Int) -> [Int] {
        if !hex {
            return around(cell, reach: 2)
        }
        var seen = Set<Int>()
        var result: [Int] = []
        for next in neighbours(cell) {
            for other in [next] + neighbours(next) where other != cell && seen.insert(other).inserted {
                result.append(other)
            }
        }
        return result
    }

    func around(_ cell: Int, reach: Int) -> [Int] {
        let row = cell / columns
        let column = cell % columns
        var result: [Int] = []
        for dr in -reach...reach {
            for dc in -reach...reach {
                let r = row + dr
                let c = column + dc
                if (dr != 0 || dc != 0) && r >= 0 && r < rows && c >= 0 && c < columns {
                    result.append(r * columns + c)
                }
            }
        }
        return result
    }

    public func mineCount(_ cell: Int) -> Int {
        neighbours(cell).filter { mines[$0] }.count
    }

    public func openFrom(opened: [Bool], flagged: [Bool], cell: Int) -> [Bool] {
        var next = opened
        var queue = [cell]
        while let current = queue.popLast() {
            if next[current] || flagged[current] || mines[current] {
                continue
            }
            next[current] = true
            if mineCount(current) == 0 {
                queue.append(contentsOf: neighbours(current))
            }
        }
        return next
    }

    public func encode() -> String {
        let placed = mines.indices.filter { mines[$0] }.map(String.init).joined(separator: ".")
        return "\(columns) \(rows) \(start) \(placed)" + (hex ? " \(Self.hexShape)" : "")
    }

    public static func decode(_ text: String) -> Board? {
        let parts = text.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count >= 3, let columns = Int(parts[0]), let rows = Int(parts[1]), let start = Int(parts[2]) else {
            return nil
        }
        let placed = Set((parts.count > 3 ? parts[3] : "").split(separator: ".").compactMap { Int($0) })
        return Board(
            columns: columns, rows: rows, start: start, mines: (0..<(columns * rows)).map { placed.contains($0) },
            hex: parts.count > 4 && parts[4] == Self.hexShape)
    }
}
