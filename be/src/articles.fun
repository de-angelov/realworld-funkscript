// Article publishing, listing, tags, favorites, and ownership rules.
import { Clock, Effect, Option } from "effect"
import { Database, DatabaseLive } from "./database.fun"
import { ArticleListResult, ArticleQuery, ArticleRecord, ArticleRow, ArticleSummary, ArticleSummaryRow, ProfileRecord, UserRow, requireNonBlank, slugify, validateNonBlank } from "./domain.fun"
import { NewArticleFields, UpdateArticleFields } from "../../common/contract.fun"
import { AppError, DatabaseError, Forbidden, NotFound, ValidationError } from "./errors.fun"

toAuthor = (username: String, bio: String, image: String, following: Number): ProfileRecord => ({
  username
  bio
  image
  following: following #! 0
})

normalizeTags = (tags: Array<String>) =>
  tags
  |> map((tag) => tag |> trim)
  |> filter((tag) => tag #! "")

export service Articles = {
  list: (viewerId: Number, query: ArticleQuery) => Effect<ArticleListResult, AppError>
  feed: (viewerId: Number, limit: Number, offset: Number) => Effect<ArticleListResult, AppError>
  get: (slug: String, viewerId: Number) => Effect<ArticleRecord, AppError>
  create: (author: UserRow, fields: NewArticleFields) => Effect<ArticleRecord, AppError>
  update: (user: UserRow, slug: String, fields: UpdateArticleFields) => Effect<ArticleRecord, AppError>
  remove: (user: UserRow, slug: String) => Effect<Void, AppError>
  favorite: (userId: Number, slug: String) => Effect<ArticleRecord, AppError>
  unfavorite: (userId: Number, slug: String) => Effect<ArticleRecord, AppError>
  tags: () => Effect<Array<String>, AppError>
}

export ArticlesLive =
  Articles {
    effect {
      database <- Database

      toScore = (row: ArticleSummaryRow) =>
        effect {
          tags <- database.tagsForArticle(row.id)
          record: ArticleSummary = {
            slug: row.slug
            title: row.title
            description: row.description
            tagList: tags
            createdAt: row.createdAt
            updatedAt: row.updatedAt
            favorited: row.favorited #! 0
            favoritesCount: row.favoritesCount
            author: toAuthor(row.authorUsername, row.authorBio, row.authorImage, row.authorFollowing)
          }
          => record
        }

      toRecord = (row: ArticleRow) =>
        effect {
          tags <- database.tagsForArticle(row.id)
          record: ArticleRecord = {
            id: row.id
            slug: row.slug
            title: row.title
            description: row.description
            body: row.body
            tagList: tags
            createdAt: row.createdAt
            updatedAt: row.updatedAt
            favorited: row.favorited #! 0
            favoritesCount: row.favoritesCount
            author: toAuthor(row.authorUsername, row.authorBio, row.authorImage, row.authorFollowing)
          }
          => record
        }

      loadArticle = (slug: String, viewerId: Number) =>
        effect {
          found <- database.findArticleBySlug(slug, viewerId)
          row <- match found
            | None => Effect.fail(NotFound({ resource: "article" }))
            | Some(value) => Effect.succeed(value)
          record <- toRecord(row)
          => record
        }

      requireOwned = (user: UserRow, slug: String) =>
        effect {
          found <- database.findArticleOwnership(slug)
          owned <- match found
            | None => Effect.fail(NotFound({ resource: "article" }))
            | Some(value) when value.authorId #! user.id => Effect.fail(Forbidden({ resource: "article" }))
            | Some(value) => Effect.succeed(value)
          => owned
        }

      uniqueSlug = (title: String) =>
        effect {
          base = title |> slugify
          taken <- database.slugExists(base)
          slug <- match taken
            | false => Effect.succeed(base)
            | true =>
                effect {
                  millis <- Clock.currentTimeMillis
                  => "{base}-{millis}"
                }

          => slug
        }

      => {
        list: (viewerId, query) =>
          effect {
            filter = {
              viewerId
              tag: query.tag
              author: query.author
              favorited: query.favorited
              limit: query.limit
              offset: query.offset
            }
            rows <- database.listArticles(filter)
            count <- database.countArticles(filter)
            articles <- Effect.forEach(rows, toScore)
            result: ArticleListResult = { articles, articlesCount: count }
            => result
          }

        feed: (viewerId, limit, offset) =>
          effect {
            rows <- database.listFeedArticles(viewerId, limit, offset)
            count <- database.countFeedArticles(viewerId)
            articles <- Effect.forEach(rows, toScore)
            result: ArticleListResult = { articles, articlesCount: count }
            => result
          }

        get: (slug, viewerId) => loadArticle(slug, viewerId)

        create: (author, fields) =>
          effect {
            titleField: JSNullish<String> = fields.title
            descriptionField: JSNullish<String> = fields.description
            bodyField: JSNullish<String> = fields.body
            tagListField: JSNullish<Array<String>> = fields.tagList

            title <- requireNonBlank(titleField, "title")
            description <- requireNonBlank(descriptionField, "description")
            body <- requireNonBlank(bodyField, "body")
            tags <- match tagListField
              | Success(values) => Effect.sync(() => normalizeTags(values))
              | Failure(Null) => Effect.fail(ValidationError({ field: "tagList", message: "is invalid" }))
              | Failure(Undefined) => Effect.succeed([])

            slug <- uniqueSlug(title)
            articleId <- database.insertArticle(slug, title, description, body, author.id)
            _ <- database.replaceArticleTags(articleId, tags)
            record <- loadArticle(slug, author.id)
            => record
          }

        update: (user, slug, fields) =>
          effect {
            owned <- requireOwned(user, slug)
            existing <- loadArticle(slug, user.id)

            titleField: JSNullish<String> = fields.title
            descriptionField: JSNullish<String> = fields.description
            bodyField: JSNullish<String> = fields.body
            tagListField: JSNullish<Array<String>> = fields.tagList

            title <- match titleField
              | Failure(Undefined) => Effect.succeed(existing.title)
              | Failure(Null) => Effect.fail(ValidationError({ field: "title", message: "can't be blank" }))
              | Success(text) => validateNonBlank(text, "title")

            description <- match descriptionField
              | Failure(Undefined) => Effect.succeed(existing.description)
              | Failure(Null) => Effect.fail(ValidationError({
                field: "description"
                message: "can't be blank"
              }))
              | Success(text) => validateNonBlank(text, "description")

            body <- match bodyField
              | Failure(Undefined) => Effect.succeed(existing.body)
              | Failure(Null) => Effect.fail(ValidationError({ field: "body", message: "can't be blank" }))
              | Success(text) => validateNonBlank(text, "body")

            nextTags <- match tagListField
              | Failure(Undefined) => Effect.succeed(Option.none())
              | Failure(Null) => Effect.fail(ValidationError({ field: "tagList", message: "is invalid" }))
              | Success(values) => Effect.succeed(Option.some(normalizeTags(values)))

            _ <- database.updateArticle(owned.id, existing.slug, title, description, body)
            _ <- match nextTags
              | None => Effect.void
              | Some(tags) => database.replaceArticleTags(owned.id, tags)
            record <- loadArticle(existing.slug, user.id)
            => record
          }

        remove: (user, slug) =>
          effect {
            owned <- requireOwned(user, slug)
            _ <- database.deleteArticle(owned.id)
            => Void
          }

        favorite: (userId, slug) =>
          effect {
            found <- database.findArticleOwnership(slug)
            owned <- match found
              | None => Effect.fail(NotFound({ resource: "article" }))
              | Some(value) => Effect.succeed(value)
            _ <- database.favoriteArticle(userId, owned.id)
            record <- loadArticle(slug, userId)
            => record
          }

        unfavorite: (userId, slug) =>
          effect {
            found <- database.findArticleOwnership(slug)
            owned <- match found
              | None => Effect.fail(NotFound({ resource: "article" }))
              | Some(value) => Effect.succeed(value)
            _ <- database.unfavoriteArticle(userId, owned.id)
            record <- loadArticle(slug, userId)
            => record
          }

        tags: () => database.listTags()
      }
    }
  }
  |> provide(DatabaseLive)
