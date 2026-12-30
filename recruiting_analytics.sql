-- Recruiting Analytics 2025-2026 | BigQuery Standard SQL
-- Synthetic data, snapshot date 2026-12-31. Tables: vacancies, channel_costs, ats_pipeline_events.
-- One row in ats_pipeline_events = one candidate entering one pipeline stage.


-- 1. Data quality: volume, key uniqueness and date coverage
SELECT
  COUNT(*) AS total_rows,
  COUNT(DISTINCT event_id) AS unique_events,
  COUNT(DISTINCT candidate_id) AS unique_candidates,
  COUNT(DISTINCT IF(stage = 'Hired', candidate_id, NULL)) AS total_hires,
  MIN(stage_date) AS min_date,
  MAX(stage_date) AS max_date
FROM `recruiting_data.ats_pipeline_events`;


-- 2. Data quality: logic checks, every column should be 0
WITH hires AS (
  SELECT vacancy_id, MIN(stage_date) AS hire_date
  FROM `recruiting_data.ats_pipeline_events`
  WHERE stage = 'Hired'
  GROUP BY 1
)

SELECT
  COUNTIF(e.stage_date > '2026-12-31') AS events_after_snapshot,
  COUNTIF(e.stage_date < v.open_date) AS events_before_vacancy_opened,
  COUNTIF(e.stage != 'Hired' AND e.stage_date >= h.hire_date) AS events_after_hire,
  COUNTIF(v.status != 'Closed' AND h.hire_date IS NOT NULL) AS hires_on_unclosed_vacancies
FROM `recruiting_data.ats_pipeline_events` e
JOIN `recruiting_data.vacancies` v
  ON e.vacancy_id = v.vacancy_id
LEFT JOIN hires h
  ON e.vacancy_id = h.vacancy_id;


-- 3. Channel ROI: funnel, conversion and cost per hire (sheet Channel_ROI)
WITH channel_spend AS (
  SELECT
    channel,
    channel_type,
    ROUND(SUM(spend_usd), 2) AS total_spend_usd
  FROM `recruiting_data.channel_costs`
  GROUP BY 1, 2
),

funnel_metrics AS (
  SELECT
    channel,
    COUNT(DISTINCT candidate_id) AS candidates,
    COUNT(DISTINCT IF(stage = 'HR Screen', candidate_id, NULL)) AS hr_screen,
    COUNT(DISTINCT IF(stage = 'Tech / HM Interview', candidate_id, NULL)) AS tech_interview,
    COUNT(DISTINCT IF(stage = 'Offer', candidate_id, NULL)) AS offers,
    COUNT(DISTINCT IF(stage = 'Hired', candidate_id, NULL)) AS hires
  FROM `recruiting_data.ats_pipeline_events`
  WHERE stage_date <= '2026-12-31'
  GROUP BY 1
)

SELECT
  s.channel,
  s.channel_type,
  s.total_spend_usd,
  f.candidates,
  f.hr_screen,
  f.tech_interview,
  f.offers,
  f.hires,
  ROUND(SAFE_DIVIDE(f.hires, f.candidates) * 100, 2) AS conv_to_hire_pct,
  ROUND(SAFE_DIVIDE(f.hires, f.offers) * 100, 2) AS offer_acceptance_rate_pct,
  ROUND(SAFE_DIVIDE(s.total_spend_usd, f.hires), 2) AS cost_per_hire_usd
FROM channel_spend s
LEFT JOIN funnel_metrics f
  ON s.channel = f.channel
ORDER BY f.hires DESC, s.total_spend_usd DESC;


-- 4. Stage duration by department and year (sheet Stage_SLA)
-- stage_events counts every entry. Durations use completed stages only: a stage cut short
-- because the vacancy was filled would understate the time, and stages in progress are NULL.
WITH stage_events AS (
  SELECT
    EXTRACT(YEAR FROM stage_date) AS year,
    department,
    dept_group,
    stage,
    IF(IFNULL(rejection_reason, '') = 'Position already filled', NULL, days_in_stage) AS completed_days
  FROM `recruiting_data.ats_pipeline_events`
  WHERE stage_date <= '2026-12-31'
    AND stage != 'Hired'
)

SELECT
  year,
  department,
  dept_group,
  stage,
  COUNT(*) AS stage_events,
  ROUND(AVG(completed_days), 2) AS avg_days_in_stage,
  APPROX_QUANTILES(completed_days, 2)[OFFSET(1)] AS median_days_in_stage,
  MAX(completed_days) AS max_days_in_stage
FROM stage_events
GROUP BY 1, 2, 3, 4
ORDER BY stage, department, year;


-- 5. Time to Hire and Time to Fill (sheet Time_to_Hire)
-- TTH: first event of the hired candidate to hire. TTF: vacancy open date to hire, filled vacancies only.
WITH hired_candidates AS (
  SELECT DISTINCT candidate_id
  FROM `recruiting_data.ats_pipeline_events`
  WHERE stage = 'Hired'
    AND stage_date <= '2026-12-31'
),

candidate_tth AS (
  SELECT
    e.candidate_id,
    e.vacancy_id,
    e.dept_group,
    e.department,
    e.channel,
    MAX(e.stage_date) AS hire_date,
    SUM(e.days_in_stage) AS time_to_hire_days
  FROM `recruiting_data.ats_pipeline_events` e
  INNER JOIN hired_candidates h
    ON e.candidate_id = h.candidate_id
  WHERE e.stage_date <= '2026-12-31'
  GROUP BY 1, 2, 3, 4, 5
)

SELECT
  t.dept_group,
  t.department,
  EXTRACT(YEAR FROM t.hire_date) AS hire_year,
  COUNT(*) AS hires,
  ROUND(AVG(t.time_to_hire_days), 1) AS avg_tth_days,
  APPROX_QUANTILES(t.time_to_hire_days, 2)[OFFSET(1)] AS median_tth_days,
  MIN(t.time_to_hire_days) AS min_tth_days,
  MAX(t.time_to_hire_days) AS max_tth_days,
  ROUND(AVG(DATE_DIFF(t.hire_date, v.open_date, DAY)), 1) AS avg_ttf_days,
  APPROX_QUANTILES(DATE_DIFF(t.hire_date, v.open_date, DAY), 2)[OFFSET(1)] AS median_ttf_days
FROM candidate_tth t
INNER JOIN `recruiting_data.vacancies` v
  ON t.vacancy_id = v.vacancy_id
GROUP BY 1, 2, 3
ORDER BY dept_group, department, hire_year;


-- 6. Hires per recruiter per month (sheet Recruiter_Load)
SELECT
  DATE_TRUNC(stage_date, MONTH) AS hire_month,
  recruiter_name,
  COUNT(DISTINCT IF(dept_group = 'Tech', candidate_id, NULL)) AS tech_hires,
  COUNT(DISTINCT IF(dept_group = 'Non-Tech', candidate_id, NULL)) AS non_tech_hires,
  COUNT(DISTINCT candidate_id) AS total_hires
FROM `recruiting_data.ats_pipeline_events`
WHERE stage = 'Hired'
  AND stage_date <= '2026-12-31'
GROUP BY 1, 2
ORDER BY hire_month DESC, total_hires DESC;


-- 7. Vacancy outcomes (sheet About_Data)
SELECT
  status,
  closure_reason,
  COUNT(*) AS vacancies,
  ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 1) AS share_pct
FROM `recruiting_data.vacancies`
GROUP BY 1, 2
ORDER BY vacancies DESC;
