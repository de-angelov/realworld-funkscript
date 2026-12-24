import { Schema } from "effect"

export schema PositiveId = Int |> Schema.check(Schema.isGreaterThan(0))
export schema UserId = PositiveId |> Schema.brand("UserId")
export schema ArticleId = PositiveId |> Schema.brand("ArticleId")
export schema CommentId = PositiveId |> Schema.brand("CommentId")
