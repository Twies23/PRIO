# Testing and tools

## Headless test suite (`tests/`)

```powershell
python tests/run.py
```

- Needs Python with **`lupa`** (`python -m pip install lupa`), which bundles Lua 5.5.
- Exit codes: `0` all pass, `1` failures, `2` Lua error. It prints
  `=== PRIO tests: N passed, M failed ===` and then the CDM-read check result.
- State on 2026-12-19: **422 Lua tests pass, plus all 42 CDM-read checks.**
- `tests/harness.lua` builds a **mocked WoW and `PRIO.API`** with a mutable state table
  `H.S` (known spells, ready, usable, charges, glows, tracked auras, power, runes,
  overrides, target auras, stealth, pet, …) and `H.reset()`. It loads the **real**
  `Engine.lua` and spec files with the `(ADDON, PRIO)` varargs and calls
  `Engine:OnSpecChanged()`. Lua 5.5 shims: `unpack = table.unpack`.
- `tests/main.lua` is the tiny assert framework (`test`, `eq`, `truthy`, `falsy`,
  `evalClause`) and `dofile`s each suite. **Add new suites there.**
- Suites: conditions, hero detection (WW, Arms), Arms stacks and Executioner's Precision,
  Outlaw stage, Opportunity and supercharge, queue behavior, Devourer (cooldown resets,
  souls, meta), BM, MM, Ret, **Blood (the largest, about 1600 lines)**, Assassination,
  Subtlety, condtest, Elemental, **spec contract**, and encounter.
- `tests/test_cdm_reads.py` loads the **real `API.lua`** against simulated Cooldown Viewer
  frames (the Lua harness mocks API, so this is the only coverage of the CDM reads).
- What it doesn't cover: UI code (Options, Display, Setup), real frame behavior, and
  anything secret-value-specific. A spec can pass every rotation test and still be
  unselectable in Options. That's why the contract test exists.
- Harness gotchas: every spell is "known" by default, so set `S.known[id] = false` to
  model talents you don't have. Stealth must be `usable[1784] = false` in combat.

**Rules:** run the suite before and after every engine or spec change, add a regression
test for each fix, and gate releases on the exit code explicitly. In the past a `&&` chain
let 0.10.4-alpha ship with a failing test.

## Rotation simulator (`tools/sim.py` + `tools/sim.lua`)

```powershell
python tools/sim.py
```

This drives the real `Engine:Evaluate()` through a modelled **Assassination** fight. It
reports DoT uptimes, combo-point waste, energy stalls, Darkest Night cycling, and casts per
minute against reference M+ logs. It assumes a player who follows PRIO and waits when the
primary is unaffordable. Only **relative** comparisons are trustworthy (there are no damage
formulas).

Other simulators were built in **scratchpad folders that no longer exist**:

- The Windwalker Conduit sim (`sim/engine_bridge.py`, `world.py`, `run_sim.py`, `ab.py`, and
  **`agree.py`**, which replays roughly 3,400 real pro decision points through the engine
  and scores agreement).
- The Arms replay (`fetch.py`, `state.py`, `replay.py`, `analyze.py`, Oct 14).

To rebuild one, follow the same pattern: load the harness through lupa, set `H.S` from log
state at each cast, call `Evaluate`, and compare the primary to the pro's actual next cast.

## Warcraft Logs tooling

- **`warcraftlogs` Claude Code plugin** (MCP server). Source is at
  `C:\Users\twies\Projects\warcraftlogs-mcp`. Tools: `wcl_report`, `wcl_actors`,
  `wcl_abilities`, `wcl_events` (paged), `wcl_table`, `wcl_cast_sequence`,
  `wcl_report_rankings`, `wcl_zones`, `wcl_top_rankings`, `wcl_character`, `wcl_graphql`,
  `wcl_rate_limit`. They accept report URLs with `?fight=N&source=M`. `/warcraftlogs:install`
  sets up the `.env`. Prefer this over writing new fetch code.
- `tools/wcl.py <report|url> [player]` is the older committed fetcher (coarse). It reads
  `tools/.wcl_creds`. **Never print those credentials.**
- The `tools/fight7_casts.txt` scratch output is gitignored.

### Log-analysis method (what worked)

1. Pick reference logs: top rankings for the spec and hero tree on a current dungeon or
   boss. Scope everything to **one fight and one source ID**.
2. **Sequence**: opener (first ~14 casts), "ability immediately after X" (for example,
   Windwalker pros follow Zenith with Fists of Fury about 80% of the time), and burst order.
3. **Resource**: cast events carry Energy (the pre-cost snapshot) but not Chi. Chi gains
   are exact in `events(dataType: Resources)` (`resourcechange`, type 12 = Chi, 3 =
   Energy, with `waste`). Spends aren't logged, so reconstruct with a cost model
   **anchored** by waste events and castability floors.
4. **Rates**: casts per minute per ability, cooldown cadence, charge dumps, ratios.
5. **Replay through the engine** (agreement percentage, precision and recall per ability)
   before changing lists. A/B list variants in the sim. The objective the user wants is
   damage per GCD, ST and AoE both.
6. Logs record **combat-log aura IDs**, which differ from the CDM IDs. Use logs for
   behavior only and build specs from `/prio tracked`.
7. Always read target HP on the **cast's own target**. An Arms analysis once mis-read a
   Sweeping Strikes copy on another target.
8. When the user followed PRIO exactly, their cast stream **is** PRIO's output, so compare
   it against the pro decision function directly.

Regime-tag casts by the number of distinct targets hit within ±3 s (ST vs AoE). Pets
(Xuen) come from `masterData.actors{petOwner}`.

## In-game testing checklist the user expects

For any build meant for testing, give a numbered table with columns setup, action,
expected and validates. Typical checks: no Lua error spam (BugSack), the primary is
correct with ready cooldowns, the queue fills to 3 and doesn't repeat single-use spells,
mode switching at the target counts, Setup shows the right items, and the condition dots
are correct. Test on **tank dummies with aggro tables** or real mobs, not plain dummies.
