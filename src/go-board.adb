package body Go.Board is

   function Key (Pt : Point; Stone : Cell) return Unsigned_64 is
      Z : Unsigned_64 :=
        Unsigned_64 (Pt * 2 + (if Stone = Black_Stone then 1 else 2))
        * 16#9E37_79B9_7F4A_7C15#;
   begin
      Z := (Z xor Shift_Right (Z, 30)) * 16#BF58_476D_1CE4_E5B9#;
      Z := (Z xor Shift_Right (Z, 27)) * 16#94D0_49BB_1331_11EB#;
      return Z xor Shift_Right (Z, 31);
   end Key;

   function Board_Hash (P : Position) return Unsigned_64 is
      H : Unsigned_64 := Empty_Board_Hash;
   begin
      for Pt in 0 .. Last (P) loop
         if P.Cells (Pt) /= Empty then
            H := H xor Key (Pt, P.Cells (Pt));
         end if;
      end loop;
      return H;
   end Board_Hash;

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
         if Pt > Last (P) and then P.Cells (Pt) /= Empty then
            return False;
         end if;
      end loop;
      return B = P.Black_Count and then W = P.White_Count
        and then P.Hash = Board_Hash (P)
        and then P.Last_Move <= Last (P) and then P.Ko <= Last (P);
   end Is_Valid;

   procedure Clear (P : out Position; Size : Board_Dim) is
   begin
      P := (Size => Size, Cells => [others => Empty], To_Move => Black,
            Black_Count => 0, White_Count => 0,
            Last_Move => No_Point, Ko => No_Point, Passes => 0,
            Prisoners => [others => 0], Hash => Empty_Board_Hash);
   end Clear;

   procedure Set_Cell (P : in out Position; Pt : Point; Value : Cell) is
   begin
      case P.Cells (Pt) is
         when Black_Stone => P.Black_Count := P.Black_Count - 1;
         when White_Stone => P.White_Count := P.White_Count - 1;
         when Empty       => null;
      end case;
      if P.Cells (Pt) /= Empty then
         P.Hash := P.Hash xor Key (Pt, P.Cells (Pt));
      end if;
      P.Cells (Pt) := Value;
      case Value is
         when Black_Stone => P.Black_Count := P.Black_Count + 1;
         when White_Stone => P.White_Count := P.White_Count + 1;
         when Empty       => null;
      end case;
      if Value /= Empty then
         P.Hash := P.Hash xor Key (Pt, Value);
      end if;
   end Set_Cell;

   procedure Set_To_Move (P : in out Position; C : Color) is
   begin
      P.To_Move := C;
   end Set_To_Move;

   procedure Set_Last_Move (P : in out Position; Pt : Point_Or_None) is
   begin
      P.Last_Move := Pt;
   end Set_Last_Move;

   function Neighbour_Count (Size : Board_Dim; Pt : Point) return Positive is
      Col : constant Coord := Col_Of (Size, Pt);
      Row : constant Coord := Row_Of (Size, Pt);
      N   : Positive := 4;
   begin
      --  Every point has 4 sides; one is lost per touched edge, so a
      --  corner keeps 2, an edge point 3.
      if Col = 0 then N := N - 1; end if;
      if Col = Size - 1 then N := N - 1; end if;
      if Row = 0 then N := N - 1; end if;
      if Row = Size - 1 then N := N - 1; end if;
      return N;
   end Neighbour_Count;

   function Neighbour (Size : Board_Dim; Pt : Point; I : Positive) return Point
   is
      Col : constant Coord := Col_Of (Size, Pt);
      Row : constant Coord := Row_Of (Size, Pt);
      K   : Natural := 0;
   begin
      if Col > 0 then
         K := K + 1;
         if K = I then return Pt - 1; end if;
      end if;
      if Col < Size - 1 then
         K := K + 1;
         if K = I then return Pt + 1; end if;
      end if;
      if Row > 0 then
         K := K + 1;
         if K = I then return Pt - Size; end if;
      end if;
      if Row < Size - 1 then
         K := K + 1;
         if K = I then return Pt + Size; end if;
      end if;
      --  Unreachable under the precondition.
      return Pt;
   end Neighbour;

   function Star_Count (Size : Board_Dim) return Natural is
     (case Size is
         when 7 | 9 | 11            => 5,
         when 13 | 15 | 17 | 19     => 9,
         when others                => 0);

   function Star_Point (Size : Board_Dim; I : Positive) return Point is
      Edge : constant Natural := (if Size < 13 then 2 else 3);
      Hi   : constant Natural := Size - 1 - Edge;
      Mid  : constant Natural := Size / 2;
   begin
      --  Order: the four corners (bottom-left, bottom-right, top-left,
      --  top-right), the centre, then (13 and up) the four edge midpoints
      --  (left, right, bottom, top).
      case I is
         when 1 => return To_Point (Size, Edge, Edge);
         when 2 => return To_Point (Size, Hi, Edge);
         when 3 => return To_Point (Size, Edge, Hi);
         when 4 => return To_Point (Size, Hi, Hi);
         when 5 => return To_Point (Size, Mid, Mid);
         when 6 => return To_Point (Size, Edge, Mid);
         when 7 => return To_Point (Size, Hi, Mid);
         when 8 => return To_Point (Size, Mid, Edge);
         when others => return To_Point (Size, Mid, Hi);
      end case;
   end Star_Point;

end Go.Board;
