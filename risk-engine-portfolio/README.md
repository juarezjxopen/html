# OpenClaw Risk Engine & Telemetry Pipeline

**Author:** Juan Juarez ([juanjuarez.org](https://juanjuarez.org))  
**Focus:** Cloud Observability, Platform Reliability & Risk Recommendation Telemetry

---

## Executive Summary

This repository presents the sanitized telemetry schema and automated policy evaluation engine behind Juan Juarez's defined-risk options trading architecture. Built using enterprise observability principles honed across 1,200+ AWS accounts and large-scale SaaS environments, the system treats **risk as a first-class telemetry metric**.

Rather than relying on unmanaged premium collection or discretionary execution, all candidate structures pass through a deterministic, 5-stage evaluation pipeline that enforces systematic guardrails before any recommendation is surfaced for human review.

---

## End-to-End Pipeline Architecture

```
[ 1. Ingestion Layer ]      Options chains, Greeks, underlying spot & IV surfaces (Polygon / IBKR)
         │
         ▼
[ 2. Macro Risk Gating ]    High-impact event calendar (FOMC, CPI, NFP) & automated blackout filters
         │
         ▼
[ 3. OpenClaw Policy ]      Deterministic guardrail evaluator (10-16 DTE, 0.15-0.20 Δ, ≥15% Credit/Width)
         │                  + 1.5x expected move adverse stress simulation
         ▼
[ 4. Recommendation Packet ] Suggested limit-price, slippage, and TP/SL review levels for a human decision
         │
         ▼
[ 5. Telemetry & Schema ]   MySQL/MariaDB historical telemetry, mark-to-market drift & post-mortems
```

---

## The 6 Core Systematic Guardrails

| Guardrail | Threshold | Operational Rationale | Volatility Stress Behavior |
| :--- | :--- | :--- | :--- |
| **DTE Selection** | **10–16 DTE** | Optimal theta decay zone; avoids the severe gamma cliff of 0–5 DTE while avoiding extended multi-week macro exposure. | Controlled gamma acceleration allows orderly exit if tested. |
| **Short Delta** | **0.15–0.20 Δ** | Positions short strikes beyond the 1-standard-deviation expected move boundary (~80–85% probability OTM). | Absorbs routine intraday noise without triggering early exit thresholds. |
| **Credit / Width** | **≥ 15.0%** | Requires minimum risk-adjusted reward (e.g. collecting ≥ $0.75 on a $5.00-wide spread). | Eliminates asymmetric negative-skew trades where tail risk dwarfs premium. |
| **Take-Profit (TP)** | **50% of Credit** | Closes winning trades early once the bulk of premium is decayed, freeing up capital and resetting gamma risk. | Locks in gains before late-cycle volatility reversals erode profits. |
| **Stop-Loss (SL)** | **2.0× Credit** | Strict boundary to contain loss at 100% of collected premium (e.g., exit at $1.80 on a $0.90 credit). | Prevents maximum defined loss ($4.10) during sustained directional trends. |
| **Single-Side Defense**| **Independent Legs**| In Iron Condors, each side is evaluated and managed independently. If the tested side trips risk limits, it is trimmed or closed while the safe side decays. | Decouples leg risk and avoids compounding portfolio delta. |

---

## Repository Structure

```
├── schema.sql           # MySQL 8.0+ production DDL: snapshots, macro gates, candidate spreads,
│                        # policy evaluations, recommendation packaging, live telemetry, and post-mortems.
├── risk_evaluator.py    # Python policy engine enforcing DTE, delta, credit ratio, macro blackouts,
│                        # and simulated adverse stress loss.
├── test_evaluator.py    # Unit tests validating each guardrail constraint.
├── examples/            # Public-safe recommendation scanners and illustrative JSON reports.
└── README.md            # Architecture documentation and risk-control methodology.
```

---

## Quickstart

### 1. Run the Policy Evaluator Demo
```bash
cd risk-engine-portfolio
python3 risk_evaluator.py
```

### 2. Run the Unit Test Suite
```bash
cd risk-engine-portfolio
python3 -m unittest test_evaluator.py -v
```

### 3. Initialize the Database Schema (MySQL 8.0+)
```bash
cd risk-engine-portfolio
mysql -u root -p < schema.sql
```

---

## Key SQL Telemetry Queries

### Real-Time Tested Short Strikes
```sql
SELECT 
    t.telemetry_id,
    t.ticker,
    t.strategy_type,
    t.contracts,
    t.initial_credit,
    t.current_market_price,
    t.unrealized_pnl,
    t.current_short_delta,
    t.stop_loss_trigger
FROM trade_telemetry t
WHERE t.is_short_strike_tested = 1 
   OR t.current_market_price >= t.stop_loss_trigger;
```

### Post-Mortem Guardrail Efficacy Analysis
```sql
SELECT 
    p.guardrail_efficacy,
    p.market_regime,
    COUNT(*) AS incident_count,
    AVG(c.net_realized_pnl) AS avg_realized_pnl,
    AVG(c.hold_duration_hours) AS avg_duration_hours
FROM lessons_learned_postmortems p
JOIN trade_closures c ON p.closure_id = c.closure_id
GROUP BY p.guardrail_efficacy, p.market_regime;
```

---

## License & Attribution

Designed and open-sourced by **Juan Juarez** as a technical proof-of-work case study.  
No proprietary trading alpha, execution broker API keys, live account secrets, or autonomous order-submission code are contained in this repository.
