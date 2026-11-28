--  Native smoke test for item 1: every unit once, contracts on. The checks
--  follow Go.Types.Board_Size, so the same smoke passes for 9, 13 or 19.
with Ada.Text_IO;
with Ada.Command_Line;
with Go;
with Go.Types;         use Go.Types;
with Go.Board;         use Go.Board;
with Go.API;

procedure Smoke is
   procedure Put_Line (S : String) renames Ada.Text_IO.Put_Line;
   procedure New_Line is
   begin
      Ada.Text_IO.New_Line;
   end New_Line;

   Checks   : Natural := 0;
   Failures : Natural := 0;

   --  Run-time copies of the compile-time constants, so a check that is
   --  true for the chosen size is not flagged "always true" (-gnatwe).
   function Identity (N : Natural) return Natural is (N)
     with Inline_Always => False;
   Size  : constant Natural := Identity (Board_Size);
   Major : constant Natural := Identity (Go.Version_Major);
   Minor : constant Natural := Identity (Go.Version_Minor);

   procedure Check (Cond : Boolean; Name : String) is
   begin
      Checks := Checks + 1;
      if not Cond then
         Failures := Failures + 1;
         Put_Line ("FAIL: " & Name);
      end if;
   end Check;

   --  Position is large on 19x19 only mildly, but keep the habit from
   --  chess: big records live behind an access type and a renames.
   type Position_Access is access Position;
   P_Ref : constant Position_Access := new Position;
   P     : Position renames P_Ref.all;

   Expected_Stars : constant Natural :=
     (if Size mod 2 = 0 or else Size < 7 then 0
      elsif Size < 13 then 5 else 9);
begin
   Put_Line ("Go smoke, board" & Size'Image & " x" & Size'Image);

   --  Go, Go.Types
   Check (Major = 0 and then Minor = 2, "version 0.2");
   Check (Opponent (Black) = White and then Opponent (White) = Black,
          "Opponent");
   Check (Stone_Of (Black) = Black_Stone and then Stone_Of (White) = White_Stone,
          "Stone_Of");
   Check (Point_Count = Size * Size, "Point_Count");
   Check (Size in 2 .. Max_Board_Size, "Board_Size in range");
   declare
      Round_Trip : Boolean := True;
      Distinct   : Boolean := True;
      Seen       : array (Point) of Boolean := [others => False];
   begin
      for Row in Coord loop
         for Col in Coord loop
            declare
               Pt : constant Point := To_Point (Col, Row);
            begin
               if Col_Of (Pt) /= Col or else Row_Of (Pt) /= Row then
                  Round_Trip := False;
               end if;
               if Seen (Pt) then
                  Distinct := False;
               end if;
               Seen (Pt) := True;
            end;
         end loop;
      end loop;
      Check (Round_Trip, "To_Point / Col_Of / Row_Of round trip");
      Check (Distinct and then (for all S of Seen => S),
             "every point reached exactly once");
   end;
   Check (To_Point (0, 0) = 0 and then To_Point (Board_Size - 1, 0) = Board_Size - 1
          and then To_Point (0, Board_Size - 1) = Point_Count - Board_Size
          and then To_Point (Board_Size - 1, Board_Size - 1) = Point_Count - 1,
          "corner points");

   --  Go.Board: empty board
   Clear (P);
   Check (Is_Valid (P), "Clear gives a valid position");
   Check (P.To_Move = Black, "Black moves first");
   Check (Count (P, Black) = 0 and then Count (P, White) = 0, "no stones");
   Check ((for all Pt in Point => Cell_At (P, Pt) = Empty), "all empty");

   --  Set_Cell and the counters
   Set_Cell (P, To_Point (0, 0), Black_Stone);
   Set_Cell (P, To_Point (1, 0), White_Stone);
   Set_Cell (P, To_Point (1, 1), Black_Stone);
   Check (Count (P, Black) = 2 and then Count (P, White) = 1, "counts 2/1");
   Check (Cell_At (P, To_Point (1, 0)) = White_Stone, "white stone at B1");
   Set_Cell (P, To_Point (1, 0), Black_Stone);   --  overwrite white with black
   Check (Count (P, Black) = 3 and then Count (P, White) = 0, "overwrite 3/0");
   Set_Cell (P, To_Point (1, 0), Empty);
   Set_Cell (P, To_Point (1, 0), Empty);         --  empty twice is harmless
   Check (Count (P, Black) = 2 and then Count (P, White) = 0, "remove 2/0");
   Check (Is_Valid (P), "valid after edits");
   P.Black_Count := 99;                          --  break the invariant
   Check (not Is_Valid (P), "Is_Valid sees a wrong counter");
   Clear (P);
   Check (Is_Valid (P) and then Count (P, Black) = 0, "Clear repairs");
   Set_To_Move (P, White);
   Check (P.To_Move = White and then Is_Valid (P), "Set_To_Move");

   --  Last move
   Clear (P);
   Check (P.Last_Move = No_Point, "no last move on a new board");
   Set_Last_Move (P, To_Point (2, 3));
   Check (P.Last_Move = To_Point (2, 3) and then Is_Valid (P), "Set_Last_Move");
   Set_Last_Move (P, No_Point);
   Check (P.Last_Move = No_Point, "last move cleared");
   Set_Last_Move (P, To_Point (1, 1));
   Clear (P);
   Check (P.Last_Move = No_Point, "Clear forgets the last move");

   --  Defaults
   Check (Default_Time_Ms = Identity (600_000), "10 minutes");
   Check (Default_Komi_X10 = (if Size < 13 then 65 else 75), "default komi");

   --  Neighbours
   declare
      Total    : Natural := 0;
      Corners  : Natural := 0;
      Edges    : Natural := 0;
      Inner    : Natural := 0;
      Symmetric : Boolean := True;
      Distinct  : Boolean := True;
   begin
      for Pt in Point loop
         declare
            N : constant Positive := Neighbour_Count (Pt);
         begin
            Total := Total + N;
            case N is
               when 2 => Corners := Corners + 1;
               when 3 => Edges := Edges + 1;
               when others => Inner := Inner + 1;
            end case;
            for I in 1 .. N loop
               declare
                  Q : constant Point := Neighbour (Pt, I);
                  Back : Boolean := False;
               begin
                  for J in 1 .. Neighbour_Count (Q) loop
                     if Neighbour (Q, J) = Pt then
                        Back := True;
                     end if;
                  end loop;
                  if not Back then
                     Symmetric := False;
                  end if;
                  for J in 1 .. I - 1 loop
                     if Neighbour (Pt, J) = Q then
                        Distinct := False;
                     end if;
                  end loop;
               end;
            end loop;
         end;
      end loop;
      Check (Corners = 4, "4 corners");
      Check (Edges = 4 * (Board_Size - 2), "edge points");
      Check (Inner = (Board_Size - 2) * (Board_Size - 2), "inner points");
      Check (Total = 4 * Board_Size * (Board_Size - 1),
             "sum of neighbour counts = 2 * number of lines between points");
      Check (Symmetric, "neighbour relation is symmetric");
      Check (Distinct, "neighbours of a point are distinct");
   end;
   Check (Neighbour (To_Point (0, 0), 1) = To_Point (1, 0)
          and then Neighbour (To_Point (0, 0), 2) = To_Point (0, 1),
          "corner neighbour order (right, up)");
   Check (Neighbour (To_Point (1, 1), 1) = To_Point (0, 1)
          and then Neighbour (To_Point (1, 1), 2) = To_Point (2, 1)
          and then Neighbour (To_Point (1, 1), 3) = To_Point (1, 0)
          and then Neighbour (To_Point (1, 1), 4) = To_Point (1, 2),
          "inner neighbour order (left, right, down, up)");

   --  Star points
   Check (Star_Count = Expected_Stars, "star point count");
   declare
      Distinct : Boolean := True;
      Rotated  : Boolean := True;
   begin
      for I in 1 .. Star_Count loop
         declare
            S : constant Point := Star_Point (I);
            R : constant Point :=
              To_Point (Board_Size - 1 - Col_Of (S), Board_Size - 1 - Row_Of (S));
            Found : Boolean := False;
         begin
            for J in 1 .. Star_Count loop
               if Star_Point (J) = R then
                  Found := True;
               end if;
               if J < I and then Star_Point (J) = S then
                  Distinct := False;
               end if;
            end loop;
            if not Found then
               Rotated := False;
            end if;
         end;
      end loop;
      Check (Distinct, "star points are distinct");
      Check (Rotated, "star points are symmetric under 180 degrees");
   end;
   if Star_Count > 0 then
      Check (Star_Point (5) = To_Point (Board_Size / 2, Board_Size / 2),
             "tengen is star point 5");
   end if;
   if Size = 19 then
      Check (Col_Of (Star_Point (1)) = 3 and then Row_Of (Star_Point (1)) = 3
             and then Col_Of (Star_Point (4)) = 15
             and then Row_Of (Star_Point (4)) = 15
             and then Col_Of (Star_Point (8)) = 9
             and then Row_Of (Star_Point (8)) = 3,
             "19x19 star points are on the 4th, 10th and 16th lines");
   elsif Size = 13 then
      Check (Col_Of (Star_Point (1)) = 3 and then Col_Of (Star_Point (4)) = 9
             and then Col_Of (Star_Point (8)) = 6,
             "13x13 star points are on the 4th, 7th and 10th lines");
   elsif Size = 9 then
      Check (Col_Of (Star_Point (1)) = 2 and then Row_Of (Star_Point (1)) = 2
             and then Col_Of (Star_Point (4)) = 6
             and then Row_Of (Star_Point (4)) = 6,
             "9x9 star points are on the 3rd and 7th lines");
   end if;

   --  Go.API, the integer host ABI
   Go.API.Ce_Init;
   Check (Go.API.Ce_Version = 2, "ce_version = 2 (0.2)");
   Check (Go.API.Ce_Board_Size = Board_Size, "ce_board_size");
   Check (Go.API.Ce_Side_To_Move = 0, "ce_side_to_move: black");
   Check (Go.API.Ce_Stones (0) = 0 and then Go.API.Ce_Stones (1) = 0,
          "ce_stones empty");
   Check (Go.API.Ce_Stones (2) = -1 and then Go.API.Ce_Stones (-1) = -1,
          "ce_stones rejects other sides");
   Check (Go.API.Ce_Stone_At (0) = 0 and then Go.API.Ce_Stone_At (Point_Count - 1) = 0,
          "ce_stone_at empty");
   Check (Go.API.Ce_Stone_At (-1) = -1 and then Go.API.Ce_Stone_At (Point_Count) = -1,
          "ce_stone_at rejects points off the board");
   Check (Go.API.Ce_Star_Count = Star_Count, "ce_star_count");
   Check (Go.API.Ce_Star_Point (0) = -1
          and then Go.API.Ce_Star_Point (Star_Count + 1) = -1,
          "ce_star_point rejects bad indices");
   if Star_Count > 0 then
      Check (Go.API.Ce_Star_Point (1) = Star_Point (1), "ce_star_point 1");
   end if;
   Check (Go.API.Ce_Komi_X10 = Default_Komi_X10, "ce_komi_x10");
   Check (Go.API.Ce_Clock (0) = 600_000 and then Go.API.Ce_Clock (1) = 600_000,
          "ce_clock: 10 minutes each");
   Check (Go.API.Ce_Clock (2) = -1 and then Go.API.Ce_Clock (-1) = -1,
          "ce_clock rejects other sides");
   Check (Go.API.Ce_Last_Move = -1, "ce_last_move: none");
   Check (Go.API.Ce_Set_Stone (To_Point (1, 1), 1) = 1
          and then Go.API.Ce_Set_Stone (To_Point (2, 1), 2) = 1,
          "ce_set_stone accepts a stone");
   Check (Go.API.Ce_Stone_At (To_Point (1, 1)) = 1
          and then Go.API.Ce_Stone_At (To_Point (2, 1)) = 2
          and then Go.API.Ce_Stones (0) = 1 and then Go.API.Ce_Stones (1) = 1,
          "stones show in ce_stone_at and ce_stones");
   Check (Go.API.Ce_Set_Stone (-1, 1) = 0
          and then Go.API.Ce_Set_Stone (Point_Count, 1) = 0
          and then Go.API.Ce_Set_Stone (0, 3) = 0
          and then Go.API.Ce_Set_Stone (0, -1) = 0,
          "ce_set_stone rejects bad arguments");
   Check (Go.API.Ce_Set_Last_Move (To_Point (1, 1)) = 1
          and then Go.API.Ce_Last_Move = To_Point (1, 1),
          "ce_set_last_move");
   Check (Go.API.Ce_Set_Last_Move (Point_Count) = 0
          and then Go.API.Ce_Set_Last_Move (-2) = 0
          and then Go.API.Ce_Last_Move = To_Point (1, 1),
          "ce_set_last_move rejects bad points");
   Check (Go.API.Ce_Set_Last_Move (-1) = 1 and then Go.API.Ce_Last_Move = -1,
          "ce_set_last_move -1 clears");
   Go.API.Ce_New_Game (777);
   Check (Go.API.Ce_Stones (0) = 0 and then Go.API.Ce_Stone_At (To_Point (1, 1)) = 0,
          "ce_new_game clears the board");
   Go.API.Ce_New_Game (12345);
   Check (Go.API.Ce_Seed = 12345, "ce_new_game keeps the seed");
   Go.API.Ce_Init;
   Check (Go.API.Ce_Seed = 0, "ce_init resets the seed");

   New_Line;
   if Failures = 0 then
      Put_Line ("smoke:" & Checks'Image & " ok");
   else
      Put_Line ("smoke:" & Failures'Image & " of" & Checks'Image & " FAILED");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Smoke;
