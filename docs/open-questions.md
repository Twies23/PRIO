# Open questions, unreleased work, known gaps

## Unreleased work in the working copy

The retail folder is **ahead of v1.4.0** (the GitHub `main` / tag). This was compared on
2026-12-19 with a fresh clone. Changed files: `API.lua`, `Core.lua`, `Debug.lua`,
`Engine.lua` (about 1100 changed lines), `Options.lua`, `UI.lua`, `Spec_Blood.lua`,
`PRIO.toc` (adds `ResourceDebug.lua`), `tests/harness.lua` and `tests/test_blood.lua`.
`ResourceDebug.lua` is new. All of it is Blood DK work from Nov 28 to Dec 1:

- Blood Boil charge tracking. "At max charges" and "Recharging" conditions.
- Bone Shield exact count from max health (`spec.healthStacks`), cap inference, and "Bone
  Shield lost (5s)" pressure conditions. The user's 15-row San'layn list with refill at 5.
- Time-aware look-ahead (`timeAwareQueue`) for rune-starved queues.
- Low-health conditions (`lowHealth` screen flash, `healthPulse` Audio Assist).
- Runic Power tracking from Audio Assist line crossings (`resourceLines`,
  `resourceLineMin`) and floating combat text energize ticks (`energizeTick`), plus the
  `/prio resourcedebug` window.
- The "Blizzard suggests" (`assistSuggests`) condition.
- Death Pact added to the picker. Condition menu cleanup (`condHide`).
- The probe log window and the long list of probe commands.
- Blood `defaultsRevision` is now 7.
- `CHANGELOG.md` / `Changelog.lua` differ only by one wording fix in the 1.4.0 entry.
  **There's no changelog entry yet for the work above.**

Status: **422 tests pass**, but most of this has **never been checked in game**. Each
change in that session ended with "hasn't been checked in game". Treat it as needing an
in-game pass before release. The user set Audio Assist "Say Your Runic Power" by hand.
The intended setting is **Every 30%**, volume 0, throttle 0.

## Small bugs found while writing these docs

- **`/prio audiosetup N` ignores N.** `SlashCmdList.PRIO` strips all whitespace before
  matching (`raw:lower():gsub("%s+", "")`), so `"audiosetup 20"` becomes
  `"audiosetup20"`. That matches neither branch and falls through to opening Options. Plain
  `/prio audiosetup` (30%) works. The fix is to match `^audiosetup%d*$` or parse `raw`.
- `docs/` isn't in the `.pkgmeta` ignore list, so these docs would ship in the CurseForge
  zip. `docs/encounter-planner.md` already did.
- A comment in `Spec_Blood.lua` (the `energizeTick` / `resourceLines` block) says "Audio
  Assist Every 20%", but the session settled on 30%.

## Open per spec

- **Elemental**: OK. Possible open item: Farseer ancestor and Overload Maelstrom
  generation are unmodelled. That's harmless now that spenders gate on the
  insufficient-power flag.
- **Enhancement**: a stub. Best-guess IDs, never verified or tuned. Maelstrom Weapon
  stacks are secret.
- **Arms**: Colossus parked. The Oct 14 log review found list issues the user held off
  on: unconditional Sweeping Strikes, no Mortal Strike-in-Bladestorm row, AoE lacking
  Heroic Strike, execute ordering. The user then rewrote lists. Check the current defaults
  before assuming. Crushing Combo free Cleaves aren't modelled.
- **Windwalker**: the Conduit ST list is still the long accreted one, and the user might
  rewrite it like the AoE one. Icon 3 consistency is about 25-30%. Virtual cooldown
  timers in the look-ahead (BoK CDR, HoJS) aren't done. Shado-Pan's Zenith→Fists pairing
  isn't encoded (the user was offered it but didn't decide).
- **Outlaw**: Fatebound real defaults (it's still a Trickster clone) and a positive
  Fatebound keystone ID. Energy pooling not modelled (deliberately). The tier-3 RtB read is
  impossible.
- **Assassination**: waiting for the user's in-game rework of both lists. The Crimson
  Tempest to Fan of Knives handoff is a proxy. The Improved Garrote snapshot is
  unreadable. Amplifying Poison's interaction with Envenom is unverified. Empowering Venom
  1293316's source is unknown.
- **Subtlety**: Deathstalker aura IDs unverified on Sub. Trickster pre-Dance setup isn't
  modelled. ResourceDelta ignores Shadow Techniques. `GetUnitChargedPowerPoints` could give
  a real supercharge read (not tried).
- **Beast Mastery**: Withering Fire ID (471877) unverified. Deathblow read via glow. Is
  the Hunter's Mark CDM read per target? Cobra Fang 4-set lines are untested.
- **Marksmanship**: the user says "not tuned". Hunter's Mark line left inert pending the
  per-target CDM test. Dark Ranger is a first pass. Trick Shots talent ID needs checking in
  the editor.
- **Retribution**: Empyrean Legacy is tracked but has no rotation line (it was offered).
  Prediction is "a little tough".
- **Devourer**: experimental. The user is still building lists. Void-Scarred shouldn't
  cast Reap (not enforced). Risk: if Void Meta's 50-soul requirement reports
  `insufficientPower`, `softPowerUsable` could surface it early. Check with `/prio usable`.
- **Blood**: Deathbringer is untested in game (Method's list). Exterminate ID is TBD. The
  Runic Power model is new and unverified in game. Essence of the Blood Queen stacks are a
  prediction.

## Feature-level open items

- **Encounters**: barely used in game and never visually tested in a real raid. Not yet
  built: a scrubbable or draggable timeline (the user wanted Lorrgs-style drag), phase
  bands, a live MRT saved-variable read (paste box only), occurrence times for phases, and
  a Display badge for the "Boss plan" primary. `E.RAID_ALLOW` needs editing each tier
  (it's currently Venomous Abyss 3004 and Midnight Lairs 2987).
- **Condition Test panel** (`CondTest.lua`) is experimental. To roll it back, delete
  `CondTest.lua` and `tests/test_condtest.lua`, remove its line from `PRIO.toc`, the
  `condtest` branch in Core.lua's slash handler, and the `test_condtest` `dofile` in
  `tests/main.lua`. The tracked-only editor filtering (1.3.4) is separate and should stay.
- **`C_Secrets.ShouldAurasBeSecret()`** could tidy up the out-of-combat vs combat aura
  logic. Not used yet.
- **Survival Hunter** and all other classes aren't started.
- **The GitHub wiki** is behind. It has no Assassination, Subtlety or Blood pages.
- Options pages rebuild their widgets on every switch (a minor, known leak since v0.1).

## Tested and rejected (don't redo without new evidence)

- Windwalker: `nearCapAt` 100→120 (neutral); holding WDP when Xuen < 20 s (worse); a
  1-charge Zenith dump at Tigereye ≥ 25 (never fires).
- Outlaw: the Opportunity 3/6 count from the CDM (phantom 6); visibly rendering an
  AuraContainer from scratch three times (it later worked when copied from
  RollTheBonesSlots).
- Elemental: gating on predicted Maelstrom.
- Arms: an inferred Sudden Death count.
- Assassination: "Tracked Bars required" and "find the separate aura ID" as general fixes.
- MM: flipping the Hunter's Mark line default again on a guess.
- Blood: anchoring the RP estimate too aggressively (it caused drift). The
  unanchored "casts + ticks only" row exists for comparison.
