# Marksmanship Hunter (254)

`Spec_Marksmanship.lua`, tests in `tests/test_mm.lua`. Rebuilt on Aug 31 (0.6.x) and
pushed stable. The **Sentinel** default is the user's tuned list, but the user said "I
wouldn't even call Marks tuned." Dark Ranger is a first pass from the guide.

## Hero and modes

Sentinel by default; `IsKnownStrict(BlackArrow 466930)` means Dark Ranger. ST and AoE
(one Sentinel list cloned to both; Hydra Multi-Shot self-gates on 2+). There's no third
variant. The AoE-defining talents are a choice node, **Trick Shots 257621 vs Aspect of
the Hydra 470945**, handled with talent-gated rows.

## Sentinel loop

Spend Precise Shots ASAP, which applies Sentinel's Mark. Aimed Shot into the marked target
procs Lunar Storm. Explosive Shot (Unstable Trigger means 2 casts) and Volley on cooldown.
Trueshot is held for 30 Bullseye. Moonlight Chakram is the Sentinel filler.

## Signal reality and features

- The user's directive: **booleans plus charges** (Aimed Shot). `cooldownTrack` covers
  only **Trueshot** (120 s, −30 s with Calling the Shots 260404) and **Explosive Shot**
  (30 s, `window = 3`: the cooldown starts on the first press, and the second Unstable
  Trigger press within 3 s doesn't restart it).
- Trueshot duration: `auraDurations` 15 s, or 17 s with Can't Miss, Won't Miss 1253830.
- **Moonlight Chakram overrides the Trueshot button** and is usable once per window.
  `cdReady` is always true and the glow isn't an overlay (unreadable), but
  `buffUp(Trueshot 288613)` reads clean. Rows gate on `AND(buffUp(Trueshot),
  [auraRemainMax(Trueshot,7)], predFalse("chakramUsed"))`. The `chakramUsed` flag is
  override-aware (a Trueshot-ID cast while Trueshot is already active is the Chakram
  press). `keybindAlias[1264902] = 288613`. The preset is "Chakram available".
- **Action node** "Target Switch" (`spec.actions.switchTargets`, icon 450908,
  desaturated with a text overlay). It's in the "+ Add ability" picker.
- **Hunter's Mark**: the line is **dropped or inert**. The CDM frame read may not be per
  target, and the target aura API is secret. Rotation debug shows both reads side by side
  (`targetAura` probe). The open test: mark a target, swap to an unmarked one, and see
  which read follows. **Don't flip the default again on a guess.**
- Pet rows gate on `talentYes(Unbreakable Bond 1223323)` (otherwise Lone Wolf).
- The mark ID: Spotter's Mark **1219616** at base, replaced by Sentinel's Mark
  **1266960** with the hero talent. `markUp` / `markDown` read either.

## Key IDs

Aimed 19434, Rapid Fire 257044, Arcane 185358, Steady 56641, Multi-Shot 257620, Explosive
212431, Volley 260243, Trueshot 288613, Kill Shot 53351, Hunter's Mark 257284, Precise
Shots 260240, Trick Shots 257621, Lock and Load 194595, Bullseye 204089, Unstable Trigger
473520, Bulletstorm 389019, Moonlight Chakram 1264902, Black Arrow 466930, Wailing Arrow
392060.
