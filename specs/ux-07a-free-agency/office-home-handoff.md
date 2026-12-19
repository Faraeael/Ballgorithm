# Office to Home Handoff (OFFICE-HANDOFF-01)

Purpose: let development continue on another computer. No gameplay, UI or schema work is part of this handoff.

## 1. Project identity

- Ballgorithm: an offline-first, deterministic basketball franchise-management **game** (Flutter app in `lib/`, pure-Dart engine in `packages/simulation_core/`, specs in `specs/`, tests in `test/` and `packages/simulation_core/test/`).
- Repository: `https://github.com/Faraeael/Ballgorithm.git`. Default branch: `main`.
- Working branch: `feat/alpha-05-contract-lifecycle`. Pre-publication baseline: `d5dd662bcf5841c91b8bdd9ffb035343889e9cb8` (tree `4db94469355628046ad28e4f7b56c9f81a23729f`). The handoff commit sits on top of it; its own hash is recorded in `START-HERE.md` in the transfer archive and is whatever `git log -1` shows on the branch tip.
- Save schema: v35 (`GmCareerCodec.currentSchemaVersion`). Unchanged by UX-07A.
- Tooling at the office: Flutter 3.44.2 (stable), Dart 3.12.2, Windows, native Windows Flutter.

## 2. Completed milestones

| Milestone | Commit | Note |
|---|---|---|
| PLAYTEST-FIX-01 | `4443203` | Deterministic schedule-generation hotfix |
| UX-05B | `62c2c8d` | Mobile franchise preview and offseason usability |
| UX-06B | `62b322d` | Production Draft Night with optional clock |
| ALPHA-06 | `d5dd662` | Authoritative draft-day trading |
| UX-07A, UX-07A-R1, UX-07A-R2 | this handoff commit | Free Agency audit and test-only prototypes (no production code) |

Earlier remote tip before this publication: `cc533fa`. These four commits were unpublished until now.

## 3. Current prototype status (UX-07A-R2)

- UX-07A-R2 is **ready for owner visual review**. It is **not production acceptance**; the owner has approved nothing.
- Reported at the office after the last source edit: 39 prototype tests pass; 9 focused production Free Agency tests pass (`test/free_agents_ui_test.dart`, `test/free_agent_market_controller_test.dart`); `flutter analyze --no-pub` clean.
- R2 corrections: single market navigation (top tabs only; bottom holds only the progression action), six equal position cells `ALL|PG|SG|SF|PF|C` with no sort/filter inside, advanced filter bottom sheet with provisional state, separate sort row/sheet, one derived financial fixture model, franchise-tinted headshots, no numeric name suffixes.
- Current-engine versus proposed-target: current-engine captures (`29`-`32`) are real production routes. Everything else is test-only target mode; asks, interest, archetypes, qualitative POT, outcomes and league signings there are **fixtures, not engine features**.
- All prototype code is under `test/` and does not change production code.

## 4. Existing Free Agency engine (audit, `current-state-audit.md`)

- Two explicit market rounds; offers are staged then locked; deterministic resolution; no day-based progression.
- Submitted offers reserve first-year cap, cash and roster space; the engine resolves players in a deterministic order; AI franchises compete for the same players.
- Standard contracts 400-8,000 CU/year, 1-4 years, 5% annual raise; two-way 250 CU/year, 1-2 years.
- Completing Free Agency does not start the season; readiness needs 14 standard players, position coverage and a valid rotation, with bounded recovery services.

## 5. Gameplay proposals (not approved; engine unchanged)

Player asking salary, requested duration, qualitative interest, attribute-derived archetypes, public qualitative potential projection, persistent offseason shortlist, counteroffers, individual decision timing, expanded Free Agency progression. Keep existing financial rules until separately authorized. See `gameplay-capability-matrix.md`, `gameplay-recommendations.md`, `owner-decision-summary.md`.

## 6. Visual limitations

- Generic player silhouettes (`HardwoodPlayerHeadshot` has no per-player appearance input); no player appearance system exists.
- 320x640 at 1.5x text shows about one card above the action.
- Production Free Agency still uses the old presentation, including an unsupported `->` glyph in the league market summary and a low-contrast pending-offer heading.
- No physical-device acceptance for UX-07A-R2 (keyboard simulated with view insets).

## 7. Next development gate

The owner inspects the R2 review package. Then decide between **FA-FOUNDATION-01** (recruitment mechanics design) and **UX-07B** (production Free Agency integration). **ALPHA-07** progressive scouting remains a separate planned milestone. Do not start any of them automatically.

## 8. Test portability (read before running tests)

`test/ux_07a_free_agency_prototypes_test.dart` hard-codes these Windows paths:

```
E:\ballgorithm-releases\UX-07A-R2          (output; screenshots, sheets, layout-metrics.json)
E:\ballgorithm-releases\UX-07A-R1          (input for R1-vs-R2 sheets)
E:\ballgorithm-releases\UX-07A-References  (input: owner reference images)
```

Consequences:
- Running the whole file **overwrites the accepted R2 evidence** and fails where those folders or drive do not exist. Do not run it unmodified on the home PC without a plan.
- Two tests write files: `evidence captures R2 screens...` and `market behavior visible-row density at supported phones` (writes `layout-metrics.json`). All other 37 tests are pure.
- Safe subset (no file output): from the repo root run
  `flutter test --no-pub test/ux_07a_free_agency_prototypes_test.dart --concurrency=1 --reporter expanded --name "^(?!evidence)(?!.*visible-row density)"`
  (expect 37 passing tests).
- Making the three paths configurable (for example via `--dart-define`) is a future change, deliberately not made here.

## 9. Home PC continuation

Do not assume drive `E:` or the same user profile. Never use `git reset --hard`, `git clean` or force push to "fix" state.

```powershell
# 1. Find an existing clone (any drive) or choose a fresh folder.
Get-ChildItem -Path <drive>:\ -Directory -Filter "Ballgorithm*" -ErrorAction SilentlyContinue

# 2. In the clone: is it clean? Is it the right remote?
git status --short --branch
git remote -v        # must be https://github.com/Faraeael/Ballgorithm.git
git fetch origin
git branch -vv
git rev-list --left-right --count HEAD...origin/feat/alpha-05-contract-lifecycle   # local-only  remote-only

# 3. If there are local changes or the clone is old/diverged, use a fresh clone instead.
git clone https://github.com/Faraeael/Ballgorithm.git Ballgorithm-home
cd Ballgorithm-home
git switch --track origin/feat/alpha-05-contract-lifecycle

# 4. Verify the published tip. It must equal the SHA in START-HERE.md.
git log -1 --format="%H %s"
git rev-parse "HEAD^{tree}"
git log --oneline d5dd662bcf5841c91b8bdd9ffb035343889e9cb8..HEAD   # exactly the handoff commit

# 5. Tooling. Use the same versions as the office (Flutter 3.44.2 / Dart 3.12.2).
flutter --version
dart --version
flutter pub get --enforce-lockfile            # does not upgrade; fails if the lock is out of date
cd packages/simulation_core; dart pub get --enforce-lockfile; cd ../..

# 6. Bounded acceptance (no evidence output)
flutter analyze --no-pub
flutter test --no-pub test/free_agents_ui_test.dart test/free_agent_market_controller_test.dart --concurrency=1
flutter test --no-pub test/ux_07a_free_agency_prototypes_test.dart --concurrency=1 --name "^(?!evidence)(?!.*visible-row density)"
```

If an existing clone cannot be fast-forwarded cleanly, stop and compare with a fresh clone rather than force anything. On Windows, `windows/flutter/generated_*` files may show as modified after a build; they are tooling output and were never committed from the office.

A private fallback exists: `Ballgorithm-career-continuity.bundle` (separate file). Use it only if GitHub is unreachable: `git clone Ballgorithm-career-continuity.bundle Ballgorithm-home`, then `git switch feat/alpha-05-contract-lifecycle`.

Transfer manually (not in Git): `Ballgorithm-OFFICE-HANDOFF-01.zip` (contains the R1 and R2 review ZIPs and owner references). Evidence PNGs and ZIPs are deliberately not committed. To re-run the capture test on the home PC, recreate the three folders above from the archive first.

## 10. Agent skills used (not in this repository)

These are machine-local at the office; install or locate equivalents on the home PC. Names matter more than paths. Nothing was copied into Git.

| Skill | Office path | Scope |
|---|---|---|
| game-ui-ux | `E:\ballgorithm-dev\.agents\skills\game-ui-ux\SKILL.md` | in the `ballgorithm-dev` worktree, untracked (machine-local) |
| flutter-custom-design-system | `E:\ballgorithm-dev\.agents\skills\flutter-custom-design-system\SKILL.md` | same |
| ui-ux-pro-max, design-system | `E:\ballgorithm-dev\.agents\skills\ui-ux-pro-max`, `...\design-system` | same |
| impeccable (v4.1.3) | `C:\Users\Pia Romualdo\.agents\skills\impeccable\SKILL.md` (also under `.gemini\config\skills\impeccable`) | user profile |
| investigate-first, verify-and-stop | `C:\Users\Pia Romualdo\.agents\skills\<name>\SKILL.md` | user profile |
| ponytail | `C:\Users\Pia Romualdo\.omp\plugins\cache\plugins\ponytail___ponytail___5.2.0\skills\ponytail\SKILL.md` | agent plugin cache |
| caveman | `C:\Users\Pia Romualdo\.omp\plugins\node_modules\caveman\skills\caveman\SKILL.md` | agent plugin |

On another PC, search for `SKILL.md` under the user profile (`.agents`, `.gemini`, `.omp`) and any `.agents\skills` folder in sibling worktrees. If a skill is missing, say so in the session rather than substituting. Project rules live in `AGENTS.md` and `.specify/memory/constitution.md` (tracked).

## 11. Protected workspaces (office)

`E:\ballgorithm-dev` and `E:\ballalgorithm-pub01-repair` were not modified. Do not use them for this branch.
