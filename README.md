# Basel III RWA engine and movement analysis

A standardised-approach credit RWA engine in SQL, a simulated internal-model RWA in Python, the output floor, and an exact month-on-month attribution of the change in RWA, reported in Power BI.

## Results

| Measure | Value |
|---|---|
| Loan-month records | 14,681,617 (1.36M loans over 13 month-ends, November 2025 to November 2026) |
| Exposure at default, November 2026 | EUR 144.0bn |
| Standardised RWA | EUR 82.2bn (average risk weight 57%) |
| Simulated internal-model RWA | EUR 47.4bn (58% of standardised) |
| Output floor at 65% | binds; adds EUR 6.0bn |
| Unexplained movement, any month | under EUR 0.01 |
| Run time | 40 s to generate, 2.5 min to calculate, on 2 cores |

![June 2026 RWA bridge](docs/img/p1_rwa_bridge_june_2026.png)

## How it works

**1. Synthetic book** (`p1_rwa_engine/generate_data.py`). 14 products across mortgages, retail and corporates in three legal entities and four currencies. Each month loans amortise, revolving lines are drawn and repaid, ratings migrate, borrowers default and cure, collateral is revalued, new loans arrive and old ones mature.

**2. Standardised engine** (`p1_rwa_engine/sql/sa_engine.sql`). One SQL statement, with the Basel numbers held in `ref/*.csv` rather than in code.

| Step | Rule | Basel reference |
|---|---|---|
| EAD | Drawn plus accrued, net of specific provisions, plus undrawn x CCF (10%, 20%, 40%, 50%, 100%) | CRE20.1, CRE20.94-101 |
| Retail | 75% regulatory, 45% transactors, 100% other; EUR 1m aggregate and 0.2% granularity tests | CRE20.65-67 |
| Corporate | 20% to 150% by external rating; 100% unrated; 85% unrated SME | CRE20.42-47 |
| Residential real estate | 20% to 70% by LTV; 30% to 105% where repayment depends on the property | CRE20.82, CRE20.84 |
| Commercial real estate | min(60%, counterparty) at LTV up to 60%; 70% to 110% for income-producing | CRE20.85, CRE20.87 |
| Currency mismatch | x1.5, capped at 150%, for unhedged retail and residential loans | CRE20.93 |
| Defaulted | 150%, or 100% with provisions of 20% or more; 100% for residential | CRE20.104-107 |
| Financial collateral | E* = max(0, E - C x (1 - Hc - Hfx)) | CRE22 |

**3. Internal-model RWA** (`p1_rwa_engine/irb.py`). The CRE31 risk-weight functions with the CRE32 input floors, applied to synthetic PD and LGD.

**4. Output floor** (`p1_rwa_engine/run.py`). Floored RWA = max(internal-model RWA, floor % x standardised RWA), with the RBC90.1 phase-in (60% in 2025, 65% in 2026, 72.5% from 2028) and the optional 25% transitional cap.

![Output floor](docs/img/p1_output_floor.png)

**5. Movement analysis** (`p1_rwa_engine/run.py`, `run_movement`). The engine is a pure function of its inputs, so for loans present in both months it is re-run four times, switching one group of inputs from last month to this month each time:

| Driver | What is switched |
|---|---|
| Volume | drawn balance, accrued interest, undrawn commitment |
| Rating migration | external rating, internal grade, days past due, default flag, provisions |
| Collateral | property value, financial collateral |
| FX | exchange rates |
| Other | everything else (for example annual sales crossing the SME threshold) |

New lending is the RWA of loans that appear; matured, repaid early and written off are the RWA of loans that leave, split by why. The steps telescope, so the drivers sum to the actual change exactly. The attribution depends on the order of the steps: a mortgage that amortises into a lower LTV bucket is counted under volume, not collateral.

## Validation

- **48 rule tests** with hand-calculated answers, one or more per Basel rule (`p1_rwa_engine/tests/test_sa_rules.py`).
- **Independent recalculation.** A second implementation in plain Python, sharing no code or reference tables with the SQL, agrees on 20,000 loans sampled across every product (`p1_rwa_engine/tests/reference_impl.py`).
- **Planted events.** Six events are written into the data; tests assert each one appears under the right driver.

![Drivers by month](docs/img/p1_drivers_by_month.png)

- **Published reference.** The corporate IRB formula reproduces the BCBS illustrative risk weight of 92.32% at PD 1%, LGD 45%, maturity 2.5 years.

One finding the data shows: the March downgrade wave raised internal-model RWA by EUR 1.4bn but standardised RWA by only EUR 0.3bn, because most corporates are unrated and the standardised approach does not see their deterioration. The floor add-on fell as a result.

## Power BI

`p1_rwa_engine/powerbi/pbip/RWA_Movement.pbip` is a Power BI project with a 12-table star schema, 29 DAX measures and four pages: RWA overview, RWA movement (waterfall), Output floor and Risk weight basis. See [BUILD_GUIDE.md](p1_rwa_engine/powerbi/BUILD_GUIDE.md) for how to open it and for its test status.

## Run it

```bash
pip install -r requirements.txt
make all
```

Needs Python 3.11+. About 4 GB of RAM and 3 GB of disk; takes about 4 minutes. `make quick` builds a 2% book in seconds. All data is synthetic and seeded.

## Companion projects

Part of a three-project Basel III risk data portfolio that shares one synthetic bank: `basel3-rwa-engine` (RWA engine and movement analysis), `risk-finance-reconciliation` (ledger-to-risk reconciliation) and `freddie-mac-onboarding-bfa-pack` (business analysis pack). All data is synthetic.
