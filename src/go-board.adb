package body Go.Board is

   function Is_Valid (P : Position) return Boolean is
      B : Natural := 0;
      W : Natural := 0;
   begin
      for Pt in Point loop
         case P.Cells (Pt) is
            when Black_Stone => B := B + 1;
            when White_Stone => W := W + 1;
            when Empty       => null;
         end case;
      end loop;
      return B = P.Black_Count and then W = P.White_Count;
   end Is_Valid;

   procedure Clear (P : out Position) is
   begin
      P := (Cells => [others => Empty], To_Move => Black,
            Black_Count => 0, White_Count => 0,
            Last_Move => No_Point, Ko => No_Point, Passes => 0,
            Prisoners => [others => 0]);
   end Clear;

   procedure Set_Cell (P : in out Position; Pt : Point; Value : Cell) is
   begin
      case P.Cells (Pt) is
         when Black_Stone => P.Black_Count := P.Black_Count - 1;
         when White_Stone => P.White_Count := P.White_Count - 1;
         when Empty       => null;
      end case;
      P.Cells (Pt) := Value;
      case Value is
         when Black_Stone => P.Black_Count := P.Black_Count + 1;
         when White_Stone => P.White_Count := P.White_Count + 1;
         when Empty       => null;
      end case;
   end Set_Cell;

   procedure Set_To_Move (P : in out Position; C : Color) is
   begin
      P.To_Move := C;
   end Set_To_Move;

   procedure Set_Last_Move (P : in out Position; Pt : Point_Or_None) is
   begin
      P.Last_Move := Pt;
   end Set_Last_Move;

   function Neighbour_Count (Pt : Point) return Positive is
      Col : constant Coord := Col_Of (Pt);
      Row : constant Coord := Row_Of (Pt);
      N   : Positive := 4;
   begin
      --  Every point has 4 sides; one is lost per touched edge, so a
      --  corner keeps 2, an edge point 3.
      if Col = 0 then N := N - 1; end if;
      if Col = Board_Size - 1 then N := N - 1; end if;
      if Row = 0 then N := N - 1; end if;
      if Row = Board_Size - 1 then N := N - 1; end if;
      return N;
   end Neighbour_Count;

   function Neighbour (Pt : Point; I : Positive) return Point is
      Col : constant Coord := Col_Of (Pt);
      Row : constant Coord := Row_Of (Pt);
      K   : Natural := 0;
   begin
      if Col > 0 then
         K := K + 1;
         if K = I then return To_Point (Col - 1, Row); end if;
      end if;
      if Col < Board_Size - 1 then
         K := K + 1;
         if K = I then return To_Point (Col + 1, Row); end if;
      end if;
      if Row > 0 then
         K := K + 1;
         if K = I then return To_Point (Col, Row - 1); end if;
      end if;
      if Row < Board_Size - 1 then
         K := K + 1;
         if K = I then return To_Point (Col, Row + 1); end if;
      end if;
      --  Unreachable under the precondition.
      return Pt;
   end Neighbour;

   function Star_Count return Natural is
     (case Board_Size is
         when 7 | 9 | 11            => 5,
         when 13 | 15 | 17 | 19     => 9,
         when others                => 0);

   function Star_Point (I : Positive) return Point is
      Edge : constant Natural := (if Board_Size < 13 then 2 else 3);
      Hi   : constant Natural := Board_Size - 1 - Edge;
      Mid  : constant Natural := Board_Size / 2;
   begin
      --  Order: the four corners (bottom-left, bottom-right, top-left,
      --  top-right), the centre, then (13 and up) the four edge midpoints
      --  (left, right, bottom, top).
      case I is
         when 1 => return To_Point (Edge, Edge);
         when 2 => return To_Point (Hi, Edge);
         when 3 => return To_Point (Edge, Hi);
         when 4 => return To_Point (Hi, Hi);
         when 5 => return To_Point (Mid, Mid);
         when 6 => return To_Point (Edge, Mid);
         when 7 => return To_Point (Hi, Mid);
         when 8 => return To_Point (Mid, Edge);
         when others => return To_Point (Mid, Hi);
      end case;
   end Star_Point;

end Go.Board;
