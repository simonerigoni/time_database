create table [time].[day]
(
    [key] INT identity (1, 1) not null
    , [id] NVARCHAR(32) not null
    , [name] NVARCHAR(128) null
    , [week] INT not null
    , [weekday] INT not null
    , [is_weekend] BIT not null default 0
    , [holiday_name] NVARCHAR(128) null
    , [modified_timestamp] DATETIME null constraint [DF_day_modified_timestamp] default getutcdate()
    , constraint [PK_day_key] primary key ([key])
    , constraint [AK_day_id] unique ([id])
    , constraint [FK_day_week] foreign key ([week]) references [time].[week] (
        [key]
    ) on delete cascade
    , constraint [CK_day_week_day] check ([weekday] >= 1 and [weekday] <= 7)
)
