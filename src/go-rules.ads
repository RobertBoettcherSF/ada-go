--  The rules of play (item 4): groups and liberties, captures, simple ko,
--  suicide and passing. Area scoring and positional superko come later
--  (items 7 and 6). Flood fills use fixed arrays and an explicit stack: no
--  heap, no recursion.
with Go.Types; use Go.Types;
with Go.Board; use Go.Board;

package Go.Rules is

   --  Why a move was refused (Ok when it was played).
   type Verdict is (Ok, Occupied, Ko_Barred, Suicide);

   --  Stones in the group through Pt (0 if Pt is empty).
   function Group_Size (P : Position; Pt : Point) return Natural
     with Pre => Is_Valid (P);

   --  Distinct empty points next to the group through Pt; a liberty shared
   --  by several stones of the group counts once. 0 if Pt is empty.
   function Liberties (P : Position; Pt : Point) return Natural
     with Pre => Is_Valid (P);

   --  Plays a stone for the side to move. Captures every neighbouring
   --  enemy group left without liberties; refuses an occupied point, the
   --  ko point, and suicide (a move that leaves its own group without
   --  liberties and captures nothing). On a refusal P is unchanged.
   procedure Play (P        : in out Position;
                   Pt       : Point;
                   Result   : out Verdict;
                   Captured : out Natural)
     with Pre  => Is_Valid (P),
          Post => Is_Valid (P)
                  and then (if Result /= Ok then P = P'Old)
                  and then (if Result = Ok then
                              P.To_Move = Opponent (P'Old.To_Move)
                              and then P.Last_Move = Pt
                              and then P.Passes = 0);

   --  Would Play accept Pt? (P is not changed.)
   function Check (P : Position; Pt : Point) return Verdict
     with Pre => Is_Valid (P);

   function Is_Legal (P : Position; Pt : Point) return Boolean is
     (Check (P, Pt) = Ok)
     with Pre => Is_Valid (P);

   --  The side to move passes: the ko bar lifts, the pass count grows.
   procedure Pass (P : in out Position)
     with Pre  => Is_Valid (P),
          Post => Is_Valid (P) and then P.Passes = P'Old.Passes + 1
                  and then P.Ko = No_Point and then P.Last_Move = No_Point
                  and then P.To_Move = Opponent (P'Old.To_Move);

   --  A simple eye of C: Pt is empty and every neighbour is a C stone.
   --  The random Auto player never fills one (so its games end).
   function Is_Own_Eye (P : Position; Pt : Point; C : Color) return Boolean;

end Go.Rules;
