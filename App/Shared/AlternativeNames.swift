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

        let shapes = shuffle(["Blocks", "Squares"])
        let numbers = shuffle(["Number Blocks", "Number Squares"])
        let words = shuffle(["Words 1", "Words 2", "Words 3"])
        return [
            .twoTone: shapes[0], .sightlines: shapes[1],
            .sudoku: numbers[0], .kakuro: numbers[1],
            .fiveLetters: words[0], .wordWheel: words[1], .crossword: words[2],
            .mines: random.nextBool() ? "Shortsightedlines" : "Oopsquares",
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

    static func name(for tab: SettingsTab, enabled: Bool) -> String {
        enabled ? session[tab] ?? tab.rawValue : tab.rawValue
    }
}

extension SettingsTab {
    var displayName: String {
        AlternativeNames.name(for: self, enabled: UserDefaults.standard.bool(forKey: AlternativeNames.key))
    }
}
