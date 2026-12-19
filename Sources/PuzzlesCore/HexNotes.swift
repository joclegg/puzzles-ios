import Foundation

/// Where a note digit sits in a pointy-top hexagonal cell, as fractions of the cell's width and height.
public struct HexNoteSpot: Equatable, Sendable {
    public let digit: Int
    public let x: Double
    public let y: Double
}

/// Lays note digits out in three rows that follow the hexagon, so none sit in the clipped corners:
/// seven digits as a honeycomb (2, 3, 2), nine as three rows of three with the outer rows drawn in.
public func hexNoteSpots(_ count: Int) -> [HexNoteSpot] {
    let rowY = [0.29, 0.5, 0.71]
    let middle = min(3, count)
    let top = max(count - 3, 0) / 2
    let rows = [top, middle, count - top - middle]
    var digit = 1
    var spots: [HexNoteSpot] = []
    for (row, size) in rows.enumerated() {
        let pitch = row != 1 && size >= 3 ? 0.18 : 0.25
        for i in 0..<size {
            spots.append(HexNoteSpot(digit: digit, x: 0.5 + (Double(i) - Double(size - 1) / 2) * pitch, y: rowY[row]))
            digit += 1
        }
    }
    return spots
}
