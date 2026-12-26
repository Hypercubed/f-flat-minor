-- Fbm.EffectMacroTests: elaboration checks for `fbm_effect` shapes
-- that assert FALSE Spec statements about `[Tok.dup]` as axioms.
-- These live here (not in `Fbm.EffectMacro`) so the false axioms do
-- not pollute the imported library: `Fbm.lean` imports
-- `Fbm.EffectMacro`, and the generated prelude imports `Fbm`, so
-- anything asserted in `Fbm.EffectMacro` sits in every importing
-- proof's environment. This file is NOT imported by the library;
-- run it standalone (`lake env lean Fbm/EffectMacroTests.lean`) to
-- verify the macro still accepts these shapes.
import Fbm.EffectMacro

fbm_effect unit_sum_test [Tok.dup] @by-axiom "unit test sum" : .. R == (List.sum R)
fbm_effect unit_reduce_test [Tok.dup] with (B_body : List Tok) (hlookupQB : lookup defs QB = some B_body) @by-axiom "unit test reduce" : .. R QB == (Fbm.reduceFn B_body defs R)
fbm_effect unit_foldr_tworest_test [Tok.dup] with (B_body : List Tok) (hlookupQB : lookup defs QB = some B_body) @by-axiom "unit test foldr two rests" : .. F .. E QB Z == .. F (Fbm.foldrFn B_body defs E (Z))
