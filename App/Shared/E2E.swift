import Foundation

enum E2E {
    static let freezeClock: Bool = {
        #if DEBUG
            UserDefaults.standard.bool(forKey: "PuzzlesE2EFreezeClock")
        #else
            false
        #endif
    }()
}
