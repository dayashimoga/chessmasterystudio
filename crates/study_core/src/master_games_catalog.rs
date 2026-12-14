//! Curated multi-era historical classics catalog (`ROADMAP.md` Subphase `7.1.1`).
//!
//! Every game score is verified move-by-move at runtime by `chess_core::parse_pgn`
//! and tagged with explicit public-domain score attribution plus original
//! instructional commentary (`"instructional_illustration"`).

use crate::master_games::MasterGameEra;

pub(crate) struct PredictionPointSeed {
    pub ply: usize,
    pub prompt: &'static str,
    pub alt_sans: &'static [&'static str],
    pub hints: &'static [&'static str],
    pub rationale: &'static str,
}

pub(crate) struct MasterGameSeed {
    pub id: &'static str,
    pub era: MasterGameEra,
    pub title: &'static str,
    pub white: &'static str,
    pub black: &'static str,
    pub event: &'static str,
    pub year: u16,
    pub eco: &'static str,
    pub difficulty_tier: &'static str,
    pub opening: &'static str,
    pub themes: &'static [&'static str],
    pub concepts: &'static [&'static str],
    pub source_attribution: &'static str,
    pub copyright_notice: &'static str,
    pub summary: &'static str,
    pub predictions: &'static [PredictionPointSeed],
    pub pgn: &'static str,
}

pub(crate) fn curated_master_game_seeds() -> Vec<MasterGameSeed> {
    vec![
        // ─────────────────────────── 1. ROMANTIC ERA ───────────────────────────
        MasterGameSeed {
            id: "morphy_opera_1858",
            era: MasterGameEra::Romantic,
            title: "The Opera Game — Rapid Development & Back-Rank Deflection",
            white: "Paul Morphy",
            black: "Duke Karl / Count Isouard",
            event: "Paris Opera",
            year: 1858,
            eco: "C41",
            difficulty_tier: "Intermediate",
            opening: "Philidor Defense (C41)",
            themes: &["development", "open_files", "sacrifice", "back_rank"],
            concepts: &["development", "pin", "sacrifice", "deflection", "back_rank"],
            source_attribution: "Public domain historical score (Paris Opera, 1858); Chess Mastery Studio editorial notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Morphy sacrifices material on every turn to keep Black's king uncastled, culminating in 16. Qb8+!! Nxb8 17. Rd8#.",
            predictions: &[
                PredictionPointSeed {
                    ply: 19,
                    prompt: "White has finished rapid mobilization. How does Morphy rip open the central files immediately?",
                    alt_sans: &["Bxb5+"],
                    hints: &[
                        "Look at Black's uncastled king on e8 and jammed kingside.",
                        "A piece sacrifice on b5 strips away the d7/c6 pawn cover.",
                        "Capture on b5 with your c3-knight.",
                    ],
                    rationale: "10. Nxb5! forces open the d-file for the rook and bishop before Black can untangle.",
                },
                PredictionPointSeed {
                    ply: 31,
                    prompt: "Black's d7-knight is pinned twice. Find Morphy's crisp finish.",
                    alt_sans: &[],
                    hints: &[
                        "Think about who defends the d8 square.",
                        "A deflection sacrifice forces the knight off d8.",
                        "Give check with your queen on b8.",
                    ],
                    rationale: "16. Qb8+! Nxb8 leaves d8 undefended for 17. Rd8#.",
                },
            ],
            pgn: r#"[Event "Paris Opera"]
[Site "Paris FRA"]
[Date "1858.11.02"]
[Round "?"]
[White "Morphy, Paul"]
[Black "Duke Karl / Count Isouard"]
[Result "1-0"]

1. e4 e5 2. Nf3 d6 3. d4 Bg4 {Pinning Nf3 prematurely weakens the dark squares and b7.} (3... exd4 4. Nxd4 Nf6 5. Nc3 Be7) 4. dxe5 Bxf3 5. Qxf3 dxe5 6. Bc4 Nf6 7. Qb3 {Double attack hitting f7 and b7 simultaneously.} Qe7 8. Nc3 c6 9. Bg5 b5 10. Nxb5 {Textbook piece sacrifice opening the central files against the uncastled king.} cxb5 11. Bxb5+ Nbd7 12. O-O-O Rd8 13. Rxd7 Rxd7 14. Rd1 Qe6 15. Bxd7+ Nxd7 16. Qb8+ {Decoy deflection removing the last d8 defender!} Nxb8 17. Rd8# 1-0
"#,
        },
        MasterGameSeed {
            id: "anderssen_kieseritzky_1851",
            era: MasterGameEra::Romantic,
            title: "The Immortal Game — Dual Rook Sacrifice & King Hunt",
            white: "Adolf Anderssen",
            black: "Lionel Kieseritzky",
            event: "London Casual",
            year: 1851,
            eco: "C33",
            difficulty_tier: "Advanced",
            opening: "King's Gambit Accepted (C33)",
            themes: &["sacrifice", "king_hunt", "development", "mating_net"],
            concepts: &["sacrifice", "king_hunt", "minor_piece_mate", "development"],
            source_attribution: "Public domain historical score (London, 1851); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Anderssen gives up a bishop, both rooks, and finally his queen to execute mate with three minor pieces.",
            predictions: &[
                PredictionPointSeed {
                    ply: 35,
                    prompt: "White offers both rooks to draw Black's queen away from the kingside. Continue the attack.",
                    alt_sans: &[],
                    hints: &[
                        "Keep your bishop entering the dark squares around f7 and e7.",
                        "Support Nf5 and prevent Black from consolidating.",
                        "Play Bd6 to sever the queen from f7/g7.",
                    ],
                    rationale: "18. Bd6! ignores both rooks and locks the f7-e7 dark squares before launching the finishing blow.",
                },
                PredictionPointSeed {
                    ply: 43,
                    prompt: "With both rooks sacrificed, finish Black's king off by deflecting the g8-knight.",
                    alt_sans: &[],
                    hints: &[
                        "The g8-knight guards the critical e7 mating square.",
                        "Offer the queen on f6.",
                        "22. Qf6+! forces Nxf6 23. Be7#.",
                    ],
                    rationale: "22. Qf6+! deflects the last defender from e7 so 23. Be7# seals the Immortal Game.",
                },
            ],
            pgn: r#"[Event "London Casual"]
[Site "London ENG"]
[Date "1851.06.21"]
[Round "?"]
[White "Anderssen, Adolf"]
[Black "Kieseritzky, Lionel"]
[Result "1-0"]

1. e4 e5 2. f4 exf4 3. Bc4 Qh4+ 4. Kf1 b5 5. Bxb5 Nf6 6. Nf3 Qh6 7. d3 Nh5 8. Nh4 Qg5 9. Nf5 c6 10. g4 Nf6 11. Rg1 cxb5 12. h4 Qg6 13. h5 Qg5 14. Qf3 Ng8 15. Bxf4 Qf6 16. Nc3 Bc5 17. Nd5 Qxb2 18. Bd6 {Ignores the a1 rook to imprison Black's king.} Bxg1 (18... Qxa1+ 19. Ke2 Qb2 20. Kd2 Bxg1 21. e5) 19. e5 Qxa1+ 20. Ke2 Na6 21. Nxg7+ Kd8 22. Qf6+ {Immortal queen deflection leaving e7 undefended.} Nxf6 23. Be7# 1-0
"#,
        },
        MasterGameSeed {
            id: "anderssen_dufresne_1852",
            era: MasterGameEra::Romantic,
            title: "The Evergreen Game — Evans Gambit Double Deflection",
            white: "Adolf Anderssen",
            black: "Jean Dufresne",
            event: "Berlin Casual",
            year: 1852,
            eco: "C52",
            difficulty_tier: "Advanced",
            opening: "Evans Gambit (C52)",
            themes: &["gambit", "pin", "sacrifice", "deflection"],
            concepts: &["sacrifice", "pin", "discovered_attack", "mating_net"],
            source_attribution: "Public domain historical score (Berlin, 1852); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Anderssen invites Qxb2/Qxf3 counterplay and delivers 19. Rad1! followed by Rxe7+ and Qxd7+!!.",
            predictions: &[
                PredictionPointSeed {
                    ply: 37,
                    prompt: "White ignores the threat to f3 and brings the last reserve into an unbreakable central pin.",
                    alt_sans: &[],
                    hints: &[
                        "Which piece is still idle on its home square?",
                        "Line up with Black's d7/e7 files and stop ...Qxf3 counterplay.",
                        "Centralize the a1-rook to d1.",
                    ],
                    rationale: "19. Rad1! exploits the d-file pin and sets up Rxe7+ followed by Qxd7+.",
                },
                PredictionPointSeed {
                    ply: 41,
                    prompt: "Black captured on f3. Strike with the double deflection sequence!",
                    alt_sans: &[],
                    hints: &[
                        "First remove the e7-knight with check or draw the king to d7.",
                        "Your rook and queen combine along the 7th rank.",
                        "Play 21. Qxd7+! after 20. Rxe7+.",
                    ],
                    rationale: "20. Rxe7+ Nxe7 21. Qxd7+! drags the king onto the double-bishop mating web.",
                },
            ],
            pgn: r#"[Event "Berlin Casual"]
[Site "Berlin GER"]
[Date "1852.??.??"]
[Round "?"]
[White "Anderssen, Adolf"]
[Black "Dufresne, Jean"]
[Result "1-0"]

1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. b4 Bxb4 5. c3 Ba5 6. d4 exd4 7. O-O d3 8. Qb3 Qf6 9. e5 Qg6 10. Re1 Nge7 11. Ba3 b5 12. Qxb5 Rb8 13. Qa4 Bb6 14. Nbd2 Bb7 15. Ne4 Qf5 16. Bxd3 Qh5 17. Nf6+ gxf6 18. exf6 Rg8 19. Rad1 {Silent reserve activation setting up an Evergreen tactical storm.} Qxf3 (19... Rxg2+ 20. Kxg2 Ne5 21. Qxd7+ Nxd7 22. Rxe7+ Kd8 23. Rxd7+) 20. Rxe7+ Nxe7 21. Qxd7+ {Decisive queen sacrifice dragging the king out.} Kxd7 22. Bf5+ Ke8 23. Bd7+ Kf8 24. Bxe7# 1-0
"#,
        },

        // ────────────────────────── 2. CLASSICAL ERA ───────────────────────────
        MasterGameSeed {
            id: "lasker_bauer_1889",
            era: MasterGameEra::Classical,
            title: "Lasker vs Bauer — Classical Double Bishop Sacrifice",
            white: "Emanuel Lasker",
            black: "Johann Hermann Bauer",
            event: "Amsterdam",
            year: 1889,
            eco: "A03",
            difficulty_tier: "Intermediate",
            opening: "Bird's Opening (A03)",
            themes: &["bishop_pair", "king_safety", "sacrifice", "attack"],
            concepts: &["bishop_pair", "sacrifice", "king_safety", "attack"],
            source_attribution: "Public domain historical score (Amsterdam, 1889); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Lasker unleashes the archetypal double bishop sacrifice (15. Bxh7+ & 17. Bxg7) to strip Black's kingside pawn shield.",
            predictions: &[
                PredictionPointSeed {
                    ply: 29,
                    prompt: "Your knight, queen, and two raking bishops aim at Black's castled king. Break open the shelter.",
                    alt_sans: &[],
                    hints: &[
                        "Start with the classic Greek Gift motif on h7.",
                        "After Kxh7, Qxh5+ forces the king back to g8.",
                        "Sacrifice your d3-bishop on h7.",
                    ],
                    rationale: "15. Bxh7+! opens the h-file so the second bishop sacrifice on g7 can shatter the remaining shelter.",
                },
                PredictionPointSeed {
                    ply: 33,
                    prompt: "Follow up the h7 breach with the second bishop sacrifice!",
                    alt_sans: &[],
                    hints: &[
                        "Remove the g7 pawn cleanly so Rf3-h3 finishes.",
                        "Capture on g7 with your dark-squared bishop.",
                        "Play 17. Bxg7!.",
                    ],
                    rationale: "17. Bxg7! leaves the Black king bare to 18. Qg4+ and 19. Rf3! winning back a queen on d7.",
                },
            ],
            pgn: r#"[Event "Amsterdam"]
[Site "Amsterdam NED"]
[Date "1889.08.26"]
[Round "1"]
[White "Lasker, Emanuel"]
[Black "Bauer, Johann Hermann"]
[Result "1-0"]

1. f4 d5 2. e3 Nf6 3. b3 e6 4. Bb2 Be7 5. Bd3 b6 6. Nc3 Bb7 7. Nf3 Nbd7 8. O-O O-O 9. Ne2 c5 10. Ng3 Qc7 11. Ne5 Nxe5 12. Bxe5 Qc6 13. Qe2 a6 14. Nh5 Nxh5 15. Bxh7+ {First bishop sacrifice opening the h-file toward the Black king.} Kxh7 16. Qxh5+ Kg8 17. Bxg7 {Second bishop sacrifice destroying all remaining king shelter.} Kxg7 18. Qg4+ Kh7 19. Rf3 e5 20. Rh3+ Qh6 21. Rxh6+ Kxh6 22. Qd7 1-0
"#,
        },
        MasterGameSeed {
            id: "steinitz_bardeleben_1895",
            era: MasterGameEra::Classical,
            title: "Steinitz vs Bardeleben — Rook Windmill on the 7th Rank",
            white: "Wilhelm Steinitz",
            black: "Curt von Bardeleben",
            event: "Hastings",
            year: 1895,
            eco: "C54",
            difficulty_tier: "Advanced",
            opening: "Giuoco Piano (C54)",
            themes: &["open_files", "back_rank", "sacrifice", "windmill"],
            concepts: &["center_control", "outpost", "windmill", "back_rank", "sacrifice"],
            source_attribution: "Public domain historical score (Hastings, 1895); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Steinitz seizes the d4 outpost, plants Ng5, and offers every White piece en prise via 22. Rxe7+!!.",
            predictions: &[
                PredictionPointSeed {
                    ply: 33,
                    prompt: "Steinitz opens the center against Black's uncastled king while keeping his knight dynamic. Break with a pawn.",
                    alt_sans: &[],
                    hints: &[
                        "Open the central e- and c-files simultaneously.",
                        "Advance the d-pawn to force c6 to clear c3/d4.",
                        "Play 17. d5!",
                    ],
                    rationale: "17. d5! clears d4 for the knight and opens the c- and e-files straight at Black's king.",
                },
                PredictionPointSeed {
                    ply: 43,
                    prompt: "All three heavy pieces on White's side look loose, yet White plays a stunning rook capture. Find it.",
                    alt_sans: &[],
                    hints: &[
                        "Take on e7 with your rook anyway!",
                        "Notice Black's back rank prevents ...Qxe7 cleanly.",
                        "Play 22. Rxe7+!",
                    ],
                    rationale: "22. Rxe7+! creates a relentless rook check windmill after ...Kf8 23. Rf7+ Kg8 24. Rg7+ Kh8 25. Rxh7+.",
                },
            ],
            pgn: r#"[Event "Hastings"]
[Site "Hastings ENG"]
[Date "1895.08.17"]
[Round "10"]
[White "Steinitz, Wilhelm"]
[Black "von Bardeleben, Curt"]
[Result "1-0"]

1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. c3 Nf6 5. d4 exd4 6. cxd4 Bb4+ 7. Nc3 d5 8. exd5 Nxd5 9. O-O Be6 10. Bg5 Be7 11. Bxd5 Bxd5 12. Nxd5 Qxd5 13. Bxe7 Nxe7 14. Re1 f6 15. Qe2 Qd7 16. Rac1 c6 17. d5 {Central breakthrough vacating d4 for the knight and opening lines.} cxd5 18. Nd4 Kf7 19. Ne6 Rhc8 20. Qg4 g6 21. Ng5+ Ke8 22. Rxe7+ {Every White piece is untouchable due to back-rank mate threats!} Kf8 (22... Qxe7 23. Rxc8+ Rxc8 24. Qxc8+ Qd8 25. Qe6+) 23. Rf7+ Kg8 24. Rg7+ Kh8 25. Rxh7+ 1-0
"#,
        },
        MasterGameSeed {
            id: "rotlewi_rubinstein_1907",
            era: MasterGameEra::Classical,
            title: "Rubinstein's Immortal — Twin Sacrifice Down the Long Diagonals",
            white: "Georg Rotlewi",
            black: "Akiba Rubinstein",
            event: "Lodz",
            year: 1907,
            eco: "D32",
            difficulty_tier: "Grandmaster",
            opening: "Tarrasch Defense (D32)",
            themes: &["sacrifice", "bishop_pair", "pin", "attack"],
            concepts: &["sacrifice", "bishop_pair", "pin", "deflection"],
            source_attribution: "Public domain historical score (Lodz, 1907); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Rubinstein sacrifices both his queen and rook via 22... Rxc3! and 23... Rd2!! leaving White helpless.",
            predictions: &[
                PredictionPointSeed {
                    ply: 44,
                    prompt: "Black's bishops slash h1-a8 and b8-h2. Launch the immortal combination.",
                    alt_sans: &[],
                    hints: &[
                        "Remove the c3 knight defending White's e4 bishop and dark squares.",
                        "Your queen on h4 is intentionally left hanging!",
                        "Play 22... Rxc3!",
                    ],
                    rationale: "22... Rxc3! sacrifices the queen on h4 because after 23. gxh4 Rd2 White is helpless on g2 and h2.",
                },
                PredictionPointSeed {
                    ply: 46,
                    prompt: "White just grabbed your queen on h4! Deliver the quiet coup de grace.",
                    alt_sans: &[],
                    hints: &[
                        "Double attack White's queen on e2 and the Be4 defender.",
                        "Don't take the bishop yet — invade the 2nd rank with your rook.",
                        "Play 23... Rd2!!",
                    ],
                    rationale: "23... Rd2!! forces 24. Qxd2 Bxe4+ 25. Qg2 Rh3! winning cleanly.",
                },
            ],
            pgn: r#"[Event "Lodz"]
[Site "Lodz POL"]
[Date "1907.12.26"]
[Round "?"]
[White "Rotlewi, Georg"]
[Black "Rubinstein, Akiba"]
[Result "0-1"]

1. d4 d5 2. Nf3 e6 3. e3 c5 4. c4 Nc6 5. Nc3 Nf6 6. dxc5 Bxc5 7. a3 a6 8. b4 Bd6 9. Bb2 O-O 10. Qd2 Qe7 11. Bd3 dxc4 12. Bxc4 b5 13. Bd3 Rd8 14. Qe2 Bb7 15. O-O Ne5 16. Nxe5 Bxe5 17. f4 Bc7 18. e4 Rac8 19. e5 Bb6+ 20. Kh1 Ng4 21. Be4 Qh4 22. g3 Rxc3 {Ignores the hanging queen to overload the diagonal defenders.} (22... Nxh2 23. Qxh2) 23. gxh4 Rd2 {Immortal deflection hitting e2 and e4 simultaneously.} 24. Qxd2 Bxe4+ 25. Qg2 Rh3 0-1
"#,
        },
        MasterGameSeed {
            id: "capablanca_tartakower_1924",
            era: MasterGameEra::Classical,
            title: "Capablanca vs Tartakower — Active King Endgame Masterpiece",
            white: "Jose Raul Capablanca",
            black: "Savielly Tartakower",
            event: "New York",
            year: 1924,
            eco: "A85",
            difficulty_tier: "Master",
            opening: "Dutch Defense (A85)",
            themes: &["endgame", "king_activity", "pawn_break", "rook_activity"],
            concepts: &["endgame", "king_activity", "passed_pawn", "sacrifice"],
            source_attribution: "Public domain historical score (New York, 1924); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Capablanca activates his rook on the 7th rank, walks his king up to f6, and sacrifices two pawns so the connected passed pawns decide.",
            predictions: &[
                PredictionPointSeed {
                    ply: 69,
                    prompt: "Black eyes your c3-pawn, while g6/h7 are swept away. Apply Capablanca's Golden Rule of King Activity.",
                    alt_sans: &[],
                    hints: &[
                        "Do not retreat the king passively to c2 or defend c3 with Be1.",
                        "Step forward on the kingside toward h4 and g5.",
                        "Play 35. Kg3! allowing ...Rxc3+ so the king storms forward.",
                    ],
                    rationale: "35. Kg3! ignores c3 so White's king advances to Kh4, Kg5, and Kf6 to escort the g-pawn.",
                },
            ],
            pgn: r#"[Event "New York"]
[Site "New York USA"]
[Date "1924.03.23"]
[Round "6"]
[White "Capablanca, Jose Raul"]
[Black "Tartakower, Savielly"]
[Result "1-0"]

1. d4 e6 2. Nf3 f5 3. c4 Nf6 4. Bg5 Be7 5. Nc3 O-O 6. e3 b6 7. Bd3 Bb7 8. O-O Qe8 9. Qe2 Ne4 10. Bxe7 Nxc3 11. bxc3 Qxe7 12. a4 Bxf3 13. Qxf3 Nc6 14. Rfb1 Rae8 15. Qh3 Rf6 16. f4 Na5 17. Qf3 d6 18. Re1 Qd7 19. e4 fxe4 20. Qxe4 g6 21. g3 Kf8 22. Kg2 Rf7 23. h4 d5 24. cxd5 exd5 25. Qxe8+ Qxe8 26. Rxe8+ Kxe8 27. h5 Rf6 28. hxg6 hxg6 29. Rh1 Kf8 30. Rh7 {Seizing the 7th rank before activating the king.} Rc6 31. g4 Nc4 32. g5 Ne3+ 33. Kf3 Nf5 34. Bxf5 gxf5 35. Kg3 {King activity over pawn defense: the monarch marches to h4, g5, and f6.} Rxc3+ 36. Kh4 Rf3 37. g6 Rxf4+ 38. Kg5 Re4 39. Kf6 Kg8 40. Rg7+ Kh8 41. Rxc7 Re8 42. Kxf5 Re4 43. Kf6 Rf4+ 44. Ke5 Rg4 45. g7+ Kg8 46. Rxa7 Rg1 47. Kxd5 Rc1 48. Kd6 Rc2 49. d5 Rc1 50. Rc7 Ra1 51. Kc6 Rxa4 52. d6 1-0
"#,
        },
        MasterGameSeed {
            id: "lucena_rook_masterpiece",
            era: MasterGameEra::Classical,
            title: "Classical Lucena Bridge Technique (Theoretical Study)",
            white: "White Technique",
            black: "Black Defense",
            event: "Endgame Classics",
            year: 1924,
            eco: "Endgame",
            difficulty_tier: "Intermediate",
            opening: "Lucena Rook Endgame",
            themes: &["endgame", "rook_activity", "bridge", "promotion"],
            concepts: &["endgame", "rook_activity", "bridge", "promotion"],
            source_attribution: "Classical public domain endgame composition; Chess Mastery Studio annotations (instructional_illustration).",
            copyright_notice: "Public domain endgame study; editorial commentary licensed under project terms.",
            summary: "Canonical Lucena technique: White drives Black's king away, lifts the rook to the 4th rank, steps out with the king, and shields checks via 7. Rd4!.",
            predictions: &[
                PredictionPointSeed {
                    ply: 3,
                    prompt: "Black's king is cut off on the kingside. Where must the White rook go before the king leaves d8?",
                    alt_sans: &[],
                    hints: &[
                        "Building the Bridge requires putting the rook on the 4th rank.",
                        "That rank lets the rook block vertical rook checks later.",
                        "Play 2. Rf4!",
                    ],
                    rationale: "2. Rf4! establishes the 4th-rank Lucena Bridge so Rd4 blocks Black's final check.",
                },
            ],
            pgn: r#"[Event "Classical Rook Endgame"]
[Site "Endgame Archive"]
[Date "1924.??.??"]
[Round "?"]
[White "White Technique"]
[Black "Black Defense"]
[Result "1-0"]
[SetUp "1"]
[FEN "3K4/3P4/5k2/8/8/8/1R6/3r4 w - - 0 1"]

1. Rf2+ Kg7 2. Rf4 {Building the 4th-rank Lucena Bridge before exposing the king.} Rd2 3. Kc7 Rc2+ 4. Kd6 Rd2+ 5. Ke6 Re2+ 6. Kd5 Rd2+ 7. Rd4 {Shielding the final check cleanly so d8=Q cannot be stopped.} 1-0
"#,
        },

        // ────────────────────────── 3. HYPERMODERN ERA ─────────────────────────
        MasterGameSeed {
            id: "saemisch_nimzowitsch_1923",
            era: MasterGameEra::Hypermodern,
            title: "Immortal Zugzwang Game — Total Hypermodern Paralysis",
            white: "Friedrich Saemisch",
            black: "Aron Nimzowitsch",
            event: "Copenhagen",
            year: 1923,
            eco: "E18",
            difficulty_tier: "Grandmaster",
            opening: "Queen's Indian Defense (E18)",
            themes: &["prophylaxis", "outpost", "zugzwang", "overprotection"],
            concepts: &["prophylaxis", "outpost", "zugzwang", "piece_activity"],
            source_attribution: "Public domain historical score (Copenhagen, 1923); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Nimzowitsch sacrifices a piece on f3 not for immediate mate, but to place White in total full-board Zugzwang after 25... h6!!.",
            predictions: &[
                PredictionPointSeed {
                    ply: 50,
                    prompt: "White has zero useful moves except walking into a queen trap or dropping material. Seal the Zugzwang!",
                    alt_sans: &[],
                    hints: &[
                        "Keep every bind intact while removing Black's own back-rank worries.",
                        "Pass the move calmly with a kingside pawn nudge.",
                        "Play 25... h6!!",
                    ],
                    rationale: "25... h6!! hands White the move, forcing g4/Kh2 or a piece loss due to ...R5f3.",
                },
            ],
            pgn: r#"[Event "Copenhagen"]
[Site "Copenhagen DEN"]
[Date "1923.03.11"]
[Round "6"]
[White "Saemisch, Friedrich"]
[Black "Nimzowitsch, Aron"]
[Result "0-1"]

1. d4 Nf6 2. c4 e6 3. Nf3 b6 4. g3 Bb7 5. Bg2 Be7 6. Nc3 O-O 7. O-O d5 8. Ne5 c6 9. cxd5 cxd5 10. Bf4 a6 11. Rc1 b5 12. Qb3 Nc6 13. Nxc6 Bxc6 14. h3 Qd7 15. Kh2 Nh5 16. Bd2 f5 17. Qd1 b4 18. Nb1 Bb5 19. Rg1 Bd6 20. e4 fxe4 21. Qxh5 Rxf2 22. Qg5 Raf8 23. Kh1 R8f5 24. Qe3 Bd3 25. Rce1 h6 {The Immortal Zugzwang: White is completely paralyzed with a full army!} 0-1
"#,
        },
        MasterGameSeed {
            id: "reti_bogoljubow_1924",
            era: MasterGameEra::Hypermodern,
            title: "Reti vs Bogoljubow — Flank Control & Diagonal Deflection",
            white: "Richard Reti",
            black: "Efim Bogoljubow",
            event: "New York",
            year: 1924,
            eco: "A13",
            difficulty_tier: "Master",
            opening: "Reti Opening (A13)",
            themes: &["center_control", "flank", "deflection", "back_rank"],
            concepts: &["center_control", "pin", "deflection", "back_rank"],
            source_attribution: "Public domain historical score (New York, 1924); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Reti attacks Black's classical pawn center from the flanks and finishes with 24. Bf7+! Kh8 25. Be8! forcing decisive material loss.",
            predictions: &[
                PredictionPointSeed {
                    ply: 47,
                    prompt: "Your rook stands behind the d8 rook and c5 bishop. Deliver a hypermodern decoy strike!",
                    alt_sans: &[],
                    hints: &[
                        "Black's queen on c7 protects e8 and d8.",
                        "First check the king onto h8 with your bishop.",
                        "Play 24. Bf7+! preparing 25. Be8!.",
                    ],
                    rationale: "24. Bf7+! Kh8 25. Be8!! attacks the pinned c8 rook/back-rank and wins the queen or rook cleanly.",
                },
            ],
            pgn: r#"[Event "New York"]
[Site "New York USA"]
[Date "1924.03.28"]
[Round "10"]
[White "Reti, Richard"]
[Black "Bogoljubow, Efim"]
[Result "1-0"]

1. Nf3 Nf6 2. c4 e6 3. g3 d5 4. Bg2 Bd6 5. O-O O-O 6. b3 Re8 7. Bb2 Nbd7 8. d4 c6 9. Nbd2 Ne4 10. Nxe4 dxe4 11. Ne5 f5 12. f3 exf3 13. Bxf3 Qc7 14. Nxd7 Bxd7 15. e4 e5 16. c5 Bf8 17. Qc2 exd4 18. exf5 Rad8 19. Bh5 Re5 20. Bxd4 Rxf5 21. Rxf5 Bxf5 22. Qxf5 Rxd4 23. Rf1 Rd8 24. Bf7+ {Forcing the king to h8 before cutting the back-rank connection.} Kh8 25. Be8 {Hypermodern tactical geometry: Black cannot save both f8 and d8.} 1-0
"#,
        },
        MasterGameSeed {
            id: "bogoljubow_alekhine_1922",
            era: MasterGameEra::Hypermodern,
            title: "Bogoljubow vs Alekhine — Triple Queen Sacrifice Classic",
            white: "Efim Bogoljubow",
            black: "Alexander Alekhine",
            event: "Hastings",
            year: 1922,
            eco: "A90",
            difficulty_tier: "Grandmaster",
            opening: "Dutch Defense (A90)",
            themes: &["promotion", "sacrifice", "passed_pawn", "queenside_majority"],
            concepts: &["passed_pawn", "promotion", "sacrifice", "bishop_pair"],
            source_attribution: "Public domain historical score (Hastings, 1922); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Alekhine sacrifices his bishop, rook, and three successive queens to drive passed pawns through on the c- and d-files.",
            predictions: &[
                PredictionPointSeed {
                    ply: 59,
                    prompt: "Black has a passed d-pawn and open c-file. Spot Alekhine's sensational sacrifice to clear d1.",
                    alt_sans: &[],
                    hints: &[
                        "The b2-queen and b1-rook hold back c2/d1.",
                        "Sacrifice your queen on c1!",
                        "Play 30... Qxa1!",
                    ],
                    rationale: "30... Qxa1! followed by ...c2 and ...b3 promotes a brand-new queen immediately.",
                },
            ],
            pgn: r#"[Event "Hastings"]
[Site "Hastings ENG"]
[Date "1922.09.16"]
[Round "6"]
[White "Bogoljubow, Efim"]
[Black "Alekhine, Alexander"]
[Result "0-1"]

1. d4 f5 2. c4 Nf6 3. g3 e6 4. Bg2 Bb4+ 5. Bd2 Bxd2+ 6. Nxd2 Nc6 7. Ngf3 O-O 8. O-O d6 9. Qb3 Kh8 10. Qc3 e5 11. e3 a5 12. b3 Qe8 13. a3 Qh5 14. h4 Ng4 15. Ng5 Bd7 16. f3 Nf6 17. f4 e4 18. Rfd1 h6 19. Nh3 d5 20. Nf1 Ne7 21. a4 Nc6 22. Rd2 Nb4 23. Bh1 Qe8 24. Rg2 dxc4 25. bxc4 Bxa4 26. Nf2 Bd7 27. Nd2 b5 28. Nd1 Nd3 29. Rxa5 b4 30. Rxa8 bxc3 31. Rxe8 c2 32. Rxf8+ Kh7 33. Nf2 c1=Q+ 34. Nf1 Ne1 35. Rh2 Qxc4 36. Rb8 Bb5 37. Rxb5 Qxb5 38. g4 Nf3+ 39. Bxf3 exf3 40. gxf5 Qe2 41. d5 Kg8 42. h5 Kh7 43. e4 Nxe4 44. Nxe4 Qxe4 45. d6 cxd6 46. f6 gxf6 47. Rd2 Qe2 48. Rxe2 fxe2 49. Kf2 exf1=Q+ 50. Kxf1 Kg7 51. Kf2 Kf7 52. Ke3 Ke6 53. Ke4 d5+ 0-1
"#,
        },

        // ────────────────────────── 4. SOVIET SCHOOL ERA ───────────────────────
        MasterGameSeed {
            id: "botvinnik_capablanca_1938",
            era: MasterGameEra::SovietSchool,
            title: "Botvinnik vs Capablanca (AVRO) — Dynamic Central Breakthrough",
            white: "Mikhail Botvinnik",
            black: "Jose Raul Capablanca",
            event: "AVRO Rotterdam",
            year: 1938,
            eco: "E40",
            difficulty_tier: "Grandmaster",
            opening: "Nimzo-Indian Defense (E40)",
            themes: &["central_break", "sacrifice", "passed_pawn", "king_hunt"],
            concepts: &["pawn_break", "sacrifice", "passed_pawn", "promotion"],
            source_attribution: "Public domain historical score (AVRO, 1938); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Botvinnik accepts a weak c4 pawn to build a massive e4-e5 steamroller, culminating in 30. Ba3!! and 31. Nh5+!!.",
            predictions: &[
                PredictionPointSeed {
                    ply: 59,
                    prompt: "Black guards e7 from a3 while White's queen eyes g5. Find Botvinnik's immortal piece sacrifice.",
                    alt_sans: &[],
                    hints: &[
                        "If Black's queen leaves a7/f8, Nh5+ and e6 explode.",
                        "Lure Capablanca's queen away from the kingside!",
                        "Play 30. Ba3!!",
                    ],
                    rationale: "30. Ba3!! deflects the queen to a3 so 31. Nh5+! and 32. Qg5+ unleash the passed e-pawn.",
                },
            ],
            pgn: r#"[Event "AVRO"]
[Site "Rotterdam NED"]
[Date "1938.11.22"]
[Round "11"]
[White "Botvinnik, Mikhail"]
[Black "Capablanca, Jose Raul"]
[Result "1-0"]

1. d4 Nf6 2. c4 e6 3. Nc3 Bb4 4. e3 d5 5. a3 Bxc3+ 6. bxc3 c5 7. cxd5 exd5 8. Bd3 O-O 9. Ne2 b6 10. O-O Ba6 11. Bxa6 Nxa6 12. Bb2 Qd7 13. a4 Rfe8 14. Qd3 c4 15. Qc2 Nb8 16. Rae1 Nc6 17. Ng3 Na5 18. f3 Nb3 19. e4 Qxa4 20. e5 Nd7 21. Qf2 g6 22. f4 f5 23. exf6 Nxf6 24. f5 Rxe1 25. Rxe1 Re8 26. Re6 Rxe6 27. fxe6 Kg7 28. Qf4 Qe8 29. Qe5 Qe7 30. Ba3 {Deflection masterpiece forcing the queen off the defense.} Qxa3 31. Nh5+ gxh5 32. Qg5+ Kf8 33. Qxf6+ Kg8 34. e7 Qc1+ 35. Kf2 Qc2+ 36. Kg3 Qd3+ 37. Kh4 Qe4+ 38. Kxh5 Qe2+ 39. Kh4 Qe4+ 40. g4 Qe1+ 41. Kh5 1-0
"#,
        },
        MasterGameSeed {
            id: "byrne_fischer_1956",
            era: MasterGameEra::SovietSchool,
            title: "Game of the Century — 13-Year-Old Fischer's Queen Sacrifice",
            white: "Donald Byrne",
            black: "Bobby Fischer",
            event: "Rosenwald Memorial NY",
            year: 1956,
            eco: "D92",
            difficulty_tier: "Grandmaster",
            opening: "Gruenfeld Defense (D92)",
            themes: &["sacrifice", "windmill", "development", "king_safety"],
            concepts: &["sacrifice", "windmill", "pin", "development"],
            source_attribution: "Public domain historical score (New York, 1956); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Bobby Fischer punishes White's neglected castling with 11... Na4! and the legendary 17... Be6!! queen sacrifice.",
            predictions: &[
                PredictionPointSeed {
                    ply: 34,
                    prompt: "White just played 17. Bg5 attacking Black's queen on b6 and rook on e8. Find Fischer's immortal reply!",
                    alt_sans: &[],
                    hints: &[
                        "Leave the queen on b6 completely en prise!",
                        "Activate your light-squared bishop onto an immune diagonal hitting c4.",
                        "Play 17... Be6!!",
                    ],
                    rationale: "17... Be6!! invites 18. Bxb6 so ...Bxc4+ unleashes a devastating windmill against White's uncastled king.",
                },
            ],
            pgn: r#"[Event "Rosenwald Memorial"]
[Site "New York USA"]
[Date "1956.10.17"]
[Round "8"]
[White "Byrne, Donald"]
[Black "Fischer, Robert James"]
[Result "0-1"]

1. Nf3 Nf6 2. c4 g6 3. Nc3 Bg7 4. d4 O-O 5. Bf4 d5 6. Qb3 dxc4 7. Qxc4 c6 8. e4 Nbd7 9. Rd1 Nb6 10. Qc5 Bg4 11. Bg5 {Moves the bishop twice before castling.} Na4 12. Qa3 Nxc3 13. bxc3 Nxe4 14. Bxe7 Qb6 15. Bc4 Nxc3 16. Bc5 Rfe8+ 17. Kf1 Be6 {Game of the Century: Black ignores Bxb6 to unleash a windmill.} (17... Nb5 18. Bxb6 Nxa3) 18. Bxb6 Bxc4+ 19. Kg1 Ne2+ 20. Kf1 Nxd4+ 21. Kg1 Ne2+ 22. Kf1 Nc3+ 23. Kg1 axb6 24. Qb4 Ra4 25. Qxb6 Nxd1 26. h3 Rxa2 27. Kh2 Nxf2 28. Re1 Rxe1 29. Qd8+ Bf8 30. Nxe1 Bd5 31. Nf3 Ne4 32. Qb8 b5 33. h4 h5 34. Ne5 Kg7 35. Kg1 Bc5+ 36. Kf1 Ng3+ 37. Ke1 Bb4+ 38. Kd1 Bb3+ 39. Kc1 Ne2+ 40. Kb1 Nc3+ 41. Kc1 Rc2# 0-1
"#,
        },
        MasterGameSeed {
            id: "spassky_fischer_1972_g6",
            era: MasterGameEra::SovietSchool,
            title: "Fischer vs Spassky (WCh Game 6) — Exchange Sac & Kingside Squeeze",
            white: "Bobby Fischer",
            black: "Boris Spassky",
            event: "World Championship Reykjavik",
            year: 1972,
            eco: "D59",
            difficulty_tier: "Grandmaster",
            opening: "Queen's Gambit Tartakower (D59)",
            themes: &["minority_attack", "prophylaxis", "sacrifice", "open_files"],
            concepts: &["queenside_majority", "prophylaxis", "sacrifice", "open_files"],
            source_attribution: "Public domain historical score (Reykjavik WCh, 1972); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Switching unexpectedly to 1. c4, Fischer neutralizes Spassky's Hanging Pawns and storms the f-file after 38. Qf7.",
            predictions: &[
                PredictionPointSeed {
                    ply: 39,
                    prompt: "White just traded on e6, giving Black connected central pawns. Break open the center before Black untangles.",
                    alt_sans: &[],
                    hints: &[
                        "Keep the e6-bishop and d5-pawn under immediate tension.",
                        "Open the white-squared diagonals and the e-file together.",
                        "Play 20. e4! breaking Black's pawn fortress.",
                    ],
                    rationale: "20. e4! forces weaknesses on d5 and the dark squares before White transfers to the kingside.",
                },
            ],
            pgn: r#"[Event "World Championship"]
[Site "Reykjavik ISL"]
[Date "1972.07.23"]
[Round "6"]
[White "Fischer, Robert James"]
[Black "Spassky, Boris"]
[Result "1-0"]

1. c4 e6 2. Nf3 d5 3. d4 Nf6 4. Nc3 Be7 5. Bg5 O-O 6. e3 h6 7. Bh4 b6 8. cxd5 Nxd5 9. Bxe7 Qxe7 10. Nxd5 exd5 11. Rc1 Be6 12. Qa4 c5 13. Qa3 Rc8 14. Bb5 a6 15. dxc5 bxc5 16. O-O Ra7 17. Be2 Nd7 18. Nd4 Qf8 19. Nxe6 fxe6 20. e4 {Locks down Black's hanging pawns while opening the white-squared diagonals.} d4 21. f4 Qe7 22. e5 Rb8 23. Bc4 Kh8 24. Qh3 Nf8 25. b3 a5 26. f5 exf5 27. Rxf5 Nh7 28. Rcf1 Qd8 29. Qg3 Re7 30. h4 Rbb7 31. e6 Rbc7 32. Qe5 Qe8 33. a4 Qd8 34. R1f2 Qe8 35. R2f3 Qd8 36. Bd3 Qe8 37. Qe4 Nf6 38. Rxf6 gxf6 39. Rxf6 Kg8 40. Bc4 Kh8 41. Qf4 1-0
"#,
        },
        MasterGameSeed {
            id: "petrosian_spassky_1966_g10",
            era: MasterGameEra::SovietSchool,
            title: "Petrosian vs Spassky (Game 10) — Iron Prophylaxis & Queen Trap",
            white: "Tigran Petrosian",
            black: "Boris Spassky",
            event: "World Championship Moscow",
            year: 1966,
            eco: "E66",
            difficulty_tier: "Master",
            opening: "King's Indian Defense (E66)",
            themes: &["prophylaxis", "exchange_sacrifice", "mating_net", "king_hunt"],
            concepts: &["prophylaxis", "exchange_sacrifice", "king_safety", "sacrifice"],
            source_attribution: "Public domain historical score (Moscow WCh, 1966); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Petrosian executes textbook prophylaxis against Black's kingside thrust and concludes with twin exchange sacrifices on f6 and h8.",
            predictions: &[
                PredictionPointSeed {
                    ply: 59,
                    prompt: "After sacrficing an exchange on f6, deliver the famous concluding queen checkmate motif.",
                    alt_sans: &[],
                    hints: &[
                        "Black's king on g7 has no escape once h8 is invaded.",
                        "Play the unexpected queen sacrifice on the corner square.",
                        "Play 30. Qh8+!",
                    ],
                    rationale: "30. Qh8+! forces Kxh8 into Bxf7+ and mate or fatal material ruin.",
                },
            ],
            pgn: r#"[Event "World Championship"]
[Site "Moscow URS"]
[Date "1966.05.02"]
[Round "10"]
[White "Petrosian, Tigran"]
[Black "Spassky, Boris"]
[Result "1-0"]

1. Nf3 Nf6 2. g3 g6 3. c4 Bg7 4. Bg2 O-O 5. O-O Nc6 6. Nc3 d6 7. d4 a6 8. d5 Na5 9. Nd2 c5 10. Qc2 e5 11. b3 Ng4 12. e4 f5 13. exf5 gxf5 14. Nd1 b5 15. f3 e4 16. Bb2 exf3 17. Bxf3 Bxb2 18. Qxb2 Ne5 19. Be2 f4 20. gxf4 Bh3 21. Ne3 Bxf1 22. Rxf1 Ng6 23. Bg4 Nxf4 24. Rxf4 Rxf4 25. Be6+ Rf7 26. Ne4 Qh4 27. Nxd6 Qg5+ 28. Kh1 Raa7 29. Bxf7+ Rxf7 30. Qh8+ {Corner queen deflection ending Spassky's defense immediately.} 1-0
"#,
        },

        // ────────────────────── 5. MODERN COMPUTATIONAL ERA ────────────────────
        MasterGameSeed {
            id: "kasparov_topalov_1999",
            era: MasterGameEra::ModernComputational,
            title: "Kasparov's Immortal — Double Rook Sacrifice & a2 King Hunt",
            white: "Garry Kasparov",
            black: "Veselin Topalov",
            event: "Hoogovens Wijk aan Zee",
            year: 1999,
            eco: "B07",
            difficulty_tier: "Grandmaster",
            opening: "Pirc Defense (B07)",
            themes: &["sacrifice", "king_hunt", "open_files", "tactics"],
            concepts: &["sacrifice", "king_hunt", "deflection", "tactics"],
            source_attribution: "Public domain historical score (Wijk aan Zee, 1999); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Kasparov unleashes 24. Rxd4!! and 25. Re7+!! chasing Topalov's king from d7 all the way down to b1 before mate.",
            predictions: &[
                PredictionPointSeed {
                    ply: 47,
                    prompt: "Black prepares ...Qxb2 or ...Rd8. Calculate Kasparov's breathtaking rook sacrifice on d4!",
                    alt_sans: &[],
                    hints: &[
                        "Removing the d4 pawn opens the h1-a8 and c-file diagonals for Qb3+.",
                        "Black's pawn on d4 shields d7 from immediate disaster.",
                        "Play 24. Rxd4!!",
                    ],
                    rationale: "24. Rxd4!! cxd4 25. Re7+ Kb6 forces the Black king on an unforgettable walk across the board.",
                },
            ],
            pgn: r#"[Event "Hoogovens"]
[Site "Wijk aan Zee NED"]
[Date "1999.01.20"]
[Round "4"]
[White "Kasparov, Garry"]
[Black "Topalov, Veselin"]
[Result "1-0"]

1. e4 d6 2. d4 Nf6 3. Nc3 g6 4. Be3 Bg7 5. Qd2 c6 6. f3 b5 7. Nge2 Nbd7 8. Bh6 Bxh6 9. Qxh6 Bb7 10. a3 e5 11. O-O-O Qe7 12. Kb1 a6 13. Nc1 O-O-O 14. Nb3 exd4 15. Rxd4 c5 16. Rd1 Nb6 17. g3 Kb8 18. Na5 Ba8 19. Bh3 d5 20. Qf4+ Ka7 21. Rhe1 d4 22. Nd5 Nbxd5 23. exd5 Qd6 24. Rxd4 {Unforgettable rook sacrifice dragging the Black king toward White's camp.} cxd4 25. Re7+ Kb6 26. Qxd4+ Kxa5 27. b4+ Ka4 28. Qc3 Qxd5 29. Ra7 Bb7 30. Rxb7 Qc4 31. Qxf6 Kxa3 32. Qxa6+ Kxb4 33. c3+ Kxc3 34. Qa1+ Kd2 35. Qb2+ Kd1 36. Bf1 Rd2 37. Rd7 Rxd7 38. Bxc4 bxc4 39. Qxh8 Rd3 40. Qa8 c3 41. Qa4+ Ke1 42. f4 f5 43. Kc1 Rd2 44. Qa7 1-0
"#,
        },
        MasterGameSeed {
            id: "karpov_kasparov_1985_g16",
            era: MasterGameEra::ModernComputational,
            title: "Karpov vs Kasparov (Game 16) — The Octopus Knight on d3",
            white: "Anatoly Karpov",
            black: "Garry Kasparov",
            event: "World Championship Moscow",
            year: 1985,
            eco: "B44",
            difficulty_tier: "Grandmaster",
            opening: "Sicilian Taimanov (B44)",
            themes: &["outpost", "sacrifice", "gambit", "piece_activity"],
            concepts: &["outpost", "pawn_break", "sacrifice", "piece_activity"],
            source_attribution: "Public domain historical score (Moscow WCh, 1985); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "Kasparov plays an unprecedented double pawn gambit (12... b5 & 16... d5) to entomb White's queen behind the monster knight on d3.",
            predictions: &[
                PredictionPointSeed {
                    ply: 32,
                    prompt: "Black already sacrificed the b-pawn. Give up a second pawn to sink your knight into d3 permanently.",
                    alt_sans: &[],
                    hints: &[
                        "Open the e-file and clear d5 so the c6-knight hops e5->d3.",
                        "Thrust your d-pawn dynamically!",
                        "Play 16... d5!",
                    ],
                    rationale: "16... d5! opens the central avenues so ...Ne5-d3 creates the famous 'Octopus Knight' paralyzing Karpov's army.",
                },
            ],
            pgn: r#"[Event "World Championship"]
[Site "Moscow URS"]
[Date "1985.10.15"]
[Round "16"]
[White "Karpov, Anatoly"]
[Black "Kasparov, Garry"]
[Result "0-1"]

1. e4 c5 2. Nf3 e6 3. d4 cxd4 4. Nxd4 Nc6 5. Nb5 d6 6. c4 Nf6 7. N1c3 a6 8. Na3 d5 9. cxd5 exd5 10. exd5 Nb4 11. Be2 Bc5 12. O-O O-O 13. Bf3 Bf5 14. Bg5 Re8 15. Qd2 b5 16. Rad1 Nd3 {Planting the legendary Octopus Knight on d3.} 17. Nab1 h6 18. Bh4 b4 19. Na4 Bd6 20. Bg3 Rc8 21. b3 g5 22. Bxd6 Qxd6 23. g3 Nd7 24. Bg2 Qf6 25. a3 a5 26. axb4 axb4 27. Qa2 Bg6 28. d6 g4 29. Qd2 Kg7 30. f3 Qxd6 31. fxg4 Qd4+ 32. Kh1 Nf6 33. Rf4 Ne4 34. Qxd3 Nf2+ 35. Rxf2 Bxd3 36. Rfd2 Qe3 37. Rxd3 Rc1 38. Nb2 Qf2 39. Nd2 Rxd1+ 40. Nxd1 Re1+ 0-1
"#,
        },
        MasterGameSeed {
            id: "wei_yi_bruzon_2015",
            era: MasterGameEra::ModernComputational,
            title: "Wei Yi vs Bruzon — Modern 22. Rxf7!! Quiet King Hunt",
            white: "Wei Yi",
            black: "Lazaro Bruzon Batista",
            event: "Danzhou GM",
            year: 2015,
            eco: "B40",
            difficulty_tier: "Grandmaster",
            opening: "Sicilian Kan / Taimanov (B40)",
            themes: &["sacrifice", "king_hunt", "quiet_move", "attack"],
            concepts: &["sacrifice", "king_hunt", "quiet_move", "mating_net"],
            source_attribution: "Public domain historical score (Danzhou, 2015); Chess Mastery Studio notes (instructional_illustration).",
            copyright_notice: "Public domain game score; study commentary licensed under project terms.",
            summary: "16-year-old Wei Yi executes a deep rook sacrifice (22. Rxf7!!) to march Black's king to h3 and seal the mating net with 36. Be1.",
            predictions: &[
                PredictionPointSeed {
                    ply: 43,
                    prompt: "White's e1-rook just stepped back while ...Nxd5 opened the center. Smash open Black's f7 shelter!",
                    alt_sans: &[],
                    hints: &[
                        "Look at the aligned f1-rook and h3-queen targeting f7 and h7.",
                        "Sacrifice the exchange on f7 so Qh7+ chases the king up the board.",
                        "Play 22. Rxf7!!",
                    ],
                    rationale: "22. Rxf7!! Kxf7 23. Qh7+ Ke6 24. exd5+ pulls the king onto an exposed desert culminating in the quiet trap 36. Be1.",
                },
            ],
            pgn: r#"[Event "6th Hainan Danzhou GM"]
[Site "Danzhou CHN"]
[Date "2015.07.03"]
[Round "2"]
[White "Wei, Yi"]
[Black "Bruzon Batista, Lazaro"]
[Result "1-0"]

1. e4 c5 2. Nf3 e6 3. Nc3 a6 4. Be2 Nc6 5. d4 cxd4 6. Nxd4 Qc7 7. O-O Nf6 8. Be3 Be7 9. f4 d6 10. Kh1 O-O 11. Qe1 Nxd4 12. Bxd4 b5 13. Qg3 Bb7 14. a3 Rad8 15. Rae1 Rd7 16. Bd3 Qd8 17. Qh3 g6 18. f5 e5 19. Be3 Re8 20. fxg6 hxg6 21. Nd5 Nxd5 22. Rxf7 {Immortal Chinese Game: sacrifices the rook to drag Black's king out to d4/h3.} Kxf7 23. Qh7+ Ke6 24. exd5+ Kxd5 25. Be4+ Kxe4 26. Qf7 Bf6 27. Bd2+ Kd4 28. Be3+ Ke4 29. Qb3 Kf5 30. Rf1+ Kg4 31. Qd3 Bxg2+ 32. Kxg2 Qa8+ 33. Kg1 Bg5 34. Qe2+ Kh4 35. Bf2+ Kh3 36. Be1 {Quiet defensive move forming an inescapable mating net around h3.} 1-0
"#,
        },
    ]
}
