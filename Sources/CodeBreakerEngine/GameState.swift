public struct Feedback: Sendable, Equatable {
    public let exact: Int
    public let partial: Int

    public init(exact: Int, partial: Int) {
        self.exact = exact
        self.partial = partial
    }
}

public struct Progress: Sendable, Equatable {
    public let guesses: [[Int]]
    public let revealed: [Int]

    public init(guesses: [[Int]], revealed: [Int]) {
        self.guesses = guesses
        self.revealed = revealed
    }
}

public enum ProgressCodec {
    public static func encode(_ progress: Progress) -> String {
        progress.guesses.map { $0.map(String.init).joined() }.joined(separator: ",") + ";"
            + progress.revealed.map(String.init).joined(separator: ",")
    }

    public static func decode(_ text: String) -> Progress {
        let parts = text.split(separator: ";", omittingEmptySubsequences: false)
        let guesses = (parts.first ?? "").split(separator: ",").map { $0.compactMap { $0.wholeNumberValue } }
        let revealed = parts.count > 1 ? parts[1].split(separator: ",").compactMap { Int($0) } : []
        return Progress(guesses: guesses, revealed: revealed)
    }
}

public func feedback(code: [Int], guess: [Int]) -> Feedback {
    let exact = code.indices.filter { code[$0] == guess[$0] }.count
    let shared = Set(code).reduce(0) { sum, colour in
        sum + min(code.filter { $0 == colour }.count, guess.filter { $0 == colour }.count)
    }
    return Feedback(exact: exact, partial: shared - exact)
}

public struct GameState: Sendable, Equatable {
    public let puzzle: Puzzle
    public private(set) var guesses: [[Int]]
    public private(set) var revealed: [Int]
    public private(set) var draft: [Int?]
    public let extraGuesses: Int

    public init(puzzle: Puzzle, guesses: [[Int]] = [], revealed: [Int] = [], extraGuesses: Int = 0) {
        self.puzzle = puzzle
        self.extraGuesses = extraGuesses
        self.guesses = guesses
        self.revealed = revealed
        draft = Array(repeating: nil, count: puzzle.pegs)
        fillRevealed()
    }

    public static func replay(puzzle: Puzzle, progress: Progress, extraGuesses: Int = 0) -> GameState {
        GameState(puzzle: puzzle, guesses: progress.guesses, revealed: progress.revealed, extraGuesses: extraGuesses)
    }

    public var guessLimit: Int {
        maxGuesses + extraGuesses
    }

    public var progress: Progress {
        Progress(guesses: guesses, revealed: revealed)
    }

    public var isSolved: Bool {
        guesses.last == puzzle.code
    }

    public var isLost: Bool {
        !isSolved && guesses.count >= guessLimit
    }

    public var isOver: Bool {
        isSolved || isLost
    }

    public var guessesLeft: Int {
        guessLimit - guesses.count
    }

    public func shareText(title: String, duration: String) -> String {
        let score = isSolved ? String(guesses.count) : "X"
        let grid = guesses.map { guess in
            let marks = feedback(code: puzzle.code, guess: guess)
            return String(repeating: "🟩", count: marks.exact)
                + String(repeating: "🟨", count: marks.partial)
                + String(repeating: "⬛", count: puzzle.pegs - marks.exact - marks.partial)
        }
        return (["\(title) \(score)/\(maxGuesses) · \(duration)"] + grid).joined(separator: "\n")
    }

    public func placePeg(_ colour: Int, at target: Int? = nil) -> GameState {
        guard !isOver, let slot = target ?? draft.firstIndex(where: { $0 == nil }),
            draft.indices.contains(slot), draft[slot] == nil
        else {
            return self
        }
        var next = self
        next.draft[slot] = colour
        return next
    }

    public func clearPeg(_ slot: Int) -> GameState {
        guard !isOver, !revealed.contains(slot) else {
            return self
        }
        var next = self
        next.draft[slot] = nil
        return next
    }

    public func submit() -> GameState {
        guard !isOver, !draft.contains(where: { $0 == nil }) else {
            return self
        }
        var next = self
        next.guesses.append(draft.map { $0 ?? 0 })
        next.draft = Array(repeating: nil, count: puzzle.pegs)
        next.fillRevealed()
        return next
    }

    public func withHint() -> GameState {
        guard !isOver,
            let slot = puzzle.code.indices.first(where: { !revealed.contains($0) && draft[$0] != puzzle.code[$0] })
        else {
            return self
        }
        var next = self
        next.revealed.append(slot)
        next.fillRevealed()
        return next
    }

    public func restart() -> GameState {
        GameState(puzzle: puzzle, extraGuesses: extraGuesses)
    }

    private mutating func fillRevealed() {
        for slot in revealed {
            draft[slot] = puzzle.code[slot]
        }
    }
}
