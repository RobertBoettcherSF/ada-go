--  SplitMix64 (Steele, Lea, Flood 2014): small, fast, and the same numbers
--  on every target, so a seed replays the same Auto game. The state is
--  passed in; there are no globals.
with Interfaces; use Interfaces;

package Go.Random is

   subtype State is Unsigned_64;

   function Seeded (Seed : Natural) return State;

   procedure Next (S : in out State; R : out Unsigned_64);

   --  A number in 0 .. N - 1.
   procedure Below (S : in out State; N : Positive; R : out Natural)
     with Post => R < N;

end Go.Random;
