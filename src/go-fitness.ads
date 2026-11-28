--  Move fitness (v0.6, item 4): integer terms that guide MCTS (a prior
--  and a decaying UCT bonus) and the playout policy. The move played is
--  still the most visited root child; fitness is not the player (except
--  in the optional greedy Fast path, ?engine=fit).
--
--  Every term and weight was OK'd by Robert (28 Nov 2026, Europe/Berlin)
--  at the starting values in PLAN-v0.6-fitness.md.
--
--  Web-safe: no heap, no floats, no exception handlers; Score_Move is a
--  procedure because it uses Scratch for floods (functions have no side
--  effects).
with Go.Types;  use Go.Types;
with Go.Search; use Go.Search;

package Go.Fitness is

   --  Prior_Scale: UCT bonus = Fit * Prior_Scale / (Visits + 1).
   Prior_Scale : constant := 8;

   type Term_Id is
     (Capture, Escape, Self_Atari, Eye_Fill, Libs_After,
      Line, Connect, Cut, Influence, Last);
   type Weight_Set is array (Term_Id) of Integer;
   type Term_Values is array (Term_Id) of Integer;

   --  Starting weights (Robert's OK). Line is the 1st-line penalty (the
   --  other lines and the last-move mid bonus are fixed in the body, and
   --  scale with this when it is 0: all of T6 is off). Cut is separate
   --  from Connect. Eye_Fill is the false-eye penalty magnitude.
   Default_Weights : constant Weight_Set :=
     [Capture    => 8,
      Escape     => 8,
      Self_Atari => 12,
      Eye_Fill   => 30,
      Libs_After => 2,
      Line       => 40,    --  magnitude of the 1st-line penalty
      Connect    => 4,
      Cut        => 5,
      Influence  => 1,
      Last       => 4];

   procedure Reset_Weights;
   procedure Set_Weights (W_New : Weight_Set);
   function Current_Weights return Weight_Set;

   --  Fit of a point on B for B.To_Move. Pt must be empty. Pass is scored
   --  as 0 by the caller (this is for a stone).
   procedure Score_Move (S   : in out Scratch;
                         B   : Fast_Board;
                         Pt  : Point;
                         Fit : out Integer)
     with Pre => On_Board (B.Size, Pt);

   --  The same, also filling the per-term values (for tests).
   procedure Score_Terms (S     : in out Scratch;
                          B     : Fast_Board;
                          Pt    : Point;
                          Terms : out Term_Values;
                          Fit   : out Integer)
     with Pre => On_Board (B.Size, Pt);

   --  True when the stone would leave its group with at most one liberty
   --  and would capture nothing (the playout policy skips these when
   --  another legal point exists).
   procedure Is_Self_Atari (S   : in out Scratch;
                            B   : Fast_Board;
                            Pt  : Point;
                            Yes : out Boolean)
     with Pre => On_Board (B.Size, Pt);

end Go.Fitness;
