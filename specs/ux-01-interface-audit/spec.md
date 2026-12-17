# UX-01 Interface Audit Specification

- **Milestone:** `UX-01` — Live Android UI/UX Audit Using ADB
- **Baseline:** `c2d067e499dbfb57264c7ac9cdd1a1618dcfcf23` (`feat/alpha-05-contract-lifecycle`, schema `v35`)
- **Device:** `INFINIX Infinix X6882` (`192.168.1.14:43087`, Android `14`, `1080x2460`, `480 dpi`, `arm64-v8a`)
- **External Deliverable Directory:** `E:\ballgorithm-releases\UX-01-Android-Audit\`
- **Summary of Key Findings:**
  1. **P0 Dead-End (`01_initial_screen.png` -> `03_clearance_screen.png`):** Home marks `3. Free Agency ✓` and promotes `REVIEW OFFSESSION CLEARANCE`, which opens `offseasonInProgress` (`Both free-agency market rounds are not complete`) with zero action buttons.
  2. **P1 Unnecessary Manual Clearance:** `OffseasonClearanceService` requires up to 6 manual clicks (`Start Clearance Pass` -> `Lock` -> `Resolve` -> `Hardship` -> `Mark Cleared` -> `Start Season`) even when the human team is already `14/15 Std Ready`; AI/internal compliance should run automatically behind a single `Start Season` action.
  3. **P1 Developer Jargon:** Raw strings (`offseasonInProgress`, `contract-player-1-5-1`, `retainedManual`, `Autonomous`, `Legacy Unknown`, `team-1..7`) appear directly in player-facing screens.
  4. **P1–P3 IA & Layout:** 5-tab nav has redundant `CAREER` tab and duplicated `League Transactions` (3 places); `DRAFT AS` tab pill clips on `1080px` width; `Lineup & Rotation` court diagram clips behind sticky save button; `Cap & Contracts` duplicates expiring players.
- **Next Gate:** Owner + advisor review of `E:\ballgorithm-releases\UX-01-Android-Audit\` screenshots and contact sheets before authorizing `UX-02` visual concept design.
