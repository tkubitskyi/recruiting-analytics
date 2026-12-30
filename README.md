# Recruiting Analytics 2025–2026

Hiring funnel, channel ROI and time-to-fill analysis in **BigQuery SQL**, with an **Excel** dashboard for management.

> **The data is synthetic.** I worked as a recruiter and prepared this kind of reporting, but the real data is under NDA. The report structure recreates that work; all names and figures are generated. The patterns below were built into the data, so they show what the report can surface, not real findings.

<img width="1012" height="692" alt="image" src="https://github.com/user-attachments/assets/f3126bee-4b3c-4866-8142-24efd4b835d0" />

## Business questions

1. Which sourcing channels bring hires, and which only bring candidates?
2. Where does the hiring process slow down?
3. How long does the business wait for a hire, by department?
4. How are hires distributed across recruiters?

## Data

| Table | One row is | Rows |
|---|---|---|
| `vacancies` | a vacancy with open date, close date, status and closure reason | 218 |
| `ats_pipeline_events` | a candidate entering a pipeline stage | 20,661 |
| `channel_costs` | monthly spend on one channel | 192 |

Period: January 2025 to December 2026. Snapshot date: 31 December 2026.

## What the report shows

| Area | Result | Question it raises |
|---|---|---|
| Channels | Glassdoor / NoFluff and Extra Parsers cost $9.6K over 2 years with 0 hires | Should we stop paying for them? |
| Budget scenario | Disabling both and cutting Telegram by 60% frees $13.8K over 2 years (11.2% of budget, about $6.9K a year) | Are there roles that depend on these channels? |
| Process speed | Engineering Tech / HM Interview stage went from 4.9 to 9.3 days; other departments did not change | What changed in the Engineering interview process? |
| Time to Fill | Engineering went from 32.7 to 36.0 days, while the company average stayed at 28 | Why does the average hide the slowdown? |

## Metric definitions

- **Time to Hire:** first event of the hired candidate to the hire.
- **Time to Fill:** vacancy open date to the hire, filled vacancies only.
- **Cost per Hire:** channel spend divided by hires from that channel. Recruiter salaries are not included.
- **Offer Acceptance Rate:** hires divided by all offers, including withdrawn and pending ones.
- **Stage duration:** completed stages only. Stages cut short because the vacancy was filled are excluded, since they would understate the time.

## Data checks

Query 2 in the SQL file tests the pipeline logic: no events after the snapshot date, before the vacancy opened or after the hire, and no hires on vacancies that are not closed. All four checks return 0. The SQL results were reconciled with the Excel report; two medians differ by 0.5 day because `APPROX_QUANTILES` returns an existing value instead of averaging the two middle ones.

## Limitations

- The data shows where the process slowed down, not why.
- Channels serve different roles (for example, Djinni only Tech, Work.ua only Non-Tech), so their cost per hire is not directly comparable.
- Some groups are small: Operations & Support has 8 hires in 2026.
- 45 of 205 closed vacancies ended without a hire. This share was set using public benchmarks and is not a finding.

## Files

- `recruiting_analytics.sql`: 7 queries, from data checks to the final metrics
- `Recruiting Analytics 2025-2026.xlsx`: dashboard and supporting sheets
- `vacancies.csv`, `ats_pipeline_events.csv`, `channel_costs.csv`: source data

## How to run

1. Create a BigQuery dataset named `recruiting_data`.
2. Load the three CSV files into tables with the same names (schema: auto detect).
3. Run `recruiting_analytics.sql`.
