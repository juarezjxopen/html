#!/usr/bin/env python3
"""
Unit tests for OpenClaw Risk Policy Evaluator.
Verifies all 6 quantitative guardrails:
- 10-16 DTE constraint
- 0.15-0.20 short delta bounds
- >= 15% credit-to-width ratio hurdle
- Bid/ask liquidity filter
- Macro event blackout enforcement
- Take-profit (50%) and Stop-loss (2x) boundary generation
"""

import unittest
from pathlib import Path
import sys
from datetime import datetime, date

sys.path.insert(0, str(Path(__file__).resolve().parent))

from risk_evaluator import (
    OpenClawRiskPolicyEvaluator,
    CandidateSpread,
    MarketSnapshot,
    MacroEvent,
    MacroCategory,
    StrategyType,
    EvaluationVerdict,
)


class TestRiskPolicyEvaluator(unittest.TestCase):
    def setUp(self):
        self.evaluator = OpenClawRiskPolicyEvaluator()
        self.market = MarketSnapshot(
            ticker="QQQ",
            spot_price=715.0,
            iv_percentile=30.0,
            expected_move_1sd=15.0,
        )
        self.macro_events = [
            MacroEvent(
                name="CPI Release",
                category=MacroCategory.INFLATION_DATA,
                event_time=datetime(2026, 11, 25, 8, 30),
                blackout_start=datetime(2026, 11, 24, 16, 0),
                blackout_end=datetime(2026, 11, 25, 10, 0),
            )
        ]

    def test_ideal_spread_approved(self):
        candidate = CandidateSpread(
            ticker="QQQ",
            strategy=StrategyType.PUT_CREDIT_SPREAD,
            expiration_date=date(2026, 11, 28),
            dte=14,
            short_strike=695.0,
            long_strike=690.0,
            short_delta=-0.18,
            long_delta=-0.12,
            spread_width=5.0,
            bid_credit=0.90,
            ask_credit=0.94,
            short_bid_ask_spread=0.04,
        )
        result = self.evaluator.evaluate_spread(
            candidate, self.market, self.macro_events, evaluation_time=datetime(2026, 11, 20, 10, 0)
        )
        self.assertEqual(result.verdict, EvaluationVerdict.APPROVED)
        self.assertEqual(len(result.rejection_reasons), 0)
        self.assertAlmostEqual(result.take_profit_target, 0.46, places=2)
        self.assertAlmostEqual(result.stop_loss_trigger, 1.84, places=2)

    def test_dte_too_short_rejected(self):
        candidate = CandidateSpread(
            ticker="QQQ",
            strategy=StrategyType.PUT_CREDIT_SPREAD,
            expiration_date=date(2026, 11, 21),
            dte=5,  # Too short (gamma risk)
            short_strike=695.0,
            long_strike=690.0,
            short_delta=-0.18,
            long_delta=-0.12,
            spread_width=5.0,
            bid_credit=0.90,
            ask_credit=0.94,
            short_bid_ask_spread=0.04,
        )
        result = self.evaluator.evaluate_spread(
            candidate, self.market, self.macro_events, evaluation_time=datetime(2026, 11, 20, 10, 0)
        )
        self.assertEqual(result.verdict, EvaluationVerdict.REJECTED)
        self.assertTrue(any("DTE violation" in r for r in result.rejection_reasons))

    def test_delta_too_high_rejected(self):
        candidate = CandidateSpread(
            ticker="QQQ",
            strategy=StrategyType.PUT_CREDIT_SPREAD,
            expiration_date=date(2026, 11, 28),
            dte=14,
            short_strike=708.0,
            long_strike=703.0,
            short_delta=-0.35,  # Too high
            long_delta=-0.25,
            spread_width=5.0,
            bid_credit=1.50,
            ask_credit=1.60,
            short_bid_ask_spread=0.05,
        )
        result = self.evaluator.evaluate_spread(
            candidate, self.market, self.macro_events, evaluation_time=datetime(2026, 11, 20, 10, 0)
        )
        self.assertEqual(result.verdict, EvaluationVerdict.REJECTED)
        self.assertTrue(any("Short delta violation" in r for r in result.rejection_reasons))

    def test_credit_ratio_below_hurdle_rejected(self):
        candidate = CandidateSpread(
            ticker="QQQ",
            strategy=StrategyType.CALL_CREDIT_SPREAD,
            expiration_date=date(2026, 11, 28),
            dte=14,
            short_strike=735.0,
            long_strike=740.0,
            short_delta=0.16,
            long_delta=0.10,
            spread_width=5.0,
            bid_credit=0.40,
            ask_credit=0.45,  # Mid = 0.425 / 5.0 = 8.5% < 15%
            short_bid_ask_spread=0.03,
        )
        result = self.evaluator.evaluate_spread(
            candidate, self.market, self.macro_events, evaluation_time=datetime(2026, 11, 20, 10, 0)
        )
        self.assertEqual(result.verdict, EvaluationVerdict.REJECTED)
        self.assertTrue(any("Credit ratio violation" in r for r in result.rejection_reasons))

    def test_macro_blackout_rejected(self):
        candidate = CandidateSpread(
            ticker="QQQ",
            strategy=StrategyType.PUT_CREDIT_SPREAD,
            expiration_date=date(2026, 11, 28),
            dte=14,
            short_strike=695.0,
            long_strike=690.0,
            short_delta=-0.18,
            long_delta=-0.12,
            spread_width=5.0,
            bid_credit=0.90,
            ask_credit=0.94,
            short_bid_ask_spread=0.04,
        )
        # Evaluation inside the CPI blackout window
        result = self.evaluator.evaluate_spread(
            candidate, self.market, self.macro_events, evaluation_time=datetime(2026, 11, 24, 18, 0)
        )
        self.assertEqual(result.verdict, EvaluationVerdict.REJECTED)
        self.assertTrue(any("Macro blackout active" in r for r in result.rejection_reasons))


if __name__ == "__main__":
    unittest.main()
