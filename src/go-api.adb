with Go.Board;  use Go.Board;
with Go.Types;  use Go.Types;
with Go.Rules;
with Go.Game;   use Go.Game;

package body Go.API is

   G : Game_State;

   function B (X : Boolean) return Integer is (if X then 1 else 0);

   function Ce_Version return Integer is
     (Version_Major * 1000 + Version_Minor);

   procedure Ce_Init is
   begin
      New_Game (G, 0);
   end Ce_Init;

   procedure Ce_New_Game (Seed : Integer) is
   begin
      New_Game (G, Natural'Max (Seed, 0));
   end Ce_New_Game;

   function Ce_Seed return Integer is (G.Seed);

   function Ce_Board_Size return Integer is (Board_Size);

   function Ce_Stone_At (Pt : Integer) return Integer is
     (if Pt in Point then Cell'Pos (Cell_At (G.View, Pt)) else -1);

   function Ce_Side_To_Move return Integer is (Color'Pos (G.Pos.To_Move));

   function Ce_Stones (Side : Integer) return Integer is
     (if Side in 0 .. 1 then Count (G.View, Color'Val (Side)) else -1);

   function Ce_Star_Count return Integer is (Star_Count);

   function Ce_Star_Point (I : Integer) return Integer is
     (if I in 1 .. Star_Count then Star_Point (I) else -1);

   function Ce_Komi_X10 return Integer is (Default_Komi_X10);

   function Ce_Clock (Side : Integer) return Integer is
     (if Side in 0 .. 1 then G.Clock (Color'Val (Side)) else -1);

   function Ce_Last_Move return Integer is (G.View.Last_Move);

   function Ce_Play (Pt : Integer) return Integer is
      A : Answer;
   begin
      if Pt not in Point then
         return 0;
      end if;
      Human_Play (G, Pt, A);
      return B (A = Played);
   end Ce_Play;

   function Ce_Pass return Integer is
      A : Answer;
   begin
      Human_Pass (G, A);
      return B (A = Played);
   end Ce_Pass;

   function Ce_Answer return Integer is (Answer'Pos (G.Last_Answer));

   function Ce_Is_Legal (Pt : Integer) return Integer is
     (if Pt in Point then B (Go.Rules.Is_Legal (G.Pos, Pt)) else 0);

   function Ce_Liberties (Pt : Integer) return Integer is
     (if Pt in Point then Go.Rules.Liberties (G.View, Pt) else -1);

   function Ce_Ko_Point return Integer is (G.Pos.Ko);

   function Ce_Passes return Integer is (G.Pos.Passes);

   function Ce_Captures (Side : Integer) return Integer is
     (if Side in 0 .. 1 then G.View.Prisoners (Color'Val (Side)) else -1);

   procedure Ce_Set_Auto (Side : Integer; On : Integer) is
   begin
      if Side in 0 .. 1 then
         Set_Auto (G, Color'Val (Side), On /= 0);
      end if;
   end Ce_Set_Auto;

   function Ce_Auto (Side : Integer) return Integer is
     (if Side in 0 .. 1 then B (G.Auto (Color'Val (Side))) else -1);

   procedure Ce_Set_Debug (On : Integer) is
   begin
      Set_Debug (G, On /= 0);
   end Ce_Set_Debug;

   function Ce_Debug return Integer is (B (G.Debug));

   procedure Ce_Toggle_Run is
   begin
      Toggle_Run (G);
   end Ce_Toggle_Run;

   function Ce_Running return Integer is (B (G.Running));

   function Ce_Tick (Dt : Integer) return Integer is
      Changed : Boolean;
   begin
      Tick (G, Integer'Min (Integer'Max (Dt, 0), 60_000), Changed);
      return B (Changed);
   end Ce_Tick;

   function Ce_Status return Integer is (Status_Code'Pos (G.Status));

   function Ce_Winner return Integer is (Winner (G));

   function Ce_Take_End return Integer is
      Fresh : Boolean;
   begin
      Take_End (G, Fresh);
      return B (Fresh);
   end Ce_Take_End;

   function Ce_Resign_Side return Integer is (Resign_Side (G));

   function Ce_Resign return Integer is
      Done : Boolean;
   begin
      Resign (G, Done);
      return B (Done);
   end Ce_Resign;

   function Ce_Plies return Integer is (G.Plies);

   function Ce_Max_Plies return Integer is (Max_Plies);

   function Ce_View_Ply return Integer is (G.View_Ply);

   procedure Ce_Nav (Cmd : Integer) is
   begin
      if Cmd in 0 .. 3 then
         Nav (G, Cmd);
      end if;
   end Ce_Nav;

   procedure Ce_Nav_To (Ply : Integer) is
   begin
      if Ply in 0 .. G.Plies then
         Nav_To (G, Ply);
      end if;
   end Ce_Nav_To;

   function In_Game (Ply : Integer) return Boolean is
     (Ply in 1 .. G.Plies);

   function Ce_Ply_Move (Ply : Integer) return Integer is
     (if In_Game (Ply) then G.Moves (Ply).Mv else -2);

   function Ce_Ply_Auto (Ply : Integer) return Integer is
     (if In_Game (Ply) then B (G.Moves (Ply).Auto) else -1);

   function Ce_Ply_Ms (Ply : Integer) return Integer is
     (if In_Game (Ply) then G.Moves (Ply).Ms else -1);

   function Ce_Ply_Choices (Ply : Integer) return Integer is
     (if In_Game (Ply) then G.Moves (Ply).Choices else -1);

   function Ce_Ply_Captured (Ply : Integer) return Integer is
     (if In_Game (Ply) then G.Moves (Ply).Captured else -1);

end Go.API;
