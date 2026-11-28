--  The board: one fixed-size array of cells plus the side to move, the ko
--  point, the pass count and the prisoners. No heap, no tasking, no
--  exceptions raised on purpose (web-safe subset). The rules that change a
--  position (placing, capturing, ko, passing) live in Go.Rules (item 4);
--  this package holds the position, its invariant, the neighbour geometry
--  and the star points.
with Go.Types; use Go.Types;

package Go.Board is

   type Grid is array (Point) of Cell;
   type Per_Color is array (Color) of Natural;

   type Position is record
      Cells       : Grid := [others => Empty];
      To_Move     : Color := Black;
      Black_Count : Natural := 0;   --  black stones on the board
      White_Count : Natural := 0;   --  white stones on the board
      Last_Move   : Point_Or_None := No_Point;   --  for the page's mark
      Ko          : Point_Or_None := No_Point;   --  simple ko: barred point
      Passes      : Natural := 0;                --  consecutive passes
      Prisoners   : Per_Color := [others => 0];  --  stones each side took
   end record;

   --  The stone counters match the cells.
   function Is_Valid (P : Position) return Boolean;

   --  An empty board, Black to move.
   procedure Clear (P : out Position)
     with Post => Is_Valid (P) and then P.To_Move = Black
                  and then P.Black_Count = 0 and then P.White_Count = 0
                  and then P.Last_Move = No_Point and then P.Ko = No_Point
                  and then P.Passes = 0;

   function Cell_At (P : Position; Pt : Point) return Cell is
     (P.Cells (Pt));

   function Count (P : Position; C : Color) return Natural is
     (if C = Black then P.Black_Count else P.White_Count);

   --  Raw setup (tests, positions to load); no capture or legality logic.
   procedure Set_Cell (P : in out Position; Pt : Point; Value : Cell)
     with Pre  => Is_Valid (P),
          Post => Is_Valid (P) and then Cell_At (P, Pt) = Value;

   procedure Set_To_Move (P : in out Position; C : Color)
     with Post => P.To_Move = C and then Is_Valid (P);

   procedure Set_Last_Move (P : in out Position; Pt : Point_Or_None)
     with Post => P.Last_Move = Pt and then Is_Valid (P);

   --  Orthogonal neighbours that are on the board, in the order
   --  left, right, down, up (so a corner has 2, an edge 3, else 4).
   function Neighbour_Count (Pt : Point) return Positive
     with Post => Neighbour_Count'Result in 2 .. 4;

   function Neighbour (Pt : Point; I : Positive) return Point
     with Pre => I <= Neighbour_Count (Pt);

   --  Star points (hoshi): 0 for even or tiny boards, 5 on 7..11, 9 on
   --  13 and above (19x19 has the usual nine).
   function Star_Count return Natural
     with Post => Star_Count'Result in 0 | 5 | 9;

   function Star_Point (I : Positive) return Point
     with Pre => I <= Star_Count;

end Go.Board;
