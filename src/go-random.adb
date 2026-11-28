package body Go.Random is

   function Seeded (Seed : Natural) return State is
     (Unsigned_64 (Seed) * 16#9E37_79B9_7F4A_7C15# + 16#2545_F491#);

   procedure Next (S : in out State; R : out Unsigned_64) is
      Z : Unsigned_64;
   begin
      S := S + 16#9E37_79B9_7F4A_7C15#;
      Z := S;
      Z := (Z xor Shift_Right (Z, 30)) * 16#BF58_476D_1CE4_E5B9#;
      Z := (Z xor Shift_Right (Z, 27)) * 16#94D0_49BB_1331_11EB#;
      R := Z xor Shift_Right (Z, 31);
   end Next;

   procedure Below (S : in out State; N : Positive; R : out Natural) is
      X : Unsigned_64;
   begin
      Next (S, X);
      R := Natural (X mod Unsigned_64 (N));
   end Below;

end Go.Random;
