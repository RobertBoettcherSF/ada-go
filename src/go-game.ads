--  One game (item 4): the move list, clocks (10 minutes sudden death, flag
--  fall loses), run/pause, seeded random Auto per side, replay (a viewed
--  ply) and the end of play (two passes, flag, resignation). Since v0.4 it
--  also keeps the set of boards seen so far for POSITIONAL SUPERKO: a stone
--  may not recreate any earlier whole-board position (passes are always
--  allowed). Since v0.5 (item 7) two passes are scored (area scoring with
--  komi, Go.Score), and an Auto side can be played by the MCTS search
--  (Go.Search) that the host runs in a Web Worker ("external" engine).
with Interfaces; use Interfaces;
with Go.Types;  use Go.Types;
with Go.Board;  use Go.Board;
with Go.Random;

package Go.Game is

   --  A safety cap only: with superko and the eye rule, random games end
   --  by two passes far below it (about 2.5 x the points at 19x19 in the
   --  tests). It bounds the fixed move list.
   Max_Plies : constant := 4_000;

   Pass_Move : constant := -1;
   subtype Move is Integer range Pass_Move .. Max_Points - 1;

   --  Auto plays after this think time; Debug plays at once (the host
   --  batches Debug moves per animation frame, v0.4).
   Auto_Delay_Ms  : constant := 500;
   Debug_Delay_Ms : constant := 0;

   --  The search's think amount (v0.5): playouts per move, chosen on the
   --  page (?playouts=N). Debug caps it tiny so self-play stays fast. The
   --  clock caps it too (Think_Budget_Ms).
   Default_Playouts : constant := 1_000;
   Max_Playouts     : constant := 1_000_000;
   Debug_Playouts   : constant := 8;
   Fast_Playouts    : constant := 250;     --  unpaced Fast test mode (v0.6)
   Reserve_Ms       : constant := 10_000;   --  never planned into

   --  The boards seen in this game: an open-addressing set of Zobrist
   --  hashes (at most one per ply plus the empty board).
   Seen_Slots : constant := 8_192;   --  a power of two above 2 x Max_Plies
   type Slot_Array is array (0 .. Seen_Slots - 1) of Unsigned_64;

   type Status_Code is
     (Playing, Two_Passes, Black_Flag, White_Flag,
      Black_Resigns, White_Resigns, Ply_Limit);

   --  The answer to a human click or pass.
   type Answer is
     (Played, Occupied, Ko_Barred, Suicide, Auto_Side, Game_Over, Viewing,
      Superko);

   type Ply_Record is record
      Mv       : Move := Pass_Move;
      Auto     : Boolean := False;
      Ms       : Natural := 0;   --  think time
      Choices  : Natural := 0;   --  candidates the random Auto chose from
      Captured : Natural := 0;
      Visits   : Natural := 0;   --  search playouts (0: random Auto/human)
      Win      : Integer := -1;  --  search win rate in 0.1 % (-1: none)
   end record;

   subtype Ply_Count is Natural range 0 .. Max_Plies;
   type Ply_List is array (1 .. Max_Plies) of Ply_Record;
   type Per_Side is array (Color) of Boolean;
   type Side_Ms is array (Color) of Natural;

   type Game_State is record
      Pos        : Position;              --  the live position
      View       : Position;              --  the position at View_Ply
      Seed       : Natural := 1;
      Rng        : Go.Random.State := 0;
      Plies      : Ply_Count := 0;
      View_Ply   : Ply_Count := 0;
      Moves      : Ply_List;
      Clock      : Side_Ms := [others => Default_Time_Ms];
      Running    : Boolean := False;
      Auto       : Per_Side := [others => False];
      Debug      : Boolean := False;
      Fast       : Boolean := False;      --  Fast: 250 playouts, unpaced
      Fit_Greedy : Boolean := False;      --  ?engine=fit: argmax Fit, 0 po
      Since      : Natural := 0;          --  ms since the last move
      Status     : Status_Code := Playing;
      End_Taken  : Boolean := False;
      Last_Answer : Answer := Played;
      Seen       : Slot_Array;            --  0 = free slot
      Seen_Zero  : Boolean := False;      --  the hash 0 (kept apart)
      Seen_Count : Natural := 0;
      Komi_X10   : Natural := 75;
      Score      : Integer := 0;          --  set when two passes end play
      External   : Boolean := False;      --  the host searches for Auto
      Playouts   : Positive := Default_Playouts;
   end record;

   function Is_Valid (G : Game_State) return Boolean is
     (Is_Valid (G.Pos) and then Is_Valid (G.View)
      and then G.View_Ply <= G.Plies);

   --  A fresh game on a Size x Size board, paused, no Auto, full clocks.
   --  (In out: the big record is reset field by field, no temporaries.)
   procedure New_Game (G : in out Game_State; Seed : Natural; Size : Board_Dim)
     with Post => Is_Valid (G) and then G.Plies = 0 and then G.Pos.Size = Size
                  and then G.Status = Playing and then not G.Running;

   --  Has this board (by hash) occurred in the game?
   function Seen_Before (G : Game_State; H : Unsigned_64) return Boolean;

   --  The full legality answer for a stone of the side to move in the live
   --  position: the board rules, then positional superko. (Played = legal;
   --  whose turn it is is not checked here.)
   function Check_Move (G : Game_State; Pt : Point) return Answer
     with Pre => Is_Valid (G) and then Pt <= Last (G.Pos);

   procedure Set_Auto (G : in out Game_State; C : Color; On : Boolean);

   --  External engine: when set, an Auto side to move waits for the host's
   --  search (Engine_Play) instead of playing a random move in Tick.
   procedure Set_External (G : in out Game_State; On : Boolean);
   procedure Set_Playouts (G : in out Game_State; N : Positive);

   --  The host should be searching for the side to move.
   function Think_Pending (G : Game_State) return Boolean is
     (G.External and then G.Running and then G.Status = Playing
      and then G.Auto (G.Pos.To_Move));

   --  Playouts for this move. Precedence (v0.6): Fit_Greedy = 0, else
   --  Debug caps at 8, else Fast caps at 250, else the Think setting.
   --  0 means the host should play the highest-Fit legal root move
   --  without running playouts.
   function Think_Playouts (G : Game_State) return Natural;

   --  Time for this move (ms), simple and safe for sudden death: 5 % of
   --  the clock left, never planning into the last Reserve_Ms; below that a
   --  floor of 50 ms (or a quarter of what is left). 0 in Debug, Fast and
   --  Fit_Greedy (no clock cap: the playout cap, or greediness, keeps it
   --  short).
   function Think_Budget_Ms (G : Game_State) return Natural;

   --  The search's move (Pass_Move to pass) for the side to move, with its
   --  playouts and win rate (0.1 %). Accepted only while Think_Pending and
   --  when legal (board rules and positional superko).
   procedure Engine_Play (G       : in out Game_State;
                          Mv      : Integer;
                          Visits  : Natural;
                          Win     : Integer;
                          Choices : Natural;
                          Accepted : out Boolean)
     with Pre => Is_Valid (G), Post => Is_Valid (G);
   procedure Set_Debug (G : in out Game_State; On : Boolean);
   procedure Set_Fast (G : in out Game_State; On : Boolean);
   procedure Set_Fit_Greedy (G : in out Game_State; On : Boolean);

   --  Play / pause; nothing to run once the game is over.
   procedure Toggle_Run (G : in out Game_State);

   --  A human stone. Accepted only for a side without Auto, in a live
   --  game, with the board showing the latest position. A click while
   --  paused starts the clocks.
   procedure Human_Play (G : in out Game_State; Pt : Point; A : out Answer)
     with Pre => Is_Valid (G) and then Pt <= Last (G.Pos), Post => Is_Valid (G);

   procedure Human_Pass (G : in out Game_State; A : out Answer)
     with Pre => Is_Valid (G), Post => Is_Valid (G);

   --  The side a Resign button would resign for, if any: the human side
   --  when exactly one side is human, the side to move when both are.
   function Resign_Side (G : Game_State) return Integer
     with Post => Resign_Side'Result in -1 .. 1;

   procedure Resign (G : in out Game_State; Done : out Boolean);

   --  Host time: Dt ms passed. Runs the clock of the side to move (flag
   --  fall loses) and lets an Auto side move. Changed when the game did.
   procedure Tick (G : in out Game_State; Dt : Natural; Changed : out Boolean)
     with Pre => Is_Valid (G), Post => Is_Valid (G);

   --  Up to Max Auto moves at once (Debug at full speed): stops early when
   --  the game ends, pauses, or a human side is to move. Done = moves made.
   procedure Auto_Steps (G : in out Game_State; Max : Natural; Done : out Natural)
     with Pre => Is_Valid (G), Post => Is_Valid (G) and then Done <= Max;

   --  Replay: 0 start, 1 back, 2 forward, 3 end.
   procedure Nav (G : in out Game_State; Cmd : Natural)
     with Pre => Is_Valid (G), Post => Is_Valid (G);
   procedure Nav_To (G : in out Game_State; Ply : Ply_Count)
     with Pre => Is_Valid (G), Post => Is_Valid (G);

   --  -1 no winner (yet, or a draw), 0 Black, 1 White. Two passes are
   --  decided by G.Score (area scoring with komi).
   function Winner (G : Game_State) return Integer
     with Post => Winner'Result in -1 .. 1;

   --  True exactly once after the game ended (the host's game-over hook).
   procedure Take_End (G : in out Game_State; Fresh : out Boolean);

end Go.Game;
