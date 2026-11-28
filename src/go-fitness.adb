with Go.Board; use Go.Board;
with Interfaces; use Interfaces;

package body Go.Fitness is

   W : Weight_Set := Default_Weights;

   --  Line 1 .. 5+ when the Line weight is the default 40. Scaled by
   --  W (Line) / 40 so a zero Line weight turns T6 off.
   Line_Base : constant array (1 .. 5) of Integer :=
     [-40, -16, 12, 16, 8];

   procedure Reset_Weights is
   begin
      W := Default_Weights;
   end Reset_Weights;

   procedure Set_Weights (W_New : Weight_Set) is
   begin
      W := W_New;
   end Set_Weights;

   function Current_Weights return Weight_Set is (W);

   --  Stones and liberties of the group at Pt (a stone). Stones capped at 32.
   procedure Group_Info (S         : in out Scratch;
                         B         : Fast_Board;
                         Pt        : Point;
                         Stones    : out Natural;
                         Libs      : out Natural)
   is
      Stone    : constant Cell := B.Cells (Pt);
      Top      : Natural := 1;
      Cur, Nb  : Point;
   begin
      Stones := 0;
      Libs := 0;
      if Stone = Empty then
         return;
      end if;
      Next_Stamp (S);
      S.Mark (Pt) := S.Stamp;
      S.Stack (1) := Pt;
      while Top > 0 loop
         Cur := S.Stack (Top);
         Top := Top - 1;
         if Stones < 32 then
            Stones := Stones + 1;
         end if;
         for I in 1 .. Neighbour_Count (B.Size, Cur) loop
            Nb := Neighbour (B.Size, Cur, I);
            if B.Cells (Nb) = Empty then
               if S.Lib_Mark (Nb) /= S.Stamp then
                  S.Lib_Mark (Nb) := S.Stamp;
                  Libs := Libs + 1;
               end if;
            elsif B.Cells (Nb) = Stone and then S.Mark (Nb) /= S.Stamp then
               S.Mark (Nb) := S.Stamp;
               Top := Top + 1;
               S.Stack (Top) := Nb;
            end if;
         end loop;
      end loop;
   end Group_Info;

   procedure Collect_Group (S    : in out Scratch;
                            B    : Fast_Board;
                            Pt   : Point;
                            List : in out Point_List;
                            N    : in out Natural)
   is
      Stone   : constant Cell := B.Cells (Pt);
      Top     : Natural := 1;
      Cur, Nb : Point;
   begin
      if Stone = Empty then
         return;
      end if;
      Next_Stamp (S);
      S.Mark (Pt) := S.Stamp;
      S.Stack (1) := Pt;
      while Top > 0 loop
         Cur := S.Stack (Top);
         Top := Top - 1;
         if N < Max_Points then
            N := N + 1;
            List (N) := Cur;
         end if;
         for I in 1 .. Neighbour_Count (B.Size, Cur) loop
            Nb := Neighbour (B.Size, Cur, I);
            if B.Cells (Nb) = Stone and then S.Mark (Nb) /= S.Stamp then
               S.Mark (Nb) := S.Stamp;
               Top := Top + 1;
               S.Stack (Top) := Nb;
            end if;
         end loop;
      end loop;
   end Collect_Group;

   procedure Score_Terms (S     : in out Scratch;
                          B     : Fast_Board;
                          Pt    : Point;
                          Terms : out Term_Values;
                          Fit   : out Integer)
   is
      Me      : constant Color := B.To_Move;
      Mine    : constant Cell := Stone_Of (Me);
      Col     : constant Natural := Col_Of (B.Size, Pt);
      Row     : constant Natural := Row_Of (B.Size, Pt);
      Ln      : Natural;
      Own_G   : Natural := 0;
      En_G    : Natural := 0;
      Cap     : Natural := 0;
      Saved   : Natural := 0;
      All_Own : Boolean := True;
      Own_N   : Natural := 0;
      En_N    : Natural := 0;
      X, Y, D : Integer;
      Nb, Q   : Point;
      Stones, Libs : Natural;
      Caps    : Point_List;
      N_Cap   : Natural := 0;
      Got     : Point_List;
      Ng      : Natural;
      After   : Point_List;
      N_After : Natural;
      Lib_After : Natural;
      Marked  : array (Point) of Boolean := [others => False];
      Seen_Lib : array (Point) of Boolean := [others => False];
      Touches : Boolean;
   begin
      Terms := [others => 0];

      --  T6 opening line.
      Ln := 1 + Natural'Min (Natural'Min (Col, B.Size - 1 - Col),
                             Natural'Min (Row, B.Size - 1 - Row));
      if W (Line) /= 0 and then B.Stone_Count < 2 * Natural (B.Size) then
         if Ln > 5 then
            Ln := 5;
         end if;
         Terms (Line) := Line_Base (Ln) * W (Line) / 40;
      end if;

      --  T8 influence, Chebyshev radius 2.
      if W (Influence) /= 0 then
         for DR in -2 .. 2 loop
            for DC in -2 .. 2 loop
               if DC /= 0 or else DR /= 0 then
                  X := Integer (Col) + DC;
                  Y := Integer (Row) + DR;
                  if X >= 0 and then Y >= 0
                    and then X < Integer (B.Size)
                    and then Y < Integer (B.Size)
                  then
                     case B.Cells (Y * Integer (B.Size) + X) is
                        when Black_Stone =>
                           if Me = Black then
                              Own_N := Own_N + 1;
                           else
                              En_N := En_N + 1;
                           end if;
                        when White_Stone =>
                           if Me = White then
                              Own_N := Own_N + 1;
                           else
                              En_N := En_N + 1;
                           end if;
                        when Empty => null;
                     end case;
                  end if;
               end if;
            end loop;
         end loop;
         Terms (Influence) :=
           W (Influence) * (Integer (Own_N) - Integer (En_N));
      end if;

      --  T9 last move.
      if W (Last) /= 0 and then B.Last_Move /= No_Point then
         D := abs (Integer (Col) - Integer (Col_Of (B.Size, B.Last_Move)))
            + abs (Integer (Row) - Integer (Row_Of (B.Size, B.Last_Move)));
         if D <= 2 then
            Terms (Last) := W (Last);
         elsif D <= 4 then
            Terms (Last) := W (Last) / 2;
         end if;
      end if;

      --  Unique adjacent groups.
      for I in 1 .. Neighbour_Count (B.Size, Pt) loop
         Nb := Neighbour (B.Size, Pt, I);
         if B.Cells (Nb) = Empty then
            All_Own := False;
         elsif B.Cells (Nb) = Mine then
            if not Marked (Nb) then
               Group_Info (S, B, Nb, Stones, Libs);
               Ng := 0;
               Collect_Group (S, B, Nb, Got, Ng);
               for K in 1 .. Ng loop
                  Marked (Got (K)) := True;
               end loop;
               Own_G := Own_G + 1;
               if Libs = 1 then
                  Saved := Saved + Stones;
               end if;
            end if;
         else
            All_Own := False;
            if not Marked (Nb) then
               Group_Info (S, B, Nb, Stones, Libs);
               Ng := 0;
               Collect_Group (S, B, Nb, Got, Ng);
               for K in 1 .. Ng loop
                  Marked (Got (K)) := True;
               end loop;
               En_G := En_G + 1;
               if Libs = 1 then
                  Cap := Cap + Stones;
                  for K in 1 .. Ng loop
                     if N_Cap < Max_Points then
                        N_Cap := N_Cap + 1;
                        Caps (N_Cap) := Got (K);
                     end if;
                  end loop;
               end if;
            end if;
         end if;
      end loop;

      if W (Capture) /= 0 and then Cap > 0 then
         Terms (Capture) := W (Capture) * Integer (Natural'Min (32, Cap));
      end if;
      if W (Escape) /= 0 and then Saved > 0 then
         Terms (Escape) := W (Escape) * Integer (Natural'Min (32, Saved));
      end if;
      if W (Connect) /= 0 and then Own_G >= 2 then
         Terms (Connect) := W (Connect) * Integer (Own_G - 1);
      end if;
      if W (Cut) /= 0 and then En_G >= 2 then
         Terms (Cut) := W (Cut);
      end if;

      --  T4: every orthogonal neighbour is our stone (a false eye if legal).
      if W (Eye_Fill) /= 0 and then All_Own
        and then Neighbour_Count (B.Size, Pt) >= 2
      then
         Terms (Eye_Fill) := -(W (Eye_Fill));
      end if;

      --  T3 / T5: the new group is {Pt} plus adjacent own groups.
      --  Liberties are its empty neighbours (not Pt) plus captured stones
      --  that touch it.
      After (1) := Pt;
      N_After := 1;
      Marked := [others => False];
      Marked (Pt) := True;
      for I in 1 .. Neighbour_Count (B.Size, Pt) loop
         Nb := Neighbour (B.Size, Pt, I);
         if B.Cells (Nb) = Mine and then not Marked (Nb) then
            Ng := 0;
            Collect_Group (S, B, Nb, Got, Ng);
            for K in 1 .. Ng loop
               if not Marked (Got (K)) then
                  Marked (Got (K)) := True;
                  if N_After < Max_Points then
                     N_After := N_After + 1;
                     After (N_After) := Got (K);
                  end if;
               end if;
            end loop;
         end if;
      end loop;

      Lib_After := 0;
      for K in 1 .. N_After loop
         for I in 1 .. Neighbour_Count (B.Size, After (K)) loop
            Q := Neighbour (B.Size, After (K), I);
            if Q /= Pt and then not Seen_Lib (Q) and then B.Cells (Q) = Empty
            then
               Seen_Lib (Q) := True;
               Lib_After := Lib_After + 1;
            end if;
         end loop;
      end loop;
      for K in 1 .. N_Cap loop
         if not Seen_Lib (Caps (K)) then
            Touches := False;
            for I in 1 .. Neighbour_Count (B.Size, Caps (K)) loop
               Q := Neighbour (B.Size, Caps (K), I);
               if Q = Pt then
                  Touches := True;
                  exit;
               end if;
               if Marked (Q) and then Q /= Caps (K) and then B.Cells (Q) = Mine
               then
                  Touches := True;
                  exit;
               end if;
            end loop;
            if Touches then
               Seen_Lib (Caps (K)) := True;
               Lib_After := Lib_After + 1;
            end if;
         end if;
      end loop;

      if Lib_After >= 2 then
         if W (Libs_After) /= 0 then
            Terms (Libs_After) :=
              W (Libs_After) * Integer (Natural'Min (4, Lib_After));
         end if;
      elsif Cap = 0 then
         --  Self-atari, no capture: not a real escape.
         Terms (Escape) := 0;
         if W (Self_Atari) /= 0 then
            Terms (Self_Atari) :=
              (-W (Self_Atari)) * Integer (Natural'Min (32, N_After));
         end if;
      else
         --  A capture that leaves one liberty: the "save" did not get two.
         if Saved > 0 then
            Terms (Escape) := 0;
         end if;
      end if;

      Fit := 0;
      for Id in Term_Id loop
         Fit := Fit + Terms (Id);
      end loop;
   end Score_Terms;

   procedure Score_Move (S   : in out Scratch;
                         B   : Fast_Board;
                         Pt  : Point;
                         Fit : out Integer)
   is
      Terms : Term_Values;
   begin
      Score_Terms (S, B, Pt, Terms, Fit);
   end Score_Move;

   procedure Is_Self_Atari (S   : in out Scratch;
                            B   : Fast_Board;
                            Pt  : Point;
                            Yes : out Boolean)
   is
      Terms : Term_Values;
      Fit   : Integer;
      Saved : Weight_Set;
      W_Tmp : Weight_Set;
   begin
      --  Score with only Self_Atari on so the term is a reliable flag,
      --  then restore the caller's weights.
      Saved := Current_Weights;
      W_Tmp := [others => 0];
      W_Tmp (Self_Atari) := 1;
      Set_Weights (W_Tmp);
      Score_Terms (S, B, Pt, Terms, Fit);
      Set_Weights (Saved);
      Yes := Terms (Self_Atari) < 0;
   end Is_Self_Atari;

end Go.Fitness;
