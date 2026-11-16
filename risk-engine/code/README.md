# Options Risk Recommendation Engine — Sanitized Code Package

This directory contains the public-safe code bundle linked from the portfolio site.

## Scope

These files demonstrate:
- policy-driven risk evaluation
- recommendation generation for human review
- telemetry-first data modeling
- unit-testable decision logic
- sanitized examples derived from private workflow patterns

These files do **not** provide:
- broker authentication
- API keys or tokens
- order submission
- account identifiers
- live fills or private trade history

## Included files

- `risk_evaluator.py` — deterministic evaluator for recommendation screening and review thresholds
- `test_risk_evaluator.py` — unit tests for the evaluator
- `trade_telemetry.sql` — MySQL schema for decisions, lifecycle telemetry, and lessons learned
- `recommendation_scanner_qqq_12_14dte_condors.py` — sanitized example derived from the private QQQ 12-14 DTE iron-condor scanner
- `recommendation_scanner_spx_5_8dte_condors.py` — sanitized example derived from the shorter-DTE SPX workflow pattern
- `sample_qqq_put_credit_spread.json` — illustrative JSON output matching the shape of a private spread-analysis report
- `sample_qqq_iron_condor.json` — illustrative JSON output matching the shape of a private iron-condor report

## Trade-log summary

The surrounding workflow uses a PostgreSQL trade log to record:
- date
- ticker
- strategy
- expiration
- legs
- account type
- entry price
- credit
- max loss
- breakevens
- result / close price / P&L
- notes and post-mortem context

That trade log is intentionally summarized here rather than published in full, because the public repo is meant to show architecture and engineering approach without exposing private account activity.

## Safety boundary

All public artifacts are recommendation-oriented and human-reviewed. Any real brokerage action happens outside this repo and requires separate human authorization.
