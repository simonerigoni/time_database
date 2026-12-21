create function [time].[get_easter_holidays](
    @year INT
)
returns TABLE
as
return
(
    with x as (
        select
            [date] = convert(
                DATE, rtrim(@year) + '0' + rtrim([month]) + right('0' + rtrim([day]), 2)
            )
        from
            (
                select [month], [day] = days_to_sunday + 28 - (31 * ([month] / 4))
                from
                    (
                        select [month] = 3 + (days_to_sunday + 40) / 44, days_to_sunday
                        from
                            (
                                select
                                    days_to_sunday = paschal
                                    - ((@year + @year / 4 + paschal - 13) % 7)
                                from
                                    (
                                        select paschal = epact - (epact / 28)
                                        from
                                            (
                                                select epact = (24 + 19 * (@year % 19)) % 30
                                            ) as epact
                                    ) as paschal
                            ) as dts
                    ) as m
            ) as d
    )

    select [date], [holiday_name] = N'Easter Sunday' from x
    union all
    select dateadd(day, -2, [date]) as [date], N'Good Friday' as [holiday_name] from x
    union all
    select dateadd(day, 1, [date]) as [date], N'Easter Monday' as [holiday_name] from x
)
