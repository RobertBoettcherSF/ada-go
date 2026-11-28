--  The integer-only host ABI (D-004). Everything crossing to the host is a
--  32-bit integer; no strings, floats or records. The host calls ce_init
--  first (the wasm has no binder). One game state is owned here; the core
--  packages below it have no globals. All rules live in Ada (Go.Rules,
--  Go.Game); the page only draws and forwards clicks and time.
--
--  Points are Row * size + Col, with Col 0 = A and Row 0 = the bottom line.
--  Stones: 0 empty, 1 black, 2 white. Sides: 0 black, 1 white.
--  Out-of-range arguments return -1 (or 0 for 1/0 answers); they never
--  raise. Item 4 dropped item 2's raw ce_set_stone / ce_set_last_move: the
--  board now changes only through the rules.
package Go.API is

   function Ce_Version return Integer
     with Export, Convention => C, External_Name => "ce_version";
   --  Version_Major * 1000 + Version_Minor.

   procedure Ce_Init
     with Export, Convention => C, External_Name => "ce_init";
   --  Call first (the wasm has no binder).

   procedure Ce_New_Game (Seed : Integer)
     with Export, Convention => C, External_Name => "ce_new_game";
   --  A fresh, paused game with no Auto, at the size last set; the seed drives
   --  Auto's choices.

   function Ce_Seed return Integer
     with Export, Convention => C, External_Name => "ce_seed";

   function Ce_Set_Size (Size : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_set_size";
   --  Board size 2 .. 19 (the page offers 9, 13, 19; default 19): starts a
   --  new game of that size with the same seed and keeps it for the next
   --  ce_new_game. 1 if done, 0 for a bad size.

   function Ce_Board_Size return Integer
     with Export, Convention => C, External_Name => "ce_board_size";

   function Ce_Stone_At (Pt : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_stone_at";
   --  In the viewed position: 0 empty, 1 black, 2 white.

   function Ce_Side_To_Move return Integer
     with Export, Convention => C, External_Name => "ce_side_to_move";
   --  In the live game: 0 black, 1 white.

   function Ce_Stones (Side : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_stones";
   --  Stones on the board in the viewed position.

   function Ce_Star_Count return Integer
     with Export, Convention => C, External_Name => "ce_star_count";

   function Ce_Star_Point (I : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_star_point";

   function Ce_Komi_X10 return Integer
     with Export, Convention => C, External_Name => "ce_komi_x10";
   --  Default komi in tenths (65 = 6.5).

   function Ce_Clock (Side : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_clock";
   --  Milliseconds left (10 minutes sudden death).

   function Ce_Last_Move return Integer
     with Export, Convention => C, External_Name => "ce_last_move";
   --  The last point played in the viewed position, or -1 (none or a pass).

   function Ce_Play (Pt : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_play";
   --  A human stone for the side to move: 1 played, 0 refused (see ce_answer).

   function Ce_Pass return Integer
     with Export, Convention => C, External_Name => "ce_pass";
   --  A human pass: 1 done, 0 refused (see ce_answer).

   function Ce_Answer return Integer
     with Export, Convention => C, External_Name => "ce_answer";
   --  Why the last click or pass was refused: 0 played, 1 occupied, 2 ko, 3 suicide,
   --  4 Auto's side, 5 game over, 6 viewing an earlier move, 7 positional
   --  superko (the stone would repeat an earlier board).

   function Ce_Is_Legal (Pt : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_is_legal";
   --  1 if the side to move may play Pt in the live position (board rules
   --  and positional superko).

   function Ce_Liberties (Pt : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_liberties";
   --  Liberties of the group at Pt in the viewed position (0 if empty).

   function Ce_Ko_Point return Integer
     with Export, Convention => C, External_Name => "ce_ko_point";
   --  The point barred by simple ko in the live position, or -1.

   function Ce_Passes return Integer
     with Export, Convention => C, External_Name => "ce_passes";
   --  Consecutive passes in the live position.

   function Ce_Captures (Side : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_captures";
   --  Prisoners Side has taken in the viewed position.

   procedure Ce_Set_Auto (Side : Integer; On : Integer)
     with Export, Convention => C, External_Name => "ce_set_auto";

   function Ce_Auto (Side : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_auto";

   procedure Ce_Set_Debug (On : Integer)
     with Export, Convention => C, External_Name => "ce_set_debug";
   --  Debug: Auto at full speed, search capped at 8 playouts, no clock cap.

   function Ce_Debug return Integer
     with Export, Convention => C, External_Name => "ce_debug";

   procedure Ce_Toggle_Run
     with Export, Convention => C, External_Name => "ce_toggle_run";
   --  Play / pause.

   function Ce_Running return Integer
     with Export, Convention => C, External_Name => "ce_running";

   function Ce_Tick (Dt : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_tick";
   --  Dt ms of host time passed (clamped to 0 .. 60000): runs the clock of the
   --  side to move and lets Auto move. 1 when the game changed.

   function Ce_Auto_Steps (Max : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_auto_steps";
   --  Debug at full speed: up to Max (0 .. 10000) Auto moves at once, no
   --  think time; stops at the end, a pause or a human turn. Moves made.

   function Ce_Hash_Hi return Integer
     with Export, Convention => C, External_Name => "ce_hash_hi";
   --  The Zobrist hash of the viewed board, high 32 bits (signed).

   function Ce_Hash_Lo return Integer
     with Export, Convention => C, External_Name => "ce_hash_lo";

   function Ce_Status return Integer
     with Export, Convention => C, External_Name => "ce_status";
   --  0 playing, 1 two passes, 2 Black's flag fell, 3 White's flag fell,
   --  4 Black resigned, 5 White resigned, 6 ply cap.

   function Ce_Winner return Integer
     with Export, Convention => C, External_Name => "ce_winner";
   --  -1 none (yet; two-pass scoring is item 7), 0 Black, 1 White.

   function Ce_Take_End return Integer
     with Export, Convention => C, External_Name => "ce_take_end";
   --  1 exactly once after the game ended.

   function Ce_Resign_Side return Integer
     with Export, Convention => C, External_Name => "ce_resign_side";
   --  The side Resign would resign for, or -1.

   function Ce_Resign return Integer
     with Export, Convention => C, External_Name => "ce_resign";
   --  1 if a side resigned.

   function Ce_Plies return Integer
     with Export, Convention => C, External_Name => "ce_plies";

   function Ce_Max_Plies return Integer
     with Export, Convention => C, External_Name => "ce_max_plies";

   function Ce_View_Ply return Integer
     with Export, Convention => C, External_Name => "ce_view_ply";

   procedure Ce_Nav (Cmd : Integer)
     with Export, Convention => C, External_Name => "ce_nav";
   --  0 start, 1 back, 2 forward, 3 end.

   procedure Ce_Nav_To (Ply : Integer)
     with Export, Convention => C, External_Name => "ce_nav_to";

   function Ce_Ply_Move (Ply : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_ply_move";
   --  Point played at Ply (1-based), -1 for a pass, -2 out of range.

   function Ce_Ply_Auto (Ply : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_ply_auto";

   function Ce_Ply_Ms (Ply : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_ply_ms";
   --  Think time of Ply in ms.

   function Ce_Ply_Choices (Ply : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_ply_choices";
   --  Candidates Auto chose from at Ply (0 for a human or a pass).

   function Ce_Ply_Captured (Ply : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_ply_captured";

   procedure Ce_Set_External (On : Integer)
     with Export, Convention => C, External_Name => "ce_set_external";
   --  1: an Auto side to move waits for the host's search (Web Worker).

   procedure Ce_Set_Playouts (N : Integer)
     with Export, Convention => C, External_Name => "ce_set_playouts";
   --  Playouts per move (1 .. 1 000 000; the page's Think setting).

   function Ce_Ply_Visits (Ply : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_ply_visits";
   --  Search playouts behind Ply (0 for random Auto or human, -1 out of range).

   function Ce_Ply_Win (Ply : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_ply_win";
   --  Search win rate of Ply for its mover in 0.1 % (-1 none).

   function Ce_Score_X10 return Integer
     with Export, Convention => C, External_Name => "ce_score_x10";
   --  Area score * 10 - komi of the live board: the final score after two
   --  passes, else the board as it stands. > 0 Black ahead.

   function Ce_Area (Side : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_area";
   --  Area (stones + own empty regions) of Side on the viewed board.

   function Ce_Think_Pending return Integer
     with Export, Convention => C, External_Name => "ce_think_pending";
   --  1 when the host should search for the side to move (external engine).

   function Ce_Think_Playouts return Integer
     with Export, Convention => C, External_Name => "ce_think_playouts";
   --  Playouts for this move (the setting, capped in Debug).

   function Ce_Think_Budget_Ms return Integer
     with Export, Convention => C, External_Name => "ce_think_budget_ms";
   --  Time for this move in ms (0 = no limit, Debug).

   function Ce_Playouts return Integer
     with Export, Convention => C, External_Name => "ce_playouts";
   --  The playouts setting.

   function Ce_Engine_Play (Mv : Integer; Visits : Integer; Win : Integer; Choices : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_engine_play";
   --  The search's move for the side to move (-1 pass). 1 if accepted.

   function Ce_Search_Begin (Seed : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_search_begin";
   --  Starts a search for the side to move in the live position; returns
   --  the root's children (0: the root rule or no move says pass).

   function Ce_Search_Run (N : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_search_run";
   --  N more playouts (0 .. 100 000); returns the playouts so far.

   function Ce_Search_Best return Integer
     with Export, Convention => C, External_Name => "ce_search_best";
   --  Most visited root move (-1 pass).

   function Ce_Search_Win return Integer
     with Export, Convention => C, External_Name => "ce_search_win";
   --  Its win rate for the side to move in 0.1 % (-1 none).

   function Ce_Search_Nodes return Integer
     with Export, Convention => C, External_Name => "ce_search_nodes";
   --  Tree nodes in use.

   function Ce_Search_Cands return Integer
     with Export, Convention => C, External_Name => "ce_search_cands";
   --  Candidates to show (up to 5).

   function Ce_Search_Cand_Move (I : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_search_cand_move";
   --  Candidate I (1-based, by visits): point, or -2.

   function Ce_Search_Cand_Visits (I : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_search_cand_visits";

   function Ce_Search_Cand_Win (I : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_search_cand_win";

   function Ce_Search_Cand_Fit (I : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_search_cand_fit";
   --  Fitness of candidate I (1-based, by visits).

   function Ce_Fit_Of (Pt : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_fit_of";
   --  Fitness of Pt as a move in the current search root (0 if unknown).

   function Ce_Best_Fit return Integer
     with Export, Convention => C, External_Name => "ce_best_fit";
   --  Highest-Fit root move (-1 pass). Used by ?engine=fit.

   procedure Ce_Set_Fast (On : Integer)
     with Export, Convention => C, External_Name => "ce_set_fast";
   --  Fast test mode: 250 playouts, unpaced, no clock cap. Debug still
   --  wins if both are on.

   function Ce_Fast return Integer
     with Export, Convention => C, External_Name => "ce_fast";

   procedure Ce_Set_Fit_Greedy (On : Integer)
     with Export, Convention => C, External_Name => "ce_set_fit_greedy";
   --  Fitness-greedy: 0 playouts, play argmax Fit.

   function Ce_Fit_Greedy return Integer
     with Export, Convention => C, External_Name => "ce_fit_greedy";

end Go.API;
