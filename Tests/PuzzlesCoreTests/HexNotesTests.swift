import Testing

@testable import PuzzlesCore

struct HexNotesTests {
    @Test("given seven digits when laid out then rows are two three two")
    func sevenDigits() {
        let spots = hexNoteSpots(7)
        let rows = [0.29, 0.5, 0.71].map { y in spots.filter { $0.y == y }.count }
        #expect(rows == [2, 3, 2])
    }

    @Test("given nine digits when laid out then every digit is inside the hexagon")
    func nineDigits() {
        let spots = hexNoteSpots(9)
        #expect(spots.map(\.digit) == Array(1...9))
        for spot in spots {
            let dy = abs(spot.y - 0.5)
            let halfWidth = dy <= 0.25 ? 0.5 : (0.5 - dy) * 2
            #expect(abs(spot.x - 0.5) + 0.1 <= halfWidth)
        }
    }
}
