import PuzzlesCore
import Testing

@testable import KakuroEngine

struct HexTests {
    @Test("given a seed when a hex puzzle is generated then it matches the web board")
    func matchesWeb() {
        // Act
        let puzzle = Hex.generate(seed: 1)

        // Assert
        #expect(
            puzzle.encode()
                == "8h;00000000081962000162375008546970074958200324758007100620056049100735168005687230071943500431960000000000;"
                + "13,17,21,28,29,36,37,41,53,68,83,86"
        )
    }

    @Test("given a hex puzzle when it is encoded and decoded then its runs go three ways")
    func roundTrip() {
        // Act
        let puzzle = Puzzle.decode(Hex.generate(seed: 2).encode())

        // Assert
        #expect(puzzle?.runs.count == 37)
        #expect(Set(puzzle?.runs.map(\.direction.rawValue) ?? []).count == 3)
        #expect(puzzle?.hex == true)
    }
}
