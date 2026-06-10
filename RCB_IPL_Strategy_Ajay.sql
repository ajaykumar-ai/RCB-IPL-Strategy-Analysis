-- RCB IPL Auction Strategy Project - G Ajay kumar 


-- //////////////////////////////////// OBJECTIVE QUESTIONS ///////////////////////////////////


-- 1.	List the different dtypes of columns in table “ball_by_ball” (using information schema)
SELECT COLUMN_NAME, DATA_TYPE
FROM information_schema.columns
WHERE table_name = 'ball_by_ball'
  AND table_schema = 'ipl';
  
  -- 2.	What is the total number of run scored in 1st season by RCB (bonus : also include the extra runs using the extra runs table)
select sum(coalesce(b.runs_scored,0) + coalesce(e.extra_runs,0)) as total_runs
from ball_by_ball b
left join extra_runs e
on b.match_id = e.match_id
and b.innings_no = e.innings_no
and b.over_id = e.over_id
and b.ball_id = e.ball_id
where b.team_batting = 2
and b.match_id in (
    select match_id
    from matches
    where season_id = (select min(season_id) from matches)
);

-- 3. How many players were more than the age of 25 during season 2014?
with matches_2014 as (
    select match_id, match_date
    from matches m
    join season s on m.season_id = s.season_id
    where s.season_year = 2014
),
player_last_match as (
    select pm.player_id,
           max(m.match_date) as last_match_date
    from player_match pm
    join matches_2014 m on pm.match_id = m.match_id
    group by pm.player_id
)
select count(*) as Number_of_players_above_25
from player_last_match pl
join player p on p.player_id = pl.player_id
where timestampdiff(year, p.dob, pl.last_match_date) > 25;

-- 4. How many matches did RCB win in 2013? 

SELECT COUNT(*) AS no_of_rcb_win_in_season1
FROM matches m
JOIN season s ON m.season_id = s.season_id
JOIN team t ON m.match_winner = t.team_id
WHERE s.season_year = 2013
  AND t.team_name = 'Royal Challengers Bangalore'
  AND m.match_winner IS NOT NULL;
  
-- 5. List the top 10 players according to their strike rate in the last 4 seasons

WITH LAST4 AS (
    SELECT SEASON_ID
    FROM SEASON
    ORDER BY SEASON_YEAR DESC
    LIMIT 4
)
SELECT 
    RANK() OVER(ORDER BY (SUM(BB.RUNS_SCORED)*100.0 / COUNT(BB.BALL_ID)) DESC) AS POSITION,
    P.PLAYER_NAME,
    SUM(BB.RUNS_SCORED) AS TOTAL_RUNS,
    COUNT(BB.BALL_ID) AS BALLS_FACED,
    ROUND(SUM(BB.RUNS_SCORED)*100.0 / COUNT(BB.BALL_ID),2) AS STRIKE_RATE
FROM BALL_BY_BALL BB
JOIN MATCHES M ON BB.MATCH_ID = M.MATCH_ID
JOIN LAST4 L ON M.SEASON_ID = L.SEASON_ID
JOIN PLAYER P ON BB.STRIKER = P.PLAYER_ID
LEFT JOIN EXTRA_RUNS ER
ON ER.MATCH_ID = BB.MATCH_ID
AND ER.INNINGS_NO = BB.INNINGS_NO
AND ER.OVER_ID = BB.OVER_ID
AND ER.BALL_ID = BB.BALL_ID
WHERE ER.MATCH_ID IS NULL
GROUP BY BB.STRIKER, P.PLAYER_NAME
HAVING COUNT(BB.BALL_ID) >= 100
ORDER BY STRIKE_RATE DESC
LIMIT 10;

-- 6. What are the average runs scored by each batsman considering all the seasons?

SELECT 
    P.PLAYER_NAME,
    ROUND(
        SUM(BB.RUNS_SCORED) / 
        NULLIF(COUNT(DISTINCT CONCAT(BB.MATCH_ID,'-',BB.INNINGS_NO)),0),
    2) AS AVG_RUNS
FROM BALL_BY_BALL BB
JOIN PLAYER P ON BB.STRIKER = P.PLAYER_ID
LEFT JOIN EXTRA_RUNS ER
ON ER.MATCH_ID = BB.MATCH_ID
AND ER.INNINGS_NO = BB.INNINGS_NO
AND ER.OVER_ID = BB.OVER_ID
AND ER.BALL_ID = BB.BALL_ID
WHERE ER.MATCH_ID IS NULL
GROUP BY BB.STRIKER, P.PLAYER_NAME
ORDER BY AVG_RUNS DESC;

--   7. What are the average wickets taken by each bowler considering all the seasons?

SELECT 
    P.PLAYER_NAME,
    ROUND(AVG(WICKETS_PER_SEASON),2) AS AVG_WICKETS
FROM (
    SELECT 
        BB.BOWLER,
        M.SEASON_ID,
        COUNT(*) AS WICKETS_PER_SEASON
    FROM WICKET_TAKEN WT
    JOIN BALL_BY_BALL BB 
        ON BB.MATCH_ID = WT.MATCH_ID 
        AND BB.INNINGS_NO = WT.INNINGS_NO
        AND BB.OVER_ID = WT.OVER_ID 
        AND BB.BALL_ID = WT.BALL_ID
    JOIN OUT_TYPE OT ON WT.KIND_OUT = OT.OUT_ID
    JOIN MATCHES M ON M.MATCH_ID = WT.MATCH_ID
    WHERE OT.OUT_NAME IN ('CAUGHT','BOWLED','LBW','STUMPED','CAUGHT AND BOWLED','HIT WICKET')
    GROUP BY BB.BOWLER, M.SEASON_ID
) T
JOIN PLAYER P ON T.BOWLER = P.PLAYER_ID
GROUP BY T.BOWLER, P.PLAYER_NAME
ORDER BY AVG_WICKETS DESC;

-- 8. 

WITH BAT_DATA AS (
    SELECT 
        BB.STRIKER AS PLAYER_ID,
        SUM(BB.RUNS_SCORED) / COUNT(DISTINCT BB.MATCH_ID) AS AVG_RUNS_PER_MATCH
    FROM BALL_BY_BALL BB
    LEFT JOIN EXTRA_RUNS ER
        ON ER.MATCH_ID = BB.MATCH_ID
        AND ER.INNINGS_NO = BB.INNINGS_NO
        AND ER.OVER_ID = BB.OVER_ID
        AND ER.BALL_ID = BB.BALL_ID
    WHERE ER.MATCH_ID IS NULL
    GROUP BY BB.STRIKER
),
BOWL_DATA AS (
    SELECT 
        BB.BOWLER AS PLAYER_ID,
        COUNT(*) AS TOTAL_WICKETS
    FROM WICKET_TAKEN WT
    JOIN BALL_BY_BALL BB 
        ON BB.MATCH_ID = WT.MATCH_ID 
        AND BB.INNINGS_NO = WT.INNINGS_NO
        AND BB.OVER_ID = WT.OVER_ID 
        AND BB.BALL_ID = WT.BALL_ID
    GROUP BY BB.BOWLER
)
SELECT 
    P.PLAYER_NAME,
    ROUND(B.AVG_RUNS_PER_MATCH,2) AS AVG_RUNS_PER_MATCH,
    BD.TOTAL_WICKETS
FROM BAT_DATA B
JOIN BOWL_DATA BD ON B.PLAYER_ID = BD.PLAYER_ID
JOIN PLAYER P ON P.PLAYER_ID = B.PLAYER_ID
WHERE B.AVG_RUNS_PER_MATCH > (SELECT AVG(AVG_RUNS_PER_MATCH) FROM BAT_DATA)
AND BD.TOTAL_WICKETS > (SELECT AVG(TOTAL_WICKETS) FROM BOWL_DATA)
ORDER BY AVG_RUNS_PER_MATCH DESC;

-- 9. Create a table rcb_record table that shows the wins and losses of RCB in an individual venue.

WITH RCB AS (
    SELECT TEAM_ID
    FROM TEAM
    WHERE TEAM_NAME = 'Royal Challengers Bangalore'
)
SELECT 
    V.VENUE_NAME,
    COUNT(*) AS TOTAL_MATCHES,
    SUM(CASE WHEN M.MATCH_WINNER = R.TEAM_ID THEN 1 ELSE 0 END) AS WIN_COUNT,
    SUM(CASE WHEN M.MATCH_WINNER != R.TEAM_ID THEN 1 ELSE 0 END) AS LOSE_COUNT
FROM MATCHES M
JOIN VENUE V ON M.VENUE_ID = V.VENUE_ID
JOIN RCB R
WHERE M.TEAM_1 = R.TEAM_ID OR M.TEAM_2 = R.TEAM_ID
GROUP BY V.VENUE_NAME;

-- 10 . What is the impact of bowling style on wickets taken?

SELECT 
    BS.BOWLING_SKILL AS BOWLING_STYLE,
    COUNT(*) AS TOTAL_WICKETS,
    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 
    2) AS WICKET_SHARE_PCT
FROM WICKET_TAKEN WT
JOIN BALL_BY_BALL BB 
    ON BB.MATCH_ID = WT.MATCH_ID 
    AND BB.INNINGS_NO = WT.INNINGS_NO
    AND BB.OVER_ID = WT.OVER_ID 
    AND BB.BALL_ID = WT.BALL_ID
JOIN PLAYER P ON BB.BOWLER = P.PLAYER_ID
JOIN BOWLING_STYLE BS ON BS.BOWLING_ID = P.BOWLING_SKILL
GROUP BY BS.BOWLING_SKILL
ORDER BY TOTAL_WICKETS DESC;

-- 11. Write the SQL query to provide a status of whether the performance of the team is better than the previous year's 
-- performance on the basis of the number of runs scored by the team in the season and the number of wickets taken
WITH team_season_stats AS (
    SELECT 
        BB.TEAM_BATTING AS TEAM_ID,
        M.SEASON_ID,
        SUM(COALESCE(BB.RUNS_SCORED,0) + COALESCE(ER.EXTRA_RUNS,0)) AS TOTAL_RUNS,
        SUM(CASE WHEN WT.MATCH_ID IS NOT NULL THEN 1 ELSE 0 END) AS TOTAL_WICKETS
    FROM BALL_BY_BALL BB
    JOIN MATCHES M ON BB.MATCH_ID = M.MATCH_ID
    LEFT JOIN EXTRA_RUNS ER 
        ON BB.MATCH_ID = ER.MATCH_ID 
        AND BB.INNINGS_NO = ER.INNINGS_NO
        AND BB.OVER_ID = ER.OVER_ID 
        AND BB.BALL_ID = ER.BALL_ID
    LEFT JOIN WICKET_TAKEN WT 
        ON BB.MATCH_ID = WT.MATCH_ID 
        AND BB.INNINGS_NO = WT.INNINGS_NO
        AND BB.OVER_ID = WT.OVER_ID 
        AND BB.BALL_ID = WT.BALL_ID
    GROUP BY BB.TEAM_BATTING, M.SEASON_ID
),
final_data AS (
    SELECT 
        T.TEAM_NAME,
        S.SEASON_YEAR,
        TS.TOTAL_RUNS,
        TS.TOTAL_WICKETS,
        LAG(TS.TOTAL_RUNS) OVER(PARTITION BY TS.TEAM_ID ORDER BY S.SEASON_YEAR) AS PREV_RUNS,
        LAG(TS.TOTAL_WICKETS) OVER(PARTITION BY TS.TEAM_ID ORDER BY S.SEASON_YEAR) AS PREV_WICKETS
    FROM team_season_stats TS
    JOIN TEAM T ON TS.TEAM_ID = T.TEAM_ID
    JOIN SEASON S ON TS.SEASON_ID = S.SEASON_ID
)
SELECT 
    TEAM_NAME,
    SEASON_YEAR,
    TOTAL_RUNS,
    PREV_RUNS,
    TOTAL_WICKETS,
    PREV_WICKETS,
    CASE
        WHEN TOTAL_RUNS > PREV_RUNS AND TOTAL_WICKETS > PREV_WICKETS THEN 'Improved'
        WHEN TOTAL_RUNS < PREV_RUNS AND TOTAL_WICKETS < PREV_WICKETS THEN 'Declined'
        WHEN TOTAL_RUNS = PREV_RUNS AND TOTAL_WICKETS = PREV_WICKETS THEN 'Same'
        ELSE 'Mixed'
    END AS PERFORMANCE_STATUS
FROM final_data
WHERE PREV_RUNS IS NOT NULL
ORDER BY TEAM_NAME, SEASON_YEAR;

-- 12.Can you derive more KPIs for the team strategy?

-- KPI-1 Boundary Contribution Percentage (RCB Batting)
SELECT 
    P.PLAYER_NAME,
    SUM(BB.RUNS_SCORED) AS TOTAL_RUNS,
    SUM(CASE WHEN BB.RUNS_SCORED IN (4,6) THEN BB.RUNS_SCORED ELSE 0 END) AS BOUNDARY_RUNS,
    ROUND(
        SUM(CASE WHEN BB.RUNS_SCORED IN (4,6) THEN BB.RUNS_SCORED ELSE 0 END) * 100.0 /
        NULLIF(SUM(BB.RUNS_SCORED),0),2
    ) AS BOUNDARY_RUN_PCT
FROM BALL_BY_BALL BB
JOIN PLAYER P ON BB.STRIKER = P.PLAYER_ID
WHERE BB.TEAM_BATTING = 2
GROUP BY BB.STRIKER, P.PLAYER_NAME
HAVING SUM(BB.RUNS_SCORED) > 100
ORDER BY BOUNDARY_RUN_PCT DESC
LIMIT 15;

-- KPI - 2 Bowling Strike Rate (RCB Bowlers)

SELECT 
    P.PLAYER_NAME,
    COUNT(*) AS BALLS_BOWLED,
    COUNT(WT.PLAYER_OUT) AS WICKETS,
    ROUND(COUNT(*) / NULLIF(COUNT(WT.PLAYER_OUT),0),2) AS STRIKE_RATE
FROM BALL_BY_BALL BB
LEFT JOIN WICKET_TAKEN WT 
    ON BB.MATCH_ID = WT.MATCH_ID 
    AND BB.INNINGS_NO = WT.INNINGS_NO
    AND BB.OVER_ID = WT.OVER_ID 
    AND BB.BALL_ID = WT.BALL_ID
JOIN PLAYER P ON BB.BOWLER = P.PLAYER_ID
WHERE BB.TEAM_BOWLING = 2
GROUP BY BB.BOWLER, P.PLAYER_NAME
HAVING COUNT(WT.PLAYER_OUT) > 5
ORDER BY STRIKE_RATE ASC
LIMIT 15;

-- KPI-3 Death Over Run Rate (Overs 16–20)

SELECT 
    ROUND(
        SUM(BB.RUNS_SCORED + COALESCE(ER.EXTRA_RUNS,0)) * 6.0 /
        COUNT(*),2
    ) AS DEATH_OVER_RUN_RATE
FROM BALL_BY_BALL BB
LEFT JOIN EXTRA_RUNS ER 
    ON BB.MATCH_ID = ER.MATCH_ID
    AND BB.INNINGS_NO = ER.INNINGS_NO
    AND BB.OVER_ID = ER.OVER_ID
    AND BB.BALL_ID = ER.BALL_ID
WHERE BB.TEAM_BATTING = 2
AND BB.OVER_ID BETWEEN 16 AND 20;

-- KPI-4 Dot Ball Percentage (Bowling Pressure)

SELECT 
    P.PLAYER_NAME,
    ROUND(
        SUM(CASE WHEN BB.RUNS_SCORED = 0 THEN 1 ELSE 0 END) * 100.0 /
        COUNT(*),2
    ) AS DOT_BALL_PCT
FROM BALL_BY_BALL BB
JOIN PLAYER P ON BB.BOWLER = P.PLAYER_ID
WHERE BB.TEAM_BOWLING = 2
GROUP BY BB.BOWLER, P.PLAYER_NAME
HAVING COUNT(*) > 50
ORDER BY DOT_BALL_PCT DESC;

-- KPI-5 Average Runs per Match 

SELECT 
    P.PLAYER_NAME,
    ROUND(SUM(BB.RUNS_SCORED) / COUNT(DISTINCT BB.MATCH_ID),2) AS AVG_RUNS
FROM BALL_BY_BALL BB
JOIN PLAYER P ON BB.STRIKER = P.PLAYER_ID
WHERE BB.TEAM_BATTING = 2
GROUP BY BB.STRIKER, P.PLAYER_NAME
ORDER BY AVG_RUNS DESC;

-- KPI-6 Wickets per Match 

SELECT 
    P.PLAYER_NAME,
    ROUND(COUNT(*) / COUNT(DISTINCT BB.MATCH_ID),2) AS WICKETS_PER_MATCH
FROM WICKET_TAKEN WT
JOIN BALL_BY_BALL BB 
    ON BB.MATCH_ID = WT.MATCH_ID
    AND BB.INNINGS_NO = WT.INNINGS_NO
    AND BB.OVER_ID = WT.OVER_ID
    AND BB.BALL_ID = WT.BALL_ID
JOIN PLAYER P ON BB.BOWLER = P.PLAYER_ID
WHERE BB.TEAM_BOWLING = 2
GROUP BY BB.BOWLER, P.PLAYER_NAME
ORDER BY WICKETS_PER_MATCH DESC;

-- 13.Using SQL, write a query to find out the average wickets taken by each bowler in each venue. Also, rank the gender according to the average value.

WITH bowler_venue AS (
    SELECT 
        V.VENUE_NAME,
        BB.BOWLER,
        P.PLAYER_NAME,
        COUNT(*) AS TOTAL_WICKETS,
        COUNT(DISTINCT BB.MATCH_ID) AS MATCHES_PLAYED,
        ROUND(COUNT(*) * 1.0 / COUNT(DISTINCT BB.MATCH_ID), 2) AS AVG_WICKETS
    FROM WICKET_TAKEN WT
    JOIN OUT_TYPE OT 
        ON WT.KIND_OUT = OT.OUT_ID
        AND OT.OUT_NAME IN ('caught','bowled','lbw','stumped','caught and bowled','hit wicket')
    JOIN BALL_BY_BALL BB 
        ON BB.MATCH_ID = WT.MATCH_ID 
        AND BB.INNINGS_NO = WT.INNINGS_NO
        AND BB.OVER_ID = WT.OVER_ID 
        AND BB.BALL_ID = WT.BALL_ID
    JOIN MATCHES M ON BB.MATCH_ID = M.MATCH_ID
    JOIN VENUE V ON M.VENUE_ID = V.VENUE_ID
    JOIN PLAYER P ON BB.BOWLER = P.PLAYER_ID
    GROUP BY V.VENUE_NAME, BB.BOWLER, P.PLAYER_NAME
    HAVING COUNT(DISTINCT BB.MATCH_ID) >= 5
)
SELECT 
    VENUE_NAME,
    PLAYER_NAME,
    TOTAL_WICKETS,
    MATCHES_PLAYED,
    AVG_WICKETS,
    DENSE_RANK() OVER(PARTITION BY VENUE_NAME ORDER BY AVG_WICKETS DESC) AS VENUE_RANK
FROM bowler_venue
ORDER BY VENUE_NAME, VENUE_RANK;

-- 14.Which of the given players have consistently performed well in past seasons? (will you use any visualization to solve the problem)

-- Batting Consistency 

WITH season_bat AS (
    SELECT 
        BB.STRIKER AS PLAYER_ID,
        P.PLAYER_NAME,
        S.SEASON_YEAR,
        SUM(BB.RUNS_SCORED) AS SEASON_RUNS
    FROM BALL_BY_BALL BB
    JOIN MATCHES M ON BB.MATCH_ID = M.MATCH_ID
    JOIN SEASON S ON M.SEASON_ID = S.SEASON_ID
    JOIN PLAYER P ON BB.STRIKER = P.PLAYER_ID
    LEFT JOIN EXTRA_RUNS ER 
        ON ER.MATCH_ID = BB.MATCH_ID
        AND ER.INNINGS_NO = BB.INNINGS_NO
        AND ER.OVER_ID = BB.OVER_ID
        AND ER.BALL_ID = BB.BALL_ID
    WHERE ER.MATCH_ID IS NULL
    GROUP BY BB.STRIKER, P.PLAYER_NAME, S.SEASON_YEAR
)
SELECT 
    PLAYER_NAME,
    COUNT(SEASON_YEAR) AS SEASONS_ACTIVE,
    ROUND(AVG(SEASON_RUNS), 2) AS AVG_RUNS_PER_SEASON,
    MIN(SEASON_RUNS) AS WORST_SEASON,
    MAX(SEASON_RUNS) AS BEST_SEASON
FROM season_bat
GROUP BY PLAYER_ID, PLAYER_NAME
HAVING COUNT(SEASON_YEAR) >= 3 
AND AVG(SEASON_RUNS) > 100
ORDER BY AVG_RUNS_PER_SEASON DESC;

-- Bowling Consistency 

WITH season_bowl AS (
    SELECT 
        BB.BOWLER AS PLAYER_ID,
        P.PLAYER_NAME,
        S.SEASON_YEAR,
        COUNT(*) AS SEASON_WICKETS
    FROM WICKET_TAKEN WT
    JOIN OUT_TYPE OT 
        ON WT.KIND_OUT = OT.OUT_ID
        AND OT.OUT_NAME IN ('caught','bowled','lbw','stumped','caught and bowled','hit wicket')
    JOIN BALL_BY_BALL BB 
        ON BB.MATCH_ID = WT.MATCH_ID
        AND BB.INNINGS_NO = WT.INNINGS_NO
        AND BB.OVER_ID = WT.OVER_ID
        AND BB.BALL_ID = WT.BALL_ID
    JOIN MATCHES M ON WT.MATCH_ID = M.MATCH_ID
    JOIN SEASON S ON M.SEASON_ID = S.SEASON_ID
    JOIN PLAYER P ON BB.BOWLER = P.PLAYER_ID
    GROUP BY BB.BOWLER, P.PLAYER_NAME, S.SEASON_YEAR
)
SELECT 
    PLAYER_NAME,
    COUNT(SEASON_YEAR) AS SEASONS_ACTIVE,
    ROUND(AVG(SEASON_WICKETS), 2) AS AVG_WICKETS_PER_SEASON
FROM season_bowl
GROUP BY PLAYER_ID, PLAYER_NAME
HAVING COUNT(SEASON_YEAR) >= 3 
AND AVG(SEASON_WICKETS) >= 8
ORDER BY AVG_WICKETS_PER_SEASON DESC;

-- 15.Are there players whose performance is more suited to specific venues or conditions? (how would you present this using charts?) 

-- Batsman Venue Performance 

WITH bat_venue AS (
    SELECT 
        BB.STRIKER AS PLAYER_ID,
        P.PLAYER_NAME,
        V.VENUE_NAME,
        COUNT(DISTINCT BB.MATCH_ID) AS MATCHES,
        SUM(BB.RUNS_SCORED) AS TOTAL_RUNS,
        ROUND(SUM(BB.RUNS_SCORED) * 100.0 / COUNT(*), 2) AS STRIKE_RATE
    FROM BALL_BY_BALL BB
    JOIN MATCHES M ON BB.MATCH_ID = M.MATCH_ID
    JOIN VENUE V ON M.VENUE_ID = V.VENUE_ID
    JOIN PLAYER P ON BB.STRIKER = P.PLAYER_ID
    LEFT JOIN EXTRA_RUNS ER 
        ON ER.MATCH_ID = BB.MATCH_ID
        AND ER.INNINGS_NO = BB.INNINGS_NO
        AND ER.OVER_ID = BB.OVER_ID
        AND ER.BALL_ID = BB.BALL_ID
    WHERE ER.MATCH_ID IS NULL
    GROUP BY BB.STRIKER, P.PLAYER_NAME, V.VENUE_NAME
    HAVING COUNT(*) > 100 AND SUM(BB.RUNS_SCORED) > 0
)
SELECT *
FROM bat_venue
ORDER BY TOTAL_RUNS DESC, STRIKE_RATE DESC;

-- Bowler Venue Performance 

WITH bowl_venue AS (
    SELECT 
        BB.BOWLER AS PLAYER_ID,
        P.PLAYER_NAME,
        V.VENUE_NAME,
        COUNT(*) AS WICKETS_TAKEN,
        COUNT(DISTINCT BB.MATCH_ID) AS MATCHES_PLAYED,
        COUNT(BB.BALL_ID) AS BALLS_BOWLED
    FROM WICKET_TAKEN WT
    JOIN BALL_BY_BALL BB 
        ON BB.MATCH_ID = WT.MATCH_ID
        AND BB.INNINGS_NO = WT.INNINGS_NO
        AND BB.OVER_ID = WT.OVER_ID
        AND BB.BALL_ID = WT.BALL_ID
    JOIN MATCHES M ON WT.MATCH_ID = M.MATCH_ID
    JOIN VENUE V ON M.VENUE_ID = V.VENUE_ID
    JOIN PLAYER P ON BB.BOWLER = P.PLAYER_ID
    GROUP BY BB.BOWLER, P.PLAYER_NAME, V.VENUE_NAME
    HAVING COUNT(BB.BALL_ID) > 30
)
SELECT *
FROM bowl_venue
ORDER BY WICKETS_TAKEN DESC;

-- ===================== SUBJECTIVE QUESTIONS =====================

-- 1. How does the toss decision affect the result of the match? 
-- (which visualizations could be used to present your answer better) And is the impact limited to only specific venues?

WITH TOSS_STATS AS (
    SELECT 
        V.VENUE_NAME,
        TD.TOSS_NAME AS TOSS_DECISION,
        COUNT(*) AS TOTAL_MATCHES,
        SUM(CASE 
                WHEN M.MATCH_WINNER = M.TOSS_WINNER THEN 1 
                ELSE 0 
            END) AS MATCHES_WON_AFTER_TOSS,
        ROUND(
            SUM(CASE 
                    WHEN M.MATCH_WINNER = M.TOSS_WINNER THEN 1 
                    ELSE 0 
                END) * 100.0 / COUNT(*), 
        2) AS WIN_PERCENTAGE
    FROM MATCHES M
    JOIN TOSS_DECISION TD ON M.TOSS_DECIDE = TD.TOSS_ID
    JOIN VENUE V ON M.VENUE_ID = V.VENUE_ID
    GROUP BY V.VENUE_NAME, TD.TOSS_NAME
)

SELECT 
    ROW_NUMBER() OVER (ORDER BY WIN_PERCENTAGE DESC, TOTAL_MATCHES DESC) AS RANK_NO,
    VENUE_NAME,
    TOSS_DECISION,
    TOTAL_MATCHES,
    MATCHES_WON_AFTER_TOSS,
    WIN_PERCENTAGE
FROM TOSS_STATS
WHERE TOTAL_MATCHES >= 10
ORDER BY WIN_PERCENTAGE DESC, TOTAL_MATCHES DESC;

-- 2. Suggest some of the players who would be best fit for the team.

-- Top Batsmen
SELECT 
    P.PLAYER_NAME,
    SUM(BB.RUNS_SCORED) AS TOTAL_RUNS,
    COUNT(*) AS BALLS_FACED,
    ROUND(SUM(BB.RUNS_SCORED) * 100.0 / COUNT(*), 2) AS STRIKE_RATE,
    ROUND(SUM(BB.RUNS_SCORED) / COUNT(DISTINCT BB.MATCH_ID), 2) AS AVG_RUNS_PER_MATCH
FROM PLAYER P
JOIN BALL_BY_BALL BB ON P.PLAYER_ID = BB.STRIKER
JOIN MATCHES M ON BB.MATCH_ID = M.MATCH_ID
WHERE M.SEASON_ID >= 4
GROUP BY P.PLAYER_ID, P.PLAYER_NAME
HAVING SUM(BB.RUNS_SCORED) > 300 
AND (SUM(BB.RUNS_SCORED) * 100.0 / COUNT(*)) > 120
ORDER BY TOTAL_RUNS DESC, STRIKE_RATE DESC
LIMIT 10;

-- TopBowler

SELECT 
    P.PLAYER_NAME,
    COUNT(W.PLAYER_OUT) AS WICKETS_TAKEN,
    COUNT(*) AS BALLS_BOWLED,
    ROUND(COUNT(*) / NULLIF(COUNT(W.PLAYER_OUT),0), 2) AS BOWLING_STRIKE_RATE,
    ROUND(SUM(BB.RUNS_SCORED) * 6.0 / COUNT(*), 2) AS ECONOMY_RATE
FROM PLAYER P
JOIN BALL_BY_BALL BB ON P.PLAYER_ID = BB.BOWLER
JOIN MATCHES M ON BB.MATCH_ID = M.MATCH_ID
LEFT JOIN WICKET_TAKEN W 
    ON BB.MATCH_ID = W.MATCH_ID 
    AND BB.INNINGS_NO = W.INNINGS_NO
    AND BB.OVER_ID = W.OVER_ID 
    AND BB.BALL_ID = W.BALL_ID
WHERE M.SEASON_ID >= 4
GROUP BY P.PLAYER_ID, P.PLAYER_NAME
HAVING COUNT(W.PLAYER_OUT) >= 10
ORDER BY WICKETS_TAKEN DESC, ECONOMY_RATE ASC
LIMIT 10;

-- 3.What are some of the parameters that should be focused on while selecting the players?

WITH Batting AS (
    SELECT 
        striker AS player_id,
        SUM(COALESCE(runs_scored,0)) AS total_runs,
        COUNT(DISTINCT match_id) AS matches,
        COUNT(ball_id) AS balls_faced,
        ROUND(SUM(COALESCE(runs_scored,0)) 
              / NULLIF(COUNT(DISTINCT match_id),0),2) AS avg_runs,
        ROUND(SUM(COALESCE(runs_scored,0)) * 100.0 
              / NULLIF(COUNT(ball_id),0),2) AS strike_rate
    FROM ball_by_ball
    GROUP BY striker
),

Bowling AS (
    SELECT 
        bb.bowler AS player_id,
        COUNT(*) AS wickets,
        COUNT(bb.ball_id) AS balls_bowled,
        ROUND(COUNT(bb.ball_id) 
              / NULLIF(COUNT(*),0),2) AS bowling_strike_rate
    FROM wicket_taken wt
    JOIN ball_by_ball bb
        ON wt.match_id = bb.match_id
        AND wt.innings_no = bb.innings_no
        AND wt.over_id = bb.over_id
        AND wt.ball_id = bb.ball_id
    GROUP BY bb.bowler
)

SELECT 
    p.player_name,
    COALESCE(b.total_runs,0) AS Total_runs,
    COALESCE(b.avg_runs,0) AS Average_runs,
    COALESCE(b.strike_rate,0) AS Strike_rate,
    COALESCE(bw.wickets,0) AS Total_Wickets,
    COALESCE(bw.bowling_strike_rate,0) AS Bowling_Strike_Rate
FROM player p
LEFT JOIN Batting b ON p.player_id = b.player_id
LEFT JOIN Bowling bw ON p.player_id = bw.player_id
WHERE 
    COALESCE(b.matches,0) >= 5 
    AND COALESCE(b.total_runs,0) > 200
    AND COALESCE(bw.wickets,0) >= 5
ORDER BY 
    b.total_runs DESC,bw.wickets DESC,b.strike_rate DESC
LIMIT 10;

-- 4.Which players offer versatility in their skills and can contribute 
-- effectively with both bat and ball? (can you visualize the data for the same)


WITH Batting AS (
    SELECT 
        striker AS player_id,
        SUM(COALESCE(runs_scored,0)) AS total_runs,
        COUNT(DISTINCT match_id) AS matches_played,
        ROUND(SUM(COALESCE(runs_scored,0)) 
              / NULLIF(COUNT(DISTINCT match_id),0),2) AS avg_runs_per_match
    FROM ball_by_ball
    GROUP BY striker
),

Bowling AS (
    SELECT 
        bb.bowler AS player_id,
        COUNT(*) AS total_wickets,
        COUNT(DISTINCT bb.match_id) AS matches_played,
        ROUND(COUNT(*) * 1.0 
              / NULLIF(COUNT(DISTINCT bb.match_id),0),2) AS avg_wickets_per_match
    FROM wicket_taken wt
    JOIN ball_by_ball bb
        ON wt.match_id = bb.match_id
        AND wt.innings_no = bb.innings_no
        AND wt.over_id = bb.over_id
        AND wt.ball_id = bb.ball_id
    GROUP BY bb.bowler
)

SELECT 
    p.player_name,
    COALESCE(b.total_runs,0) AS total_runs,
    COALESCE(b.avg_runs_per_match,0) AS avg_runs_per_match,
    COALESCE(bw.total_wickets,0) AS total_wickets,
    COALESCE(bw.avg_wickets_per_match,0) AS avg_wickets_per_match
FROM player p
LEFT JOIN Batting b ON p.player_id = b.player_id
LEFT JOIN Bowling bw ON p.player_id = bw.player_id
WHERE 
    COALESCE(b.total_runs,0) >= 500
    AND COALESCE(bw.total_wickets,0) >= 20

ORDER BY 
    total_runs DESC,
    total_wickets DESC;

-- 5.Are there players whose presence positively influences the morale and performance of the team? (justify your answer using visualization)

WITH player_impact AS (
    SELECT 
        pm.player_id,
        p.player_name,
        m.match_id,
        CASE 
            WHEN m.match_winner = pm.team_id THEN 1 
            ELSE 0 
        END AS win_flag
    FROM player_match pm
    JOIN matches m ON pm.match_id = m.match_id
    JOIN player p ON p.player_id = pm.player_id
)

SELECT 
    player_name,
    COUNT(*) AS matches_played,
    SUM(win_flag) AS matches_won,
    ROUND(SUM(win_flag) * 100.0 / COUNT(*), 2) AS win_percentage
FROM player_impact
GROUP BY player_id, player_name
HAVING COUNT(*) >= 20
ORDER BY win_percentage DESC;

-- 8.Analyze the impact of home-ground advantage on team performance and identify strategies to maximize this advantage for RCB.

WITH chinnaswamy AS (
    SELECT venue_id, venue_name
    FROM venue
    WHERE venue_name LIKE '%Chinnaswamy%'
),

team_matches AS (
    SELECT 
        m.match_id,
        m.team_1 AS team_id,
        m.match_winner,
        m.venue_id
    FROM matches m
    WHERE m.venue_id = (SELECT venue_id FROM chinnaswamy)
    UNION ALL
    SELECT 
        m.match_id,
        m.team_2 AS team_id,
        m.match_winner,
        m.venue_id
    FROM matches m
    WHERE m.venue_id = (SELECT venue_id FROM chinnaswamy)
)
SELECT 
    v.venue_name,
    t.team_name,
    COUNT(*) AS matches_played,
    SUM(CASE WHEN tm.match_winner = tm.team_id THEN 1 ELSE 0 END) AS wins,
    ROUND(
        SUM(CASE WHEN tm.match_winner = tm.team_id THEN 1 ELSE 0 END) * 100.0 
        / COUNT(*), 2
    ) AS win_percentage
FROM team_matches tm
JOIN team t ON tm.team_id = t.team_id
JOIN venue v ON tm.venue_id = v.venue_id
GROUP BY v.venue_name, t.team_name
ORDER BY win_percentage DESC;

-- 9. Come up with a visual and analytical analysis of the RCB's past season's performance and potential reasons for them not winning a trophy

-- 1. Season-wise Performance

WITH rcb AS (
    SELECT team_id 
    FROM team 
    WHERE team_name = 'Royal Challengers Bangalore'
),
rcb_matches AS (
    SELECT 
        m.match_id,
        s.season_year,
        CASE 
            WHEN m.match_winner = (SELECT team_id FROM rcb) THEN 1 
            ELSE 0 
        END AS win_flag
    FROM matches m
    JOIN season s ON m.season_id = s.season_id
    WHERE m.team_1 = (SELECT team_id FROM rcb)
       OR m.team_2 = (SELECT team_id FROM rcb)
)
SELECT 
    season_year,
    COUNT(*) AS matches_played,
    SUM(win_flag) AS wins,
    COUNT(*) - SUM(win_flag) AS losses,
    ROUND(SUM(win_flag)*100.0/COUNT(*),2) AS win_percentage
FROM rcb_matches
GROUP BY season_year
ORDER BY season_year;

-- 2. Venue-wise Performance

WITH rcb AS (
    SELECT team_id 
    FROM team 
    WHERE team_name = 'Royal Challengers Bangalore'
),
rcb_matches AS (
    SELECT 
        m.match_id,
        v.venue_name,
        CASE 
            WHEN m.match_winner = (SELECT team_id FROM rcb) THEN 1 
            ELSE 0 
        END AS win_flag
    FROM matches m
    JOIN venue v ON m.venue_id = v.venue_id
    WHERE m.team_1 = (SELECT team_id FROM rcb)
       OR m.team_2 = (SELECT team_id FROM rcb)
)
SELECT 
    venue_name,
    COUNT(*) AS matches_played,
    SUM(win_flag) AS wins,
    ROUND(SUM(win_flag)*100.0/COUNT(*),2) AS win_percentage
FROM rcb_matches
GROUP BY venue_name
ORDER BY win_percentage DESC;

-- Home vs Away performance 

WITH rcb AS (
    SELECT team_id 
    FROM team 
    WHERE team_name = 'Royal Challengers Bangalore'
),
home_venue AS (
    SELECT venue_id 
    FROM venue 
    WHERE venue_name LIKE '%Chinnaswamy%'
),
rcb_matches AS (
    SELECT 
        m.match_id,
        CASE 
            WHEN m.venue_id = (SELECT venue_id FROM home_venue) 
                THEN 'Home'
            ELSE 'Away'
        END AS match_type,
        CASE 
            WHEN m.match_winner = (SELECT team_id FROM rcb) THEN 1 
            ELSE 0 
        END AS win_flag
    FROM matches m
    WHERE m.team_1 = (SELECT team_id FROM rcb)
       OR m.team_2 = (SELECT team_id FROM rcb)
)
SELECT 
    match_type,
    COUNT(*) AS matches_played,
    SUM(win_flag) AS wins,
    ROUND(SUM(win_flag)*100.0/COUNT(*),2) AS win_percentage
FROM rcb_matches
GROUP BY match_type;

-- Chasing vs Defending

WITH rcb AS (
    SELECT team_id 
    FROM team 
    WHERE team_name = 'Royal Challengers Bangalore'
),
rcb_matches AS (
    SELECT 
        m.match_id,
        CASE 
            WHEN m.toss_winner = (SELECT team_id FROM rcb) 
                 AND m.toss_decide = 2 THEN 'Chasing'
            WHEN m.toss_winner = (SELECT team_id FROM rcb) 
                 AND m.toss_decide = 1 THEN 'Defending'
            ELSE 'Other'
        END AS strategy,
        CASE 
            WHEN m.match_winner = (SELECT team_id FROM rcb) THEN 1 
            ELSE 0 
        END AS win_flag
    FROM matches m
    WHERE m.team_1 = (SELECT team_id FROM rcb)
       OR m.team_2 = (SELECT team_id FROM rcb)
)
SELECT 
    strategy,
    COUNT(*) AS matches_played,
    SUM(win_flag) AS wins,
    ROUND(SUM(win_flag)*100.0/COUNT(*),2) AS win_percentage
FROM rcb_matches
WHERE strategy != 'Other'
GROUP BY strategy;

-- Key Player Performance

WITH batting AS (
    SELECT 
        bb.striker AS player_id,
        m.season_id,
        SUM(bb.runs_scored) AS total_runs
    FROM ball_by_ball bb
    JOIN matches m ON bb.match_id = m.match_id
    GROUP BY bb.striker, m.season_id
),
bowling AS (
    SELECT 
        bb.bowler AS player_id,
        m.season_id,
        COUNT(*) AS total_wickets
    FROM wicket_taken wt
    JOIN ball_by_ball bb 
        ON wt.match_id = bb.match_id 
        AND wt.innings_no = bb.innings_no
        AND wt.over_id = bb.over_id 
        AND wt.ball_id = bb.ball_id
    JOIN matches m ON wt.match_id = m.match_id
    GROUP BY bb.bowler, m.season_id
)
SELECT 
    p.player_name,
    s.season_year,
    COALESCE(b.total_runs,0) AS total_runs,
    COALESCE(w.total_wickets,0) AS total_wickets
FROM player p
LEFT JOIN batting b ON p.player_id = b.player_id
LEFT JOIN bowling w 
    ON p.player_id = w.player_id 
    AND b.season_id = w.season_id
JOIN season s ON s.season_id = COALESCE(b.season_id, w.season_id)
ORDER BY total_runs DESC, total_wickets DESC;

-- 11.In the "Match" table, some entries in the "Opponent_Team" column are 
-- incorrectly spelled as "Delhi_Capitals" instead of "Delhi_Daredevils". Write an SQL query to replace all occurrences of "Delhi_Capitals" with "Delhi_Daredevils".

SET SQL_SAFE_UPDATES = 0;

UPDATE `team`
SET team_name = 'Delhi Daredevils'
WHERE team_name = 'Delhi Capitals';

SET SQL_SAFE_UPDATES = 1;

