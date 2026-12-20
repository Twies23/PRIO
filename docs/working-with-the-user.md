# Working with the user: standing rules and preferences

These come from explicit instructions across many sessions. Where a rule changed over
time, **the latest one is listed**, with the history noted so you aren't confused by old
transcripts.

## Workflow (current, since 2026-11-25)

- **Work directly in the retail folder.**
  `C:\Program Files (x86)\World of Warcraft\_retail_\Interface\AddOns\PRIO` is the only
  working copy. The old "develop in `_ptr_`, then flash or robocopy to retail" workflow is
  **retired**. Don't touch the PTR folder.
- **Don't cut releases unless asked.** No alpha tag after every change. Stop at "edited
  and tested" and wait for the user to say "cut a release" or "push stable".
  (History: from August to October every change shipped as a `vX.Y.Z-alpha` tag and was
  synced to retail with pre-authorization. That ended on 2026-11-25.)
- The retail folder **isn't a git repo**. Releasing means cloning GitHub, copying the
  folder over and committing. See [release-process.md](release-process.md).

## Engineering rules

- **Run `python tests/run.py` before and after** any engine or spec change. Baseline green,
  still green afterwards, and **add a test that would have caught the bug** you're fixing.
  Gate any release on the exit code explicitly (don't rely on `&&` chains).
- **Resetting defaults must be per spec.** Never wipe `customPriorities` wholesale. When a
  spec's shipped default list changes, bump **that spec's** `defaultsRevision`. The global
  `PRIO.defaultsRevision` is legacy and no longer prompts.
- **Don't break other specs.** The user regularly says "do not break Elemental or
  Warrior". Engine relaxations must be **opt-in per spec flag**. For example, a global
  `softPowerUsable` once broke Elemental's Maelstrom gating (0.4.0, fixed 0.4.1).
- **Read reference addons before guessing** about Blizzard frame behavior. Diff against a
  spec where the same signal already works (Elemental's Flame Shock is the canonical one).
  Then read how **EllesmereUI** (in the retail AddOns folder) reads those frames. The worst
  session in the project's history (Assassination Garrote tracking, Oct 12-13) was a string
  of confident wrong guesses while the user kept saying "copy Flame Shock". The user
  switched models out of frustration. **Present unverified hypotheses as unverified.**
  Don't tell the user to change their setup on a guess. One small verified change beats
  several stacked speculative ones.
- **Only offer conditions that work.** The user doesn't want editor options that can't
  read in combat, for example "Buff time left" on an aura nothing tracks. See
  `Cond.TrackedSpells` and `condHide`.
- **Prefer readable booleans over drifting predictions** for gates. Predictions are fine
  for the look-ahead queue and for debug output. When a prediction keeps drifting, the
  user's instinct ("let's just use the boolean") has usually been right. Examples:
  Elemental Maelstrom (0.4.5), Outlaw Opportunity (0.3.12) and BM charge recharge (0.5.10).
- **Ask the user for game facts instead of guessing.** The user knows mechanics well and
  gives exact numbers ("Energy regenerates 1 per decisecond", "Dance is 2 charges, flat
  20s", "Marrowrend always gives 3"). The in-game tooltip and Cooldown Manager dump are the
  authority for IDs, not Wowhead.
- **Lists the user hands you are the defaults, verbatim.** The user often tunes a list in
  game, exports it (Options export button or `/prio export`, header
  `PRIO vX.Y.Z | Spec | Hero | Mode (customized)`), and says "make this the default". Copy
  it exactly. When asked to "clone X's list, I'll rework it", clone it and wait.
- **Default lists use presets, not raw glow clauses.** A raw `glowing()` clause renders as
  a blank "—" in the editor. Use `{ type = "preset:<key>" }`.
- Lua must stay **5.1-compatible**: no `goto`, no integer division, no `table.unpack`
  without a fallback.
- Avoid combat taint: never call protected functions, and never touch secret values in
  boolean tests. A past bug: `SetText` on a Blizzard frame from PRIO code gave "forbidden
  object" errors.

## Communication preferences

- After a build the user wants to test, give a **table of test cases**: setup, action,
  expected result, and what it validates. (Requested 2026-08-21.)
- Changelogs (`CHANGELOG.md` and `Changelog.lua`) must be **player-facing plain English**
  ("what it does for you"). Never paste raw commit text, never include emails or
  co-author trailers. CurseForge uses `CHANGELOG.md` via `.pkgmeta manual-changelog`.
- The user often tests on their phone or mid-raid and sends screenshots or pasted dumps
  (`/prio tracked`, `/prio rotdebug` exports, probe logs). Prefer probes that write to the
  copyable **probe log window** (`PRIO:ProbeLog`, `/prio log`) over chat output.
- "Don't make changes yet" or "research only" means exactly that.
- If the user says they're building a list themselves, don't edit that spec's defaults
  until they send it.
- The user tests in **open world with real mobs or tank dummies with aggro tables**. Plain
  training dummies give misleading reads for "engaged" enemy counting and target debuffs.

## Personal context useful for log work

- WoW characters on Warcraft Logs: Shaman **Bilbrotem** (earlier "Bilbro"), Monk
  **Initiative**.
- Warcraft Logs API credentials live in `tools/.wcl_creds` (two lines: client id, secret;
  gitignored, excluded from the package). **Never print or commit them.** The
  `warcraftlogs` Claude Code plugin reads its own `.env`.
- The user is a regular Mythic+ player and sometimes asks for non-addon analysis (key-night
  reports, defensive usage tables, Raider.IO season stats). Those are one-off chats, not
  PRIO work.

## Things the user explicitly decided

- Hero-talent-dependent lists: yes, via `priorityByVariant`. Elemental stays one
  all-inclusive list.
- Cleave mode exists only where it matters. Most specs collapse it (`cleaveAt == aoeAt`)
  and show only ST and AoE.
- Execute lists for Arms: **ST, AoE, ST (Exec)**. The AoE Exec list was dropped because the
  AoE list is used at any target health.
- Tank scope (Blood): the rotation plus Bone Shield upkeep and Death Strike spending. Big
  defensives stay the player's job, except Vampiric Blood, which is on cooldown in
  San'layn by the user's choice.
- Encounters: **BigWigs is a hard dependency** for that module only. The combat log is
  unusable in 12.1. The approach is to inject into slot 1, not take over the whole strip.
- Pet check for Hunters: visible, editable `Call Pet` / `Revive Pet` rows at the top of the
  lists, not a hidden engine hook.
- Keep It Rolling (Outlaw): prompt the player rather than auto-cast it, now done through
  the Roll-Keeper overlay mask.
- Defensives and interrupts: possibly a separate addon someday, not part of PRIO
  (discussed Sep 9, nothing built).
