#!/usr/bin/env python3
"""Sanitized SPX 5-8 DTE iron-condor recommendation scanner.

Derived from a private workflow pattern, but intentionally reduced to mocked inputs,
plain Python data structures, and review-oriented outputs.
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
    wing_width: float

    @property
    def max_loss(self) -> float:
        return round(self.wing_width - self.entry_credit, 2)


def evaluate(candidate: CondorCandidate) -> tuple[str, list[str]]:
    notes: list[str] = []
    if not 5 <= candidate.dte <= 8:
        notes.append("DTE outside 5-8 window")
    if not 0.10 <= abs(candidate.put_short_delta) <= 0.18:
        notes.append("put delta outside conservative SPX range")
    if not 0.10 <= abs(candidate.call_short_delta) <= 0.18:
        notes.append("call delta outside conservative SPX range")
    if candidate.entry_credit <= 0:
        notes.append("non-positive credit")
    if candidate.put_short >= candidate.call_short:
        notes.append("invalid strike ordering")
    status = "RECOMMEND_REVIEW" if not notes else "REJECT"
    return status, notes


def render(candidates: Iterable[CondorCandidate]) -> list[dict]:
    rows = []
    for candidate in candidates:
        status, notes = evaluate(candidate)
        rows.append(
            {
                "symbol": candidate.symbol,
                "expiration": candidate.expiration,
                "dte": candidate.dte,
                "structure": f"{candidate.put_short}/{candidate.put_long} / {candidate.call_short}/{candidate.call_long}",
                "entry_credit": candidate.entry_credit,
                "max_loss": candidate.max_loss,
                "review_threshold": round(candidate.entry_credit * 2.0, 2),
                "status": status,
                "notes": notes,
            }
        )
    return rows


if __name__ == "__main__":
    sample = [
        CondorCandidate("SPX", "2026-09-18", 6, 5400, 5390, 5710, 5720, -0.12, 0.11, 2.35, 10.0),
        CondorCandidate("SPX", "2026-09-18", 4, 5420, 5410, 5700, 5710, -0.21, 0.10, 1.95, 10.0),
    ]
    for row in render(sample):
        print(row)
