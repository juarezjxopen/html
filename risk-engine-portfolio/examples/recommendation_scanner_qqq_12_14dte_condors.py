#!/usr/bin/env python3
"""Sanitized QQQ 12-14 DTE iron-condor recommendation scanner.

This public-safe sample preserves the rule shape of the private tool while removing
all live brokerage connectivity, account identifiers, and order-submission paths.
It produces reviewable recommendations from mocked candidate data only.
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Iterable


@dataclass(frozen=True)
class CondorCandidate:
    symbol: str
    expiration: str
    dte: int
    put_short: float
    put_long: float
    call_short: float
    call_long: float
    put_short_delta: float
    call_short_delta: float
    entry_credit: float
    max_width: float
    expected_move: float

    @property
    def max_loss(self) -> float:
        return round(self.max_width - self.entry_credit, 2)

    @property
    def credit_width_ratio(self) -> float:
        return round(self.entry_credit / self.max_width, 4)


def passes_policy(candidate: CondorCandidate) -> tuple[bool, list[str]]:
    reasons: list[str] = []
    if not 12 <= candidate.dte <= 14:
        reasons.append("DTE outside 12-14 window")
    if not 0.15 <= abs(candidate.put_short_delta) <= 0.20:
        reasons.append("put delta outside 0.15-0.20")
    if not 0.15 <= abs(candidate.call_short_delta) <= 0.20:
        reasons.append("call delta outside 0.15-0.20")
    if candidate.credit_width_ratio < 0.15:
        reasons.append("credit/width below 15%")
    if candidate.put_short >= candidate.call_short:
        reasons.append("invalid strike ordering")
    return (len(reasons) == 0, reasons)


def recommend(candidates: Iterable[CondorCandidate]) -> list[dict]:
    recommendations = []
    for candidate in candidates:
        ok, reasons = passes_policy(candidate)
        if not ok:
            continue
        recommendations.append(
            {
                "symbol": candidate.symbol,
                "expiration": candidate.expiration,
                "dte": candidate.dte,
                "structure": (
                    f"{candidate.put_short:.0f}/{candidate.put_long:.0f} put spread + "
                    f"{candidate.call_short:.0f}/{candidate.call_long:.0f} call spread"
                ),
                "entry_credit": candidate.entry_credit,
                "max_loss": candidate.max_loss,
                "credit_width_ratio_pct": round(candidate.credit_width_ratio * 100, 1),
                "profit_take_recommendation": round(candidate.entry_credit * 0.50, 2),
                "review_threshold": round(candidate.entry_credit * 2.0, 2),
                "expected_move_reference": candidate.expected_move,
                "status": "RECOMMEND_REVIEW",
            }
        )
    return recommendations


if __name__ == "__main__":
    mocked_candidates = [
        CondorCandidate("QQQ", "2026-09-18", 13, 675, 672, 740, 743, -0.17, 0.16, 1.02, 3.0, 18.5),
        CondorCandidate("QQQ", "2026-09-18", 11, 680, 677, 738, 741, -0.22, 0.16, 0.84, 3.0, 18.5),
    ]
    for row in recommend(mocked_candidates):
        print(row)
