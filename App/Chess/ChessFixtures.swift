import ChessEngine

#if DEBUG
    enum ChessFixtures {
        private static let tactic = "000o3|8/2p1k3/6p1/1p1P1p2/1P3P2/3K2Pp/7P/8 b - - 1 43|e7d6 d3d4 g6g5 f4g5|959|crushing endgame|"
        private static let mateInOne =
            "0000H|r4rk1/pp3ppp/8/2bqp2b/3N4/P2Bn2P/1PPN1P2/R1BQ1RK1 w - - 1 15|d1h5 d5g2|916|mate mateIn1 middlegame oneMove|"
        private static let promotion = "promo|4k3/1P6/8/8/8/8/8/4K2r b - - 0 1|h1h2 b7b8q|900|mate|"

        static func bank(_ name: String) -> [String: [String]]? {
            switch name {
            case "chess_tactic", "chess_mate_in_one", "chess_promotion":
                [:]
            case "chess_daily_beginner":
                ["chess/beginner.txt": [tactic, mateInOne]]
            default:
                nil
            }
        }

        static func puzzle(_ name: String) -> PuzzleRef? {
            let line =
                switch name {
                case "chess_tactic":
                    tactic
                case "chess_mate_in_one":
                    mateInOne
                case "chess_promotion":
                    promotion
                default:
                    ""
                }
            guard let puzzle = try? Puzzle.decode(line) else {
                return nil
            }
            return PuzzleRef(id: "fixture_\(name)", level: .beginner, puzzle: puzzle)
        }
    }
#endif
