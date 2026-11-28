package body Go.Rules is

   type Marks is array (Point) of Boolean;
   type Stack is array (1 .. Point_Count) of Point;

   --  Walks the group through Pt (a stone), counting stones and distinct
   --  liberties. When Remove is set, the group is taken off the board.
   procedure Walk (P      : in out Position;
                   Pt     : Point;
                   Remove : Boolean;
                   Size   : out Natural;
                   Libs   : out Natural)
   is
      Stone : constant Cell := Cell_At (P, Pt);
      Seen  : Marks := [others => False];   --  stones of the group
      Lib   : Marks := [others => False];   --  liberties already counted
      Todo  : Stack := [others => 0];
      Top   : Natural := 0;
      Cur   : Point;
      N     : Point;
   begin
      Size := 0;
      Libs := 0;
      if Stone = Empty then
         return;
      end if;
      Seen (Pt) := True;
      Top := 1;
      Todo (1) := Pt;
      while Top > 0 loop
         Cur := Todo (Top);
         Top := Top - 1;
         Size := Size + 1;
         for I in 1 .. Neighbour_Count (Cur) loop
            N := Neighbour (Cur, I);
            if Cell_At (P, N) = Empty then
               if not Lib (N) then
                  Lib (N) := True;
                  Libs := Libs + 1;
               end if;
            elsif Cell_At (P, N) = Stone and then not Seen (N) then
               Seen (N) := True;
               Top := Top + 1;
               Todo (Top) := N;
            end if;
         end loop;
      end loop;
      if Remove then
         for Q in Point loop
            if Seen (Q) then
               Set_Cell (P, Q, Empty);
            end if;
         end loop;
      end if;
   end Walk;

   function Group_Size (P : Position; Pt : Point) return Natural is
      Copy : Position := P;
      Size, Libs : Natural;
   begin
      Walk (Copy, Pt, False, Size, Libs);
      return Size;
   end Group_Size;

   function Liberties (P : Position; Pt : Point) return Natural is
      Copy : Position := P;
      Size, Libs : Natural;
   begin
      Walk (Copy, Pt, False, Size, Libs);
      return Libs;
   end Liberties;

   procedure Play (P        : in out Position;
                   Pt       : Point;
                   Result   : out Verdict;
                   Captured : out Natural)
   is
      Me      : constant Color := P.To_Move;
      Enemy   : constant Cell := Stone_Of (Opponent (Me));
      Q       : Position := P;
      N       : Point;
      Taken   : Point_Or_None := No_Point;   --  the stone a 1-capture took
      Size    : Natural;
      Libs    : Natural;
   begin
      Captured := 0;
      if Cell_At (P, Pt) /= Empty then
         Result := Occupied;
         return;
      end if;
      if Pt = P.Ko then
         Result := Ko_Barred;
         return;
      end if;
      Set_Cell (Q, Pt, Stone_Of (Me));
      for I in 1 .. Neighbour_Count (Pt) loop
         N := Neighbour (Pt, I);
         if Cell_At (Q, N) = Enemy then
            Walk (Q, N, False, Size, Libs);
            if Libs = 0 then
               Walk (Q, N, True, Size, Libs);
               Captured := Captured + Size;
               Taken := N;
            end if;
         end if;
      end loop;
      Walk (Q, Pt, False, Size, Libs);
      if Libs = 0 then
         Captured := 0;
         Result := Suicide;
         return;
      end if;
      --  Simple ko: a lone stone that took exactly one stone and now has
      --  that point as its only liberty may not be retaken at once.
      if Captured = 1 and then Size = 1 and then Libs = 1 then
         Q.Ko := Taken;
      else
         Q.Ko := No_Point;
      end if;
      Q.Prisoners (Me) := Q.Prisoners (Me) + Captured;
      Q.Last_Move := Pt;
      Q.Passes := 0;
      Q.To_Move := Opponent (Me);
      P := Q;
      Result := Ok;
   end Play;

   function Check (P : Position; Pt : Point) return Verdict is
      Copy     : Position := P;
      Result   : Verdict;
      Captured : Natural;
   begin
      if Cell_At (P, Pt) /= Empty then
         return Occupied;
      elsif Pt = P.Ko then
         return Ko_Barred;
      end if;
      Play (Copy, Pt, Result, Captured);
      return Result;
   end Check;

   procedure Pass (P : in out Position) is
   begin
      P.Ko := No_Point;
      P.Passes := P.Passes + 1;
      P.Last_Move := No_Point;
      P.To_Move := Opponent (P.To_Move);
   end Pass;

   function Is_Own_Eye (P : Position; Pt : Point; C : Color) return Boolean
   is
   begin
      if Cell_At (P, Pt) /= Empty then
         return False;
      end if;
      for I in 1 .. Neighbour_Count (Pt) loop
         if Cell_At (P, Neighbour (Pt, I)) /= Stone_Of (C) then
            return False;
         end if;
      end loop;
      return True;
   end Is_Own_Eye;

end Go.Rules;
