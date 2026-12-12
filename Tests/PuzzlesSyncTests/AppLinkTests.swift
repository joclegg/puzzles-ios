import Foundation
import Testing

@testable import PuzzlesSync

struct AppLinkTests {
    @Test("given an app link to a result when it is read then it names the puzzle, the time and the friend")
    func readsAResultLink() throws {
        // Arrange
        let url = try #require(URL(string: "com.joclegg.puzzles://open/code-breaker/play/easy?d=2026-12-12&t=167000&m=5&f=jo7k2q"))

        // Act
        let link = AppLink.parse(url)

        // Assert
        #expect(
            link
                == .puzzle(
                    LinkChallenge(route: "code-breaker", play: "easy", date: "2026-12-12", score: Score(ms: 167000, moves: 5)),
                    friendCode: "JO7K2Q"))
    }

    @Test("given an app link to an invite when it is read then it gives the friend code")
    func readsAnInviteLink() throws {
        // Arrange
        let url = try #require(URL(string: "com.joclegg.puzzles://open/friends/jo7k2q"))

        // Act
        let link = AppLink.parse(url)

        // Assert
        #expect(link == .invite(code: "JO7K2Q"))
    }

    @Test("given a sign-in link when it is read as an app link then it is not one")
    func ignoresSignInLinks() throws {
        // Arrange
        let url = try #require(URL(string: "com.joclegg.puzzles://auth?code=abc"))

        // Act
        let link = AppLink.parse(url)

        // Assert
        #expect(link == nil)
    }
}
