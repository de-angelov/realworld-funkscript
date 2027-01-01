export schema PositiveId = Int |> check(isGreaterThan(0))
export schema UserId = PositiveId |> brand("UserId")
export schema ArticleId = PositiveId |> brand("ArticleId")
export schema CommentId = PositiveId |> brand("CommentId")
