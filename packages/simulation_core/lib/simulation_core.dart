/// Pure Dart basketball domain. No Flutter, Flame, database or network.
library;

export 'src/domain_versions.dart';
export 'src/generation/deterministic_random.dart';
export 'src/generation/league_generator.dart';
export 'src/generation/name_corpus.dart'
    show namePairCapacity, teamCatalog, TeamSeed;
export 'src/models/franchise_situation.dart';
export 'src/models/generation_config.dart';
export 'src/models/ids.dart';
export 'src/models/league.dart';
export 'src/models/player.dart';
export 'src/models/player_attributes.dart';
export 'src/models/player_career_profile.dart';
export 'src/models/position.dart';
export 'src/models/roster.dart';
export 'src/models/team.dart';
export 'src/validation/league_validator.dart';
export 'src/validation/validation_result.dart';
export 'src/simulation/action_intent.dart';
export 'src/simulation/court_lineup.dart';
export 'src/simulation/box_score.dart';
export 'src/simulation/event_accounting.dart';
export 'src/simulation/game_event.dart';
export 'src/simulation/game_fingerprint.dart';
export 'src/simulation/game_input.dart';
export 'src/simulation/game_reducer.dart';
export 'src/simulation/game_result.dart';
export 'src/simulation/game_rules.dart';
export 'src/simulation/game_simulator.dart';
export 'src/simulation/game_state.dart';
export 'src/simulation/game_validation.dart';
export 'src/simulation/game_versions.dart';
export 'src/simulation/offensive_opportunity.dart';
export 'src/simulation/offensive_role.dart';
export 'src/simulation/phase_trace.dart';
export 'src/simulation/shot_decision_trace.dart';
export 'src/simulation/game_metrics.dart';
export 'src/simulation/probability_model.dart';
export 'src/simulation/rotation_plan.dart';
export 'src/simulation/rotation_policy.dart';
export 'src/simulation/rotation_window_history.dart';
export 'src/simulation/shot_preference.dart';
export 'src/season/franchise_strategy.dart';
export 'src/season/season_fixture.dart';
export 'src/season/season_player_totals.dart';
export 'src/season/season_round.dart';
export 'src/season/season_schedule.dart';
export 'src/season/season_standing.dart';
export 'src/season/season_state.dart';
export 'src/season/season_codec.dart';
export 'src/career/career_setup.dart';
export 'src/career/career_phase.dart';
export 'src/career/gm_career.dart';
export 'src/career/gm_career_codec.dart';
export 'src/career/career_rotation_settings.dart';
export 'src/career/career_rotation_service.dart';
export 'src/career/coach_rotation_policy.dart';
export 'src/career/staff_member.dart';
export 'src/career/staff_identity_generator.dart';
export 'src/career/staff_state.dart';
export 'src/career/staff_market_service.dart';
export 'src/career/regular_season_state.dart';
export 'src/career/regular_season_entry_service.dart';
export 'src/career/play_in_state.dart';
export 'src/career/play_in_entry_service.dart';
export 'src/career/play_in_game_service.dart';
export 'src/career/playoff_state.dart';
export 'src/career/playoff_entry_service.dart';
export 'src/career/playoff_game_service.dart';
export 'src/career/season_archive.dart';
export 'src/career/season_history_record.dart';
export 'src/career/career_bundle_service.dart';
export 'src/career/regular_season_schedule.dart';
export 'src/career/regular_season_schedule_generator.dart';
export 'src/career/regular_season_schedule_service.dart';
export 'src/career/regular_season_game_result.dart';
export 'src/career/regular_season_game_input_evidence.dart';
export 'src/career/regular_season_game_adapter.dart';
export 'src/career/regular_season_round_service.dart';
export 'src/career/league_readiness.dart';
export 'src/models/draft_pick.dart';
export 'src/models/draft_order.dart';
export 'src/models/future_draft_pick.dart';
export 'src/models/future_draft_pick_inventory.dart';
export 'src/career/future_draft_pick_migration.dart';
export 'src/models/rookie_prospect.dart';
export 'src/models/rookie_draft_class.dart';
export 'src/generation/draft_generator.dart';
export 'src/models/roster_category.dart';
export 'src/models/roster_membership.dart';
export 'src/models/roster_rules.dart';
export 'src/models/draft_selection.dart';
export 'src/models/draft_rights.dart';
export 'src/models/carried_unsigned_prospect.dart';
export 'src/models/draft_execution_state.dart';
export 'src/models/public_prospect_scouting_view.dart';
export 'src/draft/ai_draft_strategy.dart';
export 'src/draft/draft_execution_service.dart';
export 'src/models/rookie_contract.dart';
export 'src/models/rookie_signing_ledger.dart';
export 'src/career/rookie_signing_service.dart';
export 'src/career/free_agent_acquisition_service.dart';
export 'src/career/free_agent_market_value_service.dart';
export 'src/career/free_agent_offer_evaluator.dart';
export 'src/career/free_agent_offer_submission_service.dart';
export 'src/career/free_agent_market_service.dart';
export 'src/career/offseason_readiness_gate.dart';
export 'src/career/offseason_progression_resolver.dart';
export 'src/career/player_development_service.dart';
export 'src/career/season_development_record.dart';
export 'src/career/hardship_settlement_service.dart';
export 'src/career/emergency_roster_service.dart';
export 'src/career/offseason_clearance_service.dart';
export 'src/models/offseason_clearance.dart';
export 'src/career/ai_free_agent_offer_policy.dart';
export 'src/models/hardship_settlement.dart';
export 'src/career/competitive_offer_ranker.dart';
export 'src/models/free_agent_acquisition.dart';
export 'src/models/free_agent_offer.dart';
export 'src/models/free_agent_market.dart';
export 'src/finance/career_finances.dart';
export 'src/finance/financial_migration.dart';
export 'src/finance/financial_rollover_plan.dart';
export 'src/finance/financial_rollover_service.dart';
export 'src/finance/financial_transactions.dart';
export 'src/finance/financial_rules.dart';
export 'src/finance/money.dart';
export 'src/models/guaranteed_liability.dart';
export 'src/models/player_contract.dart';
export 'src/models/contract_financials.dart';
export 'src/models/team_finances.dart';
export 'src/models/staff_commitment.dart';
export 'src/models/facility_state.dart';
export 'src/models/ai_rookie_signing.dart';
export 'src/models/free_agent.dart';
export 'src/career/retired_player_record.dart';
export 'src/career/season_rollover_plan.dart';
export 'src/career/season_rollover_planner.dart';
export 'src/career/next_season_population_plan.dart';
export 'src/career/next_season_population_service.dart';
export 'src/career/season_market_history_record.dart';
export 'src/career/season_rollover_service.dart';
export 'src/career/season_settlement_record.dart';
export 'src/generation/free_agent_generator.dart';
export 'src/draft/ai_rookie_signing_policy.dart';
export 'src/draft/ai_rookie_signing_service.dart';
export 'src/career/trade_api.dart';
export 'src/career/trade_service.dart'
    show
        AutonomousTradeDecision,
        AutonomousTradeDecisionRejection,
        AutonomousTradeService,
        DraftPickTradeAsset,
        DraftRightsTradeAsset,
        FutureDraftPickTradeAsset,
        PlayerTradeAsset,
        PlayerTradeProposal,
        PlayerTradeRejected,
        PlayerTradeRejection,
        IncomingTradeOfferEvaluation,
        IncomingTradeOfferEvaluationRejection,
        IncomingTradeOfferResolutionResult,
        IncomingTradeOfferService,
        TradeStepienStatus;
export 'src/career/trade_record.dart'
    show TradeAssetKind, TradeAssetTransfer, TradeRecord, TradeRecordOrigin;
export 'src/career/incoming_trade_offer.dart'
    show
        IncomingTradeAssetSnapshot,
        IncomingTradeOffer,
        IncomingTradeOfferCheckpoint,
        IncomingTradeOfferCheckpointDisposition,
        IncomingTradeOfferResolutionReason,
        IncomingTradeOfferStatus;
export 'src/career/autonomous_trade_market.dart'
    show
        AutonomousTradeMarketCheckpoint,
        AutonomousTradeMarketContext,
        AutonomousTradeMarketDisposition;
export 'src/career/autonomous_trade_market_coordinator.dart'
    show
        AutonomousTradeMarketCoordinator,
        AutonomousTradeMarketRunResult,
        AutonomousTradeMarketStage;
export 'src/career/incoming_trade_offer_coordinator.dart'
    show IncomingTradeOfferCoordinator, IncomingTradeOfferMarketResult;
export 'src/career/autonomous_trade_candidate_generator.dart'
    show
        AutonomousTradeAssetScreenRejection,
        AutonomousTradeCandidate,
        AutonomousTradeCandidateBudget,
        AutonomousTradeCandidateDiagnostics,
        AutonomousTradeCandidateGenerationResult,
        AutonomousTradeCandidateGenerationStage,
        AutonomousTradeCandidateGenerator,
        AutonomousTradeCandidateSignal,
        AutonomousTradeCandidateSource,
        AutonomousTradeCandidateState,
        AutonomousTradeCandidateTimingObserver,
        AutonomousTradeMarketRejection,
        AutonomousTradePackageScreenRejection,
        IncomingTradeCandidate,
        IncomingTradeCandidateBudget,
        IncomingTradeCandidateDiagnostics,
        IncomingTradeCandidateGenerationResult,
        IncomingTradeCandidateGenerator,
        AutonomousTradePackageTemplate;
export 'src/career/trade_window.dart';
export 'src/career/trade_valuation.dart'
    show
        FranchiseTradeStrategy,
        TradeEvaluationContext,
        TradeEvaluationReason,
        TradePickQualityBand,
        TradeProjectionRankSource,
        TradeValuation,
        TradeValuationV2Breakdown,
        TradeValuationV2Result;
export 'src/career/trade_franchise_assessment.dart'
    show
        TradeDraftAssetAssessment,
        TradeDraftRightsAssessment,
        TradeFinancialYearAssessment,
        TradeFranchiseAssessment,
        TradeFranchiseAssessmentService,
        TradeManagementObjective,
        TradePlayerAssessment,
        TradePositionQualityAssessment;
export 'src/career/ai_contract_management_service.dart';
export 'src/career/contract_extension_service.dart';
export 'src/career/player_release_service.dart';
export 'src/models/extension_offer_ledger.dart';
export 'src/models/ai_contract_checkpoint.dart';
export 'src/models/release_ledger.dart';
export 'src/models/guaranteed_liability.dart'
    show GuaranteedLiability, LiabilityOrigin;
