import Foundation

/// Switches for the Maestro e2e run. e2e/run.sh sets these in the simulator's
/// global defaults, so they survive `clearState`. Release builds ignore them.
enum E2E {
    /// Stops the on-screen game clocks ticking. A clock that changes twice a second
    /// keeps Maestro waiting for the screen to settle after every tap.
    static let freezeClock: Bool = {
        #if DEBUG
            UserDefaults.standard.bool(forKey: "PuzzlesE2EFreezeClock")
        #else
            false
        #endif
    }()
}
