--  Basic types. The board size is ONE constant (Board_Size below): change
--  that line to 13 or 19 and everything else (arrays, points, the host ABI)
--  follows. Rules are standard Go: Black moves first, area scoring later.
package Go.Types is
   pragma Pure;

   Max_Board_Size : constant := 19;

   --  The one place to change the board size (Robert: 9x9 for v0.1, the
   --  standard 19x19 right after legal play).
   Board_Size : constant := 9;

   subtype Board_Dim is Positive range 2 .. Max_Board_Size;
   --  Static check that Board_Size is a legal dimension.
   Dim : constant Board_Dim := Board_Size;

   Point_Count : constant := Board_Size * Board_Size;

   type Color is (Black, White);
   function Opponent (C : Color) return Color is
     (if C = Black then White else Black);

   --  What a point holds.
   type Cell is (Empty, Black_Stone, White_Stone);

   function Stone_Of (C : Color) return Cell is
     (if C = Black then Black_Stone else White_Stone);

   --  Coordinates, 0-based: column 0 is the left (A), row 0 is the bottom (1).
   subtype Coord is Natural range 0 .. Board_Size - 1;

   --  One integer per point: Row * Board_Size + Col. This is also the
   --  integer the host ABI uses for a point.
   subtype Point is Natural range 0 .. Point_Count - 1;

   function To_Point (Col, Row : Coord) return Point is
     (Row * Board_Size + Col);
   function Col_Of (P : Point) return Coord is (P mod Board_Size);
   function Row_Of (P : Point) return Coord is (P / Board_Size);


   --  "No point" (no last move yet, a pass later).
   No_Point : constant := -1;
   subtype Point_Or_None is Integer range No_Point .. Point_Count - 1;

   --  10 minutes per player, sudden death (Robert, 28 Nov 2026).
   Default_Time_Ms : constant := 600_000;

   --  Default komi in tenths of a point, area scoring: 6.5 up to 12x12,
   --  7.5 from 13x13 (Robert: komi is a setting; this is the default).
   Default_Komi_X10 : constant Natural :=
     (case Board_Size is
         when 2 .. 12 => 65,
         when others  => 75);
end Go.Types;
