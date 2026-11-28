--  MCTS / UCT v1 (item 8, v0.5). Plain Monte Carlo tree search over a
--  fixed node pool (no heap): select by UCT, expand a leaf once it has
--  1 + points / 64 visits (2 on 9x9, 3 on 13x13, 6 on 19x19, so the pool
--  lasts on big boards), play a random game out, back the result up. Everything is
--  integer: visits, wins (two per win, one per draw), win rates in 0.1 %
--  (millipoints), and the UCT bonus from a fixed-point ln and an integer
--  square root. The move played is the most visited child of the root.
--
--  Playouts use their own small board (Fast_Board): a uniformly random
--  legal point that does not fill one of the mover's own eyes (an eye here
--  also looks at the diagonals, so false eyes may be filled: with the
--  random Auto's simpler rule 15 to 60 % of playouts cycled to the cap),
--  else a pass; two passes (or a cap of
--  3 x points plies) end it, and it is scored by area as it stands plus
--  komi. Inside the tree and the playouts only SIMPLE ko is checked (cheap);
--  positional superko is checked at the root, against the game's history,
--  so the move actually played is always legal.
--
--  The root and tree use the same eye rule.
--
--  Root rule: when the opponent has just passed and the board as it stands
--  already wins for the side to move, it passes (ending the game).
--
--  The tree is a single record owned by Go.API (the host's one search,
--  in a Web Worker on the page); procedures get it passed in.
with Interfaces; use Interfaces;
with Go.Types;   use Go.Types;
with Go.Board;   use Go.Board;
with Go.Game;    use Go.Game;
with Go.Random;

package Go.Search is

   Max_Nodes : constant := 262_144;
   subtype Node_Ref is Natural range 0 .. Max_Nodes;   --  0 = none
   subtype Mv_Type is Integer range Pass_Move .. Max_Points - 1;

   --  UCT exploration constant, in 0.001.
   Explore_Milli : constant := 700;

   type Node is record
      Mv     : Mv_Type;
      Parent : Node_Ref;
      First  : Node_Ref;   --  first child; the children are contiguous
      Count  : Natural;    --  children (0 = not expanded)
      Visits : Natural;
      Wins2  : Natural;    --  2 per win, 1 per draw, for the side that played Mv
   end record;
   type Node_Pool is array (1 .. Max_Nodes) of Node;

   type Cell_Grid is array (Point) of Cell;
   type Point_List is array (1 .. Max_Points) of Point;
   type Index_Grid is array (Point) of Natural;
   type Stamp_Grid is array (Point) of Unsigned_32;

   --  The playout board: cells, side to move, simple ko, passes and the
   --  list of empty points (with each point's place in that list).
   type Fast_Board is record
      Size    : Board_Dim;
      Cells   : Cell_Grid;
      To_Move : Color;
      Ko      : Point_Or_None;
      Passes  : Natural;
      Empties : Point_List;
      N_Empty : Natural;
      Where   : Index_Grid;
   end record;

   --  Work space of the floods and the random stream (kept apart from the
   --  boards so that no call passes overlapping actuals).
   type Scratch is record
      Rng      : Go.Random.State;
      Mark     : Stamp_Grid;
      Lib_Mark : Stamp_Grid;
      Stamp    : Unsigned_32;
      Stack    : Point_List;
   end record;

   --  No default values: the wasm has no elaboration, Begin_Search sets
   --  every field it reads.
   type Tree is record
      Nodes      : Node_Pool;
      Used       : Natural;
      Root       : Fast_Board;
      Work       : Fast_Board;
      Root_Color : Color;
      Komi_X10   : Natural;
      Playouts   : Natural;    --  run so far
      Pass_Now   : Boolean;    --  the root rule (or no move) says pass
      Expand_At  : Positive;   --  a leaf grows children at this many visits
      S          : Scratch;
   end record;

   --  A new search for the side to move in G's live position. The root's
   --  children are the legal (superko-checked) points that do not fill an
   --  own eye, in a seeded random order.
   procedure Begin_Search (T : in out Tree; G : Game_State; Seed : Natural)
     with Pre => Is_Valid (G);

   --  N more playouts (none when the root rule passes).
   procedure Run (T : in out Tree; N : Natural);

   --  The move to play: the most visited root child (Pass_Move to pass).
   function Best_Move (T : Tree) return Integer;

   --  Its win rate for the side to move in 0.1 % (-1 when not searched).
   function Best_Win (T : Tree) return Integer;

   --  Root children (the "choices") and the I-th candidate by visits.
   function Root_Children (T : Tree) return Natural;
   function Cand_Count (T : Tree) return Natural;
   function Cand_Node (T : Tree; I : Positive) return Node_Ref
     with Pre => I <= Cand_Count (T);
   function Win_Of (T : Tree; N : Node_Ref) return Integer;

   --  The nodes in use (for the thinking line and tests).
   function Nodes_Used (T : Tree) return Natural is (T.Used);

   --  Area score of a playout board as it stands, * 10 - komi (empty
   --  points count for a side when all their neighbours are its stones).
   function Fast_Score (B : Fast_Board; Komi_X10 : Natural) return Integer;

   --  One random playout from B to its end (for tests and timing).
   procedure Playout (S : in out Scratch; B : in out Fast_Board);

   --  Fresh flood marks and a seeded random stream.
   procedure Reset (S : out Scratch; Seed : Natural);

   procedure Load (B : out Fast_Board; P : Position)
     with Pre => Is_Valid (P);

end Go.Search;
