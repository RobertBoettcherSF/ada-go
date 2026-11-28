--  Native smoke test: every unit once, contracts on, plus the named rules
--  suite of item 4 (liberties, capture, suicide, ko, pass, game). The checks
--  follow Go.Types.Board_Size, so the same smoke passes for 9, 13 or 19.
with Ada.Text_IO;
with Ada.Command_Line;
with Go;
with Go.Types;         use Go.Types;
with Go.Board;         use Go.Board;
with Go.API;
with Go.Rules;         use Go.Rules;
with Go.Game;          use Go.Game;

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

   --  The game state holds the whole move list: also behind an access.
   type Game_Access is access Game_State;
   G_Ref : constant Game_Access := new Game_State;
   G     : Game_State renames G_Ref.all;
   G2_Ref : constant Game_Access := new Game_State;
   G2     : Game_State renames G2_Ref.all;

   Far : constant Coord := Board_Size - 1;
   Last_Captured : Natural := 0;
   Suite_Start   : Natural := 0;

   procedure Suite (Name : String) is
   begin
      Put_Line ("  rules/" & Name & ":" & Natural'Image (Checks - Suite_Start)
                & " checks");
      Suite_Start := Checks;
   end Suite;

   procedure Put (Col, Row : Coord; C : Cell) is
   begin
      Set_Cell (P, To_Point (Col, Row), C);
   end Put;

   function Stone (Col, Row : Coord) return Cell is
     (Cell_At (P, To_Point (Col, Row)));

   --  Plays for the side to move in P.
   function Try (Col, Row : Coord) return Verdict is
      V : Verdict;
      N : Natural;
   begin
      Play (P, To_Point (Col, Row), V, N);
      Last_Captured := N;
      return V;
   end Try;

   function Libs (Col, Row : Coord) return Natural is
     (Liberties (P, To_Point (Col, Row)));

   --  Runs G (both sides Auto) to its end, at most Limit ticks of 500 ms.
   procedure Run_Auto (X : in out Game_State; Seed : Natural) is
      Changed : Boolean;
   begin
      New_Game (X, Seed);
      Set_Auto (X, Black, True);
      Set_Auto (X, White, True);
      Toggle_Run (X);
      for I in 1 .. 4 * Max_Plies loop
         Tick (X, 500, Changed);
         exit when X.Status /= Playing;
      end loop;
   end Run_Auto;
begin
   Put_Line ("Go smoke, board" & Size'Image & " x" & Size'Image);

   --  Go, Go.Types
   Check (Major = 0 and then Minor = 3, "version 0.3");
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

   ------------------------------------------------------------------
   --  Rules suite (item 4)
   ------------------------------------------------------------------
   Put_Line ("rules suite:");
   Suite_Start := Checks;

   --  liberties
   Clear (P);
   Put (4, 4, Black_Stone);
   Check (Libs (4, 4) = 4, "liberties: lone stone in the middle has 4");
   Put (0, 0, Black_Stone);
   Check (Libs (0, 0) = 2, "liberties: corner stone has 2");
   Put (3, 0, White_Stone);
   Check (Libs (3, 0) = 3, "liberties: edge stone has 3");
   Clear (P);
   Put (2, 2, Black_Stone);
   Put (3, 2, Black_Stone);
   Check (Libs (2, 2) = 6 and then Libs (3, 2) = 6
          and then Group_Size (P, To_Point (2, 2)) = 2,
          "liberties: two joined stones share 6");
   Put (3, 3, Black_Stone);
   Check (Libs (2, 2) = 7 and then Group_Size (P, To_Point (3, 3)) = 3,
          "liberties: shared liberty (C4) counts once in an L of 3");
   Clear (P);
   Put (2, 2, Black_Stone);
   Put (3, 3, Black_Stone);
   Check (Group_Size (P, To_Point (2, 2)) = 1 and then Libs (2, 2) = 4,
          "liberties: diagonal stones are not connected");
   Put (3, 2, White_Stone);
   Check (Libs (2, 2) = 3 and then Libs (3, 2) = 2,
          "liberties: an enemy stone takes a liberty");
   Check (Libs (5, 5) = 0 and then Group_Size (P, To_Point (5, 5)) = 0,
          "liberties: empty point has none");
   Suite ("liberties");

   --  capture
   Clear (P);
   Put (4, 4, White_Stone);
   Put (3, 4, Black_Stone);
   Put (5, 4, Black_Stone);
   Put (4, 3, Black_Stone);
   Check (Libs (4, 4) = 1, "capture: white stone in atari");
   Check (Try (4, 5) = Ok and then Last_Captured = 1
          and then Stone (4, 4) = Empty and then Count (P, White) = 0
          and then P.Prisoners (Black) = 1,
          "capture: single stone in the middle");
   Check (P.Ko = No_Point, "capture: no ko when the capturer keeps liberties");
   Check (P.To_Move = White and then P.Last_Move = To_Point (4, 5),
          "capture: turn passes, last move set");
   Clear (P);
   Put (0, 0, White_Stone);
   Put (1, 0, Black_Stone);
   Check (Try (0, 1) = Ok and then Stone (0, 0) = Empty and then Last_Captured = 1,
          "capture: corner stone");
   Clear (P);
   Put (4, 0, White_Stone);
   Put (3, 0, Black_Stone);
   Put (5, 0, Black_Stone);
   Check (Try (4, 1) = Ok and then Stone (4, 0) = Empty, "capture: edge stone");
   Clear (P);
   Put (2, 0, White_Stone);
   Put (3, 0, White_Stone);
   Put (2, 1, White_Stone);
   Put (3, 1, White_Stone);
   Check (Libs (2, 0) = 6, "capture: square of 4 on the edge has 6 liberties");
   Put (1, 0, Black_Stone);
   Put (4, 0, Black_Stone);
   Put (1, 1, Black_Stone);
   Put (4, 1, Black_Stone);
   Put (2, 2, Black_Stone);
   Check (Libs (3, 1) = 1, "capture: large group in atari");
   Check (Try (3, 2) = Ok and then Last_Captured = 4
          and then Count (P, White) = 0 and then P.Prisoners (Black) = 4,
          "capture: large group of 4");
   Check (Libs (3, 2) = 6 and then Libs (1, 0) = 5,
          "capture: captured points become liberties");
   Clear (P);
   Put (0, 0, White_Stone);
   Put (2, 0, White_Stone);
   Put (0, 1, Black_Stone);
   Put (2, 1, Black_Stone);
   Put (3, 0, Black_Stone);
   Check (Try (1, 0) = Ok and then Last_Captured = 2
          and then Stone (0, 0) = Empty and then Stone (2, 0) = Empty,
          "capture: two groups at once");
   Check (P.Ko = No_Point, "capture: taking two stones is never ko");
   Suite ("capture");

   --  suicide
   Clear (P);
   Put (1, 0, Black_Stone);
   Put (0, 1, Black_Stone);
   Set_To_Move (P, White);
   declare
      Before : constant Position := P;
   begin
      Check (Try (0, 0) = Suicide, "suicide: single stone refused");
      Check (P = Before, "suicide: refusal leaves the position unchanged");
      Check (Check (P, To_Point (0, 0)) = Suicide
             and then not Is_Legal (P, To_Point (0, 0)),
             "suicide: Check and Is_Legal agree");
   end;
   Clear (P);
   Put (0, 0, White_Stone);
   Put (2, 0, Black_Stone);
   Put (1, 1, Black_Stone);
   Put (0, 1, Black_Stone);
   Set_To_Move (P, White);
   Check (Try (1, 0) = Suicide and then Stone (1, 0) = Empty
          and then Stone (0, 0) = White_Stone,
          "suicide: two-stone suicide refused");
   Clear (P);
   Put (1, 0, Black_Stone);
   Put (0, 1, Black_Stone);
   Put (2, 0, White_Stone);
   Put (1, 1, White_Stone);
   Put (0, 2, White_Stone);
   Set_To_Move (P, White);
   Check (Is_Legal (P, To_Point (0, 0)), "suicide: a capturing move is legal");
   Check (Try (0, 0) = Ok and then Last_Captured = 2
          and then Libs (0, 0) = 2,
          "suicide: no-liberty point that captures is played");
   Check (Try (0, 0) = Occupied, "occupied point refused");
   Suite ("suicide");

   --  ko
   Clear (P);
   Put (3, 4, Black_Stone);
   Put (4, 5, Black_Stone);
   Put (4, 3, Black_Stone);
   Put (5, 5, White_Stone);
   Put (5, 3, White_Stone);
   Put (6, 4, White_Stone);
   Put (4, 4, White_Stone);
   Check (Try (5, 4) = Ok and then Last_Captured = 1
          and then Stone (4, 4) = Empty,
          "ko: black takes the ko");
   Check (P.Ko = To_Point (4, 4), "ko: the taken point is barred");
   declare
      Before : constant Position := P;
   begin
      Check (Try (4, 4) = Ko_Barred and then P = Before,
             "ko: immediate retake refused");
   end;
   Check (Try (Far, Far) = Ok and then P.Ko = No_Point,
          "ko: a move elsewhere lifts the bar");
   Check (Try (Far, 0) = Ok, "ko: black answers elsewhere");
   Check (Try (4, 4) = Ok and then Last_Captured = 1
          and then Stone (5, 4) = Empty and then P.Ko = To_Point (5, 4),
          "ko: white retakes, now black is barred");
   Check (Try (5, 4) = Ko_Barred, "ko: black's immediate retake refused");
   Pass (P);
   Check (P.Ko = No_Point, "ko: a pass lifts the bar");
   Pass (P);
   Check (Try (5, 4) = Ok and then Stone (4, 4) = Empty,
          "ko: retake allowed after the passes");
   Suite ("ko");

   --  pass
   Clear (P);
   Pass (P);
   Check (P.Passes = 1 and then P.To_Move = White
          and then P.Last_Move = No_Point, "pass: count and turn");
   Check (Try (2, 2) = Ok and then P.Passes = 0, "pass: a stone resets the count");
   Pass (P);
   Pass (P);
   Check (P.Passes = 2 and then P.To_Move = Black, "pass: two in a row");
   Suite ("pass");

   --  game: clocks, clicks, Auto, replay, end of play
   New_Game (G, 42);
   Check (Is_Valid (G) and then not G.Running and then G.Plies = 0
          and then G.Clock (Black) = 600_000, "game: new game paused, 10:00");
   declare
      A       : Answer;
      Changed : Boolean;
      Done    : Boolean;
      Fresh   : Boolean;
   begin
      Tick (G, 1000, Changed);
      Check (not Changed and then G.Clock (Black) = 600_000,
             "game: paused clocks do not run");
      Human_Play (G, To_Point (2, 2), A);
      Check (A = Played and then G.Running and then G.Plies = 1
             and then G.Moves (1).Mv = To_Point (2, 2),
             "game: a click while paused plays and starts the clocks");
      Tick (G, 1500, Changed);
      Check (G.Clock (White) = 598_500 and then G.Clock (Black) = 600_000,
             "game: only the side to move's clock runs");
      Human_Play (G, To_Point (2, 2), A);
      Check (A = Occupied and then G.Last_Answer = Occupied, "game: occupied click refused");
      Human_Pass (G, A);
      Check (A = Played and then G.Moves (2).Mv = Pass_Move
             and then G.Moves (2).Ms = 1500,
             "game: pass recorded with its think time");
      Human_Play (G, To_Point (3, 3), A);
      Nav (G, 0);
      Check (G.View_Ply = 0 and then Count (G.View, Black) = 0
             and then Count (G.Pos, Black) = 2, "game: replay to the start");
      Human_Play (G, To_Point (4, 4), A);
      Check (A = Viewing, "game: no clicks while viewing an earlier move");
      Nav (G, 2);
      Check (G.View_Ply = 1 and then Cell_At (G.View, To_Point (2, 2)) = Black_Stone
             and then Cell_At (G.View, To_Point (3, 3)) = Empty,
             "game: replay forward one move");
      Nav (G, 3);
      Check (G.View_Ply = 3 and then G.View = G.Pos, "game: replay to the end");
      Set_Auto (G, White, True);
      Human_Play (G, To_Point (4, 4), A);
      Check (A = Auto_Side, "game: no clicks for an Auto side");
      Check (Resign_Side (G) = 0, "game: the human side may resign");
      Tick (G, 499, Changed);
      Check (not Changed, "game: Auto waits its think time");
      Tick (G, 1, Changed);
      Check (Changed and then G.Plies = 4 and then G.Moves (4).Auto
             and then G.Moves (4).Choices > 0,
             "game: Auto moves after 500 ms");
      Set_Debug (G, True);
      Set_Auto (G, Black, True);
      Tick (G, 100, Changed);
      Check (Changed and then G.Plies = 5, "game: Debug Auto moves after 100 ms");
      Check (Resign_Side (G) = -1, "game: no Resign when both sides are Auto");
      Tick (G, 600_000, Changed);
      Check (G.Status = White_Flag and then Winner (G) = 0
             and then not G.Running and then G.Clock (White) = 0,
             "game: flag fall loses (White's flag, Black wins)");
      Take_End (G, Fresh);
      Check (Fresh, "game: the end is reported");
      Take_End (G, Fresh);
      Check (not Fresh, "game: ... exactly once");
      Toggle_Run (G);
      Check (not G.Running, "game: a finished game does not run");

      New_Game (G, 7);
      Human_Pass (G, A);
      Human_Pass (G, A);
      Check (G.Status = Two_Passes and then Winner (G) = -1
             and then not G.Running, "game: two passes end play (scoring: item 7)");
      Human_Pass (G, A);
      Check (A = Game_Over and then G.Plies = 2, "game: no moves after the end");

      New_Game (G, 7);
      Human_Play (G, To_Point (1, 1), A);
      Resign (G, Done);
      Check (Done and then G.Status = White_Resigns and then Winner (G) = 0,
             "game: resign (both human: side to move)");
   end;
   declare
      Games    : constant Positive := (if Size <= 9 then 20 else 2);
      Ended    : Boolean := True;
      Valid    : Boolean := True;
      Two_Pass : Natural := 0;
      Longest  : Natural := 0;
      Same     : Boolean := True;
      Mid      : Natural;
      Saved    : Position;
   begin
      for Seed in 1 .. Games loop
         Run_Auto (G, Seed);
         if G.Status not in Two_Passes | Ply_Limit then
            Ended := False;
         end if;
         if not Is_Valid (G) then
            Valid := False;
         end if;
         if G.Status = Two_Passes then
            Two_Pass := Two_Pass + 1;
         end if;
         Longest := Natural'Max (Longest, G.Plies);
      end loop;
      Check (Ended, "auto: every random game ends (two passes or the cap)");
      Check (Valid, "auto: positions stay valid");
      Check (Two_Pass * 2 >= Games, "auto: most random games end by two passes");
      Put_Line ("  auto:" & Games'Image & " games, longest" & Longest'Image
                & " plies, two-pass ends" & Two_Pass'Image);
      Run_Auto (G, 1234);
      Run_Auto (G2, 1234);
      Same := G.Plies = G2.Plies
        and then (for all I in 1 .. G.Plies => G.Moves (I).Mv = G2.Moves (I).Mv);
      Check (Same, "auto: the same seed replays the same game");
      Run_Auto (G2, 1235);
      Check (G.Plies /= G2.Plies
             or else (for some I in 1 .. G.Plies => G.Moves (I).Mv /= G2.Moves (I).Mv),
             "auto: another seed plays another game");
      Saved := G.Pos;
      Mid := G.Plies / 2;
      Nav_To (G, Mid);
      Check (G.View_Ply = Mid and then Is_Valid (G.View)
             and then Count (G.View, Black) + Count (G.View, White)
                      <= Count (Saved, Black) + Count (Saved, White) + Mid,
             "auto: replay to the middle");
      Nav (G, 3);
      Check (G.View = Saved, "auto: replay to the end rebuilds the position");
   end;
   Suite ("game");

   ------------------------------------------------------------------
   --  Go.API, the integer host ABI
   ------------------------------------------------------------------
   Go.API.Ce_Init;
   Check (Go.API.Ce_Version = 3, "ce_version = 3 (0.3)");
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
   Go.API.Ce_New_Game (12345);
   Check (Go.API.Ce_Seed = 12345 and then Go.API.Ce_Running = 0
          and then Go.API.Ce_Status = 0, "ce_new_game: seed, paused, playing");
   --  a capture, replay and two passes through the ABI
   declare
      function Pt (Col, Row : Coord) return Integer is (To_Point (Col, Row));
      type Int_List is array (Positive range <>) of Integer;
      Moves : constant Int_List :=
        [Pt (3, 4), Pt (4, 4), Pt (5, 4), Pt (0, Far), Pt (4, 3), Pt (Far, Far)];
      Ok : Boolean := True;
   begin
      for M of Moves loop
         Ok := Ok and then Go.API.Ce_Play (M) = 1;
      end loop;
      Check (Ok and then Go.API.Ce_Plies = 6 and then Go.API.Ce_Running = 1,
             "ce_play: six stones");
      Check (Go.API.Ce_Liberties (Pt (4, 4)) = 1, "ce_liberties: atari");
      Check (Go.API.Ce_Play (Pt (4, 5)) = 1 and then Go.API.Ce_Stone_At (Pt (4, 4)) = 0
             and then Go.API.Ce_Captures (0) = 1
             and then Go.API.Ce_Ply_Captured (7) = 1,
             "ce_play: capture");
      Check (Go.API.Ce_Play (Pt (4, 5)) = 0 and then Go.API.Ce_Answer = 1,
             "ce_play: occupied refused, ce_answer 1");
      Check (Go.API.Ce_Play (-1) = 0 and then Go.API.Ce_Play (Point_Count) = 0
             and then Go.API.Ce_Is_Legal (-1) = 0,
             "ce_play rejects points off the board");
      Check (Go.API.Ce_Ply_Move (1) = Pt (3, 4) and then Go.API.Ce_Ply_Move (0) = -2
             and then Go.API.Ce_Ply_Move (8) = -2 and then Go.API.Ce_Ply_Auto (1) = 0,
             "ce_ply_move");
      Go.API.Ce_Nav (1);
      Check (Go.API.Ce_View_Ply = 6 and then Go.API.Ce_Stone_At (Pt (4, 4)) = 2,
             "ce_nav back shows the stone before the capture");
      Go.API.Ce_Nav_To (7);
      Check (Go.API.Ce_View_Ply = 7 and then Go.API.Ce_Last_Move = Pt (4, 5),
             "ce_nav_to the end");
      Check (Go.API.Ce_Pass = 1 and then Go.API.Ce_Ply_Move (8) = -1
             and then Go.API.Ce_Passes = 1, "ce_pass");
      Check (Go.API.Ce_Pass = 1 and then Go.API.Ce_Status = 1
             and then Go.API.Ce_Winner = -1 and then Go.API.Ce_Take_End = 1
             and then Go.API.Ce_Take_End = 0, "two passes end play");
      Check (Go.API.Ce_Pass = 0 and then Go.API.Ce_Answer = 5, "ce_answer 5: game over");
   end;
   Go.API.Ce_New_Game (99);
   Go.API.Ce_Set_Auto (0, 1);
   Go.API.Ce_Set_Debug (1);
   Check (Go.API.Ce_Auto (0) = 1 and then Go.API.Ce_Auto (1) = 0
          and then Go.API.Ce_Debug = 1 and then Go.API.Ce_Resign_Side = 1,
          "ce_set_auto / ce_set_debug / ce_resign_side");
   Check (Go.API.Ce_Play (0) = 0 and then Go.API.Ce_Answer = 4, "ce_answer 4: Auto's side");
   Go.API.Ce_Toggle_Run;
   Check (Go.API.Ce_Tick (100) = 1 and then Go.API.Ce_Plies = 1
          and then Go.API.Ce_Ply_Auto (1) = 1 and then Go.API.Ce_Ply_Choices (1) = Point_Count
          and then Go.API.Ce_Clock (0) = 599_900,
          "ce_tick: Auto plays, clock runs");
   Check (Go.API.Ce_Tick (-5) = 0 and then Go.API.Ce_Clock (1) = 600_000,
          "ce_tick clamps negative time");
   Check (Go.API.Ce_Resign = 1 and then Go.API.Ce_Status = 5
          and then Go.API.Ce_Winner = 0, "ce_resign: White resigns");
   Check (Go.API.Ce_Max_Plies = Max_Plies, "ce_max_plies");
   Go.API.Ce_Init;
   Check (Go.API.Ce_Seed = 0 and then Go.API.Ce_Plies = 0, "ce_init resets");

   New_Line;
   if Failures = 0 then
      Put_Line ("smoke:" & Checks'Image & " ok");
   else
      Put_Line ("smoke:" & Failures'Image & " of" & Checks'Image & " FAILED");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Smoke;
