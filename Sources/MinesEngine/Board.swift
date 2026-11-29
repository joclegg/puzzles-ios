public struct Board: Sendable, Equatable {
    public let columns: Int
    public let rows: Int
    public let start: Int
    public let mines: [Bool]

    public init(columns: Int, rows: Int, start: Int, mines: [Bool]) {
        self.columns = columns
        self.rows = rows
        self.start = start
        self.mines = mines
    }

    public var cells: Int {
        columns * rows
    }

    public var mineTotal: Int {
        mines.filter { $0 }.count
    }

    public func neighbours(_ cell: Int) -> [Int] {
        around(cell, reach: 1)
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
        return "\(columns) \(rows) \(start) \(placed)"
    }

    public static func decode(_ text: String) -> Board? {
        let parts = text.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count >= 3, let columns = Int(parts[0]), let rows = Int(parts[1]), let start = Int(parts[2]) else {
            return nil
        }
        let placed = Set((parts.count > 3 ? parts[3] : "").split(separator: ".").compactMap { Int($0) })
        return Board(columns: columns, rows: rows, start: start, mines: (0..<(columns * rows)).map { placed.contains($0) })
    }
}
