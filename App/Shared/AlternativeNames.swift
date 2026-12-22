import Foundation
import PuzzlesCore

enum AlternativeNames {
    static let key = "alternativeNames"

    private static let session = assignments(seed: Int64.random(in: .min ... .max))

    static func assignments(seed: Int64) -> [SettingsTab: String] {
        var random = XorWowRandom(seed: seed)

        func shuffle(_ names: [String]) -> [String] {
            var names = names
            for index in stride(from: names.count - 1, through: 1, by: -1) {
                names.swapAt(index, random.nextInt(below: index + 1))
            }
            return names
        }

        let shapes = shuffle(["Blocks", "Squares", "Hexes"])
        let numbers = shuffle(["Number Blocks", "Number Squares", "Number Hexes"])
        let words = shuffle(["Words 1", "Words 2", "Words 3"])
        return [
            .twoTone: shapes[0], .sightlines: shapes[1],
            .sudoku: numbers[0], .kakuro: numbers[1],
            .fiveLetters: words[0], .wordWheel: words[1], .crossword: words[2],
            .mines: random.nextBool() ? "Oopsquares" : "Noopsquares",
            .codeBreaker: "Colour Words", .slideOut: "Rectangles", .solitaire: "Card Stacks", .chess: "Horse Squares",
        ]
    }

    static func fiveLettersTitle(_ title: String) -> String {
        let name = SettingsTab.fiveLetters.displayName
        guard name != SettingsTab.fiveLetters.rawValue else {
            return title
        }
        if title.hasPrefix(SettingsTab.fiveLetters.rawValue) {
            return name + String(title.dropFirst(SettingsTab.fiveLetters.rawValue.count))
        }
        return "\(name) · \(title)"
    }

    private static let oopsquaresRules = [
        ("boom", "oops"),
        ("try again", "un-oops me"),
        ("new board", "fresh oopsquares"),
        ("home", "noop"),
        ("every cell that is not a mine", "every noopsquare"),
        ("it is safe to open", "it is a noopsquare"),
        ("this flag is not on a mine", "this is not an oopsquare"),
        ("flags are not on mines", "are not oopsquares"),
        ("flag the cells you know are mines", "flag the oopsquares you know"),
        ("place flags", "place oopsquares"),
        ("flag mode", "oopsquare mode"),
        ("a mine", "an oopsquare"),
        ("mines", "oopsquares"),
        ("mine", "oopsquare"),
    ]

    static func oopsquaresText(_ text: String) -> String {
        oopsquaresRules.reduce(text) { current, rule in
            replacingWords(rule.0, with: rule.1, in: current)
        }
    }

    private static func replacingWords(_ words: String, with replacement: String, in text: String) -> String {
        var result = text
        var searchStart = result.startIndex
        while let range = result.range(
            of: "\\b\(words)\\b",
            options: [.regularExpression, .caseInsensitive],
            range: searchStart..<result.endIndex
        ) {
            let capitalised = result[range].first?.isUppercase == true
            let word = capitalised ? replacement.prefix(1).uppercased() + replacement.dropFirst() : replacement
            let offset = result.distance(from: result.startIndex, to: range.lowerBound) + word.count
            result.replaceSubrange(range, with: word)
            searchStart = result.index(result.startIndex, offsetBy: offset)
        }
        return result
    }

    static func minesText(_ text: String, enabled: Bool) -> String {
        enabled ? oopsquaresText(text) : text
    }

    static func name(for tab: SettingsTab, enabled: Bool) -> String {
        enabled ? session[tab] ?? tab.rawValue : tab.rawValue
    }

    static func hasHexName(_ tab: SettingsTab, enabled: Bool) -> Bool {
        ["Hexes", "Number Hexes"].contains(name(for: tab, enabled: enabled))
    }

    static func homeName(for tab: SettingsTab, enabled: Bool, hex: Bool, hexTitle: String? = nil) -> String {
        if hex, !enabled, let hexTitle {
            return hexTitle
        }
        return name(for: tab, enabled: enabled)
    }
}

extension SettingsTab {
    var displayName: String {
        AlternativeNames.name(for: self, enabled: UserDefaults.standard.bool(forKey: AlternativeNames.key))
    }
}
