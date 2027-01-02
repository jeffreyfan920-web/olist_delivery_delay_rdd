# Olist E-Commerce Logistics Analytics: Causal Inference (Sharp RDD), SQL & BI Dashboards

![SQL](https://img.shields.io/badge/SQL-PostgreSQL%20%7C%20CTEs%20%26%20Window%20Functions-336791?logo=postgresql&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.10+-3776AB?logo=python&logoColor=white)
![R](https://img.shields.io/badge/R-fixest%20%7C%20rdrobust%20%7C%20ggplot2-276DC3?logo=r&logoColor=white)
![Tableau](https://img.shields.io/badge/Tableau-Live%20Interactive%20Dashboard-E97627?logo=tableau&logoColor=white)
![Power BI](https://img.shields.io/badge/Power%20BI-Star%20Schema%20%7C%20DAX-F2C811?logo=powerbi&logoColor=black)
![Causal Inference](https://img.shields.io/badge/Method-Sharp%20RDD-2E8B57)
![License: MIT](https://img.shields.io/badge/License-MIT-lightgrey)

An end-to-end commercial analytics project on the **Olist Brazilian E-Commerce** dataset (`96,470` delivered orders across 9 relational tables), combining:

1. **SQL Analytics Layer (PostgreSQL):** Relational DDL schema, strict `1-to-1` ETL, 90-day right-censored customer cohort retention (`ROW_NUMBER`, `LEAD`), and state/category commercial delay sizing (`sql/`).
2. **Causal Inference (Python + R):** A **Sharp Regression Discontinuity Design (RDD)** estimating the causal impact of crossing the promised delivery deadline (`delay_days = 0`) on customer review scores and repeat-purchase retention.
3. **Interactive BI Reporting (Tableau Public + Power BI):** A **[Live Interactive Tableau Public Dashboard](https://public.tableau.com/views/Olist_Delivery_Delay_Analytics/Dashboard1)** for immediate executive exploration, alongside a **Power BI** Star Schema model (`powerbi/Olist_Sales_Logistics_Dashboard.pbix`).

> **Live Dashboard:** [Open Interactive Tableau Public Dashboard](https://public.tableau.com/views/Olist_Delivery_Delay_Analytics/Dashboard1)  
> **Data Source:** [Brazilian E-Commerce Public Dataset by Olist (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)

---

## Executive Summary

| Dimension | Key Finding |
| :--- | :--- |
| **Sample Scope** | `96,470` delivered orders (`93,350` first-time buyers) cleanly joined across 9 relational tables with programmatic `1-to-1` assertions |
| **Late Delivery Rate** | `6.77%` of delivered orders arrive past the promised deadline (`delay_days > 0`) |
| **Causal Impact on Ratings** | Crossing Day 0 triggers a **10x steeper rating penalty** — an asymmetric **slope kink** of **`-0.29` to `-0.37` stars per additional day of delay** (`p < 0.001`), compared to only `~0.03` stars/day before the deadline |
| **Causal Impact on Retention** | **Null effect** on platform-level repeat purchases (any-time or within 90 days; baseline repeat rate `3.52%`), indicating dissatisfied customers penalize sellers via ratings rather than immediately churning from the marketplace |
| **Commercial Sizing (SQL)** | **SP + RJ** drive **50.7%** of all platform delays (`3,315 / 6,534` orders; **R$ 484.8K** delayed GMV). **RJ** alone has a **12.11%** late rate (nearly 3x SP) with **62.9%** of late orders receiving 1-star reviews. A **`+2` day ETA buffer** would eliminate **21.0%** of all late orders (**R$ 186.4K** GMV) |
| **BI Monitoring** | **[Live Tableau Public Dashboard](https://public.tableau.com/views/Olist_Delivery_Delay_Analytics/Dashboard1)** & Power BI Star Schema tracking **Total Revenue (R$ 13.2M)**, **Delivered Orders (96,470)**, **AOV (R$ 137)**, and **Late Delivery % (6.77%)** |

---

## 1. Research Question

**Does crossing the promised delivery deadline causally hurt customer review scores and future repeat-purchase behavior in e-commerce?**

Across all `96,470` delivered orders, late orders score **2.02 stars lower** on average (`2.271` vs. `4.290` stars). However, naive comparisons conflate severe multi-week delays with unobserved seller quality, product attributes, and seasonal surges. Using a **Sharp RDD** around `delay_days = 0` isolates the local causal effect of missing the promised delivery window.

---

## 2. Data Engineering & Relational Schema Integrity

Multi-table e-commerce logs are prone to `1-to-Many` join explosions that silently double-count orders. Before econometric estimation, the Python ETL pipeline enforces strict `1-to-1` order-level granularity:

* **Pre-Aggregation (`1-to-1` Enforcement):**
  * `order_payments`: Aggregated at the `order_id` level (`total_payment`, `max_installments`, `n_payment_methods`).
  * `order_items`: Aggregated at the `order_id` level (`total_price`, `total_freight`, `n_items`, `n_sellers`), retaining the highest-priced item's `seller_id` and `product_id` as primary fixed-effect attributes.
  * `order_reviews`: Deduplicated at the `order_id` level by keeping the most recent review timestamp.
  * Verified strict `1-to-1` row-count preservation (`N = 96,470`) via programmatic `assert` checks.
* **Running Variable Construction (`delay_days`):**
  * Truncated both `order_delivered_customer_date` and `order_estimated_delivery_date` to the **date level** (`.dt.floor("D")`) before differencing so that orders arriving on the afternoon of Day 0 are accurately classified as on-time (`delay_days = 0`), placing the treatment cutoff strictly at `delay_days > 0`.
* **Retention & Right-Censoring Adjustment:**
  * Tracked chronological repeat purchases via `customer_unique_id`.
  * Restricted main estimation to **first-time orders** (`is_first_order == 1`) to eliminate within-customer serial correlation, and excluded orders lacking a full 90-day post-purchase observation window (`valid_90d_window == 1`) for the 90-day retention outcome.

---

## 3. Empirical Strategy & Identification Validity

We estimate local linear regressions within a symmetric bandwidth of `delay_days` in `[-7, 7]` around the cutoff:

$$
Y_{ist} = \alpha + \tau \cdot \mathbb{I}(\text{DelayDays}_i > 0) + \beta_1 \text{DelayDays}_i + \beta_2 \mathbb{I}(\text{DelayDays}_i > 0) \times \text{DelayDays}_i + \mu_s + \lambda_c + \delta_t + \varepsilon_{ist}
$$

where $\mu_s$, $\lambda_c$, and $\delta_t$ denote `main_seller_id`, `product_category_name_english`, and `purchase_ym` fixed effects, respectively, with standard errors clustered by `main_seller_id`.

* **No Manipulation at Cutoff:** Daily order counts across `[-7, 7]` decline smoothly across the threshold (`1,462` at Day -1, `1,292` at Day 0, `825` at Day +1), showing no abnormal bunching right before the deadline.
* **Covariate Balance (Placebo RDD Tests, `BW = [-7, 7]`):** Pre-determined order characteristics exhibit no statistically significant discontinuity at the cutoff:
  * Order Price (`total_price`): `-1.70` (`SE = 5.43`)
  * Freight Value (`total_freight`): `+0.41` (`SE = 0.66`)
  * Product Weight (`product_weight_g`): `+55.73g` (`SE = 103.40`)
  * *(Because `total_price` displays a slight post-cutoff slope of `+3.05*` (`SE = 1.30`), Section 5 explicitly verifies stability when adding all three covariates directly as regression controls.)*

---

## 4. Main Causal Results

### Regression Summary (`fixest`, First-Time Buyers, Bandwidth = `[-7, 7]`)

| Dependent Variable | (1) Review Score (No FE) | (2) Review Score (Full FE) | (3) Repeat Order (Any) | (4) Repeat Order (90d) |
| :--- | :---: | :---: | :---: | :---: |
| **`is_delayed` (Cutoff Jump τ)** | <b>-0.1737<sup>&#42;&#42;</sup></b><br>(0.0537) | <b>-0.1102<sup>&#42;</sup></b><br>(0.0555) | 0.0019<br>(0.0061) | 0.0035<br>(0.0065) |
| **`delay_days` (Pre-cutoff Slope)** | -0.0274<sup>&#42;&#42;&#42;</sup><br>(0.0043) | -0.0308<sup>&#42;&#42;&#42;</sup><br>(0.0045) | -0.0003<br>(0.0005) | -0.0006<br>(0.0005) |
| **`is_delayed × delay_days` (Slope Kink)** | <b>-0.2987<sup>&#42;&#42;&#42;</sup></b><br>(0.0118) | <b>-0.2868<sup>&#42;&#42;&#42;</sup></b><br>(0.0121) | -0.0002<br>(0.0015) | 0.0007<br>(0.0015) |
| Seller, Category & Year-Month FE | No | Yes | Yes | Yes |
| Clustered SE (`main_seller_id`) | Yes | Yes | Yes | Yes |
| Observations | 21,438 | 20,849 | 21,032 | 15,657 |
| R² | 0.1955 | 0.2866 | 0.0835 | 0.0868 |

<sub><i>Note: Standard errors clustered by <code>main_seller_id</code> in parentheses. <sup>·</sup> p &lt; 0.10, <sup>&#42;</sup> p &lt; 0.05, <sup>&#42;&#42;</sup> p &lt; 0.01, <sup>&#42;&#42;&#42;</sup> p &lt; 0.001. Full LaTeX output in <a href="outputs/tables/rdd_main_results.tex"><code>outputs/tables/rdd_main_results.tex</code></a>.</i></sub>

### Visual Evidence

![Sharp RDD: Causal Effect of Delivery Delay on Review Score](outputs/figures/rdd_review_score_plot.png)

---

## 5. Robustness Checks

To test sensitivity to bandwidth selection, pre-determined covariates, and local weighting near Day 0, we re-estimate the Full FE specification across five variants:

| Specification | (1) BW `[-5, 5]` | (2) BW `[-7, 7]` (Main) | (3) BW `[-10, 10]` | (4) BW `[-7, 7]` + Ctrls | (5) Triangular Kernel `[-7, 7]` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **`is_delayed` (Cutoff Jump)** | 0.0399<br>(0.0680) | <b>-0.1102<sup>&#42;</sup></b><br>(0.0555) | <b>-0.3186<sup>&#42;&#42;&#42;</sup></b><br>(0.0470) | -0.1085<sup>·</sup><br>(0.0554) | -0.0141<br>(0.0596) |
| **`delay_days` (Pre-cutoff Slope)** | -0.0224<sup>&#42;&#42;</sup><br>(0.0081) | -0.0308<sup>&#42;&#42;&#42;</sup><br>(0.0045) | -0.0280<sup>&#42;&#42;&#42;</sup><br>(0.0028) | -0.0297<sup>&#42;&#42;&#42;</sup><br>(0.0045) | -0.0289<sup>&#42;&#42;&#42;</sup><br>(0.0050) |
| **`is_delayed × delay_days` (Slope Kink)** | <b>-0.3733<sup>&#42;&#42;&#42;</sup></b><br>(0.0223) | <b>-0.2868<sup>&#42;&#42;&#42;</sup></b><br>(0.0121) | <b>-0.2237<sup>&#42;&#42;&#42;</sup></b><br>(0.0079) | <b>-0.2854<sup>&#42;&#42;&#42;</sup></b><br>(0.0121) | <b>-0.3289<sup>&#42;&#42;&#42;</sup></b><br>(0.0147) |
| Pre-determined Controls | No | No | No | Yes | No |
| Seller, Category & Year-Month FE | Yes | Yes | Yes | Yes | Yes |
| Observations | 11,868 | 20,849 | 35,220 | 20,847 | 20,849 |
| R² | 0.2737 | 0.2866 | 0.2694 | 0.2913 | 0.2629 |

* **Controls Stability:** Adding `total_price`, `total_freight`, and `product_weight_g` leaves both the jump (`-0.1085` vs. `-0.1102`) and slope kink (`-0.2854***` vs. `-0.2868***`) virtually unchanged.
* **Discrete Running Variable & Non-Parametric `rdrobust`:** Estimating `rdrobust` (`c = 0.5`, `h = 7`, `masspoints = "adjust"`) yields a noisy, insignificant level jump (`-0.213`, robust `p = 0.903`, 95% CI `[-0.163, 0.144]`). Combined with the shrinking jump under narrower bandwidths (`[-5, 5]`) and Triangular Kernel weighting (`-0.0141`), this indicates that the apparent intercept jump at wider windows (`[-10, 10]`) is partly driven by **post-cutoff concavity** as ratings approach the 1-star floor.
* **Core Robust Signal (Slope Kink):** Across every bandwidth, kernel, and control specification, the **post-cutoff slope change (`is_delayed × delay_days`)** remains highly significant (`p < 0.001`), strengthening to **`-0.33` to `-0.37` stars/day** closest to the cutoff.

---

## 6. Interactive BI Dashboards & SQL Commercial Sizing

### Live Tableau Public Dashboard
Explore the interactive executive dashboard directly in your browser (click any state bar in *Top 10 States by Delayed Orders* to cross-filter KPIs, monthly trends, and review score impact):

👉 **[Open Live Dashboard on Tableau Public](https://public.tableau.com/views/Olist_Delivery_Delay_Analytics/Dashboard1)**

[![Olist E-Commerce Sales & Delivery Delay Tableau Dashboard](outputs/figures/tableau_dashboard.png)](https://public.tableau.com/views/Olist_Delivery_Delay_Analytics/Dashboard1)

### SQL Commercial Sizing (`sql/03_delay_commercial_sizing.sql`)
To translate the causal RDD estimates into prioritized operational targets, the PostgreSQL analytics layer (`sql/`) replicates the 1-to-1 ETL, builds 90-day right-censored retention cohorts, and quantifies commercial exposure across states and delay windows:

| Commercial Lever | Quantified Finding (All 96,470 Delivered Orders) |
| :--- | :--- |
| **Regional Bottleneck (Pareto)** | **SP + RJ** account for **50.7%** of all late orders (`3,315 / 6,534`) and **R$ 484.8K** of delayed GMV. **RJ** is the top pain point: **12.11%** late rate, **13.5** avg delay days when late, and **62.9%** 1-star rate on delayed orders |
| **1-Star Review Escalation** | 1-star review rate jumps from **9.4%** on Day 0 to **26.1%** (1–3d late), **58.0%** (4–7d late), and **68.7%** (8+d late) |
| **ETA Buffer Sizing** | Out of `6,534` delayed orders (**R$ 985.9K** GMV), a **`+1` day** buffer covers **12.6%** (`825` orders / **R$ 115.3K** GMV) and a **`+2` day** buffer covers **21.0%** (`1,370` orders / **R$ 186.4K** GMV) |

### Power BI Desktop Model
A companion **Power BI Desktop** workbook ([`powerbi/Olist_Sales_Logistics_Dashboard.pbix`](powerbi/Olist_Sales_Logistics_Dashboard.pbix)) is also included with a Star Schema semantic model and DAX measures (`Total Revenue`, `Total Orders`, `AOV`, `On-Time Delivery %`). See [`powerbi/README.md`](powerbi/README.md) for data model details.

---

## 7. Business Recommendations

1. **Focus Regional Logistics Recovery on RJ & SP First (50.7% of All Delays):** Rather than blanket carrier upgrades, prioritizing Rio de Janeiro (**12.11%** late rate, **62.9%** 1-star rate when late) and São Paulo (**27.9%** of all late volume) addresses over half of platform delay exposure (**R$ 484.8K** GMV).
2. **Calibrate Promised Delivery ETAs (+1 to +2 Day Buffer in High-Risk Lanes):** Because customer expectations anchor sharply at `delay_days = 0` while early delivery adds negligible lift (`~0.03` stars/day), adding a targeted 1–2 day ETA buffer could prevent **12.6%–21.0%** of late-delivery breaches (**R$ 115K–186K** GMV) without carrier capex—subject to A/B testing checkout conversion elasticity.
3. **Trigger Proactive CS Interventions at Day 0:** **42.4%** of delayed orders arrive within `Day +1` to `Day +5`, right inside the steepest rating collapse window (`-0.29` to `-0.37` stars/day). Automated delay alerts and small recovery vouchers at `Day 0` can intercept 1-star review escalation before `Day +4` (where 1-star probability hits **58.0%**).

---

## 8. Limitations

* **Historical & Single-Market Scope:** Data covers Brazilian e-commerce orders from 2016–2018; consumer tolerance for delivery delays and baseline repeat rates may differ in modern high-frequency marketplaces.
* **Retention Power Constraint:** Because Olist's baseline 90-day repeat-purchase rate is low (`~2.3%`, any-time `3.52%`), the null RDD retention result rules out large immediate churn effects but cannot rule out subtle long-term LTV effects.
* **ETA Conversion Trade-Off:** Extending promised delivery windows reduces late-delivery breaches, but overly conservative ETAs can reduce checkout conversion; any buffer rollout requires a controlled A/B test measuring net GMV impact.

---

## 9. Repository Structure

```text
olist_delivery_delay_rdd/
├── notebooks/
│   └── olist_delivery_delay_rdd.ipynb     # End-to-end Python ETL + R Sharp RDD notebook
├── sql/
│   ├── 00_create_schema_postgres.sql      # PostgreSQL staging DDL for 7 Olist tables
│   ├── 01_order_master_etl.sql            # Strict 1-to-1 relational ETL & grain audit
│   ├── 02_cohort_retention.sql            # Window-function 90d retention & monthly cohorts
│   ├── 03_delay_commercial_sizing.sql     # State Pareto, category risk & ETA buffer sizing
│   └── README.md                          # PostgreSQL documentation & psql run guide
├── outputs/
│   ├── figures/
│   │   ├── rdd_review_score_plot.png      # High-res RDD binscatter & local linear fit plot
│   │   └── tableau_dashboard.png          # Live Tableau Public dashboard preview
│   └── tables/
│       ├── rdd_main_results.tex           # Publication-ready main RDD LaTeX table
│       └── rdd_robustness_results.tex     # Bandwidth, controls & kernel robustness table
├── powerbi/
│   ├── Olist_Sales_Logistics_Dashboard.pbix  # Companion Power BI Star Schema workbook
│   └── README.md                          # Data model & DAX KPI documentation
├── requirements.txt                       # Python dependencies
├── .gitignore
├── LICENSE
└── README.md
```

---

## 10. How to Reproduce

### Causal Inference Notebook (Google Colab / Jupyter)
1. Install Python dependencies:
   ```bash
   pip install -r requirements.txt
   ```
2. Open [`notebooks/olist_delivery_delay_rdd.ipynb`](notebooks/olist_delivery_delay_rdd.ipynb) in Google Colab (recommended, as R and `rpy2` are pre-configured) or local Jupyter with R installed.
3. Run all cells — the notebook automatically downloads the Olist dataset via `kagglehub`, runs `1-to-1` ETL assertions, and executes the R (`fixest`, `rdrobust`, `dplyr`, `ggplot2`) regressions and plots.

### SQL Analytics Layer (PostgreSQL)
See [`sql/README.md`](sql/README.md) to load the Olist CSVs into PostgreSQL via `psql \copy` and execute `00`–`03`.

### Interactive Dashboards
* **Tableau Public (Recommended):** View live in any browser at [Tableau Public](https://public.tableau.com/views/Olist_Delivery_Delay_Analytics/Dashboard1).
* **Power BI Desktop:** Open [`powerbi/Olist_Sales_Logistics_Dashboard.pbix`](powerbi/Olist_Sales_Logistics_Dashboard.pbix) on Windows.
