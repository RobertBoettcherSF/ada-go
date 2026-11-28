--  MCTS / UCT (v0.5, extended in v0.6). Plain Monte Carlo tree search over a
--  fixed node pool (no heap): select by UCT, expand a leaf once it has
--  Expand_At visits, play a game out, back the result up. Everything is
--  integer: visits, wins (two per win, one per draw), win rates in 0.1 %
--  (millipoints), and the UCT bonus from a fixed-point ln and an integer
--  square root. The move played is the most visited child of the root
--  (real visits only; the v0.6 fitness prior is a decaying UCT bonus, not
--  virtual visits).
--
--  v0.6: a leaf expands at 1 visit (was 1 + points/64). Children are
--  scored by Go.Fitness, ordered by Fit, and selected under progressive
--  widening (the first 4 + parent.Visits/16 children by Fit). At most
--  Max_Branch children are stored, the best by Fit. Playouts prefer a
--  stored atari-capture or atari-escape point, else they pick among K=8
--  legal samples by fitness roulette and skip self-atari when another
--  legal point exists.
--
--  Playouts use their own small board (Fast_Board). A legal point that
--  does not fill one of the mover's own eyes (an eye here also looks at
--  the diagonals, so false eyes may be filled). Two passes (or a cap of
--  3 x points plies) end it, and it is scored by area as it stands plus
--  komi. Inside the tree and the playouts only SIMPLE ko is checked
--  (cheap); positional superko is checked at the root, against the game's
--  history, so the move actually played is always legal.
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

   Max_Nodes  : constant := 262_144;
   Max_Branch : constant := 96;    --  best-by-Fit children kept at a node
   Max_Atari  : constant := 8;
   Sample_K   : constant := 8;     --  playout roulette sample
   Widen_Base : constant := 4;     --  progressive widening: Base + Visits/16
   Widen_Div  : constant := 16;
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
      Fit    : Integer;    --  v0.6 fitness prior (0 for the root / pass)
   end record;
   type Node_Pool is array (1 .. Max_Nodes) of Node;

   type Cell_Grid is array (Point) of Cell;
   type Point_List is array (1 .. Max_Points) of Point;
   type Index_Grid is array (Point) of Natural;
   type Stamp_Grid is array (Point) of Unsigned_32;
   type Atari_List is array (1 .. Max_Atari) of Point;

   --  The playout board: cells, side to move, simple ko, passes and the
   --  list of empty points (with each point's place in that list).
   type Fast_Board is record
      Size        : Board_Dim;
      Cells       : Cell_Grid;
      To_Move     : Color;
      Ko          : Point_Or_None;
      Passes      : Natural;
      Empties     : Point_List;
      N_Empty     : Natural;
      Where       : Index_Grid;
      Last_Move   : Point_Or_None;
      Stone_Count : Natural;
      Atari_Pts   : Atari_List;
      N_Atari     : Natural;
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
   --  own eye, the best Max_Branch of them by fitness.
   procedure Begin_Search (T : in out Tree; G : Game_State; Seed : Natural)
     with Pre => Is_Valid (G);

   --  N more playouts (none when the root rule passes).
   procedure Run (T : in out Tree; N : Natural);

   --  The move to play: the most visited root child (Pass_Move to pass).
   function Best_Move (T : Tree) return Integer;

   --  The legal root child with the highest Fit (Pass_Move when none).
   function Best_Fit_Move (T : Tree) return Integer;

   --  Its win rate for the side to move in 0.1 % (-1 when not searched).
   function Best_Win (T : Tree) return Integer;

   --  Root children (the "choices") and the I-th candidate by visits.
   function Root_Children (T : Tree) return Natural;
   function Cand_Count (T : Tree) return Natural;
   function Cand_Node (T : Tree; I : Positive) return Node_Ref
     with Pre => I <= Cand_Count (T);
   function Win_Of (T : Tree; N : Node_Ref) return Integer;
   function Fit_Of (T : Tree; N : Node_Ref) return Integer;

   --  The nodes in use (for the thinking line and tests).
   function Nodes_Used (T : Tree) return Natural is (T.Used);

   --  Area score of a playout board as it stands, * 10 - komi (empty
   --  points count for a side when all their neighbours are its stones).
   function Fast_Score (B : Fast_Board; Komi_X10 : Natural) return Integer;

   --  One random (fitness-guided) playout from B to its end (for tests
   --  and timing).
   procedure Playout (S : in out Scratch; B : in out Fast_Board);

   --  Fresh flood marks and a seeded random stream.
   procedure Reset (S : out Scratch; Seed : Natural);

   --  Next flood stamp (wraps and clears the mark grids).
   procedure Next_Stamp (S : in out Scratch);

   procedure Load (B : out Fast_Board; P : Position)
     with Pre => Is_Valid (P);

   --  Primitives used by Go.Fitness and the tests (functions have no side
   --  effects: floods go through Scratch).
   function Is_Eye (B : Fast_Board; Pt : Point; C : Color) return Boolean
     with Pre => On_Board (B.Size, Pt);

   procedure Count_Libs (S     : in out Scratch;
                         B     : Fast_Board;
                         Pt    : Point;
                         Limit : Positive;
                         Libs  : out Natural)
     with Pre => On_Board (B.Size, Pt);

   procedure Count_Stones (S      : in out Scratch;
                           B      : Fast_Board;
                           Pt     : Point;
                           Limit  : Positive;
                           Stones : out Natural)
     with Pre => On_Board (B.Size, Pt);

   procedure Check_Legal (S  : in out Scratch;
                          B  : Fast_Board;
                          Pt : Point;
                          Ok : out Boolean)
     with Pre => On_Board (B.Size, Pt);

   procedure Play_Fast (S : in out Scratch; B : in out Fast_Board; Pt : Point)
     with Pre => On_Board (B.Size, Pt);

   procedure Pass_Fast (B : in out Fast_Board);

end Go.Search;
