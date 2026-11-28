--  The integer-only host ABI (D-004). Everything crossing to the host is a
--  32-bit integer; no strings, floats or records. The host (item 2's page)
--  calls ce_init first (the wasm has no binder). One game state is owned
--  here; the core packages below it have no globals.
--
--  Points are Row * size + Col, with Col 0 = A and Row 0 = the bottom line.
--  Stones: 0 empty, 1 black, 2 white. Colours: 0 black, 1 white.
--  Sides in ce_clock and ce_stones: 0 black, 1 white. Clocks are in ms.
--  Out-of-range arguments return -1; they never raise.
package Go.API is

   function Ce_Version return Integer
     with Export, Convention => C, External_Name => "ce_version";
   --  Version_Major * 1000 + Version_Minor.

   procedure Ce_Init
     with Export, Convention => C, External_Name => "ce_init";

   procedure Ce_New_Game (Seed : Integer)
     with Export, Convention => C, External_Name => "ce_new_game";

   function Ce_Seed return Integer
     with Export, Convention => C, External_Name => "ce_seed";

   function Ce_Board_Size return Integer
     with Export, Convention => C, External_Name => "ce_board_size";

   function Ce_Stone_At (Pt : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_stone_at";

   function Ce_Side_To_Move return Integer
     with Export, Convention => C, External_Name => "ce_side_to_move";

   function Ce_Stones (Side : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_stones";

   function Ce_Star_Count return Integer
     with Export, Convention => C, External_Name => "ce_star_count";

   function Ce_Star_Point (I : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_star_point";

   function Ce_Komi_X10 return Integer
     with Export, Convention => C, External_Name => "ce_komi_x10";
   --  Default komi in tenths (65 = 6.5).

   function Ce_Clock (Side : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_clock";
   --  Milliseconds left. Item 2: the full 10 minutes, the clocks do not
   --  run yet (legal play and flag fall are item 4).

   function Ce_Last_Move return Integer
     with Export, Convention => C, External_Name => "ce_last_move";
   --  The last point played, or -1.

   --  Position loading (tests, and later SGF replay): raw, no rules.
   function Ce_Set_Stone (Pt : Integer; Stone : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_set_stone";
   --  1 if done, 0 if the arguments were out of range.

   function Ce_Set_Last_Move (Pt : Integer) return Integer
     with Export, Convention => C, External_Name => "ce_set_last_move";
   --  Pt in 0 .. points-1, or -1 to clear. 1 if done, else 0.

end Go.API;
