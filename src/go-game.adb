with Go.Rules; use Go.Rules;
with Go.Score;

package body Go.Game is

   Slot_Mask : constant Unsigned_64 := Seen_Slots - 1;

   function Seen_Before (G : Game_State; H : Unsigned_64) return Boolean is
      I : Natural := Natural (H and Slot_Mask);
   begin
      if H = 0 then
         return G.Seen_Zero;
      end if;
      loop
         if G.Seen (I) = H then
            return True;
         elsif G.Seen (I) = 0 then
            return False;
         end if;
         I := (I + 1) mod Seen_Slots;
      end loop;
   end Seen_Before;

   procedure Remember (G : in out Game_State; H : Unsigned_64) is
      I : Natural := Natural (H and Slot_Mask);
   begin
      if H = 0 then
         G.Seen_Zero := True;
         return;
      end if;
      --  The set never fills: at most Max_Plies + 1 of Seen_Slots slots.
      while G.Seen (I) /= 0 and then G.Seen (I) /= H loop
         I := (I + 1) mod Seen_Slots;
      end loop;
      if G.Seen (I) = 0 then
         G.Seen (I) := H;
         G.Seen_Count := G.Seen_Count + 1;
      end if;
   end Remember;

   procedure New_Game (G : in out Game_State; Seed : Natural; Size : Board_Dim)
   is
   begin
      Clear (G.Pos, Size);
      Clear (G.View, Size);
      G.Seed := Seed;
      G.Rng := Go.Random.Seeded (Seed);
      G.Plies := 0;
      G.View_Ply := 0;
      G.Clock := [others => Default_Time_Ms];
      G.Running := False;
      G.Auto := [others => False];
      G.Debug := False;
      G.Fast := False;
      G.Fit_Greedy := False;
      G.Since := 0;
      G.Status := Playing;
      G.End_Taken := False;
      G.Last_Answer := Played;
      for I in G.Seen'Range loop
         G.Seen (I) := 0;
      end loop;
      G.Seen_Zero := False;
      G.Seen_Count := 0;
      G.Komi_X10 := Default_Komi_X10 (Size);
      G.Score := 0;
      G.External := False;
      G.Playouts := Default_Playouts;
      Remember (G, G.Pos.Hash);
   end New_Game;

   procedure Set_External (G : in out Game_State; On : Boolean) is
   begin
      G.External := On;
   end Set_External;

   procedure Set_Playouts (G : in out Game_State; N : Positive) is
   begin
      G.Playouts := Positive'Min (N, Max_Playouts);
   end Set_Playouts;

   function Think_Playouts (G : Game_State) return Natural is
   begin
      if G.Fit_Greedy then
         return 0;
      elsif G.Debug then
         return Natural'Min (G.Playouts, Debug_Playouts);
      elsif G.Fast then
         return Natural'Min (G.Playouts, Fast_Playouts);
      else
         return G.Playouts;
      end if;
   end Think_Playouts;

   function Think_Budget_Ms (G : Game_State) return Natural is
      Left : constant Natural := G.Clock (G.Pos.To_Move);
      B    : Natural := Left / 20;
   begin
      if G.Debug or else G.Fast or else G.Fit_Greedy then
         return 0;
      end if;
      if Left < Reserve_Ms + B then
         B := (if Left > Reserve_Ms then Left - Reserve_Ms else 0);
      end if;
      return Natural'Max (B, Natural'Min (50, Left / 4));
   end Think_Budget_Ms;

   procedure Set_Auto (G : in out Game_State; C : Color; On : Boolean) is
   begin
      G.Auto (C) := On;
   end Set_Auto;

   procedure Set_Debug (G : in out Game_State; On : Boolean) is
   begin
      G.Debug := On;
   end Set_Debug;

   procedure Set_Fast (G : in out Game_State; On : Boolean) is
   begin
      G.Fast := On;
   end Set_Fast;

   procedure Set_Fit_Greedy (G : in out Game_State; On : Boolean) is
   begin
      G.Fit_Greedy := On;
   end Set_Fit_Greedy;

   procedure Toggle_Run (G : in out Game_State) is
   begin
      G.Running := G.Status = Playing and then not G.Running;
   end Toggle_Run;

   procedure Finish (G : in out Game_State; S : Status_Code) is
   begin
      G.Status := S;
      G.Running := False;
   end Finish;

   --  Appends a move already applied to G.Pos; the view follows when it
   --  was showing the latest position.
   procedure Record_Move (G        : in out Game_State;
                          Mv       : Move;
                          Auto     : Boolean;
                          Choices  : Natural;
                          Captured : Natural;
                          Visits   : Natural := 0;
                          Win      : Integer := -1) is
      Follow : constant Boolean := G.View_Ply = G.Plies;
   begin
      G.Plies := G.Plies + 1;
      G.Moves (G.Plies) := (Mv => Mv, Auto => Auto, Ms => G.Since,
                            Choices => Choices, Captured => Captured,
                            Visits => Visits, Win => Win);
      G.Since := 0;
      if Mv /= Pass_Move then
         Remember (G, G.Pos.Hash);
      end if;
      if Follow then
         G.View := G.Pos;
         G.View_Ply := G.Plies;
      end if;
      if G.Pos.Passes >= 2 then
         G.Score := Go.Score.Score_X10 (G.Pos, G.Komi_X10);
         Finish (G, Two_Passes);
      elsif G.Plies = Max_Plies then
         Finish (G, Ply_Limit);
      end if;
   end Record_Move;

   function Check_Move (G : Game_State; Pt : Point) return Answer is
      A : Analysis;
      V : Verdict;
      H : Unsigned_64;
   begin
      if Cell_At (G.Pos, Pt) /= Empty then
         return Occupied;
      end if;
      Analyze (G.Pos, A);
      Probe (G.Pos, A, Pt, V, H);
      case V is
         when Occupied  => return Occupied;
         when Ko_Barred => return Ko_Barred;
         when Suicide   => return Suicide;
         when Ok        => return (if Seen_Before (G, H) then Superko else Played);
      end case;
   end Check_Move;

   function Human_Turn_Check (G : Game_State) return Answer is
     (if G.Status /= Playing then Game_Over
      elsif G.Auto (G.Pos.To_Move) then Auto_Side
      elsif G.View_Ply /= G.Plies then Viewing
      else Played);

   procedure Human_Play (G : in out Game_State; Pt : Point; A : out Answer)
   is
      V        : Verdict;
      Captured : Natural;
   begin
      A := Human_Turn_Check (G);
      if A = Played then
         A := Check_Move (G, Pt);
      end if;
      if A = Played then
         Play (G.Pos, Pt, V, Captured);
         pragma Assert (V = Ok);
         G.Running := True;
         Record_Move (G, Pt, False, 0, Captured);
      end if;
      G.Last_Answer := A;
   end Human_Play;

   procedure Human_Pass (G : in out Game_State; A : out Answer) is
   begin
      A := Human_Turn_Check (G);
      if A = Played then
         Pass (G.Pos);
         G.Running := True;
         Record_Move (G, Pass_Move, False, 0, 0);
      end if;
      G.Last_Answer := A;
   end Human_Pass;

   function Resign_Side (G : Game_State) return Integer is
   begin
      if G.Status /= Playing then
         return -1;
      elsif not G.Auto (Black) and then not G.Auto (White) then
         return Color'Pos (G.Pos.To_Move);
      elsif not G.Auto (Black) then
         return Color'Pos (Black);
      elsif not G.Auto (White) then
         return Color'Pos (White);
      else
         return -1;
      end if;
   end Resign_Side;

   procedure Resign (G : in out Game_State; Done : out Boolean) is
      Side : constant Integer := Resign_Side (G);
   begin
      Done := Side >= 0;
      if Side = Color'Pos (Black) then
         Finish (G, Black_Resigns);
      elsif Side = Color'Pos (White) then
         Finish (G, White_Resigns);
      end if;
   end Resign;

   --  The random Auto player: a uniformly chosen legal point (board rules
   --  and positional superko) that does not fill one of its own simple
   --  eyes. When only eye-filling moves remain (or none), it passes, so
   --  random games end with two passes.
   procedure Auto_Move (G : in out Game_State) is
      type Cand_List is array (1 .. Max_Points) of Point;
      Cands    : Cand_List;
      Count    : Natural := 0;
      Me       : constant Color := G.Pos.To_Move;
      A        : Analysis;
      V        : Verdict;
      H        : Unsigned_64;
      Pick     : Natural;
      Captured : Natural;
   begin
      Analyze (G.Pos, A);
      for Pt in 0 .. Last (G.Pos) loop
         if Cell_At (G.Pos, Pt) = Empty
           and then not Is_Own_Eye (G.Pos, Pt, Me)
         then
            Probe (G.Pos, A, Pt, V, H);
            if V = Ok and then not Seen_Before (G, H) then
               Count := Count + 1;
               Cands (Count) := Pt;
            end if;
         end if;
      end loop;
      if Count = 0 then
         Pass (G.Pos);
         Record_Move (G, Pass_Move, True, 0, 0);
      else
         Go.Random.Below (G.Rng, Count, Pick);
         Play (G.Pos, Cands (Pick + 1), V, Captured);
         pragma Assert (V = Ok);
         Record_Move (G, Cands (Pick + 1), True, Count, Captured);
      end if;
   end Auto_Move;

   procedure Tick (G : in out Game_State; Dt : Natural; Changed : out Boolean)
   is
      C : constant Color := G.Pos.To_Move;
   begin
      Changed := False;
      if not G.Running or else G.Status /= Playing then
         return;
      end if;
      if Dt >= G.Clock (C) then
         G.Clock (C) := 0;
         Finish (G, (if C = Black then Black_Flag else White_Flag));
         Changed := True;
         return;
      end if;
      G.Clock (C) := G.Clock (C) - Dt;
      G.Since := (if G.Since > Default_Time_Ms then G.Since
                  else G.Since + Dt);
      if G.Auto (C) and then not G.External
        and then G.Since >= (if G.Debug or else G.Fast or else G.Fit_Greedy
                             then Debug_Delay_Ms
                             else Auto_Delay_Ms)
      then
         Auto_Move (G);
         Changed := True;
      end if;
   end Tick;

   procedure Auto_Steps (G : in out Game_State; Max : Natural; Done : out Natural)
   is
   begin
      Done := 0;
      while Done < Max
        and then G.Running and then G.Status = Playing
        and then G.Auto (G.Pos.To_Move)
      loop
         Auto_Move (G);
         Done := Done + 1;
      end loop;
   end Auto_Steps;

   procedure Nav_To (G : in out Game_State; Ply : Ply_Count) is
      Target   : constant Ply_Count := Natural'Min (Ply, G.Plies);
      V        : Verdict;
      Captured : Natural;
   begin
      if Target = G.Plies then
         G.View := G.Pos;
      else
         Clear (G.View, G.Pos.Size);
         for I in 1 .. Target loop
            if G.Moves (I).Mv = Pass_Move then
               Pass (G.View);
            else
               Play (G.View, G.Moves (I).Mv, V, Captured);
               pragma Assert (V = Ok);
            end if;
         end loop;
      end if;
      G.View_Ply := Target;
   end Nav_To;

   procedure Nav (G : in out Game_State; Cmd : Natural) is
   begin
      case Cmd is
         when 0 => Nav_To (G, 0);
         when 1 => Nav_To (G, (if G.View_Ply > 0 then G.View_Ply - 1 else 0));
         when 2 => Nav_To (G, Natural'Min (G.View_Ply + 1, G.Plies));
         when 3 => Nav_To (G, G.Plies);
         when others => null;
      end case;
   end Nav;

   function Winner (G : Game_State) return Integer is
     (case G.Status is
         when Black_Flag | Black_Resigns => Color'Pos (White),
         when White_Flag | White_Resigns => Color'Pos (Black),
         when Two_Passes =>
           (if G.Score > 0 then Color'Pos (Black)
            elsif G.Score < 0 then Color'Pos (White) else -1),
         when Playing | Ply_Limit => -1);

   procedure Engine_Play (G       : in out Game_State;
                          Mv      : Integer;
                          Visits  : Natural;
                          Win     : Integer;
                          Choices : Natural;
                          Accepted : out Boolean)
   is
      V        : Verdict;
      Captured : Natural;
   begin
      Accepted := False;
      if not Think_Pending (G) then
         return;
      end if;
      if Mv = Pass_Move then
         Pass (G.Pos);
         Record_Move (G, Pass_Move, True, Choices, 0, Visits, Win);
         Accepted := True;
      elsif Mv in 0 .. Last (G.Pos) and then Check_Move (G, Mv) = Played then
         Play (G.Pos, Mv, V, Captured);
         pragma Assert (V = Ok);
         Record_Move (G, Mv, True, Choices, Captured, Visits, Win);
         Accepted := True;
      end if;
   end Engine_Play;

   procedure Take_End (G : in out Game_State; Fresh : out Boolean) is
   begin
      Fresh := G.Status /= Playing and then not G.End_Taken;
      if Fresh then
         G.End_Taken := True;
      end if;
   end Take_End;

end Go.Game;
