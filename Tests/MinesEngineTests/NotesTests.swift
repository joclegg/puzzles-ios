import Testing

@testable import MinesEngine

struct NotesTests {
    private let game = GameState(board: Board.decode("4 3 0 3.11")!)

    @Test("given a number when noted then it is marked in that colour")
    func marksNumber() {
        // Act
        let notes = Notes().toggled(game, colour: 1, cell: 2)

        // Assert
        #expect(notes.marks == [Note(colour: 1, cell: 2)])
    }

    @Test("given hidden cells when noted in two colours then the cages overlap")
    func overlappingCages() {
        // Act
        let notes = Notes().toggled(game, colour: 0, cell: 3).toggled(game, colour: 1, cell: 3)

        // Assert
        #expect(notes.cages == [Note(colour: 0, cell: 3), Note(colour: 1, cell: 3)])
    }

    @Test("given a caged cell when noted again then it leaves the cage")
    func leavesCage() {
        // Act
        let notes = Notes().toggled(game, colour: 0, cell: 3).toggled(game, colour: 0, cell: 3)

        // Assert
        #expect(notes.cages.isEmpty)
    }

    @Test("given the last mark of a colour when cleared then its cage goes too")
    func clearsCage() {
        // Arrange
        let notes = Notes().toggled(game, colour: 0, cell: 2).toggled(game, colour: 0, cell: 3).toggled(game, colour: 1, cell: 3)

        // Act
        let cleared = notes.toggled(game, colour: 0, cell: 2)

        // Assert
        #expect(cleared.marks.isEmpty)
        #expect(cleared.cages == [Note(colour: 1, cell: 3)])
    }

    @Test("given an empty open cell when noted then nothing changes")
    func ignoresEmptyCell() {
        // Act
        let notes = Notes().toggled(game, colour: 0, cell: 0)

        // Assert
        #expect(notes == Notes())
    }
}
