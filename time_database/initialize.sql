create procedure [time].[initialize]
    @start_date DATE = N'20000101'
    , @number_of_years INT = 1
    , @country_holiday NVARCHAR(3) = N'ITA'
    , @debug BIT = 0
as
/* based on mssqltips.com/sqlservertip/4054/
 * creating-a-date-dimension-or-calendar-table-in-sql-server/
 */

-- prevent set or regional settings from interfering with interpretation of dates / literals

set nocount on
set datefirst 7
set dateformat mdy
set language US_ENGLISH

if @start_date = N'20000101'
    set @start_date = cast(year(getutcdate()) as NVARCHAR) + N'0101'

declare
    @state INT = 16
    , @severity INT = 1
    , @message NVARCHAR(max)
    , @sql NVARCHAR(max)
    , @cut_off_date DATE = dateadd(year, @number_of_years, @start_date)

if @country_holiday not in (N'ITA', N'USA')
    begin
        set @message = N'Error: ' + @country_holiday + N'not implemented'
        raiserror (@message, @state, @severity)
    end

-- this is just a holding table for intermediate calculations

drop table if exists [dbo].[#dimension]

create table [dbo].[#dimension]
(
    [date] DATE primary key
    , [day] as datepart(day, [date])
    , [month] as datepart(month, [date])
    , [first_of_month] as convert(DATE, dateadd(month, datediff(month, 0, [date]), 0))
    , [month_name] as datename(month, [date])
    , [week] as datepart(week, [date])
    , [ISO_week] as datepart(iso_week, [date])
    , [day_of_week] as datepart(weekday, [date])
    , [quarter] as datepart(quarter, [date])
    , [year] as datepart(year, [date])
    , [first_of_year] as convert(DATE, dateadd(year, datediff(year, 0, [date]), 0))
    , [style_112] as convert(CHAR(8), [date], 112)
    , [style_101] as convert(CHAR(10), [date], 101)
)

insert [dbo].[#dimension] ([date])
select D
from
    (
        select D = dateadd(day, RN - 1, @start_date)
        from
            (
                select top (datediff(day, @start_date, @cut_off_date))
                    RN = row_number() over (order by S1.[object_id])
                from [sys].[all_objects] as S1
                cross join [sys].[all_objects] as S2
                -- on my system this would support > 5 million days
                order by S1.[object_id]
            ) as X
    ) as Y

--SELECT * FROM [dbo].[#dimension]

drop table if exists [dbo].[date_dimension]

create table [dbo].[date_dimension]
(
    [date] DATE not null
    , [day] TINYINT not null
    , [day_suffix] CHAR(2) not null
    , [weekday] TINYINT not null
    , [weekday_name] VARCHAR(10) not null
    , [is_weekend] BIT not null
    , [is_holiday] BIT not null
    , [holiday_text] VARCHAR(64) sparse
    , [DOW_in_month] TINYINT not null
    , [day_of_year] SMALLINT not null
    , [week_of_month] TINYINT not null
    , [week_of_year] TINYINT not null
    , [ISO_week_of_year] TINYINT not null
    , [month] TINYINT not null
    , [month_name] VARCHAR(10) not null
    , [quarter] TINYINT not null
    , [quarter_name] VARCHAR(6) not null
    , [year] INT not null
    , [MMYYYY] CHAR(6) not null
    , [month_year] CHAR(7) not null
    , [first_day_of_month] DATE not null
    , [last_day_of_month] DATE not null
    , [first_day_of_quarter] DATE not null
    , [last_day_of_quarter] DATE not null
    , [first_day_of_year] DATE not null
    , [last_day_of_year] DATE not null
    , [first_day_of_next_month] DATE not null
    , [first_day_of_next_year] DATE not null
)

insert [dbo].[date_dimension] with (tablockx)
select
    [date]
    , [day] = convert(TINYINT, [day])
    , [day_suffix] = convert(CHAR(2), case
        when [day] / 10 = 1 then N'th'
        else
            case right([day], 1)
                when N'1' then N'st'
                when N'2' then N'nd'
                when N'3' then N'rd'
                else N'th'
            end
    end)
    , [weekday] = convert(TINYINT, [day_of_week])
    , [weekday_name] = convert(VARCHAR(10), datename(weekday, [date]))
    , [is_weekend] = convert(BIT, case when [day_of_Week] in (1, 7) then 1 else 0 end)
    , [is_holiday] = convert(BIT, 0)
    , [holiday_text] = convert(VARCHAR(64), null)
    , [DOW_in_month] = convert(
        TINYINT, row_number() over (partition by [first_of_month], [day_of_week] order by [date])
    )
    , [day_of_year] = convert(SMALLINT, datepart(dayofyear, [date]))
    , [week_of_month] = convert(
        TINYINT, dense_rank() over (partition by [year], [month] order by [week])
    )
    , [week_of_year] = convert(TINYINT, [Week])
    , [ISO_week_of_year] = convert(TINYINT, [ISO_week])
    , [month] = convert(TINYINT, [Month])
    , [month_name] = convert(VARCHAR(10), [month_name])
    , [quarter] = convert(TINYINT, [Quarter])
    , [quarter_name] = convert(VARCHAR(6), case [quarter]
        when 1 then N'First'
        when 2 then N'Second'
        when 3 then N'Third'
        when 4 then N'Fourth'
    end)
    , [year]
    , [MMYYYY] = convert(CHAR(6), left([style_101], 2) + left([style_112], 4))
    , [month_year] = convert(CHAR(7), left([month_name], 3) + left([style_112], 4))
    , [first_day_of_month] = [first_of_month]
    , [last_day_of_month] = max([date]) over (partition by [year], [month])
    , [first_day_of_quarter] = min([date]) over (partition by [year], [quarter])
    , [last_day_of_quarter] = max([date]) over (partition by [year], [quarter])
    , [first_day_of_Year] = [first_of_year]
    , [last_day_of_year] = max([date]) over (partition by [year])
    , [first_day_of_next_month] = dateadd(month, 1, [first_of_month])
    , [first_day_of_next_year] = dateadd(year, 1, [first_of_year])
from [dbo].[#dimension]
option (maxdop 1)

--SELECT * FROM [dbo].[date_dimension]

--UPDATE [dbo].[date_dimension] with country holiday
set @sql = N'
;WITH X AS 
(
	SELECT [date]
		, [is_holiday]
		, [holiday_text]
		, [first_day_of_year]
		, [DOW_in_month]
		, [month_name]
		, [weekday_name]
		, [day]
		, [last_DOW_in_month] = ROW_NUMBER() OVER 
		(
			PARTITION BY [first_day_of_month], [weekday] 
			ORDER BY [date] DESC
		)
	FROM [dbo].[date_dimension]
)
'

if @country_holiday = N'ITA'
    begin
        set @sql = @sql + N'
UPDATE X SET [is_holiday] = 1
	, [holiday_text] = CASE
		WHEN ([date] = [first_day_of_year]) THEN N''New Year Day'' -- January 1st
		WHEN ([month_name] = N''January'' AND [day] = 6) THEN N''Epiphany'' -- January 6th
		WHEN ([month_name] = N''April'' AND [day] = 25) THEN N''Liberation Day'' -- April 5th
		WHEN ([month_name] = N''May'' AND [day] = 1) THEN N''Labour Day'' -- May 1st
		WHEN ([month_name] = N''June'' AND [day] = 2) THEN N''Republic Day'' -- June 2nd
		WHEN ([month_name] = N''August'' AND [day] = 15) THEN N''Assumption of the Virgin Mary Day'' -- August 15th
		WHEN ([month_name] = N''November'' AND [day] = 1) THEN N''All Saints Day'' -- November 1st
		WHEN ([month_name] = N''December'' AND [day] = 8) THEN N''Immaculate Conception Day'' -- December 8th
		WHEN ([month_name] = N''December'' AND [day] = 25) THEN N''Christmas Day'' -- December 25th
		WHEN ([month_name] = N''December'' AND [day] = 26) THEN N''Saint Stephen Day'' -- December 26th
	END
WHERE ([date] = [first_day_of_year])
	OR ([month_name] = N''January'' AND [day] = 6)
	OR ([month_name] = N''April'' AND [day] = 25)
	OR ([month_name] = N''May'' AND [day] = 1)
	OR ([month_name] = N''June'' AND [day] = 2)
	OR ([month_name] = N''August'' AND [day] = 15)
	OR ([month_name] = N''November'' AND [day] = 1)
	OR ([month_name] = N''December'' AND [day] = 8)
	OR ([month_name] = N''December'' AND [day] = 25)
	OR ([month_name] = N''December'' AND [day] = 26)
'
    end
else --IF @country_holiday = N'USA'
    begin
        set @sql = @sql + N'
UPDATE X SET [is_holiday] = 1
	, [holiday_text] = CASE
		WHEN ([date] = [first_day_of_year]) THEN N''New Year Day'' -- January 1st
		WHEN ([DOW_in_month] = 3 AND [month_name] = N''January'' AND [weekday_name] = N''Monday'') THEN N''Martin Luther King Day'' -- 3rd Monday in January
		WHEN ([DOW_in_month] = 3 AND [month_name] = N''February'' AND [weekday_name] = N''Monday'') THEN N''President Day'' -- 3rd Monday in February
		WHEN ([last_DOW_in_month] = 1 AND [month_name] = N''May'' AND [weekday_name] = N''Monday'') THEN N''Memorial Day'' -- last Monday in May
		WHEN ([month_name] = N''July'' AND [day] = 4) THEN N''Independence Day'' -- July 4th
		WHEN ([DOW_in_month] = 1 AND [month_name] = N''September'' AND [weekday_name] = N''Monday'') THEN N''Labour Day'' -- first Monday in September
		WHEN ([DOW_in_month] = 2 AND [month_name] = N''October'' AND [weekday_name] = N''Monday'') THEN N''Columbus Day'' -- second Monday in October
		WHEN ([month_name] = N''November'' AND [day] = 11) THEN N''Veterans Day'' -- November 11th
		WHEN ([DOW_in_month] = 4 AND [month_name] = N''November'' AND [weekday_name] = N''Thursday'') THEN N''Thanksgiving Day'' -- fourth Thursday in November
		WHEN ([month_name] = N''December'' AND [day] = 25) THEN N''Christmas Day''
	END
WHERE ([date] = [first_day_of_year])
		OR ([DOW_in_month] = 3 AND [month_name] = N''January'' AND [weekday_name] = N''Monday'')
		OR ([DOW_in_month] = 3 AND [month_name] = N''February'' AND [weekday_name] = N''Monday'')
		OR ([last_DOW_in_month] = 1 AND [month_name] = N''May'' AND [weekday_name] = N''Monday'')
		OR ([month_name] = N''July'' AND [day] = 4)
		OR ([DOW_in_month] = 1 AND [month_name] = N''September'' AND [weekday_name] = N''Monday'')
		OR ([DOW_in_month] = 2 AND [month_name] = N''October'' AND [weekday_name] = N''Monday'')
		OR ([month_name] = N''November'' AND [day] = 11)
		OR ([DOW_in_month] = 4 AND [month_name] = N''November'' AND [weekday_name] = N''Thursday'')
		OR ([month_name] = N''December'' AND [day] = 25)
'
    end

execute SP_EXECUTESQL @sql

--UPDATE [dbo].[date_dimension] with Easter holidays

; with X as (
    select
        D.[date]
        , D.[is_holiday]
        , D.[holiday_text]
        , H.[holiday_name]
    from [dbo].[date_dimension] D
    cross apply [time].[get_easter_holidays](D.[year]) H
    where D.[date] = H.[date]
)

update X set
    [is_holiday] = 1
    , [holiday_text] = [holiday_name]

--UPDATE with USA shopping holiday
--(It is a working day so [IsHoliday] = 0 even if it has [HolidayText] not NULL)

if @country_holiday = N'USA'
    begin
        update D set
            [is_holiday] = 0
            , [holiday_text] = N'Black Friday'
        from [dbo].[date_dimension] D
        inner join
            (
                select
                    [date]
                    , [year]
                    , [day_of_year]
                from [dbo].[date_dimension]
                where [holiday_text] = N'Thanksgiving Day'
            ) as SRC
            on
                D.[year] = SRC.[year]
                and D.[day_of_year] = SRC.[day_of_year] + 1
    end

--SELECT * FROM [dbo].[date_dimension]

set @sql = N'
MERGE [time].[year] AS T
USING 
(
	SELECT CAST(D.[year] AS NVARCHAR(32)) AS [id]
		, CAST(D.[year] AS NVARCHAR(128)) AS [name]	
	FROM  [dbo].[date_dimension] D
	GROUP BY D.[year]
) AS S
ON (T.[id] = S.[id])
WHEN MATCHED THEN  
	UPDATE SET T.[name] = S.[name] 
WHEN NOT MATCHED BY TARGET THEN
	INSERT ([id], [name]) 
	VALUES (S.[id], S.[name])
WHEN NOT MATCHED BY SOURCE THEN
	DELETE
;
MERGE [time].[half] AS T
USING 
(
	SELECT Y.[key] AS [year]
		, CONCAT(D.[year], N''0'', D.[half]) AS [id]
		, CONCAT(N''H'', D.[half], N'' '', D.[year]) AS [name]
	FROM
	(
		SELECT D.[year],
			D.[half]
		FROM
		(
			SELECT D.[year]
				, CASE 
					WHEN D.[quarter] <= 2 THEN 1
					ELSE 2
				END AS [half]
				, D.[quarter]
			FROM [dbo].[date_dimension] D
			GROUP BY D.[year], D.[quarter]
		) D
		GROUP BY D.[year], D.[half]
	)D
	INNER JOIN [time].[year] Y
		ON D.[year] = Y.[id]
) AS S
ON (T.[id] = S.[id])
WHEN MATCHED THEN  
	UPDATE SET T.[name] = S.[name] 
WHEN NOT MATCHED BY TARGET THEN
	INSERT ([id], [name], [year]) 
	VALUES (S.[id], S.[name], S.[year])
WHEN NOT MATCHED BY SOURCE THEN
	DELETE
;
MERGE [time].[quarter] AS T
USING 
(
	SELECT H.[key] AS [half]
		, CONCAT(D.[year], N''0'', D.[quarter]) AS [id]
		, CONCAT(N''Q'', D.[quarter], N'' '', D.[Year]) AS [name]
	FROM
	(
		SELECT D.[year]
			, CONCAT( D.[year], N''0'', D.[half]) AS [half]
			, D.[quarter]
		FROM
		(
			SELECT D.[year]
				, CASE 
					WHEN D.[quarter] <= 2 THEN 1 
					ELSE 2
				END AS [half]
				, D.[quarter]
			FROM [dbo].[date_dimension] D
			GROUP BY D.[year], D.[quarter]
		) D
	)D
	INNER JOIN [time].[half] H
		ON D.[half] = H.[id]
) AS S
ON (T.[id] = S.[id])
WHEN MATCHED THEN  
	UPDATE SET T.[name] = S.[name] 
WHEN NOT MATCHED BY TARGET THEN
	INSERT ([id], [name], [half]) 
	VALUES (S.[id], S.[name], S.[half])
WHEN NOT MATCHED BY SOURCE THEN
	DELETE
;
MERGE [time].[month] AS T
USING 
(
	SELECT Q.[key] AS [quarter]
		, CASE
			WHEN D.[month] <= 9 
				THEN CONCAT(D.[year], N''0'', D.[month])
				ELSE CONCAT(D.[year], D.[month])
		END AS [id]
		, CONCAT(D.[month_name], N'' '', D.[year]) AS [name]
	FROM
	(
		SELECT D.[year]
			, CONCAT( D.[year], N''0'', D.[quarter]) AS [quarter]
			, D.[month]
			, D.[month_name]
		FROM
		(
			SELECT D.[year]
				, D.[quarter]
				, D.[month]
				, D.[month_name]
			FROM [dbo].[date_dimension] D
			GROUP BY D.[year], D.[quarter], D.[month], D.[month_name]
		) D
	)D
	INNER JOIN [time].[quarter] Q
		ON D.[quarter] = Q.[id]
) AS S
ON (T.[id] = S.[id])
WHEN MATCHED THEN  
	UPDATE SET T.[name] = S.[name] 
WHEN NOT MATCHED BY TARGET THEN
	INSERT ([id], [name], [quarter]) 
	VALUES (S.[id], S.[name], S.[quarter])
WHEN NOT MATCHED BY SOURCE THEN
	DELETE
;
MERGE [time].[week] AS T
USING 
(
	SELECT M.[key] AS [month]
		, CASE
			WHEN D.[week_of_year] <= 9 
				THEN CONCAT( D.[month], N''0'', D.[week_of_year])
				ELSE CONCAT( D.[month], D.[week_of_year])
		END AS [id]
		, CONCAT(N''W'',D.[week_of_year], N'' '', D.[year]) AS [name]
	FROM
	(
		SELECT D.[year]
			, D.[month]
			, D.[week_of_year]
		FROM
		(
			SELECT D.[year]
				, CASE
					WHEN D.[month] <= 9 
						THEN CONCAT( D.[year], N''0'', D.[month])
						ELSE CONCAT( D.[year], D.[month])
				END AS [month]
				, D.[week_of_year]
			FROM [dbo].[date_dimension] D
			GROUP BY D.[year], D.[quarter], D.[month], D.[week_of_year]
		) D
	)D
	INNER JOIN [time].[month] M
		ON D.[month] = M.[id]
) AS S
ON (T.[id] = S.[id])
WHEN MATCHED THEN  
	UPDATE SET T.[name] = S.[name] 
WHEN NOT MATCHED BY TARGET THEN
	INSERT ([id], [name], [month]) 
	VALUES (S.[id], S.[name], S.[month])
WHEN NOT MATCHED BY SOURCE THEN
	DELETE
;
MERGE [time].[Day] AS T
USING 
(
	SELECT W.[key] AS [week]
		, CASE
			WHEN D.[day] <= 9 
				THEN CONCAT( D.[month], N''0'', D.[day])
				ELSE CONCAT( D.[month], D.[day])
		END AS [id]
		, CONCAT( D.[day], D.[day_suffix], N'' '', D.[month_name], N'' '', D.[year]) AS [name]
		, [weekday]
		, [is_weekend]
		, [holiday_text] AS [holiday_name]
	FROM
	(
		SELECT D.[year]
			, D.[month]
			, D.[month_name]
			, CASE
				WHEN D.[week_of_year] <= 9 
					THEN CONCAT(D.[month], N''0'', D.[week_of_year])
					ELSE CONCAT(D.[month], D.[week_of_year])
			END AS [week]
			, D.[day]
			, D.[day_suffix]
			, D.[weekday]
			, D.[is_weekend]
			, D.[holiday_text]
		FROM
		(
			SELECT D.[year]
				, CASE
					WHEN D.[month] <= 9 
						THEN CONCAT(D.[year], N''0'', D.[month])
						ELSE CONCAT(D.[year], D.[month])
				END AS [month]
				, D.[month_name]
				, D.[week_of_year]
				, D.[day]
				, D.[day_suffix]
				, D.[weekday]
				, D.[is_weekend]
				, D.[holiday_text]
			FROM [dbo].[date_dimension] D
			GROUP BY D.[year], D.[quarter], D.[month], D.[month_name], D.[week_of_year], D.[day], D.[day_suffix], D.[weekday], D.[is_weekend], D.[holiday_text]
		) D
	)D
	INNER JOIN [time].[week] W
		ON D.[week] = W.[id]
) AS S
ON (T.[id] = S.[id])
WHEN MATCHED THEN  
	UPDATE SET T.[name] = S.[name]
		, T.[weekday] = S.[weekday]
		, T.[is_weekend] = S.[is_weekend]
		, T.[holiday_name] = S.[holiday_name]
WHEN NOT MATCHED BY TARGET THEN
	INSERT ([id], [name], [week], [weekday], [is_weekend], [holiday_name]) 
	VALUES (S.[id], S.[name], S.[week], S.[weekday], S.[is_weekend], S.[holiday_name])
WHEN NOT MATCHED BY SOURCE THEN
	DELETE
;
'

if @debug = 0
    begin
        execute SP_EXECUTESQL @sql
        drop table [dbo].[date_dimension]
        drop table [#dimension]
    end
else
    begin
        execute [dbo].[PRINT] @sql
    end

set nocount off
