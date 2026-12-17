# UX-06A — Draft Clock, Simulation & Draft-Day Trading Architecture (T05 & T06)

## 1. Draft Clock & Simulation Audit & Proposal (T05)

### Existing Authoritative Engine (`DraftExecutionService`)
- `startDraft(career)` transitions `notStarted -> inProgress`.
- `makeHumanSelection(career, prospectId)` commits one human-owned pick (throws `StateError` if AI owns the active pick).
- `executeAiSelection(career)` commits one AI-owned pick using `AiDraftStrategy` + `PublicProspectScoutingView` (throws `StateError` if human owns the active pick — **already enforces that simulation cannot silently skip a human selection**).
- `advanceAiPicks(career)` advances consecutive AI picks until the next human-owned pick or draft completion (directly powers **Simulate to My Pick**).

### Proposed Optional Draft Clock (Design Only — Not Implemented)
- **Proposed Default Durations (pending owner authorization):** Round 1 = `120s`, Round 2 = `60s`, toggleable **On / Off** (default Off or explicit toggle in Draft settings).
- **Lifecycle & Safety Rules:**
  - Timer state lives in the Flutter controller/screen lifecycle (`Timer.periodic` cancelled on `dispose`, pause, route push to `Select Player` or Trade Center, or backgrounding).
  - **Stale callback guard:** Every tick/expiry callback checks `(career.id, draftYear, activeOverallPick, activeOwnerTeamId)` before acting; any completed pick, save/reload, or draft-day trade changing ownership of the active pick immediately cancels the old timer and resets the clock for the new owner.
  - **Save/Reload:** Timer is ephemeral UI pacing (no schema mutation required); reloading restores the exact committed pick state with the clock paused or cleanly reset.
  - **Timeout Policy (decision required):** Options for owner approval: (A) auto-pause and prompt GM (safest, never auto-drafts for human), or (B) opt-in auto-select best available public-scouted prospect.

---

## 2. Draft-Day Trading Integration Plan (T06)

### Existing Authoritative Trade Engine (`TradeService`)
- `TradeProposal` and `TradeRecord` ALREADY support all four asset kinds:
  - `TradeAssetKind.player`
  - `TradeAssetKind.pick` (`DraftPickTradeAsset`: current-year unexercised picks)
  - `TradeAssetKind.rights` (`DraftRightsTradeAsset`: already-selected rookie draft rights)
  - `TradeAssetKind.futurePick` (`FutureDraftPickTradeAsset`: future-year picks with Stepien Rule enforcement)
- Valuation, salary/cap legality, ownership checks, and atomic persistence already live in `TradeService` and `GmCareerController`.

### Proposed Integration (Single Trade Engine — Zero Duplicate Logic)
1. **Unexercised Pick Row (`Trade Pick`):** Opens existing `CareerTradeScreen` pre-targeted to the pick's owning franchise with that `DraftPickTradeAsset` pre-selected (supporting trading up, trading down, active-pick trades, future picks, and player+pick packages).
2. **Completed Selection Row (`Trade Rights`):** Opens existing `CareerTradeScreen` pre-targeted to the selecting franchise with that player's `DraftRightsTradeAsset` pre-selected (never presenting an exercised pick as an unexercised pick).
3. **Other Franchise Assets:** GM can add/remove players, future picks, or other eligible picks inside the same `CareerTradeScreen`.
4. **Mid-Draft Ownership Update:** Upon atomic trade completion via `TradeService`, `DraftOrder` pick ownership and `DraftExecutionState.draftRights` update authoritatively, the Main Draft Screen refreshes row ownership/logos immediately, and any active draft timer resets cleanly if the on-the-clock owner changed.
