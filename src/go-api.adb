with Go.Board;
with Go.Types; use Go.Types;

package body Go.API is

   Game      : Go.Board.Position;
   Game_Seed : Integer := 0;

   function Ce_Version return Integer is
     (Version_Major * 1000 + Version_Minor);

   procedure Ce_Init is
   begin
      Go.Board.Clear (Game);
      Game_Seed := 0;
   end Ce_Init;

   procedure Ce_New_Game (Seed : Integer) is
   begin
      Go.Board.Clear (Game);
      Game_Seed := Seed;
   end Ce_New_Game;

   function Ce_Seed return Integer is (Game_Seed);

   function Ce_Board_Size return Integer is (Board_Size);

   function Ce_Stone_At (Pt : Integer) return Integer is
   begin
      if Pt not in Point then
         return -1;
      end if;
      return Cell'Pos (Go.Board.Cell_At (Game, Pt));
   end Ce_Stone_At;

   function Ce_Side_To_Move return Integer is
     (Color'Pos (Game.To_Move));

   function Ce_Stones (Side : Integer) return Integer is
   begin
      if Side not in 0 .. 1 then
         return -1;
      end if;
      return Go.Board.Count (Game, Color'Val (Side));
   end Ce_Stones;

   function Ce_Komi_X10 return Integer is (Default_Komi_X10);

   function Ce_Clock (Side : Integer) return Integer is
   begin
      if Side not in 0 .. 1 then
         return -1;
      end if;
      return Default_Time_Ms;
   end Ce_Clock;

   function Ce_Last_Move return Integer is (Game.Last_Move);

   function Ce_Set_Stone (Pt : Integer; Stone : Integer) return Integer is
   begin
      if Pt not in Point or else Stone not in 0 .. 2 then
         return 0;
      end if;
      Go.Board.Set_Cell (Game, Pt, Cell'Val (Stone));
      return 1;
   end Ce_Set_Stone;

   function Ce_Set_Last_Move (Pt : Integer) return Integer is
   begin
      if Pt not in Point_Or_None then
         return 0;
      end if;
      Go.Board.Set_Last_Move (Game, Pt);
      return 1;
   end Ce_Set_Last_Move;

   function Ce_Star_Count return Integer is (Go.Board.Star_Count);

   function Ce_Star_Point (I : Integer) return Integer is
   begin
      if I not in 1 .. Go.Board.Star_Count then
         return -1;
      end if;
      return Go.Board.Star_Point (I);
   end Ce_Star_Point;

end Go.API;
