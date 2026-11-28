--  The board: one fixed-size array of cells plus the side to move, the ko
--  point, the pass count and the prisoners. No heap, no tasking, no
--  exceptions raised on purpose (web-safe subset). The rules that change a
--  position (placing, capturing, ko, passing) live in Go.Rules (item 4);
--  this package holds the position, its invariant, the neighbour geometry
--  and the star points.
with Interfaces; use Interfaces;
with Go.Types;   use Go.Types;

package Go.Board is

   type Grid is array (Point) of Cell;
   type Per_Color is array (Color) of Natural;

   --  Zobrist hashing for positional superko: one 64-bit key per point and
   --  stone colour, computed (not stored: the wasm has no elaboration) by
   --  the SplitMix64 finaliser of the index. The hash of a board is the
   --  empty-board constant xor the keys of its stones.
   Empty_Board_Hash : constant Unsigned_64 := 16#6A09_E667_F3BC_C909#;
   function Key (Pt : Point; Stone : Cell) return Unsigned_64
     with Pre => Stone /= Empty;

   type Position is record
      Size        : Board_Dim := Default_Board_Size;
      Cells       : Grid := [others => Empty];
      To_Move     : Color := Black;
      Black_Count : Natural := 0;   --  black stones on the board
      White_Count : Natural := 0;   --  white stones on the board
      Last_Move   : Point_Or_None := No_Point;   --  for the page's mark
      Ko          : Point_Or_None := No_Point;   --  simple ko: barred point
      Passes      : Natural := 0;                --  consecutive passes
      Prisoners   : Per_Color := [others => 0];  --  stones each side took
      Hash        : Unsigned_64 := Empty_Board_Hash;   --  of the cells only
   end record;

   --  The last point of the live board.
   function Last (P : Position) return Point is (P.Size * P.Size - 1);

   --  The board hash recomputed from the cells.
   function Board_Hash (P : Position) return Unsigned_64;

   --  The stone counters and the hash match the cells, and nothing lies
   --  off the live board.
   function Is_Valid (P : Position) return Boolean;

   --  An empty board of the given size, Black to move.
   procedure Clear (P : out Position; Size : Board_Dim)
     with Post => Is_Valid (P) and then P.To_Move = Black
                  and then P.Size = Size
                  and then P.Black_Count = 0 and then P.White_Count = 0
                  and then P.Last_Move = No_Point and then P.Ko = No_Point
                  and then P.Passes = 0;

   function Cell_At (P : Position; Pt : Point) return Cell is
     (P.Cells (Pt));

   function Count (P : Position; C : Color) return Natural is
     (if C = Black then P.Black_Count else P.White_Count);

   --  Raw setup (tests, positions to load); no capture or legality logic.
   procedure Set_Cell (P : in out Position; Pt : Point; Value : Cell)
     with Pre  => Is_Valid (P) and then Pt <= Last (P),
          Post => Is_Valid (P) and then Cell_At (P, Pt) = Value;

   procedure Set_To_Move (P : in out Position; C : Color)
     with Pre  => Is_Valid (P),
          Post => P.To_Move = C and then Is_Valid (P);

   procedure Set_Last_Move (P : in out Position; Pt : Point_Or_None)
     with Pre  => Is_Valid (P) and then Pt <= Last (P),
          Post => P.Last_Move = Pt and then Is_Valid (P);

   --  Orthogonal neighbours that are on the board, in the order
   --  left, right, down, up (so a corner has 2, an edge 3, else 4; a 2x2
   --  board's points have 2).
   function Neighbour_Count (Size : Board_Dim; Pt : Point) return Positive
     with Pre  => On_Board (Size, Pt),
          Post => Neighbour_Count'Result in 2 .. 4;

   function Neighbour (Size : Board_Dim; Pt : Point; I : Positive) return Point
     with Pre  => On_Board (Size, Pt) and then I <= Neighbour_Count (Size, Pt),
          Post => On_Board (Size, Neighbour'Result);

   --  Star points (hoshi): 0 for even or tiny boards, 5 on 7..11, 9 on
   --  13 and above (19x19 has the usual nine).
   function Star_Count (Size : Board_Dim) return Natural
     with Post => Star_Count'Result in 0 | 5 | 9;

   function Star_Point (Size : Board_Dim; I : Positive) return Point
     with Pre  => I <= Star_Count (Size),
          Post => On_Board (Size, Star_Point'Result);

end Go.Board;
