--  Native smoke test: every unit, contracts on, plus the named rules suite
--  (liberties, capture, suicide, ko, superko, pass, probe, game, size,
--  auto, Robert's v0.3 game; since v0.5 also scoring, Robert's v0.4 game
--  scored, the MCTS search and MCTS against random). Since v0.4 the board size is chosen at run
--  time, so the geometry and rules sections run at 9, 13 and 19.
with Ada.Text_IO;
with Ada.Command_Line;
with Interfaces;       use Interfaces;
with Go;
with Go.Types;         use Go.Types;
with Go.Board;         use Go.Board;
with Go.Rules;         use Go.Rules;
with Go.Game;          use Go.Game;
with Go.API;
with Go.Score;
with Go.Search;
with Go.Fitness; use Go.Fitness;
with Robert_Game;
with Robert_Game_V4;
with Ada.Calendar;     use Ada.Calendar;

procedure Smoke is
   procedure Put_Line (S : String) renames Ada.Text_IO.Put_Line;

   Checks      : Natural := 0;
   Failures    : Natural := 0;
   Suite_Start : Natural := 0;

   --  Run-time copies of compile-time constants (no "always true" warnings).
   function Identity (N : Natural) return Natural is (N)
     with Inline_Always => False;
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

   procedure Suite (Name : String) is
   begin
      Put_Line ("  " & Name & ":" & Natural'Image (Checks - Suite_Start)
                & " checks");
      Suite_Start := Checks;
   end Suite;

   function Img (N : Integer) return String is
      S : constant String := Integer'Image (N);
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Img;

   --  Big records live behind access types (the test side may allocate).
   type Position_Access is access Position;
   P_Ref : constant Position_Access := new Position;
   P     : Position renames P_Ref.all;
   type Game_Access is access Game_State;
   G_Ref  : constant Game_Access := new Game_State;
   G      : Game_State renames G_Ref.all;
   G2_Ref : constant Game_Access := new Game_State;
   G2     : Game_State renames G2_Ref.all;
   type Tree_Access is access Go.Search.Tree;
   Tr_Ref : constant Tree_Access := new Go.Search.Tree;
   Tr     : Go.Search.Tree renames Tr_Ref.all;
   type Analysis_Access is access Analysis;
   A_Ref : constant Analysis_Access := new Analysis;
   A     : Analysis renames A_Ref.all;

   type Size_List is array (Positive range <>) of Board_Dim;
   Sizes : constant Size_List := [9, 13, 19];
   type Int_List is array (Positive range <>) of Integer;
   Ko_Seq : constant Int_List :=
     [To_Point (9, 3, 4), To_Point (9, 5, 5), To_Point (9, 4, 5),
      To_Point (9, 5, 3), To_Point (9, 4, 3), To_Point (9, 6, 4),
      To_Point (9, 0, 8), To_Point (9, 4, 4), To_Point (9, 5, 4)];
   Api_Seq : constant Int_List := [31, 40, 49, 8, 39, 80];

   Sz            : Board_Dim := 9;   --  size of the rules section running
   Ans_V         : Answer;
   Robert_V4_Score : constant Integer := 1155;   --  B+115.5 (B 242, W 119)
   Last_Captured : Natural := 0;

   function Pt (Col, Row : Coord) return Point is (To_Point (Sz, Col, Row));
   function Far return Coord is (Sz - 1);

   procedure Put (Col, Row : Coord; C : Cell) is
   begin
      Set_Cell (P, Pt (Col, Row), C);
   end Put;

   function Stone (Col, Row : Coord) return Cell is (Cell_At (P, Pt (Col, Row)));

   function Try (Col, Row : Coord) return Verdict is
      V : Verdict;
      N : Natural;
   begin
      Play (P, Pt (Col, Row), V, N);
      Last_Captured := N;
      return V;
   end Try;

   function Libs (Col, Row : Coord) return Natural is
     (Liberties (P, Pt (Col, Row)));

   procedure Human (X : in out Game_State; Col, Row : Coord; Ans : out Answer) is
   begin
      Human_Play (X, To_Point (X.Pos.Size, Col, Row), Ans);
   end Human;

   --  Both sides Auto at full speed until the game ends.
   procedure Run_Auto (X : in out Game_State; Seed : Natural; Size : Board_Dim) is
      Done : Natural;
   begin
      New_Game (X, Seed, Size);
      Set_Auto (X, Black, True);
      Set_Auto (X, White, True);
      Set_Debug (X, True);
      Toggle_Run (X);
      Auto_Steps (X, Max_Plies, Done);
   end Run_Auto;

   ------------------------------------------------------------------
   procedure Geometry (Size : Board_Dim) is
      S        : constant String := Img (Size) & "x" & Img (Size);
      Round    : Boolean := True;
      Total    : Natural := 0;
      Corners  : Natural := 0;
      Edges    : Natural := 0;
      Inner    : Natural := 0;
      Sym      : Boolean := True;
      Distinct : Boolean := True;
      Expected_Stars : constant Natural :=
        (if Size mod 2 = 0 or else Size < 7 then 0
         elsif Size < 13 then 5 else 9);
   begin
      for Row in 0 .. Size - 1 loop
         for Col in 0 .. Size - 1 loop
            if Col_Of (Size, To_Point (Size, Col, Row)) /= Col
              or else Row_Of (Size, To_Point (Size, Col, Row)) /= Row
              or else To_Point (Size, Col, Row) /= Row * Size + Col
            then
               Round := False;
            end if;
         end loop;
      end loop;
      Check (Round, S & ": To_Point / Col_Of / Row_Of round trip");
      for Q in 0 .. Size * Size - 1 loop
         declare
            N : constant Positive := Neighbour_Count (Size, Q);
         begin
            Total := Total + N;
            if Size > 2 then
               case N is
                  when 2 => Corners := Corners + 1;
                  when 3 => Edges := Edges + 1;
                  when others => Inner := Inner + 1;
               end case;
            end if;
            for I in 1 .. N loop
               declare
                  R    : constant Point := Neighbour (Size, Q, I);
                  Back : Boolean := False;
               begin
                  for J in 1 .. Neighbour_Count (Size, R) loop
                     Back := Back or else Neighbour (Size, R, J) = Q;
                  end loop;
                  Sym := Sym and then Back;
                  for J in 1 .. I - 1 loop
                     Distinct := Distinct and then Neighbour (Size, Q, J) /= R;
                  end loop;
               end;
            end loop;
         end;
      end loop;
      if Size > 2 then
         Check (Corners = 4 and then Edges = 4 * (Size - 2)
                and then Inner = (Size - 2) * (Size - 2),
                S & ": corner, edge and inner points");
      end if;
      Check (Total = 4 * Size * (Size - 1), S & ": neighbour sum");
      Check (Sym and then Distinct, S & ": neighbours symmetric and distinct");
      Check (Star_Count (Size) = Expected_Stars, S & ": star point count");
      if Star_Count (Size) > 0 then
         declare
            Rot : Boolean := True;
         begin
            for I in 1 .. Star_Count (Size) loop
               declare
                  St : constant Point := Star_Point (Size, I);
                  R  : constant Point :=
                    To_Point (Size, Size - 1 - Col_Of (Size, St),
                              Size - 1 - Row_Of (Size, St));
                  Found : Boolean := False;
               begin
                  for J in 1 .. Star_Count (Size) loop
                     Found := Found or else Star_Point (Size, J) = R;
                  end loop;
                  Rot := Rot and then Found;
               end;
            end loop;
            Check (Rot, S & ": star points symmetric under 180 degrees");
            Check (Star_Point (Size, 5) = To_Point (Size, Size / 2, Size / 2),
                   S & ": tengen is star point 5");
            Check (Col_Of (Size, Star_Point (Size, 1)) = (if Size < 13 then 2 else 3),
                   S & ": corner stars on the 3rd (small) or 4th line");
         end;
      end if;
   end Geometry;

   ------------------------------------------------------------------
   --  The board-rules suites, run at one size (coordinates near A1 plus
   --  the far corner, so the same cases work at 9, 13 and 19).
   procedure Rules_At (Size : Board_Dim) is
      S : constant String := Img (Size) & ": ";
   begin
      Sz := Size;
      --  liberties
      Clear (P, Sz);
      Put (4, 4, Black_Stone);
      Check (Libs (4, 4) = 4, S & "liberties: lone stone has 4");
      Put (0, 0, Black_Stone);
      Check (Libs (0, 0) = 2, S & "liberties: corner stone has 2");
      Put (3, 0, White_Stone);
      Check (Libs (3, 0) = 3, S & "liberties: edge stone has 3");
      Put (Far, Far, White_Stone);
      Check (Libs (Far, Far) = 2, S & "liberties: far corner has 2");
      Clear (P, Sz);
      Put (2, 2, Black_Stone);
      Put (3, 2, Black_Stone);
      Check (Libs (2, 2) = 6 and then Group_Size (P, Pt (2, 2)) = 2,
             S & "liberties: two joined stones share 6");
      Put (3, 3, Black_Stone);
      Check (Libs (2, 2) = 7 and then Group_Size (P, Pt (3, 3)) = 3,
             S & "liberties: shared liberty counts once in an L of 3");
      Clear (P, Sz);
      Put (2, 2, Black_Stone);
      Put (3, 3, Black_Stone);
      Check (Group_Size (P, Pt (2, 2)) = 1, S & "liberties: diagonals not connected");
      Put (3, 2, White_Stone);
      Check (Libs (2, 2) = 3 and then Libs (3, 2) = 2,
             S & "liberties: an enemy stone takes a liberty");
      Check (Libs (5, 5) = 0 and then Group_Size (P, Pt (5, 5)) = 0,
             S & "liberties: empty point has none");

      --  capture
      Clear (P, Sz);
      Put (4, 4, White_Stone);
      Put (3, 4, Black_Stone);
      Put (5, 4, Black_Stone);
      Put (4, 3, Black_Stone);
      Check (Try (4, 5) = Ok and then Last_Captured = 1
             and then Stone (4, 4) = Empty and then Count (P, White) = 0
             and then P.Prisoners (Black) = 1 and then P.Ko = No_Point,
             S & "capture: single stone, no ko");
      Clear (P, Sz);
      Put (Far, Far, White_Stone);
      Put (Far - 1, Far, Black_Stone);
      Check (Try (Far, Far - 1) = Ok and then Stone (Far, Far) = Empty,
             S & "capture: far corner stone");
      Clear (P, Sz);
      Put (2, 0, White_Stone);
      Put (3, 0, White_Stone);
      Put (2, 1, White_Stone);
      Put (3, 1, White_Stone);
      Put (1, 0, Black_Stone);
      Put (4, 0, Black_Stone);
      Put (1, 1, Black_Stone);
      Put (4, 1, Black_Stone);
      Put (2, 2, Black_Stone);
      Check (Try (3, 2) = Ok and then Last_Captured = 4
             and then Count (P, White) = 0 and then P.Prisoners (Black) = 4,
             S & "capture: large group of 4");
      Check (Libs (3, 2) = 6 and then Libs (1, 0) = 5,
             S & "capture: captured points become liberties");
      Clear (P, Sz);
      Put (0, 0, White_Stone);
      Put (2, 0, White_Stone);
      Put (0, 1, Black_Stone);
      Put (2, 1, Black_Stone);
      Put (3, 0, Black_Stone);
      Check (Try (1, 0) = Ok and then Last_Captured = 2 and then P.Ko = No_Point,
             S & "capture: two groups at once, never ko");

      --  suicide
      Clear (P, Sz);
      Put (1, 0, Black_Stone);
      Put (0, 1, Black_Stone);
      Set_To_Move (P, White);
      declare
         Before : constant Position := P;
      begin
         Check (Try (0, 0) = Suicide and then P = Before,
                S & "suicide: refused, position unchanged");
      end;
      Clear (P, Sz);
      Put (0, 0, White_Stone);
      Put (2, 0, Black_Stone);
      Put (1, 1, Black_Stone);
      Put (0, 1, Black_Stone);
      Set_To_Move (P, White);
      Check (Try (1, 0) = Suicide, S & "suicide: two-stone suicide refused");
      Clear (P, Sz);
      Put (1, 0, Black_Stone);
      Put (0, 1, Black_Stone);
      Put (2, 0, White_Stone);
      Put (1, 1, White_Stone);
      Put (0, 2, White_Stone);
      Set_To_Move (P, White);
      Check (Try (0, 0) = Ok and then Last_Captured = 2,
             S & "suicide: a no-liberty point that captures is legal");
      Check (Try (0, 0) = Occupied, S & "occupied point refused");

      --  ko (board rules: simple ko)
      Clear (P, Sz);
      Put (3, 4, Black_Stone);
      Put (4, 5, Black_Stone);
      Put (4, 3, Black_Stone);
      Put (5, 5, White_Stone);
      Put (5, 3, White_Stone);
      Put (6, 4, White_Stone);
      Put (4, 4, White_Stone);
      Check (Try (5, 4) = Ok and then P.Ko = Pt (4, 4), S & "ko: taken point barred");
      Check (Try (4, 4) = Ko_Barred, S & "ko: immediate retake refused");
      Check (Try (Far, Far) = Ok and then P.Ko = No_Point, S & "ko: a move elsewhere lifts the bar");
      Check (Try (Far, 0) = Ok and then Try (4, 4) = Ok and then P.Ko = Pt (5, 4),
             S & "ko: retake, now the other side is barred");
      Pass (P);
      Check (P.Ko = No_Point, S & "ko: a pass lifts the bar");

      --  pass
      Clear (P, Sz);
      Pass (P);
      Check (P.Passes = 1 and then P.To_Move = White, S & "pass: count and turn");
      Check (Try (2, 2) = Ok and then P.Passes = 0, S & "pass: a stone resets the count");
   end Rules_At;

   --  Probe and Analyze agree with Play and Liberties on every point of
   --  the positions of a seeded game.
   procedure Probe_At (Size : Board_Dim; Seed : Natural; Agree, Libs_Ok : in out Boolean) is
      V1, V2 : Verdict;
      H      : Unsigned_64;
      N      : Natural;
      Q      : Position;
   begin
      Run_Auto (G, Seed, Size);
      Clear (P, Size);
      for I in 1 .. G.Plies loop
         if I mod 7 = 0 then
            Analyze (P, A);
            for X in 0 .. Last (P) loop
               if Cell_At (P, X) /= Empty then
                  Libs_Ok := Libs_Ok
                    and then A.Libs (A.Group (X)) = Liberties (P, X)
                    and then A.Stones (A.Group (X)) = Group_Size (P, X);
               else
                  Probe (P, A, X, V1, H);
                  Q := P;
                  Play (Q, X, V2, N);
                  Agree := Agree and then V1 = V2
                    and then (V1 /= Ok or else H = Q.Hash);
               end if;
            end loop;
         end if;
         if G.Moves (I).Mv = Pass_Move then
            Pass (P);
         else
            Play (P, G.Moves (I).Mv, V1, N);
         end if;
      end loop;
   end Probe_At;

   --  At a two-pass end, neither side had a move that is legal (rules and
   --  superko) and does not fill its own eye.
   function No_Moves_Left (X : Game_State) return Boolean is
      Q : Position := X.Pos;
      V : Verdict;
      H : Unsigned_64;
   begin
      for C in Color loop
         Q.To_Move := C;
         Analyze (Q, A);
         for Y in 0 .. Last (Q) loop
            if Cell_At (Q, Y) = Empty and then not Is_Own_Eye (Q, Y, C) then
               Probe (Q, A, Y, V, H);
               if V = Ok and then not Seen_Before (X, H) then
                  return False;
               end if;
            end if;
         end loop;
      end loop;
      return True;
   end No_Moves_Left;

   --  Replays SGF moves (";B[xy]" / ";W[]") into X by human moves on a
   --  Size board; Stopped = the first refused ply (0 if none).
   procedure Replay_Sgf (X : in out Game_State; M : String; Size : Board_Dim;
                         Stopped : out Natural; Ans : out Answer) is
      I   : Natural := M'First;
      Ply : Natural := 0;
   begin
      Stopped := 0;
      Ans := Played;
      while I + 3 <= M'Last and then Stopped = 0 loop
         Ply := Ply + 1;
         if M (I + 3) = ']' then
            Human_Pass (X, Ans);
            I := I + 4;
         else
            Human_Play (X, To_Point (Size, Character'Pos (M (I + 3)) - Character'Pos ('a'),
                                     Size - 1 - (Character'Pos (M (I + 4)) - Character'Pos ('a'))), Ans);
            I := I + 6;
         end if;
         if Ans /= Played then
            Stopped := Ply;
         end if;
      end loop;
   end Replay_Sgf;

   function Ms_Since (T0 : Time) return Natural is
     (Natural (Float (Clock - T0) * 1000.0));

   function Result_Text (Score : Integer) return String is
     (if Score = 0 then "0 (jigo)"
      elsif Score > 0 then "B+" & Img (Score / 10) & "." & Img (Score mod 10)
      else "W+" & Img ((-Score) / 10) & "." & Img ((-Score) mod 10));

   --  No board occurs twice in the game (replayed on the side).
   function All_Boards_Distinct (X : Game_State) return Boolean is
      type Hash_List is array (0 .. Max_Plies) of Unsigned_64;
      type Hash_Access is access Hash_List;
      L : constant Hash_Access := new Hash_List;
      K : Natural := 0;
      V : Verdict;
      N : Natural;
   begin
      Clear (P, X.Pos.Size);
      L (0) := P.Hash;
      for I in 1 .. X.Plies loop
         if X.Moves (I).Mv = Pass_Move then
            Pass (P);
         else
            Play (P, X.Moves (I).Mv, V, N);
            K := K + 1;
            L (K) := P.Hash;
            for J in 0 .. K - 1 loop
               if L (J) = L (K) then
                  return False;
               end if;
            end loop;
         end if;
      end loop;
      return P = X.Pos;
   end All_Boards_Distinct;

begin
   Put_Line ("Go smoke (runtime board size: 9, 13, 19)");
   Check (Major = 0 and then Minor = 6, "version 0.6");
   Check (Opponent (Black) = White and then Stone_Of (White) = White_Stone, "Opponent / Stone_Of");
   Check (Max_Points = Identity (361) and then Default_Board_Size = Identity (19),
          "storage for 19x19, default size 19");
   Check (Default_Komi_X10 (9) = 65 and then Default_Komi_X10 (12) = 65
          and then Default_Komi_X10 (13) = 75 and then Default_Komi_X10 (19) = 75,
          "komi 6.5 up to 12, 7.5 from 13");
   for Size in Board_Dim loop
      Geometry (Size);
   end loop;
   Suite ("geometry (sizes 2..19)");

   --  Position, counters and the Zobrist hash
   Clear (P, 9);
   Check (Is_Valid (P) and then P.Size = 9 and then P.Hash = Empty_Board_Hash,
          "Clear: valid empty 9x9");
   Set_Cell (P, 0, Black_Stone);
   Set_Cell (P, 1, White_Stone);
   Check (Count (P, Black) = 1 and then Count (P, White) = 1
          and then P.Hash = (Empty_Board_Hash xor Key (0, Black_Stone) xor Key (1, White_Stone)),
          "Set_Cell keeps counts and the hash");
   Set_Cell (P, 1, Black_Stone);
   Set_Cell (P, 1, Empty);
   Set_Cell (P, 0, Empty);
   Check (P.Hash = Empty_Board_Hash and then Is_Valid (P), "hash returns with the board");
   Check (Key (0, Black_Stone) /= Key (0, White_Stone)
          and then Key (0, Black_Stone) /= Key (1, Black_Stone)
          and then Key (360, White_Stone) /= 0, "keys differ by point and colour");
   P.Hash := P.Hash xor 1;
   Check (not Is_Valid (P), "Is_Valid sees a wrong hash");
   Clear (P, 9);
   P.Cells (100) := Black_Stone;
   P.Black_Count := 1;
   P.Hash := Board_Hash (P);
   Check (not Is_Valid (P), "Is_Valid sees a stone off the live board");
   Clear (P, 19);
   Set_Last_Move (P, 360);
   Check (P.Last_Move = 360 and then Is_Valid (P), "19x19 uses points up to 360");
   Suite ("board");

   Put_Line ("rules suite:");
   for Size of Sizes loop
      Rules_At (Size);
   end loop;
   Suite ("rules/liberties+capture+suicide+ko+pass x3 sizes");

   --  superko: the history of boards
   declare
      Ans : Answer;
   begin
      New_Game (G, 1, 9);
      Check (Seen_Before (G, Empty_Board_Hash) and then G.Seen_Count = 1,
             "superko: the empty board is remembered");
      Human (G, 2, 2, Ans);
      Check (Seen_Before (G, G.Pos.Hash) and then G.Seen_Count = 2,
             "superko: each new board is remembered");
      Check (not Seen_Before (G, G.Pos.Hash xor Key (3, White_Stone))
             and then not Seen_Before (G, 0), "superko: unseen boards are not");
      Human_Pass (G, Ans);
      Check (G.Seen_Count = 2, "superko: a pass adds no board");
      --  The ko shape: simple ko and superko agree on the immediate retake.
      New_Game (G, 1, 9);
      for M of Ko_Seq loop
         Human_Play (G, M, Ans);
      end loop;
      Check (Check_Move (G, To_Point (9, 4, 4)) = Ko_Barred, "superko: ko retake barred");
      Human_Pass (G, Ans);
      Human (G, 8, 8, Ans);
      Human (G, 4, 4, Ans);
      Check (Ans = Played, "superko: a retake that makes a new board is legal");
   end;
   Suite ("rules/superko basics");

   --  Robert's v0.3 game: it never ended. Through the v0.4 core every move
   --  is legal until the first board repeat, which positional superko now
   --  refuses.
   declare
      M       : constant String := Robert_Game.Moves;
      I       : Natural := M'First;
      Ply     : Natural := 0;
      Ans     : Answer := Played;
      Stopped : Natural := 0;
      Stop_Mv : String (1 .. 2) := "  ";
   begin
      New_Game (G, 241619634, 9);
      while I + 4 <= M'Last and then Stopped = 0 loop
         --  ";B[xy]" or ";W[]"
         Ply := Ply + 1;
         if M (I + 3) = ']' then
            Human_Pass (G, Ans);
            I := I + 4;
         else
            Human_Play (G, To_Point (9, Character'Pos (M (I + 3)) - Character'Pos ('a'),
                                     8 - (Character'Pos (M (I + 4)) - Character'Pos ('a'))), Ans);
            Stop_Mv := M (I + 3 .. I + 4);
            I := I + 6;
         end if;
         if Ans /= Played then
            Stopped := Ply;
         end if;
      end loop;
      Put_Line ("  Robert's v0.3 game: superko refuses ply" & Stopped'Image
                & " (" & M (I - 6 + 1) & "[" & Stop_Mv & "]), answer "
                & Answer'Image (Ans));
      Check (Stopped = 102 and then Ans = Superko,
             "Robert's v0.3 game: plies 1-101 legal, ply 102 refused by superko");
      Check (G.Plies = 101, "... the game holds 101 plies");
      Check (G.Last_Answer = Superko, "... and ce_answer says superko (7)");
   end;
   Suite ("rules/robert-v0.3");

   --  Probe and Analyze agree with Play / Liberties
   declare
      Agree, Libs_Ok : Boolean := True;
   begin
      for Size of Sizes loop
         Probe_At (Size, 5, Agree, Libs_Ok);
      end loop;
      Check (Agree, "probe: verdict and resulting hash agree with Play (9, 13, 19)");
      Check (Libs_Ok, "probe: Analyze's liberties and stones agree with the flood fill");
   end;
   Suite ("rules/probe");

   --  game: clocks, clicks, Auto, replay, end of play
   New_Game (G, 42, 9);
   Check (Is_Valid (G) and then not G.Running and then G.Plies = 0
          and then G.Clock (Black) = 600_000 and then G.Seen_Count = 1,
          "game: new game paused, 10:00, empty board remembered");
   declare
      Ans     : Answer;
      Changed : Boolean;
      Done    : Boolean;
      Fresh   : Boolean;
      Steps   : Natural;
   begin
      Tick (G, 1000, Changed);
      Check (not Changed and then G.Clock (Black) = 600_000, "game: paused clocks do not run");
      Human (G, 2, 2, Ans);
      Check (Ans = Played and then G.Running and then G.Plies = 1, "game: a click while paused plays");
      Tick (G, 1500, Changed);
      Check (G.Clock (White) = 598_500 and then G.Clock (Black) = 600_000,
             "game: only the side to move's clock runs");
      Human (G, 2, 2, Ans);
      Check (Ans = Occupied, "game: occupied click refused");
      Human_Pass (G, Ans);
      Check (Ans = Played and then G.Moves (2).Mv = Pass_Move and then G.Moves (2).Ms = 1500,
             "game: pass recorded with its think time");
      Human (G, 3, 3, Ans);
      Nav (G, 0);
      Check (G.View_Ply = 0 and then Count (G.View, Black) = 0, "game: replay to the start");
      Human (G, 4, 4, Ans);
      Check (Ans = Viewing, "game: no clicks while viewing");
      Nav (G, 3);
      Check (G.View = G.Pos, "game: replay to the end");
      Set_Auto (G, White, True);
      Human (G, 4, 4, Ans);
      Check (Ans = Auto_Side and then Resign_Side (G) = 0, "game: no clicks for Auto; human may resign");
      Tick (G, 499, Changed);
      Check (not Changed, "game: Auto waits 500 ms");
      Tick (G, 1, Changed);
      Check (Changed and then G.Plies = 4 and then G.Moves (4).Auto, "game: Auto moves after 500 ms");
      Set_Debug (G, True);
      Set_Auto (G, Black, True);
      Tick (G, 1, Changed);
      Check (Changed and then G.Plies = 5, "game: Debug Auto moves at once");
      Auto_Steps (G, 10, Steps);
      Check (Steps = 10 and then G.Plies = 15, "game: Auto_Steps makes 10 moves");
      Set_Auto (G, Black, False);
      Auto_Steps (G, 10, Steps);
      Check (Steps <= 1 and then not G.Auto (G.Pos.To_Move), "game: Auto_Steps stops at a human turn");
      Set_Auto (G, Black, True);
      Toggle_Run (G);
      Auto_Steps (G, 10, Steps);
      Check (Steps = 0, "game: Auto_Steps does nothing while paused");
      Toggle_Run (G);
      for I in 1 .. 30 loop
         Tick (G, 60_000, Changed);
         exit when G.Status /= Playing;
      end loop;
      Check (G.Status in Black_Flag | White_Flag and then not G.Running, "game: flag fall loses");
      Take_End (G, Fresh);
      Check (Fresh, "game: the end is reported");
      Take_End (G, Fresh);
      Check (not Fresh, "game: ... exactly once");
      New_Game (G, 7, 9);
      Human_Pass (G, Ans);
      Human_Pass (G, Ans);
      Check (G.Status = Two_Passes and then Winner (G) = (if G.Score > 0 then 0 elsif G.Score < 0 then 1 else -1), "game: two passes end play, scored");
      Human_Pass (G, Ans);
      Check (Ans = Game_Over, "game: no moves after the end");
      New_Game (G, 7, 9);
      Human (G, 1, 1, Ans);
      Resign (G, Done);
      Check (Done and then G.Status = White_Resigns and then Winner (G) = 0, "game: resign");
   end;
   Suite ("rules/game");

   --  sizes at run time
   for Size of Sizes loop
      declare
         Ans : Answer;
      begin
         New_Game (G, 3, Size);
         Check (G.Pos.Size = Size and then Last (G.Pos) = Size * Size - 1, Img (Size) & ": new game size");
         Human_Play (G, To_Point (Size, Size - 1, Size - 1), Ans);
         Check (Ans = Played and then Cell_At (G.Pos, Size * Size - 1) = Black_Stone,
                Img (Size) & ": the far corner is playable");
      end;
   end loop;
   Suite ("rules/size");

   --  Auto games: 24 per size, all end by two passes (no cap), no board
   --  repeats, and at the end neither side had a non-eye legal move.
   for Size of Sizes loop
      declare
         Games    : constant := 24;
         Two_Pass : Natural := 0;
         Valid    : Boolean := True;
         Distinct : Boolean := True;
         Rule     : Boolean := True;
         Shortest : Natural := Natural'Last;
         Longest  : Natural := 0;
         Total    : Natural := 0;
      begin
         for Seed in 1 .. Games loop
            Run_Auto (G, Seed, Size);
            if G.Status = Two_Passes then
               Two_Pass := Two_Pass + 1;
            end if;
            Valid := Valid and then Is_Valid (G);
            Distinct := Distinct and then All_Boards_Distinct (G);
            Rule := Rule and then No_Moves_Left (G);
            Shortest := Natural'Min (Shortest, G.Plies);
            Longest := Natural'Max (Longest, G.Plies);
            Total := Total + G.Plies;
         end loop;
         Put_Line ("  auto " & Img (Size) & "x" & Img (Size) & ":" & Games'Image
                   & " games, plies min" & Shortest'Image & " avg"
                   & Natural'Image (Total / Games) & " max" & Longest'Image
                   & ", two-pass ends" & Two_Pass'Image);
         Check (Two_Pass = Games, Img (Size) & ": every Auto game ends by two passes (no cap)");
         Check (Longest < Max_Plies, Img (Size) & ": far below the safety cap");
         Check (Valid, Img (Size) & ": positions valid");
         Check (Distinct, Img (Size) & ": no board repeats in any game (superko)");
         Check (Rule, Img (Size) & ": Auto passed only when every legal move filled its own eye");
      end;
   end loop;
   Run_Auto (G, 1234, 19);
   Run_Auto (G2, 1234, 19);
   Check (G.Plies = G2.Plies
          and then (for all I in 1 .. G.Plies => G.Moves (I).Mv = G2.Moves (I).Mv),
          "auto: the same seed replays the same 19x19 game");
   Run_Auto (G2, 1235, 19);
   Check (G.Plies /= G2.Plies
          or else (for some I in 1 .. G.Plies => G.Moves (I).Mv /= G2.Moves (I).Mv),
          "auto: another seed plays another game");
   declare
      Saved : constant Position := G.Pos;
   begin
      Nav_To (G, G.Plies / 2);
      Check (G.View_Ply = G.Plies / 2 and then Is_Valid (G.View), "auto: replay to the middle");
      Nav (G, 3);
      Check (G.View = Saved, "auto: replay to the end rebuilds the position");
   end;
   Suite ("rules/auto");

   --  the integer host ABI
   Go.API.Ce_Init;
   Check (Go.API.Ce_Version = 6, "ce_version = 6 (0.6)");
   Check (Go.API.Ce_Board_Size = 19 and then Go.API.Ce_Komi_X10 = 75
          and then Go.API.Ce_Star_Count = 9, "ce_init: 19x19, komi 7.5, 9 stars");
   Check (Go.API.Ce_Set_Size (13) = 1 and then Go.API.Ce_Board_Size = 13
          and then Go.API.Ce_Komi_X10 = 75 and then Go.API.Ce_Star_Count = 9,
          "ce_set_size 13");
   Check (Go.API.Ce_Set_Size (1) = 0 and then Go.API.Ce_Set_Size (20) = 0
          and then Go.API.Ce_Board_Size = 13, "ce_set_size rejects 1 and 20");
   Check (Go.API.Ce_Set_Size (9) = 1 and then Go.API.Ce_Komi_X10 = 65
          and then Go.API.Ce_Star_Count = 5, "ce_set_size 9: komi 6.5, 5 stars");
   Go.API.Ce_New_Game (12345);
   Check (Go.API.Ce_Board_Size = 9 and then Go.API.Ce_Seed = 12345, "ce_new_game keeps the size");
   Check (Go.API.Ce_Stone_At (80) = 0 and then Go.API.Ce_Stone_At (81) = -1
          and then Go.API.Ce_Stone_At (-1) = -1, "ce_stone_at follows the live size");
   Check (Go.API.Ce_Star_Point (0) = -1 and then Go.API.Ce_Star_Point (6) = -1
          and then Go.API.Ce_Star_Point (5) = 40, "ce_star_point");
   Check (Go.API.Ce_Clock (0) = 600_000 and then Go.API.Ce_Clock (2) = -1, "ce_clock");
   declare
      H0 : constant Integer := Go.API.Ce_Hash_Lo;
      H1 : constant Integer := Go.API.Ce_Hash_Hi;
      Ok : Boolean := True;
   begin
      for M of Api_Seq loop
         Ok := Ok and then Go.API.Ce_Play (M) = 1;
      end loop;
      Check (Ok and then Go.API.Ce_Plies = 6, "ce_play: six stones");
      Check (Go.API.Ce_Liberties (40) = 1 and then Go.API.Ce_Play (41) = 1
             and then Go.API.Ce_Stone_At (40) = 0 and then Go.API.Ce_Captures (0) = 1,
             "ce_play: capture");
      Check (Go.API.Ce_Play (41) = 0 and then Go.API.Ce_Answer = 1, "ce_answer 1: occupied");
      Check (Go.API.Ce_Play (81) = 0 and then Go.API.Ce_Is_Legal (81) = 0, "points off the 9x9 board refused");
      Check (Go.API.Ce_Hash_Lo /= H0 or else Go.API.Ce_Hash_Hi /= H1, "ce_hash changes with the board");
      Go.API.Ce_Nav (0);
      Check (Go.API.Ce_Hash_Lo = H0 and then Go.API.Ce_Hash_Hi = H1, "ce_hash of the viewed (empty) board");
      Go.API.Ce_Nav (3);
      Check (Go.API.Ce_Pass = 1 and then Go.API.Ce_Pass = 1 and then Go.API.Ce_Status = 1
             and then Go.API.Ce_Take_End = 1 and then Go.API.Ce_Take_End = 0, "two passes end play");
   end;
   Go.API.Ce_New_Game (99);
   Go.API.Ce_Set_Auto (0, 1);
   Go.API.Ce_Set_Auto (1, 1);
   Go.API.Ce_Set_Debug (1);
   Check (Go.API.Ce_Auto_Steps (5) = 0, "ce_auto_steps: nothing while paused");
   Go.API.Ce_Toggle_Run;
   Check (Go.API.Ce_Auto_Steps (5) = 5 and then Go.API.Ce_Plies = 5, "ce_auto_steps 5");
   Check (Go.API.Ce_Auto_Steps (100_000) > 0 and then Go.API.Ce_Status = 1, "ce_auto_steps plays the game out");
   Check (Go.API.Ce_Max_Plies = Max_Plies, "ce_max_plies");
   Go.API.Ce_Init;
   Check (Go.API.Ce_Seed = 0 and then Go.API.Ce_Board_Size = 19, "ce_init resets to 19x19");
   Suite ("api");


   --  ------------------------------------------------------------------
   --  v0.5: area scoring (item 7)
   --  ------------------------------------------------------------------
   Sz := 9;
   declare
      Ar : Go.Score.Area_Pair;
      FB : Go.Search.Fast_Board;
   begin
      Clear (P, 9);
      Ar := Go.Score.Area (P);
      Check (Ar (Black) = 0 and then Ar (White) = 0
             and then Go.Score.Score_X10 (P, 65) = -65,
             "score: empty 9x9 is W+6.5 (komi only)");
      --  Even control: Black wall on C, White wall on G, E column dame.
      for R in 0 .. 8 loop
         Put (3, R, Black_Stone);
         Put (5, R, White_Stone);
      end loop;
      Ar := Go.Score.Area (P);
      Check (Ar (Black) = 36 and then Ar (White) = 36, "score: even split 36-36, the middle column is dame");
      Check (Go.Score.Score_X10 (P, 0) = 0 and then Go.Score.Score_X10 (P, 65) = -65
             and then Go.Score.Score_X10 (P, 75) = -75,
             "score: even board: komi 0 is jigo, 6.5 / 7.5 go to White");
      for R in 0 .. 8 loop
         Put (4, R, Black_Stone);
      end loop;
      Check (Go.Score.Score_X10 (P, 65) = 25, "score: Black 45 - White 36 - 6.5 = B+2.5");
      --  Seki: inner White B1-B2 and inner Black D1-D2 share C1 and C2 (no
      --  eyes); outer Black A1-A3, B3, outer White E1-E3, D3.
      Clear (P, 9);
      Put (1, 0, White_Stone); Put (1, 1, White_Stone);
      Put (3, 0, Black_Stone); Put (3, 1, Black_Stone);
      Put (0, 0, Black_Stone); Put (0, 1, Black_Stone); Put (0, 2, Black_Stone); Put (1, 2, Black_Stone);
      Put (4, 0, White_Stone); Put (4, 1, White_Stone); Put (4, 2, White_Stone); Put (3, 2, White_Stone);
      Check (Liberties (P, Pt (1, 0)) = 2 and then Liberties (P, Pt (3, 0)) = 2,
             "seki: both inner groups have the two shared liberties only");
      Ar := Go.Score.Area (P);
      Check (Ar (Black) = 6 and then Ar (White) = 6, "seki: the shared liberties count for nobody (6-6)");
      Check (Go.Score.Score_X10 (P, 0) = 0, "seki: komi 0 gives jigo");
      Go.Search.Load (FB, P);
      Check (Go.Search.Fast_Score (FB, 0) = 0, "seki: the playout score agrees");
      --  A played-out game: two passes give a real result.
      New_Game (G, 5, 9);
      Human (G, 4, 4, Ans_V);
      Human_Pass (G, Ans_V);
      Human_Pass (G, Ans_V);
      Check (G.Status = Two_Passes and then G.Score = 745 and then Winner (G) = 0,
             "score: one black stone, two passes: B+74.5, Black wins");
      Put_Line ("  two passes after one stone: " & Result_Text (G.Score));
   end;
   Suite ("rules/score");

   --  Robert's v0.4 game: 542 plies, two passes, "?" in v0.4. Scored now.
   declare
      Stopped : Natural;
      Ans     : Answer;
      Ar      : Go.Score.Area_Pair;
   begin
      New_Game (G, 1903820231, 19);
      Replay_Sgf (G, Robert_Game_V4.Moves, 19, Stopped, Ans);
      Ar := Go.Score.Area (G.Pos);
      Put_Line ("  Robert's v0.4 game: " & Img (G.Plies) & " plies, area B" & Img (Ar (Black))
                & " W" & Img (Ar (White)) & ", komi 7.5: " & Result_Text (G.Score));
      Check (Stopped = 0 and then G.Plies = 542 and then G.Status = Two_Passes,
             "Robert's v0.4 game: all 542 plies replay, two passes");
      Check (Winner (G) /= -1 and then G.Score = (Ar (Black) - Ar (White)) * 10 - 75,
             "Robert's v0.4 game: scored (area + komi 7.5), a winner");
      Check (G.Score = Robert_V4_Score, "Robert's v0.4 game: " & Result_Text (Robert_V4_Score));
   end;
   Suite ("rules/robert-v0.4");

   --  ------------------------------------------------------------------
   --  v0.5: MCTS / UCT (item 8)
   --  ------------------------------------------------------------------
   declare
      Sum, Prev_V : Natural;
      Sorted      : Boolean := True;
      Best1       : Integer;
      Ok          : Boolean;
      Changed     : Boolean;
      Ans         : Answer;
      Stopped     : Natural;
      F4          : constant Point := To_Point (9, 5, 3);
      Has_F4      : Boolean := False;
      FB          : Go.Search.Fast_Board;
      T0          : Time;
      Total_Plies : Natural := 0;
   begin
      New_Game (G, 11, 9);
      Go.Search.Begin_Search (Tr, G, 1);
      Check (Go.Search.Root_Children (Tr) = 81 and then not Tr.Pass_Now, "search: 81 root moves on an empty 9x9");
      Go.Search.Run (Tr, 400);
      Sum := 0;
      for C in 2 .. 82 loop
         Sum := Sum + Tr.Nodes (C).Visits;
      end loop;
      Check (Tr.Playouts = 400 and then Tr.Nodes (1).Visits = 400 and then Sum = 400,
             "search: 400 playouts, root and children visits add up");
      Best1 := Go.Search.Best_Move (Tr);
      Check (Best1 in 0 .. 80 and then Go.Search.Best_Win (Tr) in 0 .. 1000
             and then Go.Search.Nodes_Used (Tr) > 82,
             "search: a best move, a win rate in 0.1 %, the tree grew");
      Check (Go.Search.Cand_Count (Tr) = 5, "search: five candidates");
      Prev_V := Natural'Last;
      for I in 1 .. 5 loop
         Sorted := Sorted and then Tr.Nodes (Go.Search.Cand_Node (Tr, I)).Visits <= Prev_V;
         Prev_V := Tr.Nodes (Go.Search.Cand_Node (Tr, I)).Visits;
      end loop;
      Check (Sorted and then Tr.Nodes (Go.Search.Cand_Node (Tr, 1)).Mv = Best1,
             "search: candidates by visits, the first is the move");
      Go.Search.Begin_Search (Tr, G, 1);
      Go.Search.Run (Tr, 400);
      Check (Go.Search.Best_Move (Tr) = Best1, "search: same seed, same move");
      --  Superko at the root: Robert's v0.3 game at ply 101, where F4
      --  would repeat a board.
      New_Game (G, 241619634, 9);
      Replay_Sgf (G, Robert_Game.Moves, 9, Stopped, Ans);
      Check (Stopped = 102 and then Check_Move (G, F4) = Superko, "search: the v0.3 position at ply 101 (F4 is superko)");
      Go.Search.Begin_Search (Tr, G, 3);
      for C in 2 .. 1 + Go.Search.Root_Children (Tr) loop
         Has_F4 := Has_F4 or else Tr.Nodes (C).Mv = F4;
      end loop;
      Go.Search.Run (Tr, 200);
      Check (not Has_F4 and then Go.Search.Best_Move (Tr) /= F4, "search: the superko point is no root move");
      --  Root rule: after B E5 and a white pass, Black's board wins as it
      --  stands, so the search passes (ending the game).
      New_Game (G, 5, 9);
      Human (G, 4, 4, Ans_V);
      Human_Pass (G, Ans_V);
      Go.Search.Begin_Search (Tr, G, 1);
      Check (Tr.Pass_Now and then Go.Search.Best_Move (Tr) = Pass_Move
             and then Go.Search.Root_Children (Tr) = 0,
             "search: answers a pass with a pass when the board already wins");
      New_Game (G, 5, 9);
      Human (G, 4, 4, Ans_V);
      Go.Search.Begin_Search (Tr, G, 1);
      Check (not Tr.Pass_Now and then Go.Search.Root_Children (Tr) = 80, "search: no pass without the opponent's pass");
      --  Terminal scoring in the tree: a 3x3 board is searched to its end.
      New_Game (G, 5, 3);
      Go.Search.Begin_Search (Tr, G, 9);
      Go.Search.Run (Tr, 3000);
      Check (Tr.Playouts = 3000 and then Go.Search.Best_Win (Tr) in 0 .. 1000
             and then Go.Search.Best_Move (Tr) = To_Point (3, 1, 1),
             "search: 3x3, 3000 playouts, plays the centre");
      --  Playouts end (two passes or the cap) at every size.
      Ok := True;
      for S of Sizes loop
         Clear (P, S);
         Go.Search.Load (FB, P);
         Go.Search.Reset (Tr.S, S);
         Go.Search.Playout (Tr.S, FB);
         Ok := Ok and then FB.Passes >= 2;
      end loop;
      Check (Ok, "search: playouts from empty 9x9, 13x13, 19x19 end by two passes");
      --  Playout speed (native, contracts on)
      for S of Sizes loop
         Clear (P, S);
         Go.Search.Reset (Tr.S, 7);
         T0 := Clock;
         for K in 1 .. 200 loop
            Go.Search.Load (FB, P);
            Go.Search.Playout (Tr.S, FB);
         end loop;
         Put_Line ("  playouts" & S'Image & "x" & Img (S) & ": 200 in" & Ms_Since (T0)'Image & " ms");
      end loop;
      --  The external engine in Go.Game.
      New_Game (G, 21, 9);
      Set_Auto (G, Black, True);
      Set_Auto (G, White, True);
      Set_External (G, True);
      Check (not Think_Pending (G), "engine: nothing to think while paused");
      Toggle_Run (G);
      Check (Think_Pending (G) and then Think_Playouts (G) = Default_Playouts, "engine: thinks for the Auto side to move");
      Tick (G, 2000, Changed);
      Check (G.Plies = 0 and then G.Clock (Black) = Default_Time_Ms - 2000,
             "engine: Tick runs the clock and does not move for it");
      Check (Think_Budget_Ms (G) = 29_900, "engine: budget 5 % of the clock (29.9 s of 598 s)");
      Go.Search.Begin_Search (Tr, G, 4);
      Go.Search.Run (Tr, 100);
      Engine_Play (G, Go.Search.Best_Move (Tr), Tr.Playouts, Go.Search.Best_Win (Tr),
                   Go.Search.Root_Children (Tr), Ok);
      Check (Ok and then G.Plies = 1 and then G.Moves (1).Visits = 100 and then G.Moves (1).Auto
             and then G.Moves (1).Choices = 81 and then G.Moves (1).Ms = 2000
             and then G.Moves (1).Win = Go.Search.Best_Win (Tr),
             "engine: Engine_Play records the move, playouts, win rate, think ms");
      Engine_Play (G, G.Moves (1).Mv, 1, 500, 1, Ok);
      Check (not Ok and then G.Plies = 1, "engine: an occupied point is refused");
      Engine_Play (G, Pass_Move, 1, 500, 1, Ok);
      Check (Ok and then G.Plies = 2 and then G.Moves (2).Mv = Pass_Move, "engine: a pass is accepted");
      Set_Auto (G, Black, False);
      Engine_Play (G, 0, 1, 500, 1, Ok);
      Check (not Ok, "engine: no engine move for a human side");
      G.Clock (Black) := 12_000;
      Check (Think_Budget_Ms (G) = 600, "engine: 12 s left: 600 ms");
      G.Clock (Black) := 10_300;
      Check (Think_Budget_Ms (G) = 300, "engine: 10.3 s left: only down to the 10 s reserve");
      G.Clock (Black) := 8_000;
      Check (Think_Budget_Ms (G) = 50, "engine: inside the reserve: 50 ms floor");
      Set_Debug (G, True);
      Check (Think_Budget_Ms (G) = 0 and then Think_Playouts (G) = Debug_Playouts,
             "engine: Debug: no time limit, playouts capped at" & Debug_Playouts'Image);
      Set_Playouts (G, 5);
      Check (Think_Playouts (G) = 5, "engine: Debug never raises a smaller setting");
      Set_Debug (G, False);
      Check (Think_Playouts (G) = 5 and then G.Playouts = 5, "engine: the playouts setting");
      Set_Fast (G, True);
      Check (Think_Playouts (G) = 5, "engine: Fast never raises a smaller setting");
      Set_Playouts (G, 1000);
      Check (Think_Playouts (G) = Fast_Playouts and then Think_Budget_Ms (G) = 0,
             "engine: Fast: 250 playouts, no clock cap");
      Set_Debug (G, True);
      Check (Think_Playouts (G) = Debug_Playouts,
             "engine: Debug wins over Fast (still 8 playouts)");
      Set_Fit_Greedy (G, True);
      Check (Think_Playouts (G) = 0 and then Think_Budget_Ms (G) = 0,
             "engine: Fit greedy: 0 playouts, no clock cap");
      Set_Fit_Greedy (G, False);
      Set_Debug (G, False);
      Set_Fast (G, False);

      --  MCTS against random: 20 seeded 9x9 games, alternating colours.
      declare
         Games    : constant := 20;
         Playouts : constant := 300;
         Wins     : Natural := 0;
         Done     : Natural;
         Mcts     : Color;
         Score_Sum : Integer := 0;
      begin
         T0 := Clock;
         for N in 1 .. Games loop
            Mcts := (if N mod 2 = 1 then Black else White);
            New_Game (G, 1000 + N, 9);
            Set_Auto (G, Black, True);
            Set_Auto (G, White, True);
            Set_External (G, True);
            Set_Debug (G, True);
            Toggle_Run (G);
            while G.Status = Playing loop
               if G.Pos.To_Move = Mcts then
                  Go.Search.Begin_Search (Tr, G, 7919 * N + G.Plies);
                  Go.Search.Run (Tr, Playouts);
                  Engine_Play (G, Go.Search.Best_Move (Tr), Tr.Playouts,
                               Go.Search.Best_Win (Tr), Go.Search.Root_Children (Tr), Ok);
                  exit when not Ok;
               else
                  Auto_Steps (G, 1, Done);
                  exit when Done = 0;
               end if;
            end loop;
            Total_Plies := Total_Plies + G.Plies;
            if Winner (G) = Color'Pos (Mcts) then
               Wins := Wins + 1;
            end if;
            Score_Sum := Score_Sum + (if Mcts = Black then G.Score else -G.Score);
            Check (G.Status = Two_Passes, "mcts vs random: game" & N'Image & " ends by two passes");
         end loop;
         Put_Line ("  mcts (" & Img (Playouts) & " playouts) vs random, 9x9:" & Wins'Image & " of"
                   & Natural'Image (Games) & " won, MCTS ahead by " & Img (Score_Sum / Games / 10) & "." & Img (abs (Score_Sum / Games) mod 10)
                   & " points on average, avg" & Natural'Image (Total_Plies / Games) & " plies,"
                   & Ms_Since (T0)'Image & " ms");
         Check (Wins >= 18, "mcts vs random: MCTS wins at least 18 of 20");
      end;
   end;
   Suite ("search");

   --  v0.5 API
   declare
      Ch, R, Best, Win : Integer;
   begin
      Go.API.Ce_Init;
      Check (Go.API.Ce_Set_Size (9) = 1 and then Go.API.Ce_Komi_X10 = 65, "ce: 9x9, komi 6.5");
      Go.API.Ce_New_Game (77);
      Go.API.Ce_Set_Auto (0, 1);
      Go.API.Ce_Set_Auto (1, 1);
      Go.API.Ce_Set_External (1);
      Go.API.Ce_Set_Playouts (50);
      Check (Go.API.Ce_Think_Pending = 0, "ce_think_pending 0 while paused");
      Go.API.Ce_Toggle_Run;
      Check (Go.API.Ce_Think_Pending = 1 and then Go.API.Ce_Think_Playouts = 50
             and then Go.API.Ce_Playouts = 50 and then Go.API.Ce_Think_Budget_Ms = 30_000,
             "ce_think_pending / playouts / budget");
      Check (Go.API.Ce_Tick (500) = 0 and then Go.API.Ce_Plies = 0, "ce_tick: no random move with the external engine");
      Ch := Go.API.Ce_Search_Begin (5);
      R := Go.API.Ce_Search_Run (50);
      Best := Go.API.Ce_Search_Best;
      Win := Go.API.Ce_Search_Win;
      Check (Ch = 81 and then R = 50 and then Go.API.Ce_Search_Cands = 5
             and then Go.API.Ce_Search_Cand_Move (1) = Best
             and then Go.API.Ce_Search_Cand_Visits (1) >= Go.API.Ce_Search_Cand_Visits (2)
             and then Go.API.Ce_Search_Cand_Win (1) = Win
             and then Go.API.Ce_Search_Cand_Move (6) = -2
             and then Win in 0 .. 1000 and then Go.API.Ce_Search_Nodes > 81,
             "ce_search_begin / run / best / win / cands");
      Check (Go.API.Ce_Engine_Play (Best, R, Win, Ch) = 1 and then Go.API.Ce_Plies = 1
             and then Go.API.Ce_Ply_Visits (1) = 50 and then Go.API.Ce_Ply_Win (1) = Win
             and then Go.API.Ce_Ply_Visits (2) = -1 and then Go.API.Ce_Ply_Choices (1) = 81,
             "ce_engine_play and ce_ply_visits / win");
      Check (Go.API.Ce_Engine_Play (-5, 0, 0, 0) = 0, "ce_engine_play refuses a bad point");
      Check (Go.API.Ce_Area (0) = 81 and then Go.API.Ce_Area (1) = 0 and then Go.API.Ce_Area (2) = -1
             and then Go.API.Ce_Score_X10 = 745,
             "ce_area / ce_score_x10 (one black stone: B+74.5 as it stands)");
      Go.API.Ce_Init;
   end;
   Suite ("api v0.5");

   --  ------------------------------------------------------------------
   --  v0.6: one fixture per fitness term, plus Fast / Fit-greedy ABI
   --  ------------------------------------------------------------------
   declare
      FB    : Go.Search.Fast_Board;
      Terms : Term_Values;
      Fit   : Integer;
      W0    : Weight_Set;
      Yes   : Boolean;
      Mv    : Integer;
      Col, Row, Ln : Natural;

      procedure Only (Id : Term_Id) is
         W : Weight_Set := [others => 0];
      begin
         W (Id) := Default_Weights (Id);
         Set_Weights (W);
      end Only;

      procedure Board is
      begin
         Go.Search.Load (FB, P);
         Go.Search.Reset (Tr.S, 1);
      end Board;

      procedure Score (Col, Row : Coord) is
      begin
         Score_Terms (Tr.S, FB, To_Point (9, Col, Row), Terms, Fit);
      end Score;
   begin
      Sz := 9;
      Reset_Weights;
      W0 := [others => 0];

      --  T1 Capture: White D5 in atari, Black takes at D6.
      Clear (P, 9);
      Put (4, 4, White_Stone);
      Put (3, 4, Black_Stone);
      Put (5, 4, Black_Stone);
      Put (4, 3, Black_Stone);
      Board;
      Only (Capture);
      Score (4, 5);
      Check (Terms (Capture) = 8 and then Fit = 8, "fit/T1 capture: +8 x 1");

      --  T2 Escape: Black D5 in atari, plays D6.
      Clear (P, 9);
      Put (4, 4, Black_Stone);
      Put (3, 4, White_Stone);
      Put (5, 4, White_Stone);
      Put (4, 3, White_Stone);
      Board;
      Only (Escape);
      Score (4, 5);
      Check (Terms (Escape) = 8 and then Fit = 8, "fit/T2 escape: +8 x 1");

      --  T3 Self-atari: a 5-stone Black group with 2 liberties, plays
      --  the inside one; the remaining liberty is (4, 6). Size after = 6.
      Clear (P, 9);
      Put (3, 5, Black_Stone);
      Put (4, 5, Black_Stone);
      Put (5, 5, Black_Stone);
      Put (3, 4, Black_Stone);
      Put (5, 4, Black_Stone);
      Put (2, 5, White_Stone);
      Put (6, 5, White_Stone);
      Put (2, 4, White_Stone);
      Put (6, 4, White_Stone);
      Put (3, 6, White_Stone);
      Put (5, 6, White_Stone);
      Put (2, 3, White_Stone);
      Put (3, 3, White_Stone);
      Put (4, 3, White_Stone);
      Put (5, 3, White_Stone);
      Put (6, 3, White_Stone);
      Board;
      Only (Self_Atari);
      Score (4, 4);
      Check (Terms (Self_Atari) = -72 and then Fit = -72,
             "fit/T3 self-atari: -12 x 6");
      Is_Self_Atari (Tr.S, FB, To_Point (9, 4, 4), Yes);
      Check (Yes, "fit/T3 Is_Self_Atari");

      --  T4 Eye-fill: all four orthogonal neighbours are Black.
      Clear (P, 9);
      Put (3, 4, Black_Stone);
      Put (5, 4, Black_Stone);
      Put (4, 3, Black_Stone);
      Put (4, 5, Black_Stone);
      Board;
      Only (Eye_Fill);
      Score (4, 4);
      Check (Terms (Eye_Fill) = -30 and then Fit = -30, "fit/T4 eye-fill: -30");

      --  T5 Liberties after: centre 4, corner 2.
      Clear (P, 9);
      Board;
      Only (Libs_After);
      Score (4, 4);
      Check (Terms (Libs_After) = 8 and then Fit = 8, "fit/T5 libs-after centre: +2 x 4");
      Score (0, 0);
      Check (Terms (Libs_After) = 4 and then Fit = 4, "fit/T5 libs-after corner: +2 x 2");

      --  T6 Opening line (empty 9x9 is inside the window).
      Only (Line);
      Score (0, 0);
      Check (Terms (Line) = -40, "fit/T6 1st line: -40");
      Score (1, 1);
      Check (Terms (Line) = -16, "fit/T6 2nd line: -16");
      Score (2, 2);
      Check (Terms (Line) = 12, "fit/T6 3rd line: +12");
      Score (3, 3);
      Check (Terms (Line) = 16, "fit/T6 4th line: +16");
      Score (4, 4);
      Check (Terms (Line) = 8, "fit/T6 5th line: +8");
      Set_Weights (W0);
      Score (0, 0);
      Check (Terms (Line) = 0 and then Fit = 0, "fit/T6 off when Line weight is 0");

      --  T7 Connect: two Black groups meet at D5.
      Clear (P, 9);
      Put (3, 4, Black_Stone);
      Put (5, 4, Black_Stone);
      Board;
      Only (Connect);
      Score (4, 4);
      Check (Terms (Connect) = 4 and then Fit = 4, "fit/T7 connect: +4 x 1");

      --  T8 Cut: two White groups share the liberty D5.
      Clear (P, 9);
      Put (3, 4, White_Stone);
      Put (5, 4, White_Stone);
      Board;
      Only (Cut);
      Score (4, 4);
      Check (Terms (Cut) = 5 and then Fit = 5, "fit/T8 cut: +5");

      --  T9 Last move: Manhattan 1 / 3 / 8.
      Clear (P, 9);
      Set_Last_Move (P, To_Point (9, 4, 4));
      Board;
      Only (Last);
      Score (4, 5);
      Check (Terms (Last) = 4 and then Fit = 4, "fit/T9 last, d=1: +4");
      Score (4, 7);
      Check (Terms (Last) = 2 and then Fit = 2, "fit/T9 last, d=3: +2");
      Score (0, 0);
      Check (Terms (Last) = 0 and then Fit = 0, "fit/T9 last, d=8: 0");

      Reset_Weights;
      New_Game (G, 1, 9);
      Go.Search.Begin_Search (Tr, G, 1);
      Check (Tr.Expand_At = 1, "search: Expand_At is 1");
      Mv := Go.Search.Best_Fit_Move (Tr);
      Check (Mv in 0 .. 80, "search: Best_Fit_Move is a point");
      Col := Col_Of (9, Mv);
      Row := Row_Of (9, Mv);
      Ln := 1 + Natural'Min (Natural'Min (Col, 8 - Col), Natural'Min (Row, 8 - Row));
      Check (Ln = 4, "search: Best_Fit on empty 9x9 is a 4th-line point");
   end;
   Suite ("fitness");

   declare
      Ch, Best, Fit0 : Integer;
   begin
      Go.API.Ce_Init;
      Check (Go.API.Ce_Set_Size (9) = 1, "ce: 9x9 (v0.6)");
      Go.API.Ce_New_Game (3);
      Go.API.Ce_Set_Fast (1);
      Check (Go.API.Ce_Fast = 1 and then Go.API.Ce_Think_Playouts = 250
             and then Go.API.Ce_Think_Budget_Ms = 0,
             "ce_set_fast: 250 playouts, no clock");
      Go.API.Ce_Set_Debug (1);
      Check (Go.API.Ce_Think_Playouts = 8, "ce: Debug wins over Fast");
      Go.API.Ce_Set_Fit_Greedy (1);
      Check (Go.API.Ce_Fit_Greedy = 1 and then Go.API.Ce_Think_Playouts = 0
             and then Go.API.Ce_Think_Budget_Ms = 0,
             "ce_set_fit_greedy: 0 playouts");
      Go.API.Ce_Set_Fit_Greedy (0);
      Go.API.Ce_Set_Debug (0);
      Go.API.Ce_Set_Fast (0);
      Check (Go.API.Ce_Fast = 0 and then Go.API.Ce_Fit_Greedy = 0
             and then Go.API.Ce_Think_Playouts = 1000,
             "ce: flags off restore the Think setting");
      Ch := Go.API.Ce_Search_Begin (5);
      Best := Go.API.Ce_Best_Fit;
      Fit0 := Go.API.Ce_Fit_Of (Best);
      Check (Ch = 81 and then Best in 0 .. 80
             and then Go.API.Ce_Search_Cand_Fit (1) /= 0
             and then Fit0 = Go.API.Ce_Fit_Of (Best)
             and then Fit0 /= 0,
             "ce_best_fit / ce_fit_of / ce_search_cand_fit");
      Go.API.Ce_Init;
   end;
   Suite ("api v0.6");
   Ada.Text_IO.New_Line;
   if Failures = 0 then
      Put_Line ("smoke:" & Checks'Image & " ok");
   else
      Put_Line ("smoke:" & Failures'Image & " of" & Checks'Image & " FAILED");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Smoke;
