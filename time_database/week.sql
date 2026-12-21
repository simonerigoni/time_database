create table [time].[week]
(
    [key] INT identity (1, 1) not null
    , [id] NVARCHAR(32) not null
    , [name] NVARCHAR(128) null
    , [month] INT not null
    , [modified_timestamp] DATETIME null
    constraint [DF_week_modified_timestamp] default getutcdate()
    , constraint [PK_week_key] primary key ([key])
    , constraint [AK_week_id] unique ([id])
    , constraint [FK_week_month] foreign key ([month]) references [time].[month] (
        [key]
    ) on delete cascade
)
