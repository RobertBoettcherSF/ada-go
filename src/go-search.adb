with Go.Rules;
with Go.Score;
with Go.Fitness; use Go.Fitness;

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
      B.Stone_Count := 0;
      B.Last_Move := P.Last_Move;
      B.N_Atari := 0;
      B.Atari_Pts := [others => 0];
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
         else
            B.Stone_Count := B.Stone_Count + 1;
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

   procedure Count_Stones (S      : in out Scratch;
                           B      : Fast_Board;
                           Pt     : Point;
                           Limit  : Positive;
                           Stones : out Natural)
   is
      Stone : constant Cell := B.Cells (Pt);
      Top   : Natural := 1;
      Cur   : Point;
      N     : Point;
   begin
      Stones := 0;
      if Stone = Empty then
         return;
      end if;
      Next_Stamp (S);
      S.Mark (Pt) := S.Stamp;
      S.Stack (1) := Pt;
      while Top > 0 loop
         Cur := S.Stack (Top);
         Top := Top - 1;
         Stones := Stones + 1;
         if Stones >= Limit then
            return;
         end if;
         for I in 1 .. Neighbour_Count (B.Size, Cur) loop
            N := Neighbour (B.Size, Cur, I);
            if B.Cells (N) = Stone and then S.Mark (N) /= S.Stamp then
               S.Mark (N) := S.Stamp;
               Top := Top + 1;
               S.Stack (Top) := N;
            end if;
         end loop;
      end loop;
   end Count_Stones;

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

   --  Is Pt an empty liberty of a group that has only that one liberty?
   procedure In_Atari_Lib (S   : in out Scratch;
                           B   : Fast_Board;
                           Pt  : Point;
                           Yes : out Boolean)
   is
      N    : Point;
      Libs : Natural;
   begin
      Yes := False;
      if B.Cells (Pt) /= Empty then
         return;
      end if;
      for I in 1 .. Neighbour_Count (B.Size, Pt) loop
         N := Neighbour (B.Size, Pt, I);
         if B.Cells (N) /= Empty then
            Count_Libs (S, B, N, 2, Libs);
            if Libs = 1 then
               Yes := True;
               return;
            end if;
         end if;
      end loop;
   end In_Atari_Lib;

   procedure Add_Atari (B : in out Fast_Board; Pt : Point) is
   begin
      for I in 1 .. B.N_Atari loop
         if B.Atari_Pts (I) = Pt then
            return;
         end if;
      end loop;
      if B.N_Atari < Max_Atari then
         B.N_Atari := B.N_Atari + 1;
         B.Atari_Pts (B.N_Atari) := Pt;
      end if;
   end Add_Atari;

   procedure Consider_Atari (S : in out Scratch; B : in out Fast_Board; Pt : Point) is
      Yes : Boolean;
   begin
      In_Atari_Lib (S, B, Pt, Yes);
      if Yes then
         Add_Atari (B, Pt);
      end if;
   end Consider_Atari;

   procedure Rebuild_Atari (S : in out Scratch; B : in out Fast_Board) is
   begin
      B.N_Atari := 0;
      for I in 1 .. B.N_Empty loop
         exit when B.N_Atari = Max_Atari;
         Consider_Atari (S, B, B.Empties (I));
      end loop;
   end Rebuild_Atari;

   --  Recheck the old list, then the empties next to Pt and to the stones
   --  just captured (those were appended to the empty list).
   procedure Refresh_Atari (S         : in out Scratch;
                            B         : in out Fast_Board;
                            Pt        : Point;
                            Empty_Was : Natural)
   is
      Old    : constant Atari_List := B.Atari_Pts;
      Old_N  : constant Natural := B.N_Atari;
      N      : Point;
   begin
      B.N_Atari := 0;
      for I in 1 .. Old_N loop
         Consider_Atari (S, B, Old (I));
      end loop;
      for I in 1 .. Neighbour_Count (B.Size, Pt) loop
         N := Neighbour (B.Size, Pt, I);
         if B.Cells (N) = Empty then
            Consider_Atari (S, B, N);
         end if;
      end loop;
      --  The played group itself may be in atari (its liberty is a neighbour).
      for I in Empty_Was + 1 .. B.N_Empty loop
         Consider_Atari (S, B, B.Empties (I));
         for J in 1 .. Neighbour_Count (B.Size, B.Empties (I)) loop
            N := Neighbour (B.Size, B.Empties (I), J);
            if B.Cells (N) = Empty then
               Consider_Atari (S, B, N);
            end if;
         end loop;
      end loop;
   end Refresh_Atari;

   procedure Play_Fast (S : in out Scratch; B : in out Fast_Board; Pt : Point) is
      Me        : constant Cell := Stone_Of (B.To_Move);
      Enemy     : constant Cell := Stone_Of (Opponent (B.To_Move));
      Captured  : Natural := 0;
      Last_Cap  : Point_Or_None := No_Point;
      Alone     : Boolean := True;
      N         : Point;
      Libs      : Natural;
      Taken     : Natural;
      Empty_Was : Natural;
   begin
      Remove_Empty (B, Pt);
      B.Cells (Pt) := Me;
      Empty_Was := B.N_Empty;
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
      B.Last_Move := Pt;
      B.Stone_Count := B.Stone_Count + 1 - Captured;
      Refresh_Atari (S, B, Pt, Empty_Was);
      B.To_Move := Opponent (B.To_Move);
   end Play_Fast;

   procedure Pass_Fast (B : in out Fast_Board) is
   begin
      B.Passes := B.Passes + 1;
      B.Ko := No_Point;
      B.Last_Move := No_Point;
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

   --  Swap two empty-list slots so the window of still-untried points
   --  shrinks from the end (the playout sampler).
   procedure Swap_Empty (B : in out Fast_Board; Ia, Ib : Natural) is
      Pa : constant Point := B.Empties (Ia);
      Pb : constant Point := B.Empties (Ib);
   begin
      if Ia = Ib then
         return;
      end if;
      B.Empties (Ia) := Pb;
      B.Empties (Ib) := Pa;
      B.Where (Pa) := Ib;
      B.Where (Pb) := Ia;
   end Swap_Empty;

   procedure Playout (S : in out Scratch; B : in out Fast_Board) is
      Cap      : constant Natural := 3 * B.Size * B.Size;
      Window   : Natural;
      R        : Natural;
      Pt       : Point;
      Ok       : Boolean;
      Yes      : Boolean;
      Fit      : Integer;
      Best_Fit : Integer;
      Best_Pt  : Point;
      Found    : Boolean;
      N_Samp   : Natural;
      Samples  : array (1 .. Sample_K) of Point;
      Fits     : array (1 .. Sample_K) of Integer;
      Good     : array (1 .. Sample_K) of Boolean;
      N_Good   : Natural;
      Min_Fit  : Integer;
      Weight   : array (1 .. Sample_K) of Natural;
      Total    : Natural;
      Acc      : Natural;
      Pick     : Natural;
   begin
      Rebuild_Atari (S, B);
      for Ply in 1 .. Cap loop
         exit when B.Passes >= 2;
         --  Urgent: a stored atari-capture or atari-escape point, by Fit.
         Found := False;
         Best_Fit := Integer'First;
         Best_Pt := 0;
         for I in 1 .. B.N_Atari loop
            Pt := B.Atari_Pts (I);
            if B.Cells (Pt) = Empty and then not Is_Eye (B, Pt, B.To_Move) then
               Check_Legal (S, B, Pt, Ok);
               if Ok then
                  Score_Move (S, B, Pt, Fit);
                  if not Found or else Fit > Best_Fit then
                     Best_Fit := Fit;
                     Best_Pt := Pt;
                     Found := True;
                  end if;
               end if;
            end if;
         end loop;
         if Found then
            Play_Fast (S, B, Best_Pt);
         else
            --  Sample up to K legal non-eye points; skip self-atari when
            --  another legal point is in the sample (or found later in
            --  the window). If only self-atari remains, pass.
            Window := B.N_Empty;
            N_Samp := 0;
            while Window > 0 and then N_Samp < Sample_K loop
               Go.Random.Below (S.Rng, Window, R);
               Pt := B.Empties (R + 1);
               Swap_Empty (B, R + 1, Window);
               Window := Window - 1;
               if not Is_Eye (B, Pt, B.To_Move) then
                  Check_Legal (S, B, Pt, Ok);
                  if Ok then
                     N_Samp := N_Samp + 1;
                     Samples (N_Samp) := Pt;
                     Score_Move (S, B, Pt, Fits (N_Samp));
                     Is_Self_Atari (S, B, Pt, Yes);
                     Good (N_Samp) := not Yes;
                  end if;
               end if;
            end loop;
            N_Good := 0;
            for I in 1 .. N_Samp loop
               if Good (I) then
                  N_Good := N_Good + 1;
               end if;
            end loop;
            --  If the first K were all self-atari, keep looking.
            while N_Good = 0 and then Window > 0 loop
               Go.Random.Below (S.Rng, Window, R);
               Pt := B.Empties (R + 1);
               Swap_Empty (B, R + 1, Window);
               Window := Window - 1;
               if not Is_Eye (B, Pt, B.To_Move) then
                  Check_Legal (S, B, Pt, Ok);
                  if Ok then
                     Is_Self_Atari (S, B, Pt, Yes);
                     if not Yes then
                        if N_Samp < Sample_K then
                           N_Samp := N_Samp + 1;
                        else
                           --  Replace a self-atari slot.
                           N_Samp := Sample_K;
                           Samples (N_Samp) := Pt;
                           Score_Move (S, B, Pt, Fits (N_Samp));
                           Good (N_Samp) := True;
                           N_Good := 1;
                           exit;
                        end if;
                        Samples (N_Samp) := Pt;
                        Score_Move (S, B, Pt, Fits (N_Samp));
                        Good (N_Samp) := True;
                        N_Good := N_Good + 1;
                     end if;
                  end if;
               end if;
            end loop;
            if N_Good = 0 then
               Pass_Fast (B);
            else
               Min_Fit := Integer'Last;
               for I in 1 .. N_Samp loop
                  if Good (I) and then Fits (I) < Min_Fit then
                     Min_Fit := Fits (I);
                  end if;
               end loop;
               Total := 0;
               for I in 1 .. N_Samp loop
                  if Good (I) then
                     Weight (I) := Natural (Fits (I) - Min_Fit) + 1;
                     Total := Total + Weight (I);
                  else
                     Weight (I) := 0;
                  end if;
               end loop;
               Go.Random.Below (S.Rng, Total, R);
               Acc := 0;
               Pick := 1;
               for I in 1 .. N_Samp loop
                  Acc := Acc + Weight (I);
                  if Weight (I) > 0 and then R < Acc then
                     Pick := I;
                     exit;
                  end if;
               end loop;
               Play_Fast (S, B, Samples (Pick));
            end if;
         end if;
      end loop;
   end Playout;

   ------------------------------------------------------------------
   --  Tree
   ------------------------------------------------------------------

   procedure Add_Child (T   : in out Tree;
                        Parent : Node_Ref;
                        Mv  : Mv_Type;
                        Fit : Integer) is
   begin
      T.Used := T.Used + 1;
      T.Nodes (T.Used) := (Mv => Mv, Parent => Parent, First => 0, Count => 0,
                           Visits => 0, Wins2 => 0, Fit => Fit);
   end Add_Child;

   type Cand is record
      Mv  : Mv_Type;
      Fit : Integer;
   end record;
   type Cand_List is array (1 .. Max_Points) of Cand;

   --  Sort Cands (1 .. N) by Fit descending (insertion; N <= 361).
   procedure Sort_By_Fit (Cands : in out Cand_List; N : Natural) is
      J   : Natural;
      Tmp : Cand;
   begin
      for I in 2 .. N loop
         Tmp := Cands (I);
         J := I;
         while J > 1 and then Cands (J - 1).Fit < Tmp.Fit loop
            Cands (J) := Cands (J - 1);
            J := J - 1;
         end loop;
         Cands (J) := Tmp;
      end loop;
   end Sort_By_Fit;

   --  Children of a leaf for T.Work's side to move (simple ko only):
   --  scored, ordered by Fit, at most Max_Branch kept.
   procedure Expand (T : in out Tree; Leaf : Node_Ref) is
      First : Node_Ref;
      Pt    : Point;
      Ok    : Boolean;
      Fit   : Integer;
      Cands : Cand_List;
      N     : Natural := 0;
      Keep  : Natural;
      Room  : Natural;
   begin
      if T.Used + 1 > Max_Nodes then
         return;
      end if;
      for I in 1 .. T.Work.N_Empty loop
         Pt := T.Work.Empties (I);
         if not Is_Eye (T.Work, Pt, T.Work.To_Move) then
            Check_Legal (T.S, T.Work, Pt, Ok);
            if Ok then
               Score_Move (T.S, T.Work, Pt, Fit);
               N := N + 1;
               Cands (N) := (Mv => Pt, Fit => Fit);
            end if;
         end if;
      end loop;
      if N = 0 then
         Add_Child (T, Leaf, Pass_Move, 0);
         T.Nodes (Leaf).First := T.Used;
         T.Nodes (Leaf).Count := 1;
         return;
      end if;
      Sort_By_Fit (Cands, N);
      Keep := Natural'Min (N, Max_Branch);
      Room := Max_Nodes - T.Used;
      if Keep > Room then
         Keep := Room;
      end if;
      if Keep = 0 then
         return;
      end if;
      First := T.Used + 1;
      for I in 1 .. Keep loop
         Add_Child (T, Leaf, Cands (I).Mv, Cands (I).Fit);
      end loop;
      T.Nodes (Leaf).First := First;
      T.Nodes (Leaf).Count := Keep;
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

   function Fit_Of (T : Tree; N : Node_Ref) return Integer is
     (if N = 0 then 0 else T.Nodes (N).Fit);

   function Select_Child (T : Tree; Parent : Node_Ref) return Node_Ref is
      P     : Node renames T.Nodes (Parent);
      Wide  : constant Natural :=
        Natural'Min (P.Count, Widen_Base + P.Visits / Widen_Div);
      Ln    : constant Unsigned_64 := Ln_Q16 (Natural'Max (P.Visits, 1));
      Best  : Node_Ref := P.First;
      Value : Integer;
      Top   : Integer := Integer'First;
      Unvis : Node_Ref := 0;
      C     : Node_Ref;
      Expl  : Integer;
   begin
      if Wide = 0 then
         return P.First;
      end if;
      for K in 0 .. Wide - 1 loop
         C := P.First + K;
         if T.Nodes (C).Visits = 0 then
            if Unvis = 0 or else T.Nodes (C).Fit > T.Nodes (Unvis).Fit then
               Unvis := C;
            end if;
         end if;
      end loop;
      if Unvis /= 0 then
         return Unvis;
      end if;
      for K in 0 .. Wide - 1 loop
         C := P.First + K;
         Expl := Integer
           (Explore_Milli
            * Isqrt (Ln * 1_000_000
                     / (65_536 * Unsigned_64 (T.Nodes (C).Visits)))
            / 1000);
         Value := T.Nodes (C).Wins2 * 500 / T.Nodes (C).Visits
                  + Expl
                  + T.Nodes (C).Fit * Prior_Scale
                    / (T.Nodes (C).Visits + 1);
         if Value > Top then
            Top := Value;
            Best := C;
         end if;
      end loop;
      return Best;
   end Select_Child;

   --  Score, keep the best Max_Branch by Fit, store as root children.
   procedure Fill_Root (T : in out Tree; G : Game_State) is
      A     : Analysis;
      V     : Verdict;
      H     : Unsigned_64;
      Me    : constant Color := G.Pos.To_Move;
      Fit   : Integer;
      Cands : Cand_List;
      N     : Natural := 0;
      Keep  : Natural;
      First : Node_Ref;
   begin
      Analyze (G.Pos, A);
      for Pt in 0 .. Last (G.Pos) loop
         if Cell_At (G.Pos, Pt) = Empty and then not Is_Eye (T.Root, Pt, Me)
         then
            Probe (G.Pos, A, Pt, V, H);
            if V = Ok and then not Seen_Before (G, H) then
               Score_Move (T.S, T.Root, Pt, Fit);
               N := N + 1;
               Cands (N) := (Mv => Pt, Fit => Fit);
            end if;
         end if;
      end loop;
      if N = 0 then
         T.Pass_Now := True;
         return;
      end if;
      Sort_By_Fit (Cands, N);
      Keep := Natural'Min (N, Max_Branch);
      First := 2;
      T.Used := 1;
      for I in 1 .. Keep loop
         Add_Child (T, 1, Cands (I).Mv, Cands (I).Fit);
      end loop;
      T.Nodes (1).First := First;
      T.Nodes (1).Count := Keep;
   end Fill_Root;

   procedure Begin_Search (T : in out Tree; G : Game_State; Seed : Natural) is
      Me : constant Color := G.Pos.To_Move;
      S  : Integer;
   begin
      Load (T.Root, G.Pos);
      T.Root_Color := Me;
      T.Komi_X10 := G.Komi_X10;
      Reset (T.S, Seed);
      Rebuild_Atari (T.S, T.Root);
      T.Playouts := 0;
      T.Pass_Now := False;
      T.Expand_At := 1;
      T.Used := 1;
      T.Nodes (1) := (Mv => Pass_Move, Parent => 0, First => 2, Count => 0,
                      Visits => 0, Wins2 => 0, Fit => 0);
      --  Root rule: answer a pass with a pass when that already wins.
      if G.Pos.Passes >= 1 then
         S := Go.Score.Score_X10 (G.Pos, G.Komi_X10);
         if (Me = Black and then S > 0) or else (Me = White and then S < 0) then
            T.Pass_Now := True;
            return;
         end if;
      end if;
      Fill_Root (T, G);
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

   function Best_Fit_Move (T : Tree) return Integer is
      First : Node_Ref;
      Count : Natural;
      Best  : Node_Ref;
   begin
      if Root_Children (T) = 0 then
         return Pass_Move;
      end if;
      First := T.Nodes (1).First;
      Count := T.Nodes (1).Count;
      Best := First;
      for C in First + 1 .. First + Count - 1 loop
         if T.Nodes (C).Fit > T.Nodes (Best).Fit
           or else (T.Nodes (C).Fit = T.Nodes (Best).Fit and then C < Best)
         then
            Best := C;
         end if;
      end loop;
      return T.Nodes (Best).Mv;
   end Best_Fit_Move;

   function Best_Win (T : Tree) return Integer is
     (if Root_Children (T) = 0 then -1 else Win_Of (T, Cand_Node (T, 1)));

end Go.Search;
