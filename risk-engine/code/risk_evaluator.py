#!/usr/bin/env python3
"""
OpenClaw Risk-Rule Policy Evaluator & Order Staging Engine (Sanitized Mock)
Author: Juan Juarez (juanjuarez.org)

Demonstrates the core evaluation logic for options credit spreads & iron condors:
1. Ingests candidate spread structures and current market telemetry.
2. Checks macro calendar event blackouts (FOMC, CPI, etc.).
3. Evaluates quantitative guardrails:
   - DTE selection (10 to 16 DTE)
   - Short Delta bounds (0.15 to 0.20)
   - Minimum Credit-to-Width ratio (>= 15%)
   - Maximum bid/ask slippage
4. Simulates adverse stress moves (1.5x expected move).
5. Generates deterministic APPROVED / REJECTED audit records.
6. Builds a reviewable recommendation packet with dynamic 50% take-profit and 2x credit review boundaries.
"""

from __future__ import annotations
from dataclasses import dataclass, field
from datetime import datetime, date, timedelta
from enum import Enum
from typing import List, Optional, Dict, Any
import json
import math


class StrategyType(str, Enum):
    PUT_CREDIT_SPREAD = "PUT_CREDIT_SPREAD"
    CALL_CREDIT_SPREAD = "CALL_CREDIT_SPREAD"
    IRON_CONDOR = "IRON_CONDOR"


class MacroCategory(str, Enum):
    FED_MONETARY = "FED_MONETARY"
    INFLATION_DATA = "INFLATION_DATA"
    EMPLOYMENT_DATA = "EMPLOYMENT_DATA"
    MEGA_EARNINGS = "MEGA_EARNINGS"


class EvaluationVerdict(str, Enum):
    APPROVED = "APPROVED"
    REJECTED = "REJECTED"
    WARNING_FLAGGED = "WARNING_FLAGGED"


@dataclass(frozen=True)
class MacroEvent:
    name: str
    category: MacroCategory
    event_time: datetime
    blackout_start: datetime
    blackout_end: datetime


@dataclass(frozen=True)
class MarketSnapshot:
    ticker: str
    spot_price: float
    iv_percentile: float
    expected_move_1sd: float
    captured_at: datetime = field(default_factory=datetime.utcnow)


@dataclass(frozen=True)
class CandidateSpread:
    ticker: str
    strategy: StrategyType
    expiration_date: date
    dte: int
    short_strike: float
    long_strike: float
    short_delta: float
    long_delta: float
    spread_width: float
    bid_credit: float
    ask_credit: float
    short_bid_ask_spread: float

    @property
    def mid_credit(self) -> float:
        return round((self.bid_credit + self.ask_credit) / 2.0, 4)

    @property
    def credit_width_ratio(self) -> float:
        if self.spread_width <= 0:
            return 0.0
        return round(self.mid_credit / self.spread_width, 4)

    @property
    def max_defined_loss(self) -> float:
        return round(self.spread_width - self.mid_credit, 4)


@dataclass
class PolicyEvaluationResult:
    candidate: CandidateSpread
    verdict: EvaluationVerdict
    rejection_reasons: List[str]
    rule_results: Dict[str, bool]
    projected_stress_loss: float
    max_defined_loss: float
    take_profit_target: float
    stop_loss_trigger: float
    evaluated_at: datetime = field(default_factory=datetime.utcnow)


@dataclass
class StagedLimitOrder:
    order_id: str
    ticker: str
    strategy: StrategyType
    contracts: int
    limit_credit: float
    take_profit_limit: float
    stop_loss_boundary: float
    max_slippage: float = 0.03
    status: str = "STAGED"
    created_at: datetime = field(default_factory=datetime.utcnow)


class OpenClawRiskPolicyEvaluator:
    """
    Deterministic rule engine enforcing systematic capital preservation guardrails.
    """

    def __init__(
        self,
        min_dte: int = 10,
        max_dte: int = 16,
        min_abs_delta: float = 0.15,
        max_abs_delta: float = 0.20,
        min_credit_width_ratio: float = 0.15,
        max_bid_ask_spread: float = 0.10,
        max_portfolio_stress_loss_pct: float = 0.02,  # 2% max stress loss on equity
        portfolio_equity: float = 500_000.0,
    ):
        self.min_dte = min_dte
        self.max_dte = max_dte
        self.min_abs_delta = min_abs_delta
        self.max_abs_delta = max_abs_delta
        self.min_credit_width_ratio = min_credit_width_ratio
        self.max_bid_ask_spread = max_bid_ask_spread
        self.max_portfolio_stress_loss_pct = max_portfolio_stress_loss_pct
        self.portfolio_equity = portfolio_equity

    def evaluate_spread(
        self,
        candidate: CandidateSpread,
        market: MarketSnapshot,
        macro_calendar: List[MacroEvent],
        evaluation_time: Optional[datetime] = None,
    ) -> PolicyEvaluationResult:
        now = evaluation_time or datetime.utcnow()
        rejections: List[str] = []
        rules: Dict[str, bool] = {}

        # 1. DTE Selection Guardrail (10 to 16 DTE)
        # Avoids extreme gamma cliff of 0-5 DTE while maintaining rapid theta decay
        dte_pass = self.min_dte <= candidate.dte <= self.max_dte
        rules["rule_dte_range"] = dte_pass
        if not dte_pass:
            rejections.append(
                f"DTE violation: {candidate.dte} DTE outside target window [{self.min_dte}, {self.max_dte}]."
            )

        # 2. Short Delta Bound Guardrail (0.15 to 0.20)
        # Statistical buffer > 1 standard deviation out of the money
        abs_delta = abs(candidate.short_delta)
        delta_pass = self.min_abs_delta <= abs_delta <= self.max_abs_delta
        rules["rule_delta_bound"] = delta_pass
        if not delta_pass:
            rejections.append(
                f"Short delta violation: |Δ|={abs_delta:.3f} outside guideline [{self.min_abs_delta}, {self.max_abs_delta}]."
            )

        # 3. Credit-to-Width Ratio Guardrail (>= 15%)
        # Enforces positive asymmetry: prevents risking $5 to make $0.20
        ratio_pass = candidate.credit_width_ratio >= self.min_credit_width_ratio
        rules["rule_credit_width_ratio"] = ratio_pass
        if not ratio_pass:
            rejections.append(
                f"Credit ratio violation: {candidate.credit_width_ratio:.1%} below minimum hurdle {self.min_credit_width_ratio:.1%}."
            )

        # 4. Bid-Ask Spread Liquidity Filter
        liquidity_pass = candidate.short_bid_ask_spread <= self.max_bid_ask_spread
        rules["rule_liquidity_spread"] = liquidity_pass
        if not liquidity_pass:
            rejections.append(
                f"Liquidity violation: Short bid/ask spread ${candidate.short_bid_ask_spread:.2f} exceeds max ${self.max_bid_ask_spread:.2f}."
            )

        # 5. Macro Event Blackout Gating
        # Rejects entries ahead of high-impact catalysts (FOMC, CPI, Jobs reports)
        macro_clean = True
        for event in macro_calendar:
            if event.blackout_start <= now <= event.blackout_end:
                macro_clean = False
                rejections.append(
                    f"Macro blackout active: '{event.name}' ({event.category.value}) "
                    f"window active from {event.blackout_start.strftime('%Y-%m-%d %H:%M')} to {event.blackout_end.strftime('%Y-%m-%d %H:%M')}."
                )
        rules["rule_macro_event_clear"] = macro_clean

        # 6. Adverse Stress Loss Simulation
        # Simulate an immediate 1.5x 1-SD adverse gap against the short strike
        stress_loss_per_contract = self._simulate_stress_loss(candidate, market)
        rules["rule_stress_simulation"] = stress_loss_per_contract <= (candidate.spread_width * 0.70)

        # Calculate Systematic Exit Boundaries
        # Rule: Take-profit at 50% credit collected; Stop-loss at 2x credit (100% loss of credit)
        take_profit_target = round(candidate.mid_credit * 0.50, 4)
        stop_loss_trigger = round(candidate.mid_credit * 2.00, 4)

        verdict = EvaluationVerdict.APPROVED if len(rejections) == 0 else EvaluationVerdict.REJECTED

        return PolicyEvaluationResult(
            candidate=candidate,
            verdict=verdict,
            rejection_reasons=rejections,
            rule_results=rules,
            projected_stress_loss=stress_loss_per_contract,
            max_defined_loss=candidate.max_defined_loss,
            take_profit_target=take_profit_target,
            stop_loss_trigger=stop_loss_trigger,
            evaluated_at=now,
        )

    def stage_broker_order(
        self,
        evaluation: PolicyEvaluationResult,
        contracts: int = 50,
    ) -> StagedLimitOrder:
        """
        Creates a reviewable recommendation payload for approved evaluations.
        """
        if evaluation.verdict != EvaluationVerdict.APPROVED:
            raise ValueError(f"Cannot stage unapproved candidate: {evaluation.rejection_reasons}")

        c = evaluation.candidate
        order_ref = f"ORD-{c.ticker}-{int(datetime.utcnow().timestamp())}"

        return StagedLimitOrder(
            order_id=order_ref,
            ticker=c.ticker,
            strategy=c.strategy,
            contracts=contracts,
            limit_credit=c.mid_credit,
            take_profit_limit=evaluation.take_profit_target,
            stop_loss_boundary=evaluation.stop_loss_trigger,
            max_slippage=0.03,
            status="STAGED",
        )

    def _simulate_stress_loss(self, candidate: CandidateSpread, market: MarketSnapshot) -> float:
        """
        Calculates projected loss under a 1.5x expected move adverse gap.
        """
        adverse_move = market.expected_move_1sd * 1.5
        if candidate.strategy == StrategyType.PUT_CREDIT_SPREAD:
            simulated_spot = market.spot_price - adverse_move
            intrinsic = max(0.0, candidate.short_strike - simulated_spot)
        elif candidate.strategy == StrategyType.CALL_CREDIT_SPREAD:
            simulated_spot = market.spot_price + adverse_move
            intrinsic = max(0.0, simulated_spot - candidate.short_strike)
        else:
            intrinsic = max(0.0, adverse_move - (candidate.short_strike * 0.02))

        simulated_loss = min(candidate.spread_width, intrinsic + (candidate.mid_credit * 0.3)) - candidate.mid_credit
        return round(max(0.0, simulated_loss), 4)


# ------------------------------------------------------------------------------
# Demonstration / CLI Runner
# ------------------------------------------------------------------------------
if __name__ == "__main__":
    evaluator = OpenClawRiskPolicyEvaluator()

    snapshot = MarketSnapshot(
        ticker="QQQ",
        spot_price=715.50,
        iv_percentile=28.5,
        expected_move_1sd=14.20,
    )

    macro_events = [
        MacroEvent(
            name="FOMC Rate Decision",
            category=MacroCategory.FED_MONETARY,
            event_time=datetime(2026, 11, 20, 14, 0),
            blackout_start=datetime(2026, 11, 20, 10, 0),
            blackout_end=datetime(2026, 11, 20, 16, 0),
        )
    ]

    print("=== OpenClaw Risk Policy Evaluator Demo ===")

    # Case A: Ideal Qualifying Spread (14 DTE, 0.17 Delta, 18% Credit Ratio)
    qualifying = CandidateSpread(
        ticker="QQQ",
        strategy=StrategyType.PUT_CREDIT_SPREAD,
        expiration_date=date(2026, 11, 28),
        dte=14,
        short_strike=695.0,
        long_strike=690.0,
        short_delta=-0.175,
        long_delta=-0.110,
        spread_width=5.0,
        bid_credit=0.90,
        ask_credit=0.94,
        short_bid_ask_spread=0.04,
    )

    eval_a = evaluator.evaluate_spread(qualifying, snapshot, macro_events)
    print(f"\nCandidate A (Compliant Spread): Verdict = {eval_a.verdict.value}")
    print(f"  Credit Offered: ${qualifying.mid_credit:.2f} ({qualifying.credit_width_ratio:.1%} of width)")
    print(f"  Take-Profit 50%: ${eval_a.take_profit_target:.2f}")
    print(f"  Stop-Loss 2x:    ${eval_a.stop_loss_trigger:.2f}")
    staged = evaluator.stage_broker_order(eval_a, contracts=50)
    print(f"  Order Staged: {staged.order_id} ({staged.contracts} cts @ ${staged.limit_credit:.2f})")

    # Case B: Violating Spread (5 DTE - gamma risk, 0.32 Delta - too aggressive, 10% credit)
    non_compliant = CandidateSpread(
        ticker="QQQ",
        strategy=StrategyType.CALL_CREDIT_SPREAD,
        expiration_date=date(2026, 11, 18),
        dte=5,
        short_strike=725.0,
        long_strike=730.0,
        short_delta=0.320,
        long_delta=0.220,
        spread_width=5.0,
        bid_credit=0.48,
        ask_credit=0.52,
        short_bid_ask_spread=0.08,
    )

    eval_b = evaluator.evaluate_spread(non_compliant, snapshot, macro_events)
    print(f"\nCandidate B (Aggressive Spread): Verdict = {eval_b.verdict.value}")
    print("  Rejection reasons:")
    for reason in eval_b.rejection_reasons:
        print(f"    - {reason}")
