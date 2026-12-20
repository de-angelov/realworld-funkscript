// Article comments with author-only deletion.
import { Effect, Option } from "effect"
import { Database, DatabaseLive } from "./database.fun"
import { CommentRecord, CommentRow, UserRow, requireNonBlank } from "./domain.fun"
import { AppError, DatabaseError, Forbidden, NotFound } from "./errors.fun"

toComment = (row: CommentRow): CommentRecord => ({
  id: row.id
  body: row.body
  createdAt: row.createdAt
  updatedAt: row.updatedAt
  author: {
    username: row.authorUsername
    bio: row.authorBio
    image: row.authorImage
    following: row.authorFollowing #! 0
  }
})

export service Comments = {
  list: (slug: String, viewerId: Number) => Effect<Array<CommentRecord>, AppError>
  create: (user: UserRow, slug: String, bodyField: JSNullish<String>) => Effect<CommentRecord, AppError>
  remove: (user: UserRow, slug: String, id: Number) => Effect<Void, AppError>
}

export CommentsLive =
  Comments {
    effect {
      database <- Database

      requireArticle = (slug: String) =>
        effect {
          found <- database.findArticleOwnership(slug)
          article <- match found
            | None => Effect.fail(NotFound({ resource: "article" }))
            | Some(value) => Effect.succeed(value)
          => article
        }

      => {
        list: (slug, viewerId) =>
          effect {
            article <- requireArticle(slug)
            rows <- database.listComments(article.id, viewerId)
            comments = rows |> map(toComment)
            => comments
          }

        create: (user, slug, bodyField) =>
          effect {
            article <- requireArticle(slug)
            body <- requireNonBlank(bodyField, "body")
            commentId <- database.insertComment(article.id, user.id, body)
            found <- database.findCommentById(commentId, user.id)
            comment <- match found
              | None => Effect.fail(DatabaseError({
                message: "Could not load the created comment."
              }))
              | Some(row) => Effect.sync(() => toComment(row))
            => comment
          }

        remove: (user, slug, id) =>
          effect {
            article <- requireArticle(slug)
            found <- database.findCommentOwnership(id)
            comment <- match found
              | None => Effect.fail(NotFound({ resource: "comment" }))
              | Some(value) when value.articleId #! article.id =>
                  Effect.fail(NotFound({ resource: "comment" }))
              | Some(value) when value.authorId #! user.id =>
                  Effect.fail(Forbidden({ resource: "comment" }))
              | Some(value) => Effect.succeed(value)
            _ <- database.deleteComment(comment.id)
            => Void
          }
      }
    }
  }
  |> provide(DatabaseLive)
