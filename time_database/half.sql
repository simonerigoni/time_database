create table [time].[half]
(
    [key] INT identity (1, 1) not null
    , [id] NVARCHAR(32) not null
    , [name] NVARCHAR(128) null
    , [year] INT not null
    , [modified_timestamp] DATETIME null
    constraint [DF_half_modified_timestamp] default getutcdate()
    , constraint [PK_half_key] primary key ([key])
    , constraint [AK_half_id] unique ([id])
    , constraint [FK_half_year] foreign key ([year]) references [time].[year] (
        [key]
    ) on delete cascade
)
