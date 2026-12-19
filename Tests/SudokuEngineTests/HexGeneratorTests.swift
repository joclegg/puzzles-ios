import Testing

@testable import SudokuEngine

struct HexGeneratorTests {
    @Test("given the hex grid when its houses are listed then it has seven flowers of seven and no house longer than seven")
    func hexGrid() {
        // Act
        let grid = Grid.hex

        // Assert
        #expect(grid.cells == 49)
        #expect(grid.boxes.map(\.count) == [Int](repeating: 7, count: 7))
        #expect(grid.houses.map(\.count).max() == 7)
    }

    @Test("given seed 1 when a hex puzzle is generated then it matches the other apps and singles solve it")
    func matchesOtherApps() {
        // Act
        let puzzle = HexGenerator.generate(seed: 1)

        // Assert
        #expect(HexGenerator.solvesBySingles(puzzle.givens))
        #expect(
            PuzzleCodec.encode(puzzle)
                == "0000000000000000100005030000270000100000060030000|2734127275634134127565634127275634134127565634156|"
        )
    }
}
