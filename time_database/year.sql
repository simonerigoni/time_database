create table [time].[year]
(
    [key] INT identity (1, 1) not null
    , [id] NVARCHAR(32) not null
    , [name] NVARCHAR(128) null
    , [modified_timestamp] DATETIME null
    constraint [DF_year_modified_timestamp] default getutcdate()
    , constraint [PK_year_key] primary key ([key])
    , constraint [AK_year_id] unique ([id])
)
