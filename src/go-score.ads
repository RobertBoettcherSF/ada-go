--  Chinese (area) scoring, item 7 (v0.5): a side's area is its stones
--  plus the empty regions that touch only its stones. The board is scored
--  AS IT STANDS: there is no dead-stone marking. That is exact for games
--  that Auto (or the search) played out, because they pass only when every
--  remaining move would fill one of their own eyes, so dead groups have
--  been captured by then. In a human game, stones left on the board count
--  as alive (DESIGN.md, section 14, lists the limits). Komi is in tenths.
with Go.Types; use Go.Types;
with Go.Board; use Go.Board;

package Go.Score is

   type Area_Pair is array (Color) of Natural;

   --  Stones plus single-coloured empty regions, per side. Empty regions
   --  that touch both colours (dame, seki liberties) count for nobody.
   function Area (P : Position) return Area_Pair
     with Pre => Is_Valid (P);

   --  (Black area - White area) * 10 - Komi_X10: > 0 Black wins, < 0
   --  White wins, 0 a draw (jigo; impossible with a half-point komi).
   function Score_X10 (P : Position; Komi_X10 : Natural) return Integer
     with Pre => Is_Valid (P);

end Go.Score;
