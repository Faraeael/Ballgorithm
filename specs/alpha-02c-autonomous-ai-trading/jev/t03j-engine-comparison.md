# ALPHA-02C-T03J-A — Sealed Engine Comparison Sheet

> **SEALED COMPARISON RECORD.** Keep this sheet separate from the blind JEV evaluation packets (`t03j-blind-case-*.md`). Do not paste these engine scores, thresholds, safeguards, or decisions into manual JEV Playground submissions.

All four cases are reproduced from `specs/alpha-02c-autonomous-ai-trading/t03e-compensation-experiment.md` (valuation v2, balancing revision 2, candidate schema v32).

---

## 1. Case B — `B-complementary-position-exchange` (`player-for-player-alternative`)

- **Career & Proposal:**
  - Initiator: `team-21` (Wildwood Raptors, `rebuilding`) sends `prospect-y1-11` Lars Rasmussen (`contract-prospect-y1-11-1`)
  - Counterparty: `team-27` (Ironshore Leviathans, `rebuilding`) sends `prospect-y1-2` Kai Thackeray (`contract-prospect-y1-2-1`)
- **Structural Validation Result:** `PASS`
- **Initiator (`team-21`, `rebuilding`):**
  - Score: `0` | Threshold: `5` | Margin: `-5` (`0 - 5`)
  - Components (`B/C/F/D`): `B = 0`, `C = 0`, `F = 0`, `D = 0`
  - Applicable Safeguard / Rejection Reason: `insufficientValue` (`accepted = false`)
- **Counterparty (`team-27`, `rebuilding`):**
  - Score: `6` | Threshold: `5` | Margin: `+1` (`6 - 5`)
  - Components (`B/C/F/D`): `B = 8`, `C = 0`, `F = 0`, `D = 0`
  - Applicable Safeguard / Decision Reason: `accepted` (`accepted = true`; no hard safeguard triggered)
- **Final Bilateral Decision:** `false` (rejected; `counterpartyOnly` accepted)
- **Fingerprints:**
  - Career Fingerprint (`careerJsonSha256`): `ae5dc4125506fcd3ac2dc4d0217ec0924cfa4b17e3192fc5118db2a7476b4b58`
  - Proposal Digest (`canonicalProposalDigest` / `canonicalId`): `5ed32c6d0cddd5cad3e794610755754474ae46dfe5d5b165baff11137e771377`
  - Proposal-Bound State Fingerprint (`stateFingerprint`): `40f1a5b550208713debac783b90c8d88a819bab4289efdec7936727aa340d2ab`
- **Reproduction Recipe:**
  - `career = completedRegularSeasonThrough(scheduledSeason(clearOffseason(preFreeAgencyOffseason(seed: 20261102, situation: FranchiseSituation.playIn))), completedRounds: 20)`
  - `careerId = fixture-team-1-20261102`, `seasonYear = 1`, `expectedTradeCount = 0`
  - `PlayerTradeProposal(firstTeam: TeamId('team-21'), secondTeam: TeamId('team-27'), fromFirst: [(playerId: PlayerId('prospect-y1-11'), contractId: 'contract-prospect-y1-11-1')], fromSecond: [(playerId: PlayerId('prospect-y1-2'), contractId: 'contract-prospect-y1-2-1')])`

---

## 2. Case A-R2 — `A-contender-rotation-upgrade` (`player-plus-R2-for-player`)

- **Career & Proposal:**
  - Initiator: `team-11` (Southpeak Apex, `contending`) sends `player-11-6` Jalen Dunmore (`contract-player-11-6-1`) + Year-2 R2 pick (original `team-11`, current `team-11`)
  - Counterparty: `team-14` (Goldcoast Sun, `rebuilding`) sends `player-14-1` Fabricio Ravensworth (`contract-player-14-1-1`)
- **Structural Validation Result:** `PASS`
- **Initiator (`team-11`, `contending`):**
  - Score: `-7` | Threshold: `8` | Margin: `-15` (`-7 - 8`)
  - Components (`B/C/F/D`): `B = 2`, `C = 0`, `F = -6`, `D = -6`
  - Applicable Safeguard / Rejection Reason: `guaranteeBurden` (`accepted = false`)
- **Counterparty (`team-14`, `rebuilding`):**
  - Score: `-9` | Threshold: `5` | Margin: `-14` (`-9 - 5`)
  - Components (`B/C/F/D`): `B = -30`, `C = 0`, `F = 6`, `D = 6`
  - Applicable Safeguard / Rejection Reason: `insufficientValue` (`accepted = false`)
- **Final Bilateral Decision:** `false` (rejected; `bothRejected`)
- **Fingerprints:**
  - Career Fingerprint (`careerJsonSha256`): `ae5dc4125506fcd3ac2dc4d0217ec0924cfa4b17e3192fc5118db2a7476b4b58`
  - Proposal Digest (`canonicalProposalDigest` / `canonicalId`): `5851585f9697dba21fb06a7764953ed6d240aca966ded575b880a8df1e3d40fd`
  - Proposal-Bound State Fingerprint (`stateFingerprint`): `54ec6e2d2641f2db326d1843802d827b930578a070b5dca9b870a942b5f0d875`
- **Reproduction Recipe:**
  - `career = completedRegularSeasonThrough(scheduledSeason(clearOffseason(preFreeAgencyOffseason(seed: 20261102, situation: FranchiseSituation.playIn))), completedRounds: 20)`
  - `careerId = fixture-team-1-20261102`, `seasonYear = 1`, `expectedTradeCount = 0`
  - `PlayerTradeProposal(firstTeam: TeamId('team-11'), secondTeam: TeamId('team-14'), fromFirst: [(playerId: PlayerId('player-11-6'), contractId: 'contract-player-11-6-1')], fromSecond: [(playerId: PlayerId('player-14-1'), contractId: 'contract-player-14-1-1')], futurePicksFromFirst: [(draftYear: 2, round: 2, originalOwner: TeamId('team-11'), expectedOwner: TeamId('team-11'))])`

---

## 3. Case C-R2 — `C-rebuilder-surplus-for-picks` (`surplus-player-for-R2`)

- **Career & Proposal:**
  - Initiator: `team-27` (Ironshore Leviathans, `rebuilding`) sends `prospect-y1-23` Felix Kestrel (`contract-prospect-y1-23-1`)
  - Counterparty: `team-4` (Redstone Coyotes, `contending`) sends Year-2 R2 pick (original `team-4`, current `team-4`)
- **Structural Validation Result:** `PASS`
- **Initiator (`team-27`, `rebuilding`):**
  - Score: `0` | Threshold: `5` | Margin: `-5` (`0 - 5`)
  - Components (`B/C/F/D`): `B = -20`, `C = 0`, `F = 7`, `D = 6`
  - Applicable Safeguard / Rejection Reason: `eliteReplacement` (`accepted = false`)
- **Counterparty (`team-4`, `contending`):**
  - Score: `-8` | Threshold: `8` | Margin: `-16` (`-8 - 8`)
  - Components (`B/C/F/D`): `B = 2`, `C = 0`, `F = -7`, `D = -6`
  - Applicable Safeguard / Rejection Reason: `guaranteeBurden` (`accepted = false`)
- **Final Bilateral Decision:** `false` (rejected; `bothRejected`)
- **Fingerprints:**
  - Career Fingerprint (`careerJsonSha256`): `02f75b1ad943d5a7ae1b6a9c5c2a36e7b281346e93d3610f00bdfb72126500a3`
  - Proposal Digest (`canonicalProposalDigest` / `canonicalId`): `6c0ffee7f3028ddef67859da6d76be5bbc7a31f39ecb62ac6888b87c8cef01b5`
  - Proposal-Bound State Fingerprint (`stateFingerprint`): `b965244ff4b6f10e4229e2daf0a431be1b79d66cb1f3e9fd7f357596a29958d2`
- **Reproduction Recipe:**
  - `opening = preFreeAgencyOffseason(seed: 41022, situation: FranchiseSituation.tanking)`
  - Acquire lowest-OVR free agent (`free-agent-65` Milo Nakamura) onto lowest-roster-OVR rebuilding team (`team-27`) via `FreeAgentAcquisitionService().acquire(..., category: RosterCategory.standard, durationYears: 1, agreedFirstYearSalary: FinancialRules.minimumSalary)`
  - `career = completedRegularSeasonThrough(scheduledSeason(clearOffseason(acquired)), completedRounds: 10)`
  - `careerId = fixture-team-1-41022`, `seasonYear = 1`, `expectedTradeCount = 0`
  - `PlayerTradeProposal(firstTeam: TeamId('team-27'), secondTeam: TeamId('team-4'), fromFirst: [(playerId: PlayerId('prospect-y1-23'), contractId: 'contract-prospect-y1-23-1')], futurePicksFromSecond: [(draftYear: 2, round: 2, originalOwner: TeamId('team-4'), expectedOwner: TeamId('team-4'))])`

---

## 4. Case C-R1 — `C-rebuilder-surplus-for-picks` (`surplus-player-for-R1`)

- **Career & Proposal:**
  - Initiator: `team-27` (Ironshore Leviathans, `rebuilding`) sends `prospect-y1-23` Felix Kestrel (`contract-prospect-y1-23-1`)
  - Counterparty: `team-4` (Redstone Coyotes, `contending`) sends Year-2 R1 pick (original `team-4`, current `team-4`)
- **Structural Validation Result:** `PASS`
- **Initiator (`team-27`, `rebuilding`):**
  - Score: `45` | Threshold: `5` | Margin: `+40` (`45 - 5`)
  - Components (`B/C/F/D`): `B = -20`, `C = 0`, `F = 7`, `D = 36`
  - Applicable Safeguard / Rejection Reason: `eliteReplacement` (`accepted = false`; rejected despite positive `+40` margin)
- **Counterparty (`team-4`, `contending`):**
  - Score: `-29` | Threshold: `8` | Margin: `-37` (`-29 - 8`)
  - Components (`B/C/F/D`): `B = 2`, `C = 0`, `F = -7`, `D = -36`
  - Applicable Safeguard / Rejection Reason: `guaranteeBurden` (`accepted = false`)
- **Final Bilateral Decision:** `false` (rejected; `bothRejected`)
- **Fingerprints:**
  - Career Fingerprint (`careerJsonSha256`): `02f75b1ad943d5a7ae1b6a9c5c2a36e7b281346e93d3610f00bdfb72126500a3`
  - Proposal Digest (`canonicalProposalDigest` / `canonicalId`): `7cfa4f3b67c3272a5ef8fd346eecf1b440584834e0363b9ebf39bbc0ffde310b`
  - Proposal-Bound State Fingerprint (`stateFingerprint`): `5279ae58cdec805f755f945b913b2e8ed7f02d83bc5c600f724322e627eb690e`
- **Reproduction Recipe:**
  - Same career as Case C-R2 (`seed: 41022`, `FranchiseSituation.tanking`, `FreeAgentAcquisitionService` surplus signing, `completedRounds: 10`)
  - `PlayerTradeProposal(firstTeam: TeamId('team-27'), secondTeam: TeamId('team-4'), fromFirst: [(playerId: PlayerId('prospect-y1-23'), contractId: 'contract-prospect-y1-23-1')], futurePicksFromSecond: [(draftYear: 2, round: 1, originalOwner: TeamId('team-4'), expectedOwner: TeamId('team-4'))])`
