with Go.Rules; use Go.Rules;

package body Go.Game is

   procedure New_Game (G : out Game_State; Seed : Natural) is
   begin
      G := (Pos => <>, View => <>, Seed => Seed,
            Rng => Go.Random.Seeded (Seed),
            Plies => 0, View_Ply => 0, Moves => [others => <>],
            Clock => [others => Default_Time_Ms],
            Running => False, Auto => [others => False], Debug => False,
            Since => 0, Status => Playing, End_Taken => False,
            Last_Answer => Played);
      Clear (G.Pos);
      Clear (G.View);
   end New_Game;

   procedure Set_Auto (G : in out Game_State; C : Color; On : Boolean) is
   begin
      G.Auto (C) := On;
   end Set_Auto;

   procedure Set_Debug (G : in out Game_State; On : Boolean) is
   begin
      G.Debug := On;
   end Set_Debug;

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
                          Captured : Natural) is
      Follow : constant Boolean := G.View_Ply = G.Plies;
   begin
      G.Plies := G.Plies + 1;
      G.Moves (G.Plies) := (Mv => Mv, Auto => Auto, Ms => G.Since,
                            Choices => Choices, Captured => Captured);
      G.Since := 0;
      if Follow then
         G.View := G.Pos;
         G.View_Ply := G.Plies;
      end if;
      if G.Pos.Passes >= 2 then
         Finish (G, Two_Passes);
      elsif G.Plies = Max_Plies then
         Finish (G, Ply_Limit);
      end if;
   end Record_Move;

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
         Play (G.Pos, Pt, V, Captured);
         case V is
            when Ok =>
               G.Running := True;
               Record_Move (G, Pt, False, 0, Captured);
            when Occupied  => A := Occupied;
            when Ko_Barred => A := Ko_Barred;
            when Suicide   => A := Suicide;
         end case;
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

   --  The random Auto player: a uniformly chosen legal point that does not
   --  fill one of its own simple eyes; a pass when there is none.
   procedure Auto_Move (G : in out Game_State) is
      type Cand_List is array (1 .. Point_Count) of Point;
      Cands    : Cand_List := [others => 0];
      Count    : Natural := 0;
      Me       : constant Color := G.Pos.To_Move;
      Pick     : Natural;
      V        : Verdict;
      Captured : Natural;
   begin
      for Pt in Point loop
         if Cell_At (G.Pos, Pt) = Empty
           and then not Is_Own_Eye (G.Pos, Pt, Me)
           and then Is_Legal (G.Pos, Pt)
         then
            Count := Count + 1;
            Cands (Count) := Pt;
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
      if G.Auto (C)
        and then G.Since >= (if G.Debug then Debug_Delay_Ms
                             else Auto_Delay_Ms)
      then
         Auto_Move (G);
         Changed := True;
      end if;
   end Tick;

   procedure Nav_To (G : in out Game_State; Ply : Ply_Count) is
      Target   : constant Ply_Count := Natural'Min (Ply, G.Plies);
      V        : Verdict;
      Captured : Natural;
   begin
      if Target = G.Plies then
         G.View := G.Pos;
      else
         Clear (G.View);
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
         when Playing | Two_Passes | Ply_Limit => -1);

   procedure Take_End (G : in out Game_State; Fresh : out Boolean) is
   begin
      Fresh := G.Status /= Playing and then not G.End_Taken;
      if Fresh then
         G.End_Taken := True;
      end if;
   end Take_End;

end Go.Game;
