/* 1) DATA CLEANING & PREPROCESSING
1.1 Find players with missing Club or ValueEUR */
SELECT "ID","Name","Club","ValueEUR"
FROM public."Players_fifa23"
WHERE NULLIF(TRIM("Club"::text), '') IS NULL
OR NULLIF(TRIM("ValueEUR"::text), '') IS NULL;

/* 1.2 Standardize work_rate (AttackingWorkRate/DefensiveWorkRate) */
SELECT
"ID","Name","AttackingWorkRate","DefensiveWorkRate",
TRIM(REGEXP_REPLACE(CONCAT("AttackingWorkRate",'/',"DefensiveWorkRate"),
'\s/\s*', '/', 'g')) AS standardized_work_rate
FROM public."Players_fifa23"
LIMIT 50;

/* 1.3 Extract primary position from Positions */
SELECT
"ID","Name","Positions",
TRIM(SPLIT_PART("Positions", ',', 1)) AS primary_position
FROM public."Players_fifa23"
LIMIT 50;

/* 1.4 Convert Height/Weight into numeric and detect outliers */
SELECT
"ID","Name",
NULLIF(REGEXP_REPLACE("Height"::text,'[^0-9]','','g'),'')::INT AS height_cm,
NULLIF(REGEXP_REPLACE("Weight"::text,'[^0-9]','','g'),'')::INT AS weight_kg
FROM public."Players_fifa23"
WHERE (NULLIF(REGEXP_REPLACE("Height"::text,'[^0-9]','','g'),'')::INT IS NULL)
OR (NULLIF(REGEXP_REPLACE("Height"::text,'[^0-9]','','g'),'')::INT < 150)
OR (NULLIF(REGEXP_REPLACE("Height"::text,'[^0-9]','','g'),'')::INT > 220)
LIMIT 200;

/* 1.5 Normalize PreferredFoot to Left/Right */
SELECT
"ID","Name","PreferredFoot",
CASE
WHEN lower("PreferredFoot") LIKE 'l%' THEN 'Left'
WHEN lower("PreferredFoot") LIKE 'r%' THEN 'Right'
ELSE NULL
END AS preferred_foot_standardized
FROM public."Players_fifa23"
LIMIT 50;


--2) PLAYER ANALYSIS QUERIES
-- 2.1) 2.1 Top 15 Potential – Overall Gap --

WITH cleaned_players AS (
  SELECT "ID","Name","Club",
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall,
    NULLIF(REGEXP_REPLACE("Potential",'[^0-9]','','g'),'')::INT AS potential
  FROM public."Players_fifa23"
)
SELECT"ID","Name","Club",overall, potential,(potential - overall) AS pot_gap
FROM cleaned_players
WHERE overall IS NOT NULL AND potential IS NOT NULL
ORDER BY pot_gap DESC
LIMIT 15;

-- 2.2 Average Overall by Nationality (≥ 50 players)
WITH c AS (
  SELECT "Nationality",
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall
  FROM public."Players_fifa23"
)
SELECT "Nationality",
       COUNT(*) AS players,
       ROUND(AVG(overall)::numeric,2) AS avg_overall
FROM c
GROUP BY "Nationality"
HAVING COUNT(*) >= 50
ORDER BY avg_overall DESC;

-- 2.3 Young High-Rated Players (age ≤ 21, overall ≥ 80)
WITH c AS (
  SELECT "ID","Name","Club",
    NULLIF(REGEXP_REPLACE("Age",'[^0-9]','','g'),'')::INT AS age,
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall,
    TRIM(SPLIT_PART("Positions",',',1)) AS pos
  FROM public."Players_fifa23"
)
SELECT *
FROM c
WHERE age <= 21 AND overall >= 80
ORDER BY overall DESC;

-- 2.3 Young High-Rated Players (age ≤ 21, overall ≥ 80)
WITH c AS (
  SELECT "ID","Name","Club",
    NULLIF(REGEXP_REPLACE("Age",'[^0-9]','','g'),'')::INT AS age,
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall,
    TRIM(SPLIT_PART("Positions",',',1)) AS pos
  FROM public."Players_fifa23"
)
SELECT *
FROM c
WHERE age <= 21 AND overall >= 80
ORDER BY overall DESC;

-- 2.4 Fastest Players (Top 10 by Pace)
WITH c AS (
  SELECT "ID","Name","Club",
    NULLIF(REGEXP_REPLACE("PaceTotal",'[^0-9]','','g'),'')::INT AS pace,
    TRIM(SPLIT_PART("Positions",',',1)) AS pos
  FROM public."Players_fifa23"
)
SELECT *
FROM c
ORDER BY pace DESC
LIMIT 10;

-- 2.5 Average Attributes by Position (pace, shooting, passing, etc.)
WITH c AS (
  SELECT TRIM(SPLIT_PART("Positions",',',1)) AS pos,
    NULLIF(REGEXP_REPLACE("PaceTotal",'[^0-9]','','g'),'')::INT AS pace,
    NULLIF(REGEXP_REPLACE("ShootingTotal",'[^0-9]','','g'),'')::INT AS shooting,
    NULLIF(REGEXP_REPLACE("PassingTotal",'[^0-9]','','g'),'')::INT AS passing,
    NULLIF(REGEXP_REPLACE("DribblingTotal",'[^0-9]','','g'),'')::INT AS dribbling,
    NULLIF(REGEXP_REPLACE("DefendingTotal",'[^0-9]','','g'),'')::INT AS defending,
    NULLIF(REGEXP_REPLACE("PhysicalityTotal",'[^0-9]','','g'),'')::INT AS physic
  FROM public."Players_fifa23"
)
SELECT pos,
  ROUND(AVG(pace),2) AS pace,
  ROUND(AVG(shooting),2) AS shooting,
  ROUND(AVG(passing),2) AS passing,
  ROUND(AVG(dribbling),2) AS dribbling,
  ROUND(AVG(defending),2) AS defending,
  ROUND(AVG(physic),2) AS physic
FROM c
GROUP BY pos
ORDER BY pos;

-- 2.6 Over-Valued Release Clause (RC > 5× Value)
WITH c AS (
  SELECT "ID","Name","Club",
    NULLIF(REGEXP_REPLACE("ReleaseClause",'[^0-9]','','g'),'')::BIGINT AS rc,
    NULLIF(REGEXP_REPLACE("ValueEUR",'[^0-9]','','g'),'')::BIGINT AS val
  FROM public."Players_fifa23"
)
SELECT *, (rc::numeric / val::numeric) AS ratio
FROM c
WHERE val > 0 AND rc > 5 * val
ORDER BY ratio DESC;

-- 2.7 Preferred Foot Distribution by League
WITH p AS (
  SELECT "Club",
    CASE WHEN lower("PreferredFoot") LIKE 'l%' THEN 'Left'
         WHEN lower("PreferredFoot") LIKE 'r%' THEN 'Right' END AS foot
  FROM public."Players_fifa23"
)
SELECT t."League",
  COUNT(*) FILTER (WHERE foot='Left') AS left_foot,
  COUNT(*) FILTER (WHERE foot='Right') AS right_foot,
  COUNT(*) AS total
FROM p
LEFT JOIN public."Teams_fifa23" t
  ON p."Club" = t."Name"
GROUP BY t."League"
ORDER BY total DESC;

2.8 Low Skill-Moves OR Weak Foot (value = 1)
WITH c AS (
  SELECT "ID","Name","Club",
    NULLIF(REGEXP_REPLACE("SkillMoves",'[^0-9]','','g'),'')::INT AS sm,
    NULLIF(REGEXP_REPLACE("WeakFoot",'[^0-9]','','g'),'')::INT AS wf,
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall
  FROM public."Players_fifa23"
)
SELECT *
FROM c
WHERE sm = 1 OR wf = 1
ORDER BY overall DESC;

/* 3) TEAM & LEAGUE INSIGHTS */
-- 3.1 Avg Player Overall by Team (Top 15)
WITH c AS (
  SELECT "Club",
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall
  FROM public."Players_fifa23"
)
SELECT "Club",
  COUNT(*) AS players,
  ROUND(AVG(overall),2) AS avg_overall
FROM c
GROUP BY "Club"
ORDER BY avg_overall DESC
LIMIT 15;

-- WITH c AS (
  SELECT "Club",
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall
  FROM public."Players_fifa23"
)
SELECT "Club",
  COUNT(*) AS players,
  ROUND(AVG(overall),2) AS avg_overall
FROM c
GROUP BY "Club"
ORDER BY avg_overall DESC
LIMIT 15;

-- 3.2 High-Wage Leagues (avg wage > 40k)
WITH p AS (
  SELECT "Club",
    NULLIF(REGEXP_REPLACE("WageEUR",'[^0-9]','','g'),'')::INT AS wage
  FROM public."Players_fifa23"
)
SELECT t."League",
  ROUND(AVG(wage),2) AS avg_wage
FROM p
JOIN public."Teams_fifa23" t ON p."Club" = t."Name"
GROUP BY t."League"
HAVING AVG(wage) > 40000
ORDER BY avg_wage DESC;

-- 3.3 Clubs with Most Overall ≥ 85
WITH c AS (
  SELECT "Club",
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall
  FROM public."Players_fifa23"
)
SELECT "Club",
  COUNT(*) FILTER (WHERE overall >= 85) AS top_players
FROM c
GROUP BY "Club"
ORDER BY top_players DESC;

-- 3.4 League-Level Summary
WITH p AS (
  SELECT "Club",
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall,
    NULLIF(REGEXP_REPLACE("Potential",'[^0-9]','','g'),'')::INT AS potential,
    NULLIF(REGEXP_REPLACE("ValueEUR",'[^0-9]','','g'),'')::INT AS value_eur,
    NULLIF(REGEXP_REPLACE("WageEUR",'[^0-9]','','g'),'')::INT AS wage_eur
  FROM public."Players_fifa23"
)
SELECT t."League",
  COUNT(*) AS players,
  ROUND(AVG(overall),2) AS avg_overall,
  ROUND(AVG(potential),2) AS avg_potential,
  ROUND(AVG(value_eur),2) AS avg_value,
  ROUND(AVG(wage_eur),2) AS avg_wage
FROM p
JOIN public."Teams_fifa23" t ON p."Club" = t."Name"
GROUP BY t."League"
ORDER BY avg_overall DESC;

-- 3.5 Player Composition (Attack/Mid/Def)
WITH p AS (
  SELECT "Club", TRIM(SPLIT_PART("Positions",',',1)) AS pos
  FROM public."Players_fifa23"
),
g AS (
  SELECT "Club",
    CASE WHEN pos ~ '(ST|CF|LW|RW)' THEN 'A'
         WHEN pos ~ '(CM|CDM|CAM|LM|RM)' THEN 'M'
         WHEN pos ~ '(CB|LB|RB|LWB|RWB)' THEN 'D'
         ELSE 'O'
    END AS gpos
  FROM p
)
SELECT "Club",
  COUNT(*) FILTER (WHERE gpos='A') AS attackers,
  COUNT(*) FILTER (WHERE gpos='M') AS midfielders,
  COUNT(*) FILTER (WHERE gpos='D') AS defenders
FROM g
GROUP BY "Club";

-- 3.6 Team Rating Difference (Team Overall vs Player Avg)
WITH p AS (
  SELECT "Club",
    AVG(NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT) AS avg_ovr
  FROM public."Players_fifa23"
  GROUP BY "Club"
)
SELECT t."Name", t."Overall"::INT AS team_overall, p.avg_ovr,
       (t."Overall"::INT - p.avg_ovr) AS diff
FROM public."Teams_fifa23" t
JOIN p ON p."Club" = t."Name"
WHERE ABS(t."Overall"::INT - p.avg_ovr) >= 5
ORDER BY diff DESC;

/* 4) ADVANCED SQL */
-- 4.1 Top 3 Players per Club
WITH p AS (
  SELECT "ID","Name","Club",
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS overall
  FROM public."Players_fifa23"
),
r AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY "Club" ORDER BY overall DESC) AS rn
  FROM p
)
SELECT *
FROM r
WHERE rn <= 3
ORDER BY "Club", rn;

-- 4.2 Undervalued Players (lowest 10%)
WITH p AS (
  SELECT "ID","Name","Club",
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::NUMERIC AS ovr,
    NULLIF(REGEXP_REPLACE("ValueEUR",'[^0-9]','','g'),'')::NUMERIC AS val
  FROM public."Players_fifa23"
  WHERE NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT >= 80
),
calc AS (
  SELECT *, (val/ovr) AS ratio FROM p
),
cutoff AS (
  SELECT percentile_cont(0.10) WITHIN GROUP (ORDER BY ratio) AS th FROM calc
)
SELECT *
FROM calc, cutoff
WHERE ratio <= th
ORDER BY ratio;

-- 4.3 Annual Wage Cost per Club
WITH p AS (
  SELECT "Club",
    NULLIF(REGEXP_REPLACE("WageEUR",'[^0-9]','','g'),'')::INT AS wage
  FROM public."Players_fifa23"
)
SELECT "Club",
  SUM(wage) * 52 AS annual_wage
FROM p
GROUP BY "Club"
ORDER BY annual_wage DESC;

-- 4.4 Improvement Potential Ranking
WITH p AS (
  SELECT "ID","Name","Club",
    NULLIF(REGEXP_REPLACE("Age",'[^0-9]','','g'),'')::INT AS age,
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS ovr,
    NULLIF(REGEXP_REPLACE("Potential",'[^0-9]','','g'),'')::INT AS pot
  FROM public."Players_fifa23"
)
SELECT *,
  ((pot - ovr) / NULLIF(age,0)) AS score
FROM p
ORDER BY score DESC NULLS LAST
LIMIT 20;

-- 4.5 Percentile Ranking of Pace, Shooting, Dribbling
WITH p AS (
  SELECT "ID","Name",
    NULLIF(REGEXP_REPLACE("PaceTotal",'[^0-9]','','g'),'')::INT AS pace,
    NULLIF(REGEXP_REPLACE("ShootingTotal",'[^0-9]','','g'),'')::INT AS shoot,
    NULLIF(REGEXP_REPLACE("DribblingTotal",'[^0-9]','','g'),'')::INT AS drib
  FROM public."Players_fifa23"
)
SELECT *,
  percent_rank() OVER (ORDER BY pace) AS pace_pct,
  percent_rank() OVER (ORDER BY shoot) AS shoot_pct,
  percent_rank() OVER (ORDER BY drib) AS drib_pct
FROM p;

-- 4.6 Efficient High-Performing Players
WITH p AS (
  SELECT "Club","ID","Name",
    NULLIF(REGEXP_REPLACE("Overall",'[^0-9]','','g'),'')::INT AS ovr,
    NULLIF(REGEXP_REPLACE("WageEUR",'[^0-9]','','g'),'')::INT AS wage
  FROM public."Players_fifa23"
),
club_avg AS (
  SELECT "Club",
    AVG(ovr) AS avg_ovr,
    AVG(wage) AS avg_wage
  FROM p
  GROUP BY "Club")
SELECT p.*
FROM p
JOIN club_avg c USING("Club")
WHERE p.ovr > c.avg_ovr AND p.wage < c.avg_wage
ORDER BY (p.ovr - c.avg_ovr) DESC;