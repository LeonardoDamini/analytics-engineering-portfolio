# Analytics Engineering Portfolio

![dbt CI](https://github.com/LeonardoDamini/analytics-engineering-portfolio/actions/workflows/dbt-ci.yml/badge.svg)
![dbt prod build](https://github.com/LeonardoDamini/analytics-engineering-portfolio/actions/workflows/dbt-prod-build.yml/badge.svg)
![dbt docs](https://github.com/LeonardoDamini/analytics-engineering-portfolio/actions/workflows/dbt-docs.yml/badge.svg)

**📊 Live dbt docs:** **<https://leonardodamini.github.io/analytics-engineering-portfolio/>** — interactive lineage graph, model descriptions, column-level documentation, and exposures all browseable in one place.

A dbt + BigQuery project demonstrating the core competencies of an analytics engineer — layered modeling, slim CI on every PR, schema-as-access-boundary across business domains, RFM customer segmentation, exposures, and cost-controlled source filtering — built as a portfolio piece targeting an **Analytics Engineer** role.

---

## What this repo demonstrates

- **Layered modeling** — staging → intermediate → marts, with per-domain schemas via `+schema:` config so finance and marketing models land in separate BigQuery datasets that mirror real-world team access boundaries
- **Slim CI in GitHub Actions** — every PR runs `dbt build --select state:modified+ --defer --state ./prod-manifest`, deferring unchanged models to production and rebuilding only the diff. The prod manifest is passed across workflows via build artifacts
- **Two analytics domains in one project** — e-commerce (Jaffle Shop) and content (Wikipedia public dataset) under a single layered architecture
- **RFM customer segmentation** — quartile-based scoring across recency, frequency, and monetary dimensions, with seven labeled segments calibrated against the dataset's anchor date
- **Exposures** — three downstream consumers (two dashboards + one ML model) declared in YAML and wired into the lineage graph
- **Cost-controlled, partition-aware source filtering** — the Wikipedia source is deliberately scoped to a single-hour snapshot to keep BigQuery scan cost bounded against a ~65B-row / 3 TB public dataset whose warehouse-enforced `require_partition_filter` rejects unfiltered queries
- **Behavior-preserving refactors** — every structural change (extracting intermediate models, splitting marts into domain subfolders) is verified against pre-refactor totals before commit

---

## Architecture

```
sources                         staging               intermediate              marts
─────────────────               ─────                ─────────────             ──────
jaffle_shop.customers     ───►  stg_..__customers   ─────────────────────►  dim_customers (shared)
jaffle_shop.orders        ───►  stg_..__orders     ─┐                            │
stripe.payment            ───►  stg_stripe__pay..  ─┴►  int_order_payments  ─┐   │
                                                    └►  int_customer_orders ─┤   │
                                                                             ▼   ▼
                                                                       finance/  marketing/
                                                                       fct_orders   agg_customers_
                                                                       fct_payments    segmented

wikipedia.pageviews_2025  ───►  stg_wikipedia_..  ───►  int_pageviews_enriched ──►  wikipedia/
                                (1-hour filter for                                  agg_wiki_summary
                                 cost control)                                      agg_top_pages_per_wiki
```

The full interactive lineage is published at <https://leonardodamini.github.io/analytics-engineering-portfolio/> — auto-rebuilt on every push to `main`.

---

## Project structure

```
models/
├── staging/                            # 1:1 source views — rename only, no business logic
│   ├── jaffle_shop/
│   ├── stripe/
│   └── wikipedia/
├── intermediate/                       # Reusable transformations, materialized as views
│   ├── jaffle_shop/
│   └── wikipedia/
└── marts/                              # Business-facing outputs, materialized as tables
    ├── jaffle_shop/
    │   ├── dim_customers.sql           # Cross-domain entity at the jaffle_shop root
    │   ├── _exposures.yml              # Downstream consumers (dashboards + ML)
    │   ├── finance/                    # → dbt_<target>_finance dataset
    │   │   ├── fct_orders.sql
    │   │   └── fct_payments.sql
    │   └── marketing/                  # → dbt_<target>_marketing dataset
    │       └── agg_customers_segmented.sql
    └── wikipedia/                      # → dbt_<target>_wikipedia dataset
        ├── agg_wiki_summary.sql
        └── agg_top_pages_per_wiki.sql

.github/workflows/
├── dbt-ci.yml                          # Slim CI on every PR
└── dbt-prod-build.yml                  # Full build + manifest upload on push to main
```

---

## The two analytics domains

### Jaffle Shop — e-commerce

A small-but-realistic e-commerce dataset: 99 orders across ~3 months in 2018, 100 customers, 120 Stripe payment attempts (113 successful + 7 failed).

| Mart | Domain | Grain | What it answers |
|---|---|---|---|
| `dim_customers` | shared | one row per customer | Customer dimension with order-history rollup |
| `finance/fct_orders` | finance | one row per order | Order revenue, with paid amount attached from Stripe |
| `finance/fct_payments` | finance | one row per payment attempt | The full payment funnel including failed attempts — `fct_orders.amount` silently drops failures |
| `marketing/agg_customers_segmented` | marketing | one row per customer | RFM-scored segmentation across 7 labeled segments |

**Sample finding from `agg_customers_segmented`:** 38 of 100 customers never ordered. The 16 customers in the "Champions" segment average $43 lifetime value with 17-day recency, versus the 22 "Lost" customers at $14 / 63 days — a ~3× LTV gap and ~4× recency gap separating the cohorts.

### Wikipedia — content analytics

A 1-hour snapshot of pageview traffic across every Wikimedia project on 2025-01-01 at 00:00 UTC: 5.4M rows / 1,787 wikis / 4M unique pages.

| Mart | Grain | What it answers |
|---|---|---|
| `agg_wiki_summary` | one row per wiki code | Which wikis dominate traffic, mobile vs desktop, headline-article volume |
| `agg_top_pages_per_wiki` | one row per (wiki, page) for top 50 | Trending articles per language with share-of-traffic |

The single-hour filter at the staging layer is deliberate — the underlying `bigquery-public-data.wikipedia.pageviews_2025` table is ~65B rows / ~3 TB, partitioned by `datehour`, and BigQuery's `require_partition_filter` rejects any query without a `datehour` filter. Narrowing the scan window in staging keeps cost predictable while still surfacing meaningful per-wiki analytics.

**Sample finding:** English mobile (`en.m`) dominates with 8.7M views in the snapshot hour, ~3× English desktop (2.8M) — the kind of mobile-share signal that's only visible once `wiki_code` is parsed into `is_mobile` + `base_wiki_code` (handled in `int_pageviews_enriched`).

---

## Exposures

Three downstream consumers are declared in `models/marts/jaffle_shop/_exposures.yml` and feed the lineage graph:

| Exposure | Type | Depends on |
|---|---|---|
| `customer_health_dashboard` | dashboard | `agg_customers_segmented` |
| `payment_funnel_monitor` | dashboard | `fct_payments` |
| `retention_targeting_model` | ml | `agg_customers_segmented`, `fct_orders` |

These are illustrative declarations — they document the contract between marts and consumers without claiming the consumers are deployed.

---

## CI/CD

Two GitHub Actions workflows handle deployment and gating:

**`dbt-ci.yml`** runs on every pull request:
1. Installs dbt-fusion via the official curl script
2. Writes a CI-scoped `profiles.yml` using a service-account keyfile from repository secrets
3. Downloads the most recent successful prod manifest via `dawidd6/action-download-artifact`
4. Runs `dbt build --select state:modified+ --defer --state ./prod-manifest` — only models that changed in the PR (and their downstream) rebuild; everything else defers to the prod schema
5. Falls back gracefully to a full build if no prod manifest exists yet

**`dbt-prod-build.yml`** runs on every push to `main`:
1. Full `dbt build` against the prod target
2. Uploads `target/manifest.json` as a workflow artifact (30-day retention) so the next PR's slim CI can defer against it

Workflow permissions are scoped explicitly (`contents: read` + `actions: read` for the cross-workflow artifact access) rather than relying on the repo default — robust to permission-setting changes.

---

## Tech stack

- **[dbt-fusion](https://docs.getdbt.com/docs/fusion/about-fusion)** — Rust-based dbt engine (preview)
- **BigQuery** — cloud warehouse, accessed via service-account authentication
- **GitHub Actions** — CI/CD orchestration
- **[dbt_utils](https://github.com/dbt-labs/dbt-utils)** + **[dbt-labs/codegen](https://github.com/dbt-labs/dbt-codegen)** — utility packages

---

## Running locally

**Prerequisites:**
- dbt-fusion installed ([instructions](https://docs.getdbt.com/docs/fusion/install-fusion))
- A GCP project with the BigQuery API enabled
- A service-account JSON keyfile with `BigQuery Data Editor` + `BigQuery Job User` roles

**Setup** (PowerShell on Windows; analogous syntax for other shells):

```powershell
$env:DBT_GCP_PROJECT  = "your-gcp-project-id"
$env:DBT_BIGQUERY_KEYFILE = "C:\path\to\sa-keyfile.json"
```

**`~/.dbt/profiles.yml`** — both env vars are read via Jinja:

```yaml
default:
  target: dev
  outputs:
    dev:
      type: bigquery
      method: service-account
      project: "{{ env_var('DBT_GCP_PROJECT') }}"
      dataset: dbt_<your-namespace>
      threads: 4
      keyfile: "{{ env_var('DBT_BIGQUERY_KEYFILE') }}"
      location: US
```

**Build:**

```powershell
dbt deps
dbt build
```

---

## Roadmap

- **Semantic layer** — declarative `metrics:` YAML over the marts (`total_revenue`, `aov`, `customer_retention_rate`) using the dbt semantic layer
- **Order status snapshot** — dbt snapshot on `jaffle_shop.orders.status` to model the `placed → shipped → completed` lifecycle as SCD2, enabling lead-time analytics

---

## Author

**Leonardo Damini** — [LinkedIn](https://www.linkedin.com/in/leonardo-damini/) · [GitHub](https://github.com/LeonardoDamini)

Built as a portfolio artifact while targeting an Analytics Engineer role.
