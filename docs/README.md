# PRIO developer docs

This folder is the hand-off for any agent or developer working on PRIO without the
original Claude conversations. It was compiled on **2026-12-19** from about 26 Claude Code
sessions (Aug 19 to Dec 8, 2026), the saved session notes, the GitHub repo and wiki,
and the code as it stands in the retail AddOns folder.

**Read in this order:**

1. [overview.md](overview.md): what PRIO is, who it's for, and where it stands now.
2. [working-with-the-user.md](working-with-the-user.md): standing rules and preferences.
   **Read this before you change anything.**
3. [wow-12.1-api-constraints.md](wow-12.1-api-constraints.md): what the game lets an addon
   read in combat. Nearly every design decision follows from this.
4. [architecture.md](architecture.md): files, load order, the evaluation pipeline, the
   prediction state and the look-ahead queue.
5. [spec-authoring.md](spec-authoring.md): the spec-table contract, every optional spec
   field the engine understands, and the workflow for adding or tuning a spec.
6. [conditions.md](conditions.md): every condition type, presets, and fail-open vs
   fail-closed semantics.
7. [ui-and-commands.md](ui-and-commands.md): display, options pages, debug windows, and
   every `/prio` command.
8. [testing-and-tools.md](testing-and-tools.md): the headless test harness, simulators,
   and Warcraft Logs tooling and method.
9. [release-process.md](release-process.md): how a version gets to GitHub and CurseForge.
10. [history.md](history.md): a dated timeline of everything built, by session and version.
11. [open-questions.md](open-questions.md): unreleased work, known gaps, open TODOs,
    and dead ends not to retry.
12. [specs/](specs/): one page per spec with verified IDs, signal reality, list shape
    and open issues.
13. [encounter-planner.md](encounter-planner.md): the original design doc for the
    Encounters (raid cooldown planner) module. Its status is in
    [overview.md](overview.md#feature-modules).

## Quick facts

| | |
|---|---|
| Game | World of Warcraft retail, patch 12.1 / 12.1.5 "Midnight" (`## Interface: 120100`) |
| Working copy | `C:\Program Files (x86)\World of Warcraft\_retail_\Interface\AddOns\PRIO` (**not** a git repo) |
| Git remote | `https://github.com/Twies23/PRIO` (private; branch `main`; GitHub wiki at `Twies23/PRIO.wiki`) |
| Distribution | CurseForge, auto-packaged from git tags (`.pkgmeta`) |
| Last release | **v1.4.0** (2026-11-26) |
| Working copy state | Ahead of v1.4.0 with unreleased Blood DK work (see [open-questions.md](open-questions.md#unreleased-work-in-the-working-copy)) |
| Tests | `python tests/run.py`: 422 Lua tests + 42 CDM-read checks, all passing on 2026-12-19 |
| Language | Lua 5.1 (WoW). No external libraries. The tests run on Lua 5.5 via `lupa`. |

## Where the knowledge came from

- **Saved session notes**: `~/.claude/projects/C--Program-Files--x86--World-of-Warcraft--ptr--Interface-AddOns-PRIO/memory/*.md`
  (27 files, mostly August to October) and `...--retail--...PRIO/memory/*.md`
  (3 files, November onwards). They're the most detailed source per spec. Everything
  important in them has been folded into these docs.
- **Session transcripts**: the `*.jsonl` files in those same two folders. Sessions are
  listed in [history.md](history.md).
- **GitHub wiki** (`Twies23/PRIO.wiki`): player-facing spec pages written in late August
  and September. Some are now **out of date** (no Assassination, Subtlety or Blood pages,
  and older Arms list names). Use these docs and the code as the source of truth.
- **CHANGELOG.md**: the player-facing release notes, one entry per version.
