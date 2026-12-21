create procedure [dbo].[print]
    @message NVARCHAR(max)
as
print cast(@message as NTEXT)
