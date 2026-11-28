--  One game (item 4): the move list, clocks (10 minutes sudden death, flag
--  fall loses), run/pause, seeded random Auto per side, replay (a viewed
--  ply) and the end of play (two passes, flag, resignation). Since v0.4 it
--  also keeps the set of boards seen so far for POSITIONAL SUPERKO: a stone
--  may not recreate any earlier whole-board position (passes are always
--  allowed). Scoring after two passes is item 7, so a two-pass end has no
--  winner yet.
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
      Since      : Natural := 0;          --  ms since the last move
      Status     : Status_Code := Playing;
      End_Taken  : Boolean := False;
      Last_Answer : Answer := Played;
      Seen       : Slot_Array;            --  0 = free slot
      Seen_Zero  : Boolean := False;      --  the hash 0 (kept apart)
      Seen_Count : Natural := 0;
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
   procedure Set_Debug (G : in out Game_State; On : Boolean);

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

   --  -1 no winner (yet), 0 Black, 1 White.
   function Winner (G : Game_State) return Integer
     with Post => Winner'Result in -1 .. 1;

   --  True exactly once after the game ended (the host's game-over hook).
   procedure Take_End (G : in out Game_State; Fresh : out Boolean);

end Go.Game;
