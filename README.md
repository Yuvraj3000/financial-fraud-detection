# Financial Fraud Detection & Risk Analysis

> An end-to-end data analytics project simulating a real-world financial fraud detection engagement — built using PostgreSQL and Power BI on 13.3 million transactions.

---

## Project Snapshot

| Metric | Value |
|--------|-------|
| Total Transactions | 13.3 Million |
| Fraud Cases Identified | 227,814 |
| Fraud Rate | 1.71% |
| Total Value at Risk | $77.91 Million |
| Avg Credit Score of Victims | 710 / 850 |

---

## Objective

In the absence of pre-labeled fraud data, this project engineers a **rule-based fraud detection model** from scratch using behavioral, transactional, and card-level signals — and presents actionable insights through a 9-page interactive Power BI dashboard.

---

## Dataset

**Source:** [Kaggle — Financial Transactions Dataset](https://www.kaggle.com)

Three relational tables containing synthetic financial transaction data:

| Table | Rows | Key Columns |
|-------|------|-------------|
| `tr_clean` (Transactions) | 13.3M | transaction_id, client_id, card_id, amount, txn_dt_time, merchant_id, merchant_state, use_chip, errors, has_error |
| `cards_clean` (Cards) | 6146 | card_id, client_id, card_brand, card_type, credit_limit, num_cards_issued, is_compromised |
| `users_clean` (Users) | 2000 | client_id, current_age, yearly_income, credit_score, latitude, longitude |

---

## Fraud Detection Methodology

Fraud labels were engineered using a **multi-signal rule-based approach** grounded in industry fraud detection practices.

### Signal 1 — Credential Mismatch Errors
Transactions flagged with the following errors were marked fraudulent:
- Bad PIN
- Bad CVV
- Bad Card Number
- Bad Expiration
- Bad Zipcode

> Excluded: `Insufficient Balance` and `Technical Glitch` — these are not fraud indicators.

### Signal 2 — Odd Hours + Error Combination
Transactions occurring between **12AM–5AM** combined with any transaction error were flagged — representing a high-risk combination of timing and processing anomaly.

### Signal 3 — Behavioral Anomaly (User-Level Spending Pattern)
Each customer's **personal** spending average and standard deviation were calculated. Transactions were flagged when:
- Amount exceeded personal AVG + **3σ** (standalone fraud signal)
- Amount exceeded personal AVG + **2σ** during late-night hours (compounded signal)

> This approach ensures high-spending legitimate customers are not falsely flagged — a rich customer spending $5,000 regularly is not flagged, but a regular customer suddenly spending $5,000 is.

### Signal Distribution

| Signal | Fraud Cases | Share |
|--------|-------------|-------|
| High Amount / Behavioral | 163,939 | 71.9% |
| Credential Error | 50,433 | 22.1% |
| Error + Odd Hours | 13,442 | 5.9% |
| **Total** | **227,814** | **100%** |

---

## Repository Structure

```
financial-fraud-detection/
│
├── fraud_detection_complete.sql   # Complete SQL pipeline (10 sections)
├── README.md                      # Project documentation
└── dashboard/
    └── Financial_Fraud_Analysis.pbix   # Power BI dashboard file
```

---

## SQL Pipeline Overview

The SQL file covers the complete end-to-end pipeline:

| Section | Description |
|---------|-------------|
| 1. Database & Table Setup | Create database and raw tables |
| 2. Data Import | Load CSVs into PostgreSQL |
| 3. Data Validation | Null checks, type checks, error distribution |
| 4. Data Cleaning | Cast columns, create clean tables |
| 5. Database Exploration | Understand data before analysis |
| 6. Fraud Flag Engineering | Add `is_fraud` column |
| 7. Fraud Detection Logic | Apply all 3 signals |
| 8. Fraud Flag Validation | Verify counts and signal breakdown |
| 9. Exploratory Analysis | Dashboard-supporting queries |
| 10. Data Export | Export CSVs for Power BI |

---

## Power BI Dashboard — 9 Pages

| Page | Title | Key Visuals |
|------|-------|-------------|
| 1 | Cover Page | Project overview, stats, tools |
| 2 | Introduction | Problem statement, dataset overview |
| 3 | Fraud Detection Logic | Scatter plot, signal breakdown |
| 4 | Executive Overview | KPI cards, fraud trend, donut chart |
| 5 | Where & What | Top merchants, amount range, map |
| 6 | Customer Risk Profile | Age, income, credit score analysis |
| 7 | Card Analysis | Card brand, chip usage, credit limit |
| 8 | Transaction Deep Dive | Hour of day, day of week, MCC, errors |
| 9 | Recommendations | 8 actionable fraud prevention strategies |

---

## Key Findings

1. **Fraud peaks 10AM–2PM** — contradicting the assumption that late-night transactions are highest risk. Fraudsters operate during peak hours to blend in.

2. **Bad PIN is the #1 error signal** (32K cases) — pointing to unauthorized physical card possession as the dominant fraud mechanism.

3. **Swipe transactions account for 45.78% of fraud** — nearly double chip transactions, highlighting the continued vulnerability of magnetic stripe payments.

4. **$100–$500 range dominates fraud volume** — consistent with card testing behavior where fraudsters validate stolen credentials with mid-range purchases.

5. **Mastercard accounts for 49.7% of fraud cases** — broadly reflecting market share rather than inherent vulnerability.

6. **Fraud victims average credit score: 710/850** — good-credit customers are equally targeted, not just financially vulnerable individuals.

7. **Fraud is uniform across all 7 days** — consistent with automated, organized fraud operations running continuously.

---

## How to Run

### Prerequisites
- PostgreSQL installed
- pgAdmin or any SQL client
- Power BI Desktop

### Steps

1. **Clone the repository**
```bash
git clone https://github.com/Yuvraj3000/financial-fraud-detection.git
```

2. **Set up the database**
```sql
CREATE DATABASE fraud_detection_project;
```

3. **Run the SQL pipeline**
- Open `fraud_detection_complete.sql` in pgAdmin
- Update file paths in Section 2 (Data Import) to your local CSV paths
- Run sections 1–9 sequentially
- Update export paths in Section 10 and run exports

4. **Open Power BI Dashboard**
- Open `Financial_Fraud_Analysis.pbix` in Power BI Desktop
- Update data source paths to your exported CSV files
- Refresh data

---

## Tools Used

| Tool | Purpose |
|------|---------|
| PostgreSQL | Data ingestion, cleaning, transformation, fraud flag engineering |
| Power BI | Interactive dashboard and business intelligence reporting |
| GitHub | Version control and project documentation |
| Kaggle | Dataset source |
| Claude AI | Analysis assistance and query refinement |

---

## Limitations

- Fraud labels are **engineered** using rule-based logic, not ground-truth labeled data
- The dataset is **synthetic** and may not fully reflect real-world transaction complexity
- The model may produce false positives (legitimate transactions flagged as fraud) or false negatives (undetected fraud)
- `is_compromised` card flag was evaluated but contributed zero cases — no compromised cards existed in this dataset

---
## Author

**Yuvraj**

[![Gmail](https://img.shields.io/badge/Gmail-yuvipahari%40gmail.com-red?style=flat&logo=gmail)](mailto:yuvipahari@gmail.com)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-yuvraj2000-blue?style=flat&logo=linkedin)](https://linkedin.com/in/yuvraj2000)
[![GitHub](https://img.shields.io/badge/GitHub-Yuvraj3000-black?style=flat&logo=github)](https://github.com/Yuvraj3000)

---

*Portfolio Project | April 2026*
