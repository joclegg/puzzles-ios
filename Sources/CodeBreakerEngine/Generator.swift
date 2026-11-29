import PuzzlesCore

public let maxGuesses = 10

public enum Level: Int, CaseIterable, Sendable {
    case easy
    case medium
    case hard

    public var pegs: Int {
        switch self {
        case .easy: 4
        case .medium: 5
        case .hard: 6
        }
    }

    public var colours: Int {
        switch self {
        case .easy: 6
        case .medium: 7
        case .hard: 8
        }
    }

    public var repeats: Bool {
        self != .easy
    }

    public var id: String {
        String(describing: self)
    }

    public var label: String {
        id.prefix(1).uppercased() + id.dropFirst()
    }

    public static func at(_ index: Int) -> Level {
        Level(rawValue: min(max(index, 0), allCases.count - 1)) ?? .easy
    }
}

public struct Puzzle: Sendable, Equatable {
    public let pegs: Int
    public let colours: Int
    public let repeats: Bool
    public let code: [Int]

    public init(pegs: Int, colours: Int, repeats: Bool, code: [Int]) {
        self.pegs = pegs
        self.colours = colours
        self.repeats = repeats
        self.code = code
    }

    public func encode() -> String {
        "\(pegs) \(colours) \(repeats ? 1 : 0) \(code.map(String.init).joined())"
    }

    public static func decode(_ text: String) -> Puzzle? {
        let parts = text.split(separator: " ")
        guard parts.count == 4, let pegs = Int(parts[0]), let colours = Int(parts[1]) else {
            return nil
        }
        let code = parts[3].compactMap { $0.wholeNumberValue }
        guard code.count == pegs else {
            return nil
        }
        return Puzzle(pegs: pegs, colours: colours, repeats: parts[2] == "1", code: code)
    }
}

public enum Generator {
    private static let dailySeedSpread: Int64 = 7_919

    public static func dailySeed(date: CalendarDay, level: Level) -> Int64 {
        Int64(date.daysSinceEpoch) * dailySeedSpread + Int64(level.rawValue)
    }

    public static func generate(level: Level, seed: Int64) -> Puzzle {
        var random = XorWowRandom(seed: seed)
        let code: [Int]
        if level.repeats {
            code = (0..<level.pegs).map { _ in random.nextInt(below: level.colours) }
        } else {
            code = Array(Array(0..<level.colours).shuffled(using: &random).prefix(level.pegs))
        }
        return Puzzle(pegs: level.pegs, colours: level.colours, repeats: level.repeats, code: code)
    }
}
