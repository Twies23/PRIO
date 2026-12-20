# Retribution Paladin (70)

`Spec_Retribution.lua`, tests in `tests/test_ret.lua`. Built Sep 5-9 (0.8.1 to 0.9.15)
and shipped in **v0.10.0**. Marked "fully done" in the wiki. Build: **Herald of the Sun**.
No hero split. `priority = { st, cleave = aoe, aoe }`.

## Signal reality

- **Holy Power is discrete** (PowerType 9), so 5-HP dumps and 3-HP spends are exact.
  `ResourceCost` (finishers cost 3) and `ResourceDelta` (BoJ +2, Wake +3, Toll +3,
  Judgment +1, HoW +1) shape the queue.
- **No fillers** (`fillers = {}`). The user's rule: "everything has a cd or a cost." A
  filler that reads ready gets picked in every slot. That, plus a passive-ID bug, caused
  "HoW three times in a row".
- **Hammer of Wrath (24275)** is what Judgment (20271) becomes during Avenging Wrath. They
  share charges and the button 1-for-1. The game tracks the cooldown on whichever spell is
  **active**, so `overrideReads = true` reads readiness, charges and usable through
  `GetOverrideSpell`. HoW has its **own rows** on 24275 (the user didn't want it merged
  into Judgment). 24275 reads not-known outside Wings, which is why `knownAlias` and
  `keybindAlias` map 24275 to 20271. `overrideDisplay` shows the right icon. Failed IDs:
  1241288 (the free passive, never reports a cooldown) and 20271 as the HoW row (never
  dims in Wings). Buff 1241410 ("HoW can be cast") is tracked for flash and debug.
- Procs **Divine Arbiter** (1306161) and **Art of War** (406064, the 2-stack count is
  unreadable) are read via the CDM or the button glow, as the presets "Divine Arbiter
  proc" and "Art of War proc".
- **Empyrean Legacy** (387170) is tracked plus a preset, but has **no rotation line yet**.
- `cooldownTrack`: Avenging Wrath 60, Execution Sentence 60, Divine Toll 60 (−30 with
  Quickened Invocation 379391, the only modifier), Wake of Ashes 30.
- Picks that are on cooldown or unaffordable are dimmed.

## Lists

The defaults are the user's tuned dumps (0.9.12) plus the HoW changes. Builders carry
explicit `cdReady(self)` gates. The logs (Repláy, Grómm, Poloqq) showed **Judgment and
Blade of Justice** are core HP builders that the simplified guide omits, so they were added
at the bottom. **Crusading Strikes** (408385) is the auto-attack replacement and is
deliberately excluded.

## Key IDs

Avenging Wrath 31884, Execution Sentence 343527, Divine Storm 53385, Final Verdict 383328,
Wake of Ashes 255937, Divine Toll 375576, Blade of Justice 184575, Hammer of Wrath 24275,
Judgment 20271, Divine Arbiter 1306161, Art of War 406064, HoW-castable buff 1241410,
Empyrean Legacy 387170, Quickened Invocation 379391, Crusading Strikes 408385.
