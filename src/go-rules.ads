--  The rules of play: groups and liberties, captures, simple ko, suicide
--  and passing (item 4), plus a one-pass board analysis that answers
--  "is this point legal, and what board would it make?" in constant time
--  per point, for Auto and for positional superko (item 6, v0.4; the
--  history of boards lives in Go.Game). Area scoring comes in item 7.
--  Flood fills use fixed arrays and an explicit stack: no heap, no
--  recursion. Everything follows the position's live size.
with Interfaces; use Interfaces;
with Go.Types;   use Go.Types;
with Go.Board;   use Go.Board;

package Go.Rules is

   --  Why a move was refused by the board alone (Ok when it is fine).
   type Verdict is (Ok, Occupied, Ko_Barred, Suicide);

   --  Stones in the group through Pt (0 if Pt is empty).
   function Group_Size (P : Position; Pt : Point) return Natural
     with Pre => Is_Valid (P) and then Pt <= Last (P);

   --  Distinct empty points next to the group through Pt; a liberty shared
   --  by several stones of the group counts once. 0 if Pt is empty.
   function Liberties (P : Position; Pt : Point) return Natural
     with Pre => Is_Valid (P) and then Pt <= Last (P);

   --  Plays a stone for the side to move. Captures every neighbouring
   --  enemy group left without liberties; refuses an occupied point, the
   --  ko point, and suicide (a move that leaves its own group without
   --  liberties and captures nothing). On a refusal P is unchanged.
   procedure Play (P        : in out Position;
                   Pt       : Point;
                   Result   : out Verdict;
                   Captured : out Natural)
     with Pre  => Is_Valid (P) and then Pt <= Last (P),
          Post => Is_Valid (P)
                  and then (if Result /= Ok then P = P'Old)
                  and then (if Result = Ok then
                              P.To_Move = Opponent (P'Old.To_Move)
                              and then P.Last_Move = Pt
                              and then P.Passes = 0);

   --  Would Play accept Pt? (P is not changed.)
   function Check (P : Position; Pt : Point) return Verdict
     with Pre => Is_Valid (P) and then Pt <= Last (P);

   function Is_Legal (P : Position; Pt : Point) return Boolean is
     (Check (P, Pt) = Ok)
     with Pre => Is_Valid (P) and then Pt <= Last (P);

   --  The side to move passes: the ko bar lifts, the pass count grows.
   procedure Pass (P : in out Position)
     with Pre  => Is_Valid (P),
          Post => Is_Valid (P) and then P.Passes = P'Old.Passes + 1
                  and then P.Ko = No_Point and then P.Last_Move = No_Point
                  and then P.To_Move = Opponent (P'Old.To_Move);

   --  A simple eye of C: Pt is empty and every neighbour is a C stone.
   --  The random Auto player never fills one.
   function Is_Own_Eye (P : Position; Pt : Point; C : Color) return Boolean
     with Pre => Pt <= Last (P);

   --  One pass over the board: every group with its stones, liberties and
   --  the xor of its stones' Zobrist keys.
   type Group_Map is array (Point) of Natural;          --  0 = no stone
   type Group_Counts is array (1 .. Max_Points) of Natural;
   type Group_Hashes is array (1 .. Max_Points) of Unsigned_64;
   type Analysis is record
      Group  : Group_Map;
      Groups : Natural;
      Stones : Group_Counts;
      Libs   : Group_Counts;
      Keys   : Group_Hashes;
   end record;

   procedure Analyze (P : Position; A : out Analysis)
     with Pre => Is_Valid (P);

   --  What Play would say for Pt, and the board hash it would make, from
   --  an analysis of P (constant time). Agrees with Play (tested).
   procedure Probe (P        : Position;
                    A        : Analysis;
                    Pt       : Point;
                    Result   : out Verdict;
                    New_Hash : out Unsigned_64)
     with Pre => Is_Valid (P) and then Pt <= Last (P);

end Go.Rules;
