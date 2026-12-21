create table [time].[quarter]
(
    [key] INT identity (1, 1) not null
    , [id] NVARCHAR(32) not null
    , [name] NVARCHAR(128) null
    , [half] INT not null
    , [modified_timestamp] DATETIME null
    constraint [DF_quarter_modified_timestamp] default getutcdate()
    , constraint [PK_quarter_key] primary key ([key])
    , constraint [AK_quarter_id] unique ([id])
    , constraint [FK_quarter_year] foreign key ([half]) references [time].[half] (
        [key]
    ) on delete cascade
)
