import Testing

@testable import CrosswordEngine

struct HexTests {
    @Test("given a hex line when it is decoded then its words are found in three directions")
    func words() throws {
        // Act
        let hex = try #require(Puzzle.decode(hexLine))

        // Assert
        #expect(hex.isHex)
        #expect(hex.solution.count == 61)
        #expect(
            hex.words.map { hex.answer($0) } == [
                "PAL", "ASK", "PEEK", "KNEW", "DUE", "RAGS", "TACKINESS", "PASSE", "FUR", "ULCER", "SCANNER",
            ])
        #expect(hex.encode() == hexLine)
    }

    @Test("given a hex line when a down right word is found then it follows its line of hexes")
    func diagonal() throws {
        // Act
        let hex = try #require(Puzzle.decode(hexLine))

        // Assert
        #expect(
            hex.words.first { $0.direction == .down }
                == Word(number: 1, direction: .down, cells: [0, 6, 13, 21, 30, 39, 47, 54, 60]))
        #expect(hex.words.first { $0.direction == .down }?.label(isHex: true) == "1 Down right")
    }

    @Test("given a hex in three words when it is tapped again and again then it cycles through all three directions")
    func cycle() throws {
        // Arrange
        let hex = try #require(Puzzle.decode(hexLine))
        let start = GameState.start(puzzle: hex).tapCell(38).tapCell(39)

        // Act
        let second = start.tapCell(39)
        let third = second.tapCell(39)
        let fourth = third.tapCell(39)

        // Assert
        #expect([start, second, third, fourth].map(\.direction) == [.across, .down, .downLeft, .across])
    }

    @Test("given a down left word when the down arrow is pressed then it moves down that diagonal")
    func arrow() throws {
        // Arrange
        let hex = try #require(Puzzle.decode(hexLine))
        let index = try #require(hex.words.firstIndex { $0.direction == .downLeft })
        let game = GameState.start(puzzle: hex).selectWord(index)

        // Act
        let moved = game.arrow(.down)

        // Assert
        #expect(game.selected == 2)
        #expect(moved.selected == 7)
    }

    @Test("given a down left word when letters are typed then the selection moves along it")
    func typing() throws {
        // Arrange
        let hex = try #require(Puzzle.decode(hexLine))
        let index = try #require(hex.words.firstIndex { $0.direction == .downLeft })
        let game = GameState.start(puzzle: hex).selectWord(index)

        // Act
        let typed = game.type("U").type("L").type("C")

        // Assert
        #expect(typed.selected == 20)
        #expect(typed.direction == .downLeft)
    }
}
