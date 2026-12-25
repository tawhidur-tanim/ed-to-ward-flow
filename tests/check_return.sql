-- Breaks some returns on purpose to see if they get blocked, then rolls it all back.
USE WardFlow;
GO
SET NOCOUNT ON;
BEGIN TRANSACTION;

UPDATE report.monthly_return SET over_4h_type1 = attendances_type1 + 1 WHERE month_start = '2025-06-01';
EXEC report.check_return '2025-06-01';
DECLARE @too_many VARCHAR(10) = (SELECT status FROM report.monthly_return WHERE month_start = '2025-06-01');

UPDATE report.monthly_return SET attendances_type3 = attendances_type3 - 1 WHERE month_start = '2025-07-01';
EXEC report.check_return '2025-07-01';
DECLARE @missing_row VARCHAR(10) = (SELECT status FROM report.monthly_return WHERE month_start = '2025-07-01');

UPDATE report.monthly_return SET waits_over_12h = admissions_type1 + admissions_type3 + 1 WHERE month_start = '2025-08-01';
EXEC report.check_return '2025-08-01';
DECLARE @waits VARCHAR(10) = (SELECT status FROM report.monthly_return WHERE month_start = '2025-08-01');

EXEC report.build_return '2030-01-01';
DECLARE @empty INT = (SELECT COUNT(*) FROM report.return_check WHERE month_start = '2030-01-01' AND severity = 'block');

ROLLBACK;

IF @too_many <> 'blocked'    THROW 51100, 'More breaches than attendances was not blocked.', 1;
IF @missing_row <> 'blocked' THROW 51101, 'A return that misses a record was not blocked.', 1;
IF @waits <> 'blocked'       THROW 51102, 'More bed waits than admissions was not blocked.', 1;
IF @empty <> 1               THROW 51103, 'A month with no data was not blocked.', 1;

-- The return and the waiting times view work out the same totals separately, so they should agree.
IF EXISTS (
    SELECT 1 FROM report.monthly_return r
    JOIN (SELECT month_start, SUM(attendances) AS attendances, SUM(over_4h) AS over_4h, SUM(over_12h_from_decision) AS over_12h
          FROM report.waiting_times WHERE version = 'corrected' GROUP BY month_start) w ON w.month_start = r.month_start
    WHERE r.attendances_type1 + r.attendances_type3 <> w.attendances OR r.over_4h_type1 + r.over_4h_type3 <> w.over_4h OR r.waits_over_12h <> w.over_12h
) THROW 51104, 'The return does not match the waiting times.', 1;

PRINT 'Monthly return checks passed.';
GO
