with Go.Rules;
with Go.Score;

package body Go.Search is

   use Go.Rules;

   ------------------------------------------------------------------
   --  Playout board
   ------------------------------------------------------------------

   procedure Load (B : out Fast_Board; P : Position) is
   begin
      B.Size := P.Size;
      B.To_Move := P.To_Move;
      B.Ko := P.Ko;
      B.Passes := P.Passes;
      B.N_Empty := 0;
      for Pt in Point loop
         B.Cells (Pt) := Empty;
         B.Where (Pt) := 0;
      end loop;
      B.Empties := [others => 0];
      for Pt in 0 .. Last (P) loop
         B.Cells (Pt) := Cell_At (P, Pt);
         if B.Cells (Pt) = Empty then
            B.N_Empty := B.N_Empty + 1;
            B.Empties (B.N_Empty) := Pt;
            B.Where (Pt) := B.N_Empty;
         end if;
      end loop;
   end Load;

   procedure Remove_Empty (B : in out Fast_Board; Pt : Point) is
      I    : constant Natural := B.Where (Pt);
      Tail : constant Point := B.Empties (B.N_Empty);
   begin
      B.Empties (I) := Tail;
      B.Where (Tail) := I;
      B.Where (Pt) := 0;
      B.N_Empty := B.N_Empty - 1;
   end Remove_Empty;

   procedure Add_Empty (B : in out Fast_Board; Pt : Point) is
   begin
      B.N_Empty := B.N_Empty + 1;
      B.Empties (B.N_Empty) := Pt;
      B.Where (Pt) := B.N_Empty;
   end Add_Empty;

   procedure Reset (S : out Scratch; Seed : Natural) is
   begin
      S.Rng := Go.Random.Seeded (Seed);
      S.Mark := [others => 0];
      S.Lib_Mark := [others => 0];
      S.Stamp := 0;
      S.Stack := [others => 0];
   end Reset;

   procedure Next_Stamp (S : in out Scratch) is
   begin
      if S.Stamp = Unsigned_32'Last then
         S.Mark := [others => 0];
         S.Lib_Mark := [others => 0];
         S.Stamp := 0;
      end if;
      S.Stamp := S.Stamp + 1;
   end Next_Stamp;

   --  Liberties of the group through Pt (a stone), counting stops at Limit.
   procedure Count_Libs (S     : in out Scratch;
                         B     : Fast_Board;
                         Pt    : Point;
                         Limit : Positive;
                         Libs  : out Natural)
   is
      Stone : constant Cell := B.Cells (Pt);
      Top   : Natural := 1;
      Cur   : Point;
      N     : Point;
   begin
      Libs := 0;
      Next_Stamp (S);
      S.Mark (Pt) := S.Stamp;
      S.Stack (1) := Pt;
      while Top > 0 loop
         Cur := S.Stack (Top);
         Top := Top - 1;
         for I in 1 .. Neighbour_Count (B.Size, Cur) loop
            N := Neighbour (B.Size, Cur, I);
            if B.Cells (N) = Empty then
               if S.Lib_Mark (N) /= S.Stamp then
                  S.Lib_Mark (N) := S.Stamp;
                  Libs := Libs + 1;
                  if Libs >= Limit then
                     return;
                  end if;
               end if;
            elsif B.Cells (N) = Stone and then S.Mark (N) /= S.Stamp then
               S.Mark (N) := S.Stamp;
               Top := Top + 1;
               S.Stack (Top) := N;
            end if;
         end loop;
      end loop;
   end Count_Libs;

   --  An eye of C for the playouts: every orthogonal neighbour is a C
   --  stone and the diagonals do not make it false (an enemy stone on a
   --  diagonal counts 1, on the edge any one is too many, in the middle
   --  two are). False eyes may be filled: never filling them makes random
   --  games cycle by capture and recapture.
   function Is_Eye (B : Fast_Board; Pt : Point; C : Color) return Boolean is
      S     : constant Cell := Stone_Of (C);
      E     : constant Cell := Stone_Of (Opponent (C));
      Col   : constant Natural := Pt mod B.Size;
      Row   : constant Natural := Pt / B.Size;
      Bad   : Natural := 0;
      Edge  : Boolean := False;
      procedure Diag (DC, DR : Integer) is
         X : constant Integer := Col + DC;
         Y : constant Integer := Row + DR;
      begin
         if X < 0 or else Y < 0 or else X >= B.Size or else Y >= B.Size then
            Edge := True;
         elsif B.Cells (Y * B.Size + X) = E then
            Bad := Bad + 1;
         end if;
      end Diag;
   begin
      for I in 1 .. Neighbour_Count (B.Size, Pt) loop
         if B.Cells (Neighbour (B.Size, Pt, I)) /= S then
            return False;
         end if;
      end loop;
      Diag (-1, -1);
      Diag (1, -1);
      Diag (-1, 1);
      Diag (1, 1);
      return (if Edge then Bad = 0 else Bad <= 1);
   end Is_Eye;

   --  Board rules with simple ko (the caller knows Pt is empty).
   procedure Check_Legal (S  : in out Scratch;
                          B  : Fast_Board;
                          Pt : Point;
                          Ok : out Boolean)
   is
      Me   : constant Cell := Stone_Of (B.To_Move);
      N    : Point;
      Libs : Natural;
   begin
      Ok := False;
      if Pt = B.Ko then
         return;
      end if;
      for I in 1 .. Neighbour_Count (B.Size, Pt) loop
         N := Neighbour (B.Size, Pt, I);
         if B.Cells (N) = Empty then
            Ok := True;
         elsif B.Cells (N) = Me then
            Count_Libs (S, B, N, 2, Libs);
            Ok := Libs >= 2;
         else
            Count_Libs (S, B, N, 2, Libs);
            Ok := Libs = 1;   --  captures
         end if;
         exit when Ok;
      end loop;
   end Check_Legal;

   --  Takes the group through Pt off the board; returns its size.
   procedure Remove_Group (S     : in out Scratch;
                           B     : in out Fast_Board;
                           Pt    : Point;
                           Count : out Natural)
   is
      Stone : constant Cell := B.Cells (Pt);
      Top   : Natural := 1;
      Cur   : Point;
      N     : Point;
   begin
      Count := 0;
      B.Cells (Pt) := Empty;
      Add_Empty (B, Pt);
      S.Stack (1) := Pt;
      while Top > 0 loop
         Cur := S.Stack (Top);
         Top := Top - 1;
         Count := Count + 1;
         for I in 1 .. Neighbour_Count (B.Size, Cur) loop
            N := Neighbour (B.Size, Cur, I);
            if B.Cells (N) = Stone then
               B.Cells (N) := Empty;
               Add_Empty (B, N);
               Top := Top + 1;
               S.Stack (Top) := N;
            end if;
         end loop;
      end loop;
   end Remove_Group;

   procedure Play_Fast (S : in out Scratch; B : in out Fast_Board; Pt : Point) is
      Me       : constant Cell := Stone_Of (B.To_Move);
      Enemy    : constant Cell := Stone_Of (Opponent (B.To_Move));
      Captured : Natural := 0;
      Last_Cap : Point_Or_None := No_Point;
      Alone    : Boolean := True;
      N        : Point;
      Libs     : Natural;
      Taken    : Natural;
   begin
      Remove_Empty (B, Pt);
      B.Cells (Pt) := Me;
      for I in 1 .. Neighbour_Count (B.Size, Pt) loop
         N := Neighbour (B.Size, Pt, I);
         if B.Cells (N) = Enemy then
            Count_Libs (S, B, N, 1, Libs);
            if Libs = 0 then
               Remove_Group (S, B, N, Taken);
               Captured := Captured + Taken;
               Last_Cap := N;
            end if;
         elsif B.Cells (N) = Me then
            Alone := False;
         end if;
      end loop;
      if Captured = 1 and then Alone then
         Count_Libs (S, B, Pt, 2, Libs);
      else
         Libs := 0;
      end if;
      if Libs = 1 then
         B.Ko := Last_Cap;
      else
         B.Ko := No_Point;
      end if;
      B.Passes := 0;
      B.To_Move := Opponent (B.To_Move);
   end Play_Fast;

   procedure Pass_Fast (B : in out Fast_Board) is
   begin
      B.Passes := B.Passes + 1;
      B.Ko := No_Point;
      B.To_Move := Opponent (B.To_Move);
   end Pass_Fast;

   procedure Apply (S : in out Scratch; B : in out Fast_Board; Mv : Mv_Type) is
   begin
      if Mv = Pass_Move then
         Pass_Fast (B);
      else
         Play_Fast (S, B, Mv);
      end if;
   end Apply;

   function Fast_Score (B : Fast_Board; Komi_X10 : Natural) return Integer is
      Black_Area, White_Area : Natural := 0;
      All_B, All_W : Boolean;
      C : Cell;
   begin
      for Pt in 0 .. B.Size * B.Size - 1 loop
         case B.Cells (Pt) is
            when Black_Stone => Black_Area := Black_Area + 1;
            when White_Stone => White_Area := White_Area + 1;
            when Empty =>
               All_B := True;
               All_W := True;
               for I in 1 .. Neighbour_Count (B.Size, Pt) loop
                  C := B.Cells (Neighbour (B.Size, Pt, I));
                  All_B := All_B and then C = Black_Stone;
                  All_W := All_W and then C = White_Stone;
               end loop;
               if All_B then
                  Black_Area := Black_Area + 1;
               elsif All_W then
                  White_Area := White_Area + 1;
               end if;
         end case;
      end loop;
      return (Black_Area - White_Area) * 10 - Komi_X10;
   end Fast_Score;

   procedure Playout (S : in out Scratch; B : in out Fast_Board) is
      Cap    : constant Natural := 3 * B.Size * B.Size;
      K      : Natural;
      R      : Natural;
      Pt     : Point;
      Played : Boolean;
      Ok     : Boolean;
   begin
      for Ply in 1 .. Cap loop
         exit when B.Passes >= 2;
         K := B.N_Empty;
         Played := False;
         while K > 0 loop
            Go.Random.Below (S.Rng, K, R);
            Pt := B.Empties (R + 1);
            if not Is_Eye (B, Pt, B.To_Move) then
               Check_Legal (S, B, Pt, Ok);
               if Ok then
                  Play_Fast (S, B, Pt);
                  Played := True;
                  exit;
               end if;
            end if;
            --  Move the rejected point behind the window.
            B.Empties (R + 1) := B.Empties (K);
            B.Where (B.Empties (K)) := R + 1;
            B.Empties (K) := Pt;
            B.Where (Pt) := K;
            K := K - 1;
         end loop;
         if not Played then
            Pass_Fast (B);
         end if;
      end loop;
   end Playout;

   ------------------------------------------------------------------
   --  Tree
   ------------------------------------------------------------------

   procedure Shuffle (T : in out Tree; First : Node_Ref; Count : Natural) is
      R   : Natural;
      Tmp : Node;
   begin
      for I in reverse 2 .. Count loop
         Go.Random.Below (T.S.Rng, I, R);
         Tmp := T.Nodes (First + I - 1);
         T.Nodes (First + I - 1) := T.Nodes (First + R);
         T.Nodes (First + R) := Tmp;
      end loop;
   end Shuffle;

   procedure Add_Child (T : in out Tree; Parent : Node_Ref; Mv : Mv_Type) is
   begin
      T.Used := T.Used + 1;
      T.Nodes (T.Used) := (Mv => Mv, Parent => Parent, First => 0, Count => 0,
                           Visits => 0, Wins2 => 0);
   end Add_Child;

   --  Children of a leaf for T.Work's side to move (simple ko only).
   procedure Expand (T : in out Tree; Leaf : Node_Ref) is
      First : constant Node_Ref := T.Used + 1;
      Pt    : Point;
      Ok    : Boolean;
   begin
      if T.Used + T.Work.N_Empty + 1 > Max_Nodes then
         return;   --  pool full: the leaf stays a leaf
      end if;
      for I in 1 .. T.Work.N_Empty loop
         Pt := T.Work.Empties (I);
         if not Is_Eye (T.Work, Pt, T.Work.To_Move) then
            Check_Legal (T.S, T.Work, Pt, Ok);
            if Ok then
               Add_Child (T, Leaf, Pt);
            end if;
         end if;
      end loop;
      if T.Used < First then
         Add_Child (T, Leaf, Pass_Move);
      end if;
      T.Nodes (Leaf).First := First;
      T.Nodes (Leaf).Count := T.Used - First + 1;
      Shuffle (T, First, T.Nodes (Leaf).Count);
   end Expand;

   --  ln (N) * 65536 from the leading bit and a linear fraction (error
   --  below 6 %, plenty for an exploration bonus).
   function Ln_Q16 (N : Positive) return Unsigned_64 is
      K    : Natural := 0;
      Pow  : Unsigned_64 := 1;
      Frac : Unsigned_64;
   begin
      while Pow * 2 <= Unsigned_64 (N) loop
         Pow := Pow * 2;
         K := K + 1;
      end loop;
      Frac := (Unsigned_64 (N) - Pow) * 65_536 / Pow;
      return (Unsigned_64 (K) * 65_536 + Frac) * 45_426 / 65_536;
   end Ln_Q16;

   function Isqrt (X : Unsigned_64) return Unsigned_64 is
      R, Y : Unsigned_64;
   begin
      if X < 2 then
         return X;
      end if;
      R := X;
      Y := (R + 1) / 2;
      while Y < R loop
         R := Y;
         Y := (R + X / R) / 2;
      end loop;
      return R;
   end Isqrt;

   function Win_Of (T : Tree; N : Node_Ref) return Integer is
     (if N = 0 or else T.Nodes (N).Visits = 0 then -1
      else T.Nodes (N).Wins2 * 500 / T.Nodes (N).Visits);

   function Select_Child (T : Tree; Parent : Node_Ref) return Node_Ref is
      P     : Node renames T.Nodes (Parent);
      Ln    : constant Unsigned_64 := Ln_Q16 (Natural'Max (P.Visits, 1));
      Best  : Node_Ref := P.First;
      Value : Unsigned_64;
      Top   : Unsigned_64 := 0;
   begin
      for C in P.First .. P.First + P.Count - 1 loop
         if T.Nodes (C).Visits = 0 then
            return C;
         end if;
         Value := Unsigned_64 (T.Nodes (C).Wins2) * 500
                    / Unsigned_64 (T.Nodes (C).Visits)
                  + Explore_Milli
                    * Isqrt (Ln * 1_000_000
                             / (65_536 * Unsigned_64 (T.Nodes (C).Visits)))
                    / 1000;
         if Value > Top then
            Top := Value;
            Best := C;
         end if;
      end loop;
      return Best;
   end Select_Child;

   procedure Begin_Search (T : in out Tree; G : Game_State; Seed : Natural) is
      A   : Analysis;
      V   : Verdict;
      H   : Unsigned_64;
      Me  : constant Color := G.Pos.To_Move;
      S   : Integer;
   begin
      Load (T.Root, G.Pos);
      T.Root_Color := Me;
      T.Komi_X10 := G.Komi_X10;
      Reset (T.S, Seed);
      T.Playouts := 0;
      T.Pass_Now := False;
      T.Expand_At := 1 + G.Pos.Size * G.Pos.Size / 64;
      T.Used := 1;
      T.Nodes (1) := (Mv => Pass_Move, Parent => 0, First => 2, Count => 0,
                      Visits => 0, Wins2 => 0);
      --  Root rule: answer a pass with a pass when that already wins.
      if G.Pos.Passes >= 1 then
         S := Go.Score.Score_X10 (G.Pos, G.Komi_X10);
         if (Me = Black and then S > 0) or else (Me = White and then S < 0) then
            T.Pass_Now := True;
            return;
         end if;
      end if;
      Analyze (G.Pos, A);
      for Pt in 0 .. Last (G.Pos) loop
         if Cell_At (G.Pos, Pt) = Empty and then not Is_Eye (T.Root, Pt, Me)
         then
            Probe (G.Pos, A, Pt, V, H);
            if V = Ok and then not Seen_Before (G, H) then
               Add_Child (T, 1, Pt);
            end if;
         end if;
      end loop;
      T.Nodes (1).Count := T.Used - 1;
      if T.Nodes (1).Count = 0 then
         T.Pass_Now := True;
      else
         Shuffle (T, 2, T.Nodes (1).Count);
      end if;
   end Begin_Search;

   procedure One_Playout (T : in out Tree) is
      Cur   : Node_Ref := 1;
      Score : Integer;
      Black_Wins, Draw : Boolean;
      Depth : Natural := 0;
      Mover : Color;
   begin
      T.Work := T.Root;
      loop
         if T.Nodes (Cur).Count = 0 then
            exit when T.Work.Passes >= 2;
            if T.Nodes (Cur).Visits >= T.Expand_At then
               Expand (T, Cur);
            end if;
            exit when T.Nodes (Cur).Count = 0;
            Cur := Select_Child (T, Cur);
            Apply (T.S, T.Work, T.Nodes (Cur).Mv);
            Depth := Depth + 1;
            exit;
         end if;
         Cur := Select_Child (T, Cur);
         Apply (T.S, T.Work, T.Nodes (Cur).Mv);
         Depth := Depth + 1;
      end loop;
      if T.Work.Passes < 2 then
         Playout (T.S, T.Work);
      end if;
      Score := Fast_Score (T.Work, T.Komi_X10);
      Black_Wins := Score > 0;
      Draw := Score = 0;
      --  Back up: the node at depth D was played by the root side when D
      --  is odd (the root itself "by" the opponent).
      loop
         Mover := (if Depth mod 2 = 1 then T.Root_Color
                   else Opponent (T.Root_Color));
         T.Nodes (Cur).Visits := T.Nodes (Cur).Visits + 1;
         if Draw then
            T.Nodes (Cur).Wins2 := T.Nodes (Cur).Wins2 + 1;
         elsif Black_Wins = (Mover = Black) then
            T.Nodes (Cur).Wins2 := T.Nodes (Cur).Wins2 + 2;
         end if;
         exit when Cur = 1;
         Cur := T.Nodes (Cur).Parent;
         Depth := Depth - 1;
      end loop;
      T.Playouts := T.Playouts + 1;
   end One_Playout;

   procedure Run (T : in out Tree; N : Natural) is
   begin
      for I in 1 .. N loop
         exit when T.Pass_Now;
         One_Playout (T);
      end loop;
   end Run;

   function Root_Children (T : Tree) return Natural is
     (if T.Pass_Now then 0 else T.Nodes (1).Count);

   function Cand_Count (T : Tree) return Natural is
     (Natural'Min (Root_Children (T), 5));

   --  Better = more visits, then more wins, then the earlier node.
   function Better (T : Tree; A, B : Node_Ref) return Boolean is
     (T.Nodes (A).Visits > T.Nodes (B).Visits
      or else (T.Nodes (A).Visits = T.Nodes (B).Visits
               and then (T.Nodes (A).Wins2 > T.Nodes (B).Wins2
                         or else (T.Nodes (A).Wins2 = T.Nodes (B).Wins2
                                  and then A < B))));

   function Cand_Node (T : Tree; I : Positive) return Node_Ref is
      First : constant Node_Ref := T.Nodes (1).First;
      Count : constant Natural := T.Nodes (1).Count;
      Prev  : Node_Ref := 0;
      Best  : Node_Ref := 0;
   begin
      for K in 1 .. I loop
         Best := 0;
         for C in First .. First + Count - 1 loop
            if (Prev = 0 or else Better (T, Prev, C))
              and then (Best = 0 or else Better (T, C, Best))
            then
               Best := C;
            end if;
         end loop;
         Prev := Best;
      end loop;
      return Best;
   end Cand_Node;

   function Best_Move (T : Tree) return Integer is
     (if Root_Children (T) = 0 then Pass_Move
      else T.Nodes (Cand_Node (T, 1)).Mv);

   function Best_Win (T : Tree) return Integer is
     (if Root_Children (T) = 0 then -1 else Win_Of (T, Cand_Node (T, 1)));

end Go.Search;
