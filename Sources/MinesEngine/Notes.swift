public struct Note: Sendable, Hashable {
    public let colour: Int
    public let cell: Int

    public init(colour: Int, cell: Int) {
        self.colour = colour
        self.cell = cell
    }
}

public struct Notes: Sendable, Equatable {
    public private(set) var marks: Set<Note> = []
    public private(set) var cages: Set<Note> = []

    public init() {}

    public func toggled(_ game: GameState, colour: Int, cell: Int) -> Notes {
        let note = Note(colour: colour, cell: cell)
        var next = self
        if game.opened[cell] && game.board.mineCount(cell) > 0 {
            if next.marks.remove(note) == nil {
                next.marks.insert(note)
            } else if !next.marks.contains(where: { $0.colour == colour }) {
                next.cages = next.cages.filter { $0.colour != colour }
            }
            return next
        }
        if game.opened[cell] {
            return self
        }
        if next.cages.remove(note) == nil {
            next.cages.insert(note)
        }
        return next
    }
}
