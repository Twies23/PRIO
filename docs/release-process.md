# Release process

**Only release when the user explicitly says so** ("cut a release", "push stable",
"cut an alpha"). Since 2026-11-25 there are no automatic per-change alphas.

## Mechanics

- GitHub: `https://github.com/Twies23/PRIO` (private), branch `main`. There are no GitHub
  Actions.
- CurseForge has a webhook on **tag push**. The tag name decides the release type:
  containing `alpha` makes an Alpha, `beta` makes a Beta, anything else is a Release.
  CurseForge is set to package tagged commits only.
- `.pkgmeta`: `package-as: PRIO`, `manual-changelog: CHANGELOG.md` (so commit messages,
  emails and co-author trailers never reach CurseForge), and it ignores `.gitignore`,
  `.pkgmeta`, `branding`, `tests` and `tools`. **`docs/` is not ignored**, so it ships in
  the zip unless that's changed.
- Version lives in `PRIO.toc` (`## Version: X.Y.Z`). A new spec is a minor bump (Subtlety
  1.1.0, Blood 1.4.0).

## Steps (the retail folder is not a git repo)

1. Bump `## Version` in `PRIO.toc`. Add the version entry to **`CHANGELOG.md`** and
   **`Changelog.lua`** (`ENTRIES`, newest first). Both must be player-facing plain English,
   in the style of earlier entries.
2. If any shipped default list changed, check that the spec's **`defaultsRevision`** was
   bumped.
3. Fresh clone into a scratch folder: `git clone https://github.com/Twies23/PRIO.git`.
4. Copy the retail folder over the clone (`cp -r`). Line-ending "M" noise is normal, so
   check `git diff --stat` for the real changes. Make sure `tools/.wcl_creds`,
   `tools/*.txt` and `__pycache__` stay ignored.
5. Run `python tests/run.py` **in the clone** and stop on a non-zero exit.
6. Set a repo-local identity: user `Twies23` with the user's email, the same one on all
   prior commits (read it from `git log -1 --format=%ae`).
7. Commit, tag `vX.Y.Z` (stable) or `vX.Y.Z-alpha` (pre-release), push `main` and the
   tag, then:
   `gh release create vX.Y.Z --notes-file <file> --verify-tag --latest`
   (add `--prerelease` for alphas). Notes follow the earlier style, for example "Stable
   release: everything since X" with a summary of the whole arc.
8. Run the publish steps under `set -e` and **verify** with `git ls-remote --tags origin`
   that the tag points at the new commit. On 2026-11-26 the commit failed for lack of an
   identity, but the tag still got pushed on the old commit.

Notes for Windows: write notes files inside the session scratchpad, because Windows Python
can't read Git Bash's `/tmp`. `robocopy` (used in the old PTR-to-retail sync) must run
from PowerShell, not Git Bash.

## Stable release history

v0.1.0 (Aug 20), v0.2.0 (Aug 21), v0.3.0 (Aug 26), v0.4.0 / v0.4.10 / v0.4.11, v0.5.0
(Aug 30, BM), v0.6.0 / v0.7.0 (Aug 31), v0.7.14-0.7.22 (Sep 1-2, bare tags), **v0.8.0**
(Sep 3, Windwalker done), **v0.10.0** (Sep 9, Ret, Encounters, UI facelift), **v1.0.0**
(Oct 14, Assassination, Arms rebuild, CDM read fixes), v1.2.2 (Oct 19, Subtlety), v1.3.0
(Oct 20, keybind overrides), v1.3.1, v1.3.2, v1.3.6 (Oct 20-21), **v1.4.0** (Nov 26, Blood
DK, per-spec reset). Alphas fill the gaps. There are 284 tags in total.

## The GitHub wiki

`https://github.com/Twies23/PRIO.wiki.git` has player-facing spec pages (Home, Spec Pages,
a template, Elemental, Arms, Outlaw, Windwalker, BM, MM, Ret, Devourer, Encounters). The
user asked for wiki updates when a spec was "done". **It's behind**: there are no
Assassination, Subtlety or Blood pages. Update it only if asked.
