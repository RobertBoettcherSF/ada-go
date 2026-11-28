package body Go.Score is

   function Area (P : Position) return Area_Pair is
      type Marks is array (Point) of Boolean;
      type Stack is array (1 .. Max_Points) of Point;
      Seen   : Marks := [others => False];
      Todo   : Stack;
      Top    : Natural;
      Cur, N : Point;
      Result : Area_Pair := [others => 0];
      Region : Natural;
      Near_B, Near_W : Boolean;
   begin
      for Pt in 0 .. Last (P) loop
         case Cell_At (P, Pt) is
            when Black_Stone => Result (Black) := Result (Black) + 1;
            when White_Stone => Result (White) := Result (White) + 1;
            when Empty =>
               if not Seen (Pt) then
                  --  Flood the empty region through Pt.
                  Seen (Pt) := True;
                  Top := 1;
                  Todo (1) := Pt;
                  Region := 0;
                  Near_B := False;
                  Near_W := False;
                  while Top > 0 loop
                     Cur := Todo (Top);
                     Top := Top - 1;
                     Region := Region + 1;
                     for I in 1 .. Neighbour_Count (P.Size, Cur) loop
                        N := Neighbour (P.Size, Cur, I);
                        case Cell_At (P, N) is
                           when Black_Stone => Near_B := True;
                           when White_Stone => Near_W := True;
                           when Empty =>
                              if not Seen (N) then
                                 Seen (N) := True;
                                 Top := Top + 1;
                                 Todo (Top) := N;
                              end if;
                        end case;
                     end loop;
                  end loop;
                  if Near_B and then not Near_W then
                     Result (Black) := Result (Black) + Region;
                  elsif Near_W and then not Near_B then
                     Result (White) := Result (White) + Region;
                  end if;
               end if;
         end case;
      end loop;
      return Result;
   end Area;

   function Score_X10 (P : Position; Komi_X10 : Natural) return Integer is
      A : constant Area_Pair := Area (P);
   begin
      return (A (Black) - A (White)) * 10 - Komi_X10;
   end Score_X10;

end Go.Score;
