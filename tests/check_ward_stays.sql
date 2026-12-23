-- Compares the rebuilt stays with the data set's answers. Stops with an error if too few match.
USE WardFlow;
GO
SET NOCOUNT ON;
DECLARE @found DECIMAL(5,2), @real DECIMAL(5,2), @census DECIMAL(5,2);

SELECT @found = 100.0 * COUNT(s.visit_number) / COUNT(*)
FROM answers.stays t
OUTER APPLY (SELECT TOP 1 s.visit_number FROM core.ward_stay s
             WHERE s.visit_number = t.visit_number AND s.ward_name = t.ward
               AND ABS(DATEDIFF(MINUTE, s.stay_start, CONVERT(DATETIME2(0), t.[from]))) <= 60) s;

SELECT @real = 100.0 * COUNT(t.visit_number) / COUNT(*)
FROM core.ward_stay s
OUTER APPLY (SELECT TOP 1 t.visit_number FROM answers.stays t
             WHERE t.visit_number = s.visit_number AND t.ward = s.ward_name
               AND ABS(DATEDIFF(MINUTE, s.stay_start, CONVERT(DATETIME2(0), t.[from]))) <= 60) t
WHERE s.ward_name <> 'ED';   -- the answers don't count time in A&E as a ward stay

-- Count who was in a bed at each midnight and compare with the published census.
WITH nights AS (
    SELECT CAST(DATEADD(DAY, value, '2023-04-01') AS DATETIME2(0)) AS midnight
    FROM (SELECT TOP (1096) ROW_NUMBER() OVER (ORDER BY object_id) - 1 AS value FROM sys.all_objects) s
),
mine AS (
    SELECT n.midnight, s.ward_id, COUNT(*) AS beds
    FROM core.ward_stay s
    JOIN nights n ON n.midnight >= s.stay_start AND (n.midnight < s.stay_end OR s.stay_end IS NULL)
    WHERE s.ward_kind <> 'location'
    GROUP BY n.midnight, s.ward_id
)
SELECT @census = 100.0 * SUM(CASE WHEN m.beds = c.beds_occupied THEN 1 ELSE 0 END) / COUNT(*)
FROM answers.midnight_census c
LEFT JOIN mine m ON m.midnight = CONVERT(DATETIME2(0), c.census_date) AND m.ward_id = c.ward_id;

SELECT @found AS real_stays_found_pct, @real AS rebuilt_stays_that_are_real_pct, @census AS census_counts_that_match_pct;
IF @found < 98 OR @real < 98 OR @census < 98 THROW 51000, 'Fewer ward stays match than expected.', 1;
GO
