import Testing

@testable import TwoToneEngine

struct HexHintTests {
    @Test(
        "given a hex line when a colour is tried at a gap then the rule it breaks is named",
        arguments: [
            ("RR...", 2, Why.run),
            ("R.R..", 4, Why.many),
        ]
    )
    func ruledOut(text: String, cell: Int, why: Why) {
        // Arrange
        let grid = Grid(size: text.count, tiles: text.compactMap { Tile(rawValue: $0) }, hex: true)

        // Act
        let ruledOut = Hex.ruledOut(grid, cell: cell, answer: .blue)

        // Assert
        #expect(ruledOut.map(\.tile) == [.red])
        #expect(ruledOut.map(\.why) == [why])
    }
}
