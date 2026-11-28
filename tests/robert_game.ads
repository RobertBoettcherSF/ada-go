--  Robert's v0.3 game (28 Nov 2026, seed 241619634, 9x9, both sides
--  Auto): 216 plies of capture / recapture with single passes in between
--  that never ended. SGF moves, from tests/games/v0.3-robert-216.txt. The
--  smoke replays it to show where positional superko stops the cycle.
package Robert_Game is
   pragma Pure;
   Moves : constant String :=
       ";B[ad];W[gg];B[bh];W[ee];B[ci];W[dg];B[gd];W[ca];B[eh];W[fd];B[e"
     & "i];W[hc];B[hh];W[ff];B[ed];W[be];B[ba];W[da];B[ab];W[hi];B[he];W"
     & "[ii];B[dc];W[ag];B[ae];W[bi];B[fb];W[bc];B[cd];W[df];B[bf];W[cf]"
     & ";B[gi];W[fa];B[bg];W[ge];B[ai];W[ah];B[ac];W[hf];B[cb];W[if];B[f"
     & "g];W[ce];B[af];W[fc];B[ia];W[di];B[hb];W[eg];B[gc];W[fi];B[fh];W"
     & "[ec];B[bb];W[eb];B[ie];W[ig];B[ib];W[cc];B[ic];W[ah];B[hg];W[gh]"
     & ";B[de];W[ha];B[cg];W[bi];B[dh];W[dd];B[gf];W[bd];B[id];W[ag];B[h"
     & "d];W[db];B[ga];W[gh];B[ai];W[fi];B[ih];W[hf];B[gi];W[gg];B[hi];W"
     & "[gb];B[ah];W[ha];B[gf];W[ig];B[if];W[gg];B[gh];W[];B[ga];W[];B[f"
     & "e];W[ha];B[ef];W[];B[ga];W[ff];B[fb];W[ge];B[ea];W[];B[fe];W[fa]"
     & ";B[ef];W[gb];B[];W[ff];B[fb];W[ge];B[ea];W[];B[fe];W[fa];B[ef];W"
     & "[gb];B[];W[ff];B[fb];W[ge];B[ea];W[];B[fe];W[fa];B[ef];W[gb];B[]"
     & ";W[ff];B[fb];W[ge];B[ea];W[];B[fe];W[fa];B[ef];W[gb];B[];W[ha];B"
     & "[];W[ff];B[ga];W[ge];B[fb];W[];B[ea];W[];B[fe];W[fa];B[ef];W[gb]"
     & ";B[];W[ha];B[];W[ff];B[ga];W[ge];B[fb];W[];B[ea];W[];B[fe];W[fa]"
     & ";B[ef];W[gb];B[];W[ff];B[fb];W[ge];B[ea];W[];B[fe];W[fa];B[ef];W"
     & "[gb];B[];W[ha];B[];W[ff];B[ga];W[ge];B[fb];W[];B[fe];W[gb];B[ef]"
     & ";W[ha];B[];W[ff];B[ga];W[ge];B[fb];W[];B[fe];W[gb];B[ef];W[ha];B"
     & "[];W[ff];B[ga];W[ge];B[fb];W[];B[ea];W[];B[fe];W[fa];B[ef];W[gb]"
     & ";B[];W[ha];B[];W[ff]";
end Robert_Game;
