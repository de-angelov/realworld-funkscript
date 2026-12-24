// Article publishing, listing, tags, favorites, and ownership rules.
import { UserId } from "../../common/ids.fun"
import { Clock, Effect, Option } from "effect"
import { Database, DatabaseLive } from "./database.fun"
import { ArticleListResult, ArticleQuery, ArticleRecord, ArticleRow, ArticleSummary, ArticleSummaryRow, ProfileRecord, UserRow, requireNonBlank, slugify, updateRequiredText } from "./domain.fun"
import { ArticleFields } from "../../common/contract.fun"
import { requireResource, AppError, Forbidden, NotFound, ValidationError } from "./errors.fun"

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

toSummary = (row: ArticleSummaryRow): ArticleSummary => ({
  slug: row.slug
  title: row.title
  description: row.description
  tagList: row.tagList
  createdAt: row.createdAt
  updatedAt: row.updatedAt
  favorited: row.favorited #! 0
  favoritesCount: row.favoritesCount
  author: toAuthor(row.authorUsername, row.authorBio, row.authorImage, row.authorFollowing)
})

toRecord = (row: ArticleRow): ArticleRecord => ({
  ...toSummary(row)
  id: row.id
  body: row.body
})

articlePage = (rows: Array<ArticleSummaryRow>, count: Number): ArticleListResult => ({
  articles: rows |> map(toSummary)
  articlesCount: count
})

export service Articles = {
  list: (viewerId: Option<UserId>, query: ArticleQuery) => Effect<ArticleListResult, AppError>
  feed: (viewerId: UserId, limit: Number, offset: Number) => Effect<ArticleListResult, AppError>
  get: (slug: String, viewerId: Option<UserId>) => Effect<ArticleRecord, AppError>
  create: (author: UserRow, fields: ArticleFields) => Effect<ArticleRecord, AppError>
  update: (user: UserRow, slug: String, fields: ArticleFields) => Effect<ArticleRecord, AppError>
  remove: (user: UserRow, slug: String) => Effect<Void, AppError>
  favorite: (userId: UserId, slug: String) => Effect<ArticleRecord, AppError>
  unfavorite: (userId: UserId, slug: String) => Effect<ArticleRecord, AppError>
  tags: () => Effect<Array<String>, AppError>
}

export ArticlesLive =
  Articles {
    effect {
      database <- Database

      loadArticle = (slug: String, viewerId: Option<UserId>) =>
        effect {
          found <- database.findArticleBySlug(slug, viewerId)
          row <- found |> requireResource("article")
          => toRecord(row)
        }

      requireOwned = (user: UserRow, slug: String) =>
        effect {
          found <- database.findArticleOwnership(slug)
          => owned <- match found
            | None => Effect.fail(NotFound({ resource: "article" }))
            | Some(value) when value.authorId #! user.id => Effect.fail(Forbidden({ resource: "article" }))
            | Some(value) => Effect.succeed(value)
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
            rows <- database.listArticles(viewerId, query)
            count <- database.countArticles(query)
            => articlePage(rows, count)
          }

        feed: (viewerId, limit, offset) =>
          effect {
            rows <- database.listFeedArticles(viewerId, limit, offset)
            count <- database.countFeedArticles(viewerId)
            => articlePage(rows, count)
          }

        get: (slug, viewerId) => loadArticle(slug, viewerId)

        create: (author, fields) =>
          effect {
            title <- requireNonBlank(fields.title, "title")
            description <- requireNonBlank(fields.description, "description")
            body <- requireNonBlank(fields.body, "body")
            tags <- match fields.tagList
              | Success(values) => Effect.sync(() => normalizeTags(values))
              | Failure(Null) => Effect.fail(ValidationError({ field: "tagList", message: "is invalid" }))
              | Failure(Undefined) => Effect.succeed([])

            slug <- uniqueSlug(title)
            _ <- database.insertArticle({ slug, title, description, body, authorId: author.id }, tags)
            => record <- loadArticle(slug, Option.some(author.id))
          }

        update: (user, slug, fields) =>
          effect {
            owned <- requireOwned(user, slug)
            existing <- loadArticle(slug, Option.some(user.id))

            title <- updateRequiredText(fields.title, existing.title, "title")
            description <- updateRequiredText(fields.description, existing.description, "description")
            body <- updateRequiredText(fields.body, existing.body, "body")
            nextTags <- match fields.tagList
              | Failure(Undefined) => Effect.succeed(Option.none())
              | Failure(Null) => Effect.fail(ValidationError({ field: "tagList", message: "is invalid" }))
              | Success(values) => Effect.succeed(Option.some(normalizeTags(values)))

            _ <- database.updateArticle({ id: owned.id, slug: existing.slug, title, description, body }, nextTags)
            => record <- loadArticle(existing.slug, Option.some(user.id))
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
            owned <- found |> requireResource("article")
            _ <- database.favoriteArticle(userId, owned.id)
            => record <- loadArticle(slug, Option.some(userId))
          }

        unfavorite: (userId, slug) =>
          effect {
            found <- database.findArticleOwnership(slug)
            owned <- found |> requireResource("article")
            _ <- database.unfavoriteArticle(userId, owned.id)
            => record <- loadArticle(slug, Option.some(userId))
          }

        tags: () => database.listTags()
      }
    }
  }
  |> provide(DatabaseLive)
