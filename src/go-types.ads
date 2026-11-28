--  Basic types. Since v0.4 the board size is chosen at run time (9, 13 or
--  19 on the page; the core accepts 2 .. 19): every array is sized for the
--  largest board, and a position carries its live size. Rules are standard
--  Go: Black moves first, area scoring later.
package Go.Types is
   pragma Pure;

   Max_Board_Size     : constant := 19;
   Default_Board_Size : constant := 19;   --  Robert, 28 Nov 2026 (v0.4)

   subtype Board_Dim is Positive range 2 .. Max_Board_Size;

   --  Storage for the largest board; a position uses 0 .. Size * Size - 1.
   Max_Points : constant := Max_Board_Size * Max_Board_Size;

   type Color is (Black, White);
   function Opponent (C : Color) return Color is
     (if C = Black then White else Black);

   --  What a point holds.
   type Cell is (Empty, Black_Stone, White_Stone);

   function Stone_Of (C : Color) return Cell is
     (if C = Black then Black_Stone else White_Stone);

   --  Coordinates, 0-based: column 0 is the left (A), row 0 is the bottom (1).
   subtype Coord is Natural range 0 .. Max_Board_Size - 1;

   --  One integer per point: Row * Size + Col for the live Size. This is
   --  also the integer the host ABI uses for a point.
   subtype Point is Natural range 0 .. Max_Points - 1;

   function Point_Count (Size : Board_Dim) return Positive is (Size * Size);

   function On_Board (Size : Board_Dim; P : Integer) return Boolean is
     (P in 0 .. Size * Size - 1);

   function To_Point (Size : Board_Dim; Col, Row : Coord) return Point is
     (Row * Size + Col)
     with Pre => Col < Size and then Row < Size;
   function Col_Of (Size : Board_Dim; P : Point) return Coord is (P mod Size)
     with Pre => On_Board (Size, P);
   function Row_Of (Size : Board_Dim; P : Point) return Coord is (P / Size)
     with Pre => On_Board (Size, P);

   --  "No point" (no last move yet, or a pass).
   No_Point : constant := -1;
   subtype Point_Or_None is Integer range No_Point .. Max_Points - 1;

   --  10 minutes per player, sudden death (Robert, 28 Nov 2026).
   Default_Time_Ms : constant := 600_000;

   --  Default komi in tenths of a point, area scoring: 6.5 up to 12x12,
   --  7.5 from 13x13 (Robert: komi is a setting; this is the default).
   function Default_Komi_X10 (Size : Board_Dim) return Natural is
     (if Size <= 12 then 65 else 75);
end Go.Types;
