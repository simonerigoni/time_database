create table [time].[month]
(
    [key] INT identity (1, 1) not null
    , [id] NVARCHAR(32) not null
    , [name] NVARCHAR(128) null
    , [quarter] INT not null
    , [modified_timestamp] DATETIME null
    constraint [DF_month_modified_timestamp] default getutcdate()
    , constraint [PK_month_key] primary key ([key])
    , constraint [AK_month_id] unique ([id])
    , constraint [FK_month_quarter] foreign key ([quarter]) references [time].[quarter] (
        [key]
    ) on delete cascade
)
