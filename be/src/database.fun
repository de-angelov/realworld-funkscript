// SQLite data-access layer. All statements live behind the Database service.
import { ArticleId, CommentId, UserId } from "../../common/ids.fun"
import { Config, Effect, Option, Schema } from "effect"
import { SqlClient, SqlSchema } from "effect/sql"
import { SqliteClient } from "@effect/sql-sqlite-node"
import { ArticleQuery, ArticleOwnership, ArticleRow, ArticleSummaryRow, CommentAndViewer, CommentOwnership, CommentRow, CountRow, ArticleKey, CommentKey, UserKey, ProfileRow, TagRow, UserRow } from "./domain.fun"
import { DatabaseError } from "./errors.fun"

schema UserUpdate = {
  id: UserId
  username: String
  email: String
  passwordHash: String
  bio: String
  image: String
}

schema NewSession = {
  token: String
  userId: UserId
}

schema NewArticle = {
  slug: String
  title: String
  description: String
  body: String
  authorId: UserId
}

schema ArticleUpdate = {
  id: ArticleId
  slug: String
  title: String
  description: String
  body: String
}

schema SlugRequest = {
  slug: String
}

// Zero cannot match a persisted user. Keep this convention inside the SQL adapter.
sqlViewerId = (viewer: Option<UserId>): Number =>
  match viewer
    | None => 0
    | Some(id) => id

schema ArticleFilter = {
  viewerId: Number
  tag: String
  author: String
  favorited: String
  limit: Number
  offset: Number
}

schema ArticleAndViewer = {
  slug: String
  viewerId: Number
}

schema ArticleIdRequest = {
  articleId: ArticleId
}

schema TagInput = {
  name: String
}

schema ArticleTagLink = {
  articleId: ArticleId
  name: String
}

schema FavoriteRequest = {
  userId: UserId
  articleId: ArticleId
}

schema FeedRequest = {
  viewerId: UserId
  limit: Number
  offset: Number
}

schema ViewerRequest = {
  viewerId: UserId
}

schema CommentListRequest = {
  articleId: ArticleId
  viewerId: Number
}

schema NewComment = {
  articleId: ArticleId
  authorId: UserId
  body: String
}

schema CommentIdRequest = {
  id: CommentId
}

schema ProfileRequest = {
  username: String
  viewerId: Number
}

schema FollowRequest = {
  followerId: UserId
  followingId: UserId
}

schema Empty = {}

dbError = () => DatabaseError({ message: "Database query failed." })

sqliteConfig =
  Config.all({
    filename: Config.String("DATABASE_PATH") |> withDefault("conduit.sqlite")
  })

sqliteLayer = SqliteClient.layerConfig(sqliteConfig)

export service Database = {
  findUserByEmail: (email: String) => Effect<Option<UserRow>, DatabaseError>
  findUserByUsername: (username: String) => Effect<Option<UserRow>, DatabaseError>
  findUserById: (id: UserId) => Effect<Option<UserRow>, DatabaseError>
  insertUser: (username: String, email: String, passwordHash: String, bio: String, image: String) => Effect<UserId, DatabaseError>
  updateUser: (id: UserId, username: String, email: String, passwordHash: String, bio: String, image: String) => Effect<Void, DatabaseError>
  createSession: (token: String, userId: UserId) => Effect<Void, DatabaseError>
  findUserByToken: (token: String) => Effect<Option<UserRow>, DatabaseError>
  deleteSession: (token: String) => Effect<Void, DatabaseError>
  slugExists: (slug: String) => Effect<Boolean, DatabaseError>
  insertArticle: (slug: String, title: String, description: String, body: String, authorId: UserId) => Effect<ArticleId, DatabaseError>
  replaceArticleTags: (articleId: ArticleId, tags: Array<String>) => Effect<Void, DatabaseError>
  tagsForArticle: (articleId: ArticleId) => Effect<Array<String>, DatabaseError>
  findArticleBySlug: (slug: String, viewerId: Option<UserId>) => Effect<Option<ArticleRow>, DatabaseError>
  findArticleOwnership: (slug: String) => Effect<Option<ArticleOwnership>, DatabaseError>
  listArticles: (viewerId: Option<UserId>, query: ArticleQuery) => Effect<Array<ArticleSummaryRow>, DatabaseError>
  countArticles: (query: ArticleQuery) => Effect<Number, DatabaseError>
  listFeedArticles: (viewerId: UserId, limit: Number, offset: Number) => Effect<Array<ArticleSummaryRow>, DatabaseError>
  countFeedArticles: (viewerId: UserId) => Effect<Number, DatabaseError>
  updateArticle: (id: ArticleId, slug: String, title: String, description: String, body: String) => Effect<Void, DatabaseError>
  deleteArticle: (id: ArticleId) => Effect<Void, DatabaseError>
  favoriteArticle: (userId: UserId, articleId: ArticleId) => Effect<Void, DatabaseError>
  unfavoriteArticle: (userId: UserId, articleId: ArticleId) => Effect<Void, DatabaseError>
  listTags: () => Effect<Array<String>, DatabaseError>
  findProfileByUsername: (username: String, viewerId: Option<UserId>) => Effect<Option<ProfileRow>, DatabaseError>
  followUser: (followerId: UserId, followingId: UserId) => Effect<Void, DatabaseError>
  unfollowUser: (followerId: UserId, followingId: UserId) => Effect<Void, DatabaseError>
  listComments: (articleId: ArticleId, viewerId: Option<UserId>) => Effect<Array<CommentRow>, DatabaseError>
  insertComment: (articleId: ArticleId, authorId: UserId, body: String) => Effect<CommentId, DatabaseError>
  findCommentById: (id: CommentId, viewerId: UserId) => Effect<Option<CommentRow>, DatabaseError>
  findCommentOwnership: (id: CommentId) => Effect<Option<CommentOwnership>, DatabaseError>
  deleteComment: (id: CommentId) => Effect<Void, DatabaseError>
}

export DatabaseLive =
  Database {
    effect {
      sql <- SqlClient.SqlClient

      _ <- sql`
      PRAGMA foreign_keys = ON
    `
      |> Effect.mapError(dbError)

      _ <- sql`
      CREATE TABLE IF NOT EXISTS users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        bio TEXT NOT NULL DEFAULT '',
        image TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
      )
    `
      |> Effect.mapError(dbError)

      _ <- sql`
      CREATE TABLE IF NOT EXISTS sessions (
        token TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        expires_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now', '+7 days'))
      )
    `
      |> Effect.mapError(dbError)

      _ <- sql`
      CREATE TABLE IF NOT EXISTS articles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        slug TEXT NOT NULL UNIQUE,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        body TEXT NOT NULL,
        author_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
        updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
      )
    `
      |> Effect.mapError(dbError)

      _ <- sql`
      CREATE TABLE IF NOT EXISTS tags (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    `
      |> Effect.mapError(dbError)

      _ <- sql`
      CREATE TABLE IF NOT EXISTS article_tags (
        article_id INTEGER NOT NULL REFERENCES articles(id) ON DELETE CASCADE,
        tag_id INTEGER NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
        PRIMARY KEY (article_id, tag_id)
      )
    `
      |> Effect.mapError(dbError)

      _ <- sql`
      CREATE TABLE IF NOT EXISTS favorites (
        user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        article_id INTEGER NOT NULL REFERENCES articles(id) ON DELETE CASCADE,
        PRIMARY KEY (user_id, article_id)
      )
    `
      |> Effect.mapError(dbError)

      _ <- sql`
      CREATE TABLE IF NOT EXISTS follows (
        follower_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        following_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        PRIMARY KEY (follower_id, following_id)
      )
    `
      |> Effect.mapError(dbError)

      _ <- sql`
      CREATE TABLE IF NOT EXISTS comments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        article_id INTEGER NOT NULL REFERENCES articles(id) ON DELETE CASCADE,
        author_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        body TEXT NOT NULL,
        created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
        updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
      )
    `
      |> Effect.mapError(dbError)

      selectUserByEmail = SqlSchema.findOneOption({
        Request: Schema.String
        Result: UserRow
        execute: (email) => sql`
        SELECT id, username, email, password_hash AS passwordHash, bio, image
        FROM users WHERE email = ${email} LIMIT 1
      `
      })

      selectUserByUsername = SqlSchema.findOneOption({
        Request: Schema.String
        Result: UserRow
        execute: (username) => sql`
        SELECT id, username, email, password_hash AS passwordHash, bio, image
        FROM users WHERE username = ${username} LIMIT 1
      `
      })

      selectUserById = SqlSchema.findOneOption({
        Request: UserId
        Result: UserRow
        execute: (id) => sql`
        SELECT id, username, email, password_hash AS passwordHash, bio, image
        FROM users WHERE id = ${id} LIMIT 1
      `
      })

      insertUserRow = SqlSchema.findOne({
        Request: Schema.Struct({
          username: Schema.String
          email: Schema.String
          passwordHash: Schema.String
          bio: Schema.String
          image: Schema.String
        })
        Result: UserKey
        execute: (req) => sql`
        INSERT INTO users (username, email, password_hash, bio, image)
        VALUES (${req.username}, ${req.email}, ${req.passwordHash}, ${req.bio}, ${req.image})
        RETURNING id
      `
      })

      updateUserRow = SqlSchema.void({
        Request: UserUpdate
        execute: (req) => sql`
        UPDATE users
        SET username = ${req.username}, email = ${req.email}, password_hash = ${req.passwordHash},
            bio = ${req.bio}, image = ${req.image}
        WHERE id = ${req.id}
      `
      })

      insertSessionRow = SqlSchema.void({
        Request: NewSession
        execute: (req) => sql`
        INSERT INTO sessions (token, user_id) VALUES (${req.token}, ${req.userId})
      `
      })

      selectUserByToken = SqlSchema.findOneOption({
        Request: Schema.String
        Result: UserRow
        execute: (token) => sql`
        SELECT u.id AS id, u.username AS username, u.email AS email,
               u.password_hash AS passwordHash, u.bio AS bio, u.image AS image
        FROM sessions s JOIN users u ON u.id = s.user_id
        WHERE s.token = ${token} AND s.expires_at > strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
        LIMIT 1
      `
      })

      deleteSessionRow = SqlSchema.void({
        Request: Schema.String
        execute: (token) => sql`DELETE FROM sessions WHERE token = ${token}`
      })

      selectSlug = SqlSchema.findOneOption({
        Request: Schema.String
        Result: ArticleKey
        execute: (slug) => sql`SELECT id FROM articles WHERE slug = ${slug} LIMIT 1`
      })

      insertArticleRow = SqlSchema.findOne({
        Request: NewArticle
        Result: ArticleKey
        execute: (req) => sql`
        INSERT INTO articles (slug, title, description, body, author_id)
        VALUES (${req.slug}, ${req.title}, ${req.description}, ${req.body}, ${req.authorId})
        RETURNING id
      `
      })

      deleteArticleTagsRow = SqlSchema.void({
        Request: ArticleIdRequest
        execute: (req) => sql`DELETE FROM article_tags WHERE article_id = ${req.articleId}`
      })

      insertTagRow = SqlSchema.void({
        Request: TagInput
        execute: (req) => sql`INSERT INTO tags (name) VALUES (${req.name}) ON CONFLICT(name) DO NOTHING`
      })

      linkTagRow = SqlSchema.void({
        Request: ArticleTagLink
        execute: (req) => sql`
        INSERT INTO article_tags (article_id, tag_id)
        SELECT ${req.articleId}, id FROM tags WHERE name = ${req.name}
        ON CONFLICT(article_id, tag_id) DO NOTHING
      `
      })

      selectTagsForArticle = SqlSchema.findAll({
        Request: ArticleIdRequest
        Result: TagRow
        execute: (req) => sql`
        SELECT t.name AS name
        FROM article_tags at JOIN tags t ON t.id = at.tag_id
        WHERE at.article_id = ${req.articleId}
        ORDER BY at.rowid
      `
      })

      selectArticleBySlug = SqlSchema.findOneOption({
        Request: ArticleAndViewer
        Result: ArticleRow
        execute: (req) => sql`
        SELECT a.id AS id, a.slug AS slug, a.title AS title, a.description AS description, a.body AS body,
               a.created_at AS createdAt, a.updated_at AS updatedAt,
               u.id AS authorId, u.username AS authorUsername, u.bio AS authorBio, u.image AS authorImage,
               (SELECT COUNT(*) FROM favorites f WHERE f.article_id = a.id) AS favoritesCount,
               EXISTS(SELECT 1 FROM favorites fv WHERE fv.article_id = a.id AND fv.user_id = ${req.viewerId}) AS favorited,
               EXISTS(SELECT 1 FROM follows fo WHERE fo.follower_id = ${req.viewerId} AND fo.following_id = a.author_id) AS authorFollowing
        FROM articles a JOIN users u ON u.id = a.author_id
        WHERE a.slug = ${req.slug}
        LIMIT 1
      `
      })

      selectArticleOwnership = SqlSchema.findOneOption({
        Request: Schema.String
        Result: ArticleOwnership
        execute: (slug) => sql`SELECT id, author_id AS authorId FROM articles WHERE slug = ${slug} LIMIT 1`
      })

      selectArticleList = SqlSchema.findAll({
        Request: ArticleFilter
        Result: ArticleSummaryRow
        execute: (req) => sql`
        SELECT a.id AS id, a.slug AS slug, a.title AS title, a.description AS description,
               a.created_at AS createdAt, a.updated_at AS updatedAt,
               u.id AS authorId, u.username AS authorUsername, u.bio AS authorBio, u.image AS authorImage,
               (SELECT COUNT(*) FROM favorites f WHERE f.article_id = a.id) AS favoritesCount,
               EXISTS(SELECT 1 FROM favorites fv WHERE fv.article_id = a.id AND fv.user_id = ${req.viewerId}) AS favorited,
               EXISTS(SELECT 1 FROM follows fo WHERE fo.follower_id = ${req.viewerId} AND fo.following_id = a.author_id) AS authorFollowing
        FROM articles a JOIN users u ON u.id = a.author_id
        WHERE (${req.tag} = '' OR EXISTS (SELECT 1 FROM article_tags at JOIN tags t ON t.id = at.tag_id WHERE at.article_id = a.id AND t.name = ${req.tag}))
          AND (${req.author} = '' OR u.username = ${req.author})
          AND (${req.favorited} = '' OR EXISTS (SELECT 1 FROM favorites ff JOIN users fu ON fu.id = ff.user_id WHERE ff.article_id = a.id AND fu.username = ${req.favorited}))
        ORDER BY a.created_at DESC, a.id DESC
        LIMIT ${req.limit} OFFSET ${req.offset}
      `
      })

      selectArticleCount = SqlSchema.findOne({
        Request: ArticleQuery
        Result: CountRow
        execute: (req) => sql`
        SELECT COUNT(*) AS count
        FROM articles a JOIN users u ON u.id = a.author_id
        WHERE (${req.tag} = '' OR EXISTS (SELECT 1 FROM article_tags at JOIN tags t ON t.id = at.tag_id WHERE at.article_id = a.id AND t.name = ${req.tag}))
          AND (${req.author} = '' OR u.username = ${req.author})
          AND (${req.favorited} = '' OR EXISTS (SELECT 1 FROM favorites ff JOIN users fu ON fu.id = ff.user_id WHERE ff.article_id = a.id AND fu.username = ${req.favorited}))
      `
      })

      selectFeedList = SqlSchema.findAll({
        Request: FeedRequest
        Result: ArticleSummaryRow
        execute: (req) => sql`
        SELECT a.id AS id, a.slug AS slug, a.title AS title, a.description AS description,
               a.created_at AS createdAt, a.updated_at AS updatedAt,
               u.id AS authorId, u.username AS authorUsername, u.bio AS authorBio, u.image AS authorImage,
               (SELECT COUNT(*) FROM favorites f WHERE f.article_id = a.id) AS favoritesCount,
               EXISTS(SELECT 1 FROM favorites fv WHERE fv.article_id = a.id AND fv.user_id = ${req.viewerId}) AS favorited,
               EXISTS(SELECT 1 FROM follows fo WHERE fo.follower_id = ${req.viewerId} AND fo.following_id = a.author_id) AS authorFollowing
        FROM articles a JOIN users u ON u.id = a.author_id
        WHERE EXISTS (SELECT 1 FROM follows fo WHERE fo.follower_id = ${req.viewerId} AND fo.following_id = a.author_id)
        ORDER BY a.created_at DESC, a.id DESC
        LIMIT ${req.limit} OFFSET ${req.offset}
      `
      })

      selectFeedCount = SqlSchema.findOne({
        Request: ViewerRequest
        Result: CountRow
        execute: (req) => sql`
        SELECT COUNT(*) AS count
        FROM articles a
        WHERE EXISTS (SELECT 1 FROM follows fo WHERE fo.follower_id = ${req.viewerId} AND fo.following_id = a.author_id)
      `
      })

      updateArticleRow = SqlSchema.void({
        Request: ArticleUpdate
        execute: (req) => sql`
        UPDATE articles
        SET slug = ${req.slug}, title = ${req.title}, description = ${req.description}, body = ${req.body},
            updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
        WHERE id = ${req.id}
      `
      })

      deleteArticleRow = SqlSchema.void({
        Request: ArticleIdRequest
        execute: (req) => sql`DELETE FROM articles WHERE id = ${req.articleId}`
      })

      insertFavoriteRow = SqlSchema.void({
        Request: FavoriteRequest
        execute: (req) => sql`
        INSERT INTO favorites (user_id, article_id) VALUES (${req.userId}, ${req.articleId})
        ON CONFLICT(user_id, article_id) DO NOTHING
      `
      })

      deleteFavoriteRow = SqlSchema.void({
        Request: FavoriteRequest
        execute: (req) => sql`DELETE FROM favorites WHERE user_id = ${req.userId} AND article_id = ${req.articleId}`
      })

      selectAllTags = SqlSchema.findAll({
        Request: Empty
        Result: TagRow
        execute: (_) => sql`
        SELECT DISTINCT t.name AS name
        FROM tags t JOIN article_tags at ON at.tag_id = t.id
        ORDER BY t.name
      `
      })

      selectProfileByUsername = SqlSchema.findOneOption({
        Request: ProfileRequest
        Result: ProfileRow
        execute: (req) => sql`
        SELECT u.id AS id, u.username AS username, u.bio AS bio, u.image AS image,
               EXISTS(SELECT 1 FROM follows f WHERE f.follower_id = ${req.viewerId} AND f.following_id = u.id) AS following
        FROM users u WHERE u.username = ${req.username} LIMIT 1
      `
      })

      insertFollowRow = SqlSchema.void({
        Request: FollowRequest
        execute: (req) => sql`
        INSERT INTO follows (follower_id, following_id) VALUES (${req.followerId}, ${req.followingId})
        ON CONFLICT(follower_id, following_id) DO NOTHING
      `
      })

      deleteFollowRow = SqlSchema.void({
        Request: FollowRequest
        execute: (req) => sql`DELETE FROM follows WHERE follower_id = ${req.followerId} AND following_id = ${req.followingId}`
      })

      selectComments = SqlSchema.findAll({
        Request: CommentListRequest
        Result: CommentRow
        execute: (req) => sql`
        SELECT c.id AS id, c.body AS body, c.created_at AS createdAt, c.updated_at AS updatedAt,
               u.id AS authorId, u.username AS authorUsername, u.bio AS authorBio, u.image AS authorImage,
               EXISTS(SELECT 1 FROM follows fo WHERE fo.follower_id = ${req.viewerId} AND fo.following_id = c.author_id) AS authorFollowing
        FROM comments c JOIN users u ON u.id = c.author_id
        WHERE c.article_id = ${req.articleId}
        ORDER BY c.created_at ASC, c.id ASC
      `
      })

      insertCommentRow = SqlSchema.findOne({
        Request: NewComment
        Result: CommentKey
        execute: (req) => sql`
        INSERT INTO comments (article_id, author_id, body)
        VALUES (${req.articleId}, ${req.authorId}, ${req.body})
        RETURNING id
      `
      })

      selectCommentById = SqlSchema.findOneOption({
        Request: CommentAndViewer
        Result: CommentRow
        execute: (req) => sql`
        SELECT c.id AS id, c.body AS body, c.created_at AS createdAt, c.updated_at AS updatedAt,
               u.id AS authorId, u.username AS authorUsername, u.bio AS authorBio, u.image AS authorImage,
               EXISTS(SELECT 1 FROM follows fo WHERE fo.follower_id = ${req.viewerId} AND fo.following_id = c.author_id) AS authorFollowing
        FROM comments c JOIN users u ON u.id = c.author_id
        WHERE c.id = ${req.id}
        LIMIT 1
      `
      })

      selectCommentOwnership = SqlSchema.findOneOption({
        Request: CommentIdRequest
        Result: CommentOwnership
        execute: (req) => sql`
        SELECT id, article_id AS articleId, author_id AS authorId FROM comments WHERE id = ${req.id} LIMIT 1
      `
      })

      deleteCommentRow = SqlSchema.void({
        Request: CommentIdRequest
        execute: (req) => sql`DELETE FROM comments WHERE id = ${req.id}`
      })

      => {
        findUserByEmail: (email) => selectUserByEmail(email) |> mapError(dbError)
        findUserByUsername: (username) => selectUserByUsername(username) |> mapError(dbError)
        findUserById: (id) => selectUserById(id) |> mapError(dbError)
        insertUser: (username, email, passwordHash, bio, image) =>
          insertUserRow({
            username
            email
            passwordHash
            bio
            image
          })
          |> map((row) => row.id)
          |> mapError(dbError)
        updateUser: (id, username, email, passwordHash, bio, image) =>
          updateUserRow({
            id
            username
            email
            passwordHash
            bio
            image
          })
          |> mapError(dbError)
        createSession: (token, userId) =>
          insertSessionRow({ token, userId }) |> mapError(dbError)
        findUserByToken: (token) =>
          selectUserByToken(token) |> mapError(dbError)
        deleteSession: (token) =>
          deleteSessionRow(token) |> mapError(dbError)
        slugExists: (slug) =>
          selectSlug(slug)
          |> map(Option.isSome)
          |> mapError(dbError)
        insertArticle: (slug, title, description, body, authorId) =>
          insertArticleRow({
            slug
            title
            description
            body
            authorId
          })
          |> map((row) => row.id)
          |> mapError(dbError)
        replaceArticleTags: (articleId, tags) =>
          effect {
            _ <- deleteArticleTagsRow({ articleId }) |> mapError(dbError)
            _ <- Effect.forEach(tags, (name) =>
              effect {
                _ <- insertTagRow({ name }) |> mapError(dbError)
                _ <- linkTagRow({ articleId, name }) |> mapError(dbError)
                => Void
              }
            )
            => Void
          }

        tagsForArticle: (articleId) =>
          selectTagsForArticle({ articleId })
          |> map((rows) => rows |> map((row) => row.name))
          |> mapError(dbError)
        findArticleBySlug: (slug, viewerId) =>
          selectArticleBySlug({ slug, viewerId: sqlViewerId(viewerId) }) |> mapError(dbError)
        findArticleOwnership: (slug) =>
          selectArticleOwnership(slug) |> mapError(dbError)
        listArticles: (viewerId, query) =>
          selectArticleList({ ...query, viewerId: sqlViewerId(viewerId) }) |> mapError(dbError)
        countArticles: (filter) =>
          selectArticleCount(filter)
          |> map((row) => row.count)
          |> mapError(dbError)
        listFeedArticles: (viewerId, limit, offset) =>
          selectFeedList({
            viewerId
            limit
            offset
          })
          |> mapError(dbError)
        countFeedArticles: (viewerId) =>
          selectFeedCount({ viewerId })
          |> map((row) => row.count)
          |> mapError(dbError)
        updateArticle: (id, slug, title, description, body) =>
          updateArticleRow({
            id
            slug
            title
            description
            body
          })
          |> mapError(dbError)
        deleteArticle: (id) =>
          deleteArticleRow({ articleId: id }) |> mapError(dbError)
        favoriteArticle: (userId, articleId) =>
          insertFavoriteRow({ userId, articleId }) |> mapError(dbError)
        unfavoriteArticle: (userId, articleId) =>
          deleteFavoriteRow({ userId, articleId }) |> mapError(dbError)
        listTags: () =>
          selectAllTags({})
          |> map((rows) => rows |> map((row) => row.name))
          |> mapError(dbError)
        findProfileByUsername: (username, viewerId) =>
          selectProfileByUsername({ username, viewerId: sqlViewerId(viewerId) }) |> mapError(dbError)
        followUser: (followerId, followingId) =>
          insertFollowRow({ followerId, followingId }) |> mapError(dbError)
        unfollowUser: (followerId, followingId) =>
          deleteFollowRow({ followerId, followingId }) |> mapError(dbError)
        listComments: (articleId, viewerId) =>
          selectComments({ articleId, viewerId: sqlViewerId(viewerId) }) |> mapError(dbError)
        insertComment: (articleId, authorId, body) =>
          insertCommentRow({
            articleId
            authorId
            body
          })
          |> map((row) => row.id)
          |> mapError(dbError)
        findCommentById: (id, viewerId) =>
          selectCommentById({ id, viewerId }) |> mapError(dbError)
        findCommentOwnership: (id) =>
          selectCommentOwnership({ id }) |> mapError(dbError)
        deleteComment: (id) =>
          deleteCommentRow({ id }) |> mapError(dbError)
      }
    }
  }
  |> provide(sqliteLayer)
