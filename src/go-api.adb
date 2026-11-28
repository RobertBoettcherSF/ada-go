with Go.Board;  use Go.Board;
with Go.Types;  use Go.Types;
with Go.Rules;
with Go.Game;   use Go.Game;
with Interfaces; use Interfaces;
with Go.Score;
with Go.Search;
with Go.Fitness;

package body Go.API is

   G         : Game_State;
   Next_Size : Board_Dim := Default_Board_Size;   --  for the next new game
   T         : Go.Search.Tree;                     --  the one search (v0.5)

   function On (Pt : Integer) return Boolean is (On_Board (G.Pos.Size, Pt));

   --  The low 32 bits of X as a signed 32-bit integer (the host reads it
   --  back with >>> 0).
   function To_I32 (X : Unsigned_64) return Integer is
     (if X >= 2**31 then Integer (Long_Long_Integer (X) - 2**32)
      else Integer (X))
     with Pre => X < 2**32;

   function B (X : Boolean) return Integer is (if X then 1 else 0);

   function Ce_Version return Integer is
     (Version_Major * 1000 + Version_Minor);

   procedure Ce_Init is
   begin
      Next_Size := Default_Board_Size;
      New_Game (G, 0, Next_Size);
      Go.Fitness.Reset_Weights;
      T.Used := 1;
      T.Pass_Now := True;
      T.Playouts := 0;
   end Ce_Init;

   procedure Ce_New_Game (Seed : Integer) is
   begin
      New_Game (G, Natural'Max (Seed, 0), Next_Size);
   end Ce_New_Game;

   function Ce_Set_Size (Size : Integer) return Integer is
   begin
      if Size not in Board_Dim then
         return 0;
      end if;
      Next_Size := Size;
      New_Game (G, G.Seed, Next_Size);
      return 1;
   end Ce_Set_Size;

   function Ce_Seed return Integer is (G.Seed);

   function Ce_Board_Size return Integer is (G.Pos.Size);

   function Ce_Stone_At (Pt : Integer) return Integer is
     (if On (Pt) then Cell'Pos (Cell_At (G.View, Pt)) else -1);

   function Ce_Side_To_Move return Integer is (Color'Pos (G.Pos.To_Move));

   function Ce_Stones (Side : Integer) return Integer is
     (if Side in 0 .. 1 then Count (G.View, Color'Val (Side)) else -1);

   function Ce_Star_Count return Integer is (Star_Count (G.Pos.Size));

   function Ce_Star_Point (I : Integer) return Integer is
     (if I in 1 .. Star_Count (G.Pos.Size) then Star_Point (G.Pos.Size, I)
      else -1);

   function Ce_Komi_X10 return Integer is (G.Komi_X10);

   function Ce_Clock (Side : Integer) return Integer is
     (if Side in 0 .. 1 then G.Clock (Color'Val (Side)) else -1);

   function Ce_Last_Move return Integer is (G.View.Last_Move);

   function Ce_Play (Pt : Integer) return Integer is
      A : Answer;
   begin
      if not On (Pt) then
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
     (if On (Pt) then B (Check_Move (G, Pt) = Played) else 0);

   function Ce_Liberties (Pt : Integer) return Integer is
     (if On (Pt) then Go.Rules.Liberties (G.View, Pt) else -1);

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

   function Ce_Auto_Steps (Max : Integer) return Integer is
      Done : Natural;
   begin
      Auto_Steps (G, Integer'Min (Integer'Max (Max, 0), 10_000), Done);
      return Done;
   end Ce_Auto_Steps;

   function Ce_Hash_Hi return Integer is
     (To_I32 (Shift_Right (G.View.Hash, 32)));

   function Ce_Hash_Lo return Integer is
     (To_I32 (G.View.Hash and 16#FFFF_FFFF#));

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

   function Ce_Ply_Visits (Ply : Integer) return Integer is
     (if In_Game (Ply) then G.Moves (Ply).Visits else -1);

   function Ce_Ply_Win (Ply : Integer) return Integer is
     (if In_Game (Ply) then G.Moves (Ply).Win else -1);

   function Ce_Score_X10 return Integer is
     (if G.Status = Two_Passes then G.Score
      else Go.Score.Score_X10 (G.Pos, G.Komi_X10));

   function Ce_Area (Side : Integer) return Integer is
   begin
      if Side not in 0 .. 1 then
         return -1;
      end if;
      declare
         A : constant Go.Score.Area_Pair := Go.Score.Area (G.View);
      begin
         return A (Color'Val (Side));
      end;
   end Ce_Area;

   procedure Ce_Set_External (On : Integer) is
   begin
      Set_External (G, On /= 0);
   end Ce_Set_External;

   procedure Ce_Set_Playouts (N : Integer) is
   begin
      if N >= 1 then
         Set_Playouts (G, N);
      end if;
   end Ce_Set_Playouts;

   function Ce_Think_Pending return Integer is (B (Think_Pending (G)));
   function Ce_Think_Playouts return Integer is (Think_Playouts (G));
   function Ce_Think_Budget_Ms return Integer is (Think_Budget_Ms (G));
   function Ce_Playouts return Integer is (G.Playouts);

   function Ce_Engine_Play (Mv : Integer; Visits : Integer; Win : Integer;
                            Choices : Integer) return Integer
   is
      Ok : Boolean;
   begin
      if Mv < -1 or else Mv > Max_Points - 1 then
         return 0;
      end if;
      Engine_Play (G, Mv, Natural'Max (Visits, 0),
                   Integer'Max (Integer'Min (Win, 1000), -1),
                   Natural'Max (Choices, 0), Ok);
      return B (Ok);
   end Ce_Engine_Play;

   function Ce_Search_Begin (Seed : Integer) return Integer is
   begin
      Go.Search.Begin_Search (T, G, Natural'Max (Seed, 0));
      return Go.Search.Root_Children (T);
   end Ce_Search_Begin;

   function Ce_Search_Run (N : Integer) return Integer is
   begin
      Go.Search.Run (T, Integer'Min (Integer'Max (N, 0), 100_000));
      return T.Playouts;
   end Ce_Search_Run;

   function Ce_Search_Best return Integer is (Go.Search.Best_Move (T));
   function Ce_Search_Win return Integer is (Go.Search.Best_Win (T));
   function Ce_Search_Nodes return Integer is (Go.Search.Nodes_Used (T));
   function Ce_Search_Cands return Integer is (Go.Search.Cand_Count (T));

   function Ce_Search_Cand_Move (I : Integer) return Integer is
     (if I in 1 .. Go.Search.Cand_Count (T)
      then T.Nodes (Go.Search.Cand_Node (T, I)).Mv else -2);

   function Ce_Search_Cand_Visits (I : Integer) return Integer is
     (if I in 1 .. Go.Search.Cand_Count (T)
      then T.Nodes (Go.Search.Cand_Node (T, I)).Visits else -1);

   function Ce_Search_Cand_Win (I : Integer) return Integer is
     (if I in 1 .. Go.Search.Cand_Count (T)
      then Go.Search.Win_Of (T, Go.Search.Cand_Node (T, I)) else -1);

   function Ce_Search_Cand_Fit (I : Integer) return Integer is
     (if I in 1 .. Go.Search.Cand_Count (T)
      then Go.Search.Fit_Of (T, Go.Search.Cand_Node (T, I)) else 0);

   function Ce_Fit_Of (Pt : Integer) return Integer is
   begin
      if Go.Search.Root_Children (T) = 0 then
         return 0;
      end if;
      for C in T.Nodes (1).First .. T.Nodes (1).First + T.Nodes (1).Count - 1
      loop
         if T.Nodes (C).Mv = Pt then
            return T.Nodes (C).Fit;
         end if;
      end loop;
      return 0;
   end Ce_Fit_Of;

   function Ce_Best_Fit return Integer is (Go.Search.Best_Fit_Move (T));

   procedure Ce_Set_Fast (On : Integer) is
   begin
      Set_Fast (G, On /= 0);
   end Ce_Set_Fast;

   function Ce_Fast return Integer is (B (G.Fast));

   procedure Ce_Set_Fit_Greedy (On : Integer) is
   begin
      Set_Fit_Greedy (G, On /= 0);
   end Ce_Set_Fit_Greedy;

   function Ce_Fit_Greedy return Integer is (B (G.Fit_Greedy));

end Go.API;
