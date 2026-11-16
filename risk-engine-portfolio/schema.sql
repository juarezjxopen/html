-- ==============================================================================
-- OpenClaw Trade Telemetry & Risk-Engine DDL Schema (MySQL 8.0+)
-- Author: Juan Juarez (juanjuarez.org)
-- Purpose: End-to-end telemetry pipeline schema capturing market snapshots,
--          macro calendar risk filters, automated policy evaluation decisions,
--          broker order staging, position telemetry, and post-mortem lessons.
-- ==============================================================================

CREATE DATABASE IF NOT EXISTS `trade_telemetry`
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_unicode_ci;

USE `trade_telemetry`;

-- ------------------------------------------------------------------------------
-- 1. MARKET SNAPSHOTS
-- Real-time underlying pricing, implied volatility regime, and expected moves.
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `market_snapshots` (
    `snapshot_id`           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `ticker`                VARCHAR(16) NOT NULL,
    `spot_price`            DECIMAL(10, 4) NOT NULL,
    `iv_rank`               DECIMAL(5, 2) NULL COMMENT '0.00 to 100.00 percentile rank',
    `iv_percentile`         DECIMAL(5, 2) NULL COMMENT 'Trailing 1-year IV percentile',
    `vix_level`             DECIMAL(6, 2) NULL COMMENT 'VIX index at snapshot time',
    `historical_vol_20d`    DECIMAL(6, 4) NULL COMMENT '20-day annualized realized volatility',
    `expected_move_1sd`     DECIMAL(10, 4) NULL COMMENT '1-standard deviation expected move',
    `expected_move_2sd`     DECIMAL(10, 4) NULL COMMENT '2-standard deviation expected move',
    `captured_at`           DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (`snapshot_id`),
    INDEX `idx_ticker_captured` (`ticker`, `captured_at`)
) ENGINE=InnoDB COMMENT='Underlying price & volatility regime telemetry';

-- ------------------------------------------------------------------------------
-- 2. MACRO CATALYST CALENDAR
-- High-impact binary event filters (FOMC, CPI, PPI, NFP, mega-cap earnings).
-- Enforces mandatory de-risking and execution blackout windows.
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `macro_catalyst_calendar` (
    `catalyst_id`           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `event_name`            VARCHAR(64) NOT NULL COMMENT 'e.g. FOMC Rate Decision, CPI Release, NVDA Earnings',
    `category`              ENUM('FED_MONETARY', 'INFLATION_DATA', 'EMPLOYMENT_DATA', 'MEGA_EARNINGS', 'GEOPOLITICAL') NOT NULL,
    `event_timestamp`       DATETIME NOT NULL,
    `blackout_start`        DATETIME NOT NULL COMMENT 'Window where new open spreads are rejected',
    `blackout_end`          DATETIME NOT NULL COMMENT 'Window where existing positions require hedging or closure',
    `impact_tier`           ENUM('LOW', 'MEDIUM', 'HIGH', 'CRITICAL') NOT NULL DEFAULT 'HIGH',
    `is_active`             TINYINT(1) NOT NULL DEFAULT 1,
    `notes`                 TEXT NULL,
    `created_at`            DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`catalyst_id`),
    INDEX `idx_blackout_window` (`blackout_start`, `blackout_end`, `is_active`)
) ENGINE=InnoDB COMMENT='Macro risk gating calendar for automated entry/exit filters';

-- ------------------------------------------------------------------------------
-- 3. CANDIDATE SPREADS
-- Ingested vertical options spreads and iron condors evaluated by the pipeline.
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `candidate_spreads` (
    `candidate_id`          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `snapshot_id`           BIGINT UNSIGNED NOT NULL,
    `ticker`                VARCHAR(16) NOT NULL,
    `strategy_type`         ENUM('PUT_CREDIT_SPREAD', 'CALL_CREDIT_SPREAD', 'IRON_CONDOR') NOT NULL,
    `expiration_date`       DATE NOT NULL,
    `dte`                   INT UNSIGNED NOT NULL COMMENT 'Days to expiration at evaluation time',
    `short_strike`          DECIMAL(10, 4) NOT NULL,
    `long_strike`           DECIMAL(10, 4) NOT NULL,
    `condor_call_short`     DECIMAL(10, 4) NULL COMMENT 'Used if Iron Condor',
    `condor_call_long`      DECIMAL(10, 4) NULL COMMENT 'Used if Iron Condor',
    `short_delta`           DECIMAL(6, 4) NOT NULL,
    `long_delta`            DECIMAL(6, 4) NOT NULL,
    `spread_width`          DECIMAL(10, 4) NOT NULL,
    `net_credit_offered`    DECIMAL(10, 4) NOT NULL,
    `credit_width_ratio`    DECIMAL(6, 4) GENERATED ALWAYS AS (`net_credit_offered` / `spread_width`) STORED,
    `bid_ask_spread_short`  DECIMAL(6, 4) NOT NULL,
    `bid_ask_spread_long`   DECIMAL(6, 4) NOT NULL,
    `created_at`            DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (`candidate_id`),
    FOREIGN KEY (`snapshot_id`) REFERENCES `market_snapshots` (`snapshot_id`) ON DELETE CASCADE,
    INDEX `idx_candidate_filter` (`ticker`, `dte`, `short_delta`, `credit_width_ratio`)
) ENGINE=InnoDB COMMENT='Pre-evaluated spread structures ingested from options chains';

-- ------------------------------------------------------------------------------
-- 4. POLICY EVALUATION AUDIT LOG
-- Complete deterministic verification record: every rule verdict, stress-loss
-- projection, and pass/fail reasoning executed by OpenClaw.
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `policy_evaluations` (
    `evaluation_id`         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `candidate_id`          BIGINT UNSIGNED NOT NULL,
    `verdict`               ENUM('APPROVED', 'REJECTED', 'WARNING_FLAGGED') NOT NULL,
    -- Rule compliance checks (1 = pass, 0 = fail)
    `rule_dte_pass`         TINYINT(1) NOT NULL COMMENT 'Target 10 <= DTE <= 16',
    `rule_delta_pass`       TINYINT(1) NOT NULL COMMENT 'Target 0.15 <= |delta| <= 0.20',
    `rule_credit_ratio_pass` TINYINT(1) NOT NULL COMMENT 'Target credit/width >= 0.15 (15%)',
    `rule_liquidity_pass`   TINYINT(1) NOT NULL COMMENT 'Bid/ask spread within tight threshold',
    `rule_macro_clear_pass` TINYINT(1) NOT NULL COMMENT 'No active macro blackout window',
    `rule_stress_test_pass` TINYINT(1) NOT NULL COMMENT 'Stress loss within defined risk tolerance',
    -- Quantitative metrics computed
    `projected_stress_loss` DECIMAL(10, 4) NOT NULL COMMENT 'Simulated loss under 1.5x expected adverse move',
    `max_defined_loss`      DECIMAL(10, 4) NOT NULL COMMENT 'Width minus credit collected',
    `recommended_contracts` INT UNSIGNED NOT NULL DEFAULT 0,
    `rejection_reasons`     JSON NULL COMMENT 'Detailed list of violated policy constraints',
    `evaluator_engine`      VARCHAR(32) NOT NULL DEFAULT 'OpenClaw-PolicyEngine-v2.4',
    `evaluated_at`          DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (`evaluation_id`),
    FOREIGN KEY (`candidate_id`) REFERENCES `candidate_spreads` (`candidate_id`) ON DELETE CASCADE,
    INDEX `idx_verdict_eval` (`verdict`, `evaluated_at`)
) ENGINE=InnoDB COMMENT='Audit trail of algorithmic policy and risk evaluations';

-- ------------------------------------------------------------------------------
-- 5. BROKER LIMIT-ORDER STAGING
-- Staged conditional limit orders with slippage protection and execution state.
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `staged_orders` (
    `order_id`              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `evaluation_id`         BIGINT UNSIGNED NOT NULL,
    `broker_order_ref`      VARCHAR(64) NULL COMMENT 'External broker order ticket ID',
    `account_type`          ENUM('ROTH_IRA', 'TRADITIONAL_IRA', 'TAXABLE') NOT NULL,
    `order_status`          ENUM('STAGED', 'TRANSMITTED', 'FILLED', 'REJECTED', 'CANCELLED', 'EXPIRED') NOT NULL DEFAULT 'STAGED',
    `order_action`          ENUM('SELL_TO_OPEN', 'BUY_TO_CLOSE', 'SELL_TO_CLOSE', 'BUY_TO_OPEN') NOT NULL,
    `limit_price`           DECIMAL(10, 4) NOT NULL,
    `max_slippage_cents`    DECIMAL(6, 4) NOT NULL DEFAULT 0.0300 COMMENT 'Max 3 cents tolerance',
    `contracts_staged`      INT UNSIGNED NOT NULL,
    `contracts_filled`      INT UNSIGNED NOT NULL DEFAULT 0,
    `avg_fill_price`        DECIMAL(10, 4) NULL,
    `staged_at`             DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `filled_at`             DATETIME(3) NULL,
    PRIMARY KEY (`order_id`),
    FOREIGN KEY (`evaluation_id`) REFERENCES `policy_evaluations` (`evaluation_id`),
    INDEX `idx_order_state` (`order_status`, `staged_at`)
) ENGINE=InnoDB COMMENT='Limit order staging and fill execution telemetry';

-- ------------------------------------------------------------------------------
-- 6. ACTIVE TRADE TELEMETRY & RISK MONITORING
-- Live position monitoring with real-time mark-to-market, delta drift,
-- gamma cliff indicators, and automatic stop/take-profit triggers.
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `trade_telemetry` (
    `telemetry_id`          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `order_id`              BIGINT UNSIGNED NOT NULL,
    `ticker`                VARCHAR(16) NOT NULL,
    `strategy_type`         ENUM('PUT_CREDIT_SPREAD', 'CALL_CREDIT_SPREAD', 'IRON_CONDOR') NOT NULL,
    `account_type`          ENUM('ROTH_IRA', 'TRADITIONAL_IRA', 'TAXABLE') NOT NULL,
    `contracts`             INT UNSIGNED NOT NULL,
    `initial_credit`        DECIMAL(10, 4) NOT NULL,
    `take_profit_target`    DECIMAL(10, 4) GENERATED ALWAYS AS (`initial_credit` * 0.5000) STORED COMMENT '50% Take-Profit price',
    `stop_loss_trigger`     DECIMAL(10, 4) GENERATED ALWAYS AS (`initial_credit` * 2.0000) STORED COMMENT '2x Credit Stop boundary',
    `current_market_price`  DECIMAL(10, 4) NOT NULL,
    `unrealized_pnl`        DECIMAL(12, 4) NOT NULL,
    `peak_unrealized_pnl`   DECIMAL(12, 4) NOT NULL DEFAULT 0.0000,
    `current_short_delta`   DECIMAL(6, 4) NOT NULL,
    `is_short_strike_tested` TINYINT(1) NOT NULL DEFAULT 0 COMMENT '1 if underlying within 1% of short strike',
    `single_side_hedged`    TINYINT(1) NOT NULL DEFAULT 0 COMMENT '1 if tested leg trimmed/rolled',
    `last_monitored_at`     DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    PRIMARY KEY (`telemetry_id`),
    FOREIGN KEY (`order_id`) REFERENCES `staged_orders` (`order_id`),
    INDEX `idx_live_risk` (`is_short_strike_tested`, `unrealized_pnl`)
) ENGINE=InnoDB COMMENT='Real-time mark-to-market and automated trigger monitor';

-- ------------------------------------------------------------------------------
-- 7. TRADE CLOSURES & ATTRIBUTION
-- Completed trades with trigger attribution, realized P&L, and hold duration.
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `trade_closures` (
    `closure_id`            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `order_id`              BIGINT UNSIGNED NOT NULL,
    `exit_trigger`          ENUM('TAKE_PROFIT_50PCT', 'STOP_LOSS_2X', 'EXPIRATION_WORTHLESS', 'PRE_EVENT_DERISK', 'SINGLE_SIDE_DEFENSE', 'MANUAL_DISCRETIONARY') NOT NULL,
    `close_price`           DECIMAL(10, 4) NOT NULL,
    `net_realized_pnl`      DECIMAL(12, 4) NOT NULL,
    `roi_on_risk`           DECIMAL(8, 4) NOT NULL COMMENT 'Realized P&L / Max Capital at Risk',
    `hold_duration_hours`   DECIMAL(8, 2) NOT NULL,
    `closed_at`             DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    PRIMARY KEY (`closure_id`),
    FOREIGN KEY (`order_id`) REFERENCES `staged_orders` (`order_id`),
    INDEX `idx_exit_trigger` (`exit_trigger`, `closed_at`)
) ENGINE=InnoDB COMMENT='Realized trade execution and exit trigger attribution';

-- ------------------------------------------------------------------------------
-- 8. LESSONS-LEARNED & ENGINEERING POST-MORTEMS
-- Formal SRE / platform incident-style post-mortem for any trade incurring
-- abnormal slippage, stop breach, or volatility event.
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `lessons_learned_postmortems` (
    `postmortem_id`         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `closure_id`            BIGINT UNSIGNED NOT NULL,
    `market_regime`         ENUM('LOW_VOL_TRENDING', 'HIGH_VOL_CHOP', 'EVENT_GAP', 'FLASH_SPIKE', 'ORDERLY_RANGE') NOT NULL,
    `incident_summary`      VARCHAR(255) NOT NULL,
    `root_cause_analysis`   TEXT NOT NULL,
    `guardrail_efficacy`    ENUM('PREVENTED_DISASTER', 'OPERATED_AS_DESIGNED', 'EARLY_FALSE_ALARM', 'MISSED_PROTECTION') NOT NULL,
    `actionable_remedy`     TEXT NOT NULL COMMENT 'Concrete parameter refinement or pipeline enhancement',
    `status`                ENUM('OPEN_INVESTIGATION', 'RESOLVED_POLICY_UPDATED', 'ARCHIVED') NOT NULL DEFAULT 'RESOLVED_POLICY_UPDATED',
    `reviewed_by`           VARCHAR(64) NOT NULL DEFAULT 'Juan Juarez',
    `created_at`            DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`postmortem_id`),
    FOREIGN KEY (`closure_id`) REFERENCES `trade_closures` (`closure_id`)
) ENGINE=InnoDB COMMENT='Engineering post-mortems and continuous learning loops';
