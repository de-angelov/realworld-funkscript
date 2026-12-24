// Domain records and boundary schemas for the Conduit API.
import { Option, Schema } from "effect"
import { NotFound, ValidationError } from "./errors.fun"
import { SessionToken } from "../../common/contract.fun"
import { ArticleId, CommentId, UserId } from "../../common/ids.fun"

export schema RequiredText = String |> Schema.check(Schema.isMinLength(1))

export commentIdOf = (raw: String) =>
  Schema.decodeUnknownEffect(Schema.NumberFromString)(raw)
  |> flatMap(Schema.decodeUnknownEffect(CommentId))
  |> mapError(() => NotFound({ resource: "comment" }))

export schema UserRow = {
  id: UserId
  username: String
  email: String
  passwordHash: String
  bio: String
  image: String
}

export viewerIdOf = (user: Option<UserRow>): Option<UserId> =>
  user |> map((account) => account.id)

export schema StoredTags = Array<String> |> Schema.fromJsonString

export schema ArticleRow = {
  id: ArticleId
  slug: String
  title: String
  description: String
  body: String
  createdAt: String
  updatedAt: String
  authorId: UserId
  authorUsername: String
  authorBio: String
  authorImage: String
  tagList: StoredTags
  favoritesCount: Number
  favorited: Number
  authorFollowing: Number
}

export schema ArticleSummaryRow = {
  id: ArticleId
  slug: String
  title: String
  description: String
  createdAt: String
  updatedAt: String
  authorId: UserId
  authorUsername: String
  authorBio: String
  authorImage: String
  tagList: StoredTags
  favoritesCount: Number
  favorited: Number
  authorFollowing: Number
}

export schema ProfileRecord = {
  username: String
  bio: String
  image: String
  following: Boolean
}

export schema ProfileRow = {
  id: UserId
  username: String
  bio: String
  image: String
  following: Number
}

export schema ArticleRecord = {
  id: ArticleId
  slug: String
  title: String
  description: String
  body: String
  tagList: Array<String>
  createdAt: String
  updatedAt: String
  favorited: Boolean
  favoritesCount: Number
  author: ProfileRecord
}

export schema ArticleSummary = {
  slug: String
  title: String
  description: String
  tagList: Array<String>
  createdAt: String
  updatedAt: String
  favorited: Boolean
  favoritesCount: Number
  author: ProfileRecord
}

export schema CommentAndViewer = {
  id: CommentId
  viewerId: UserId
}

export schema ArticleQuery = {
  tag: String
  author: String
  favorited: String
  limit: Number
  offset: Number
}

export schema AuthSession = {
  user: UserRow
  token: SessionToken
}

export schema ArticleListResult = {
  articles: Array<ArticleSummary>
  articlesCount: Number
}

export schema CommentRow = {
  id: CommentId
  body: String
  createdAt: String
  updatedAt: String
  authorId: UserId
  authorUsername: String
  authorBio: String
  authorImage: String
  authorFollowing: Number
}

export schema CommentRecord = {
  id: CommentId
  body: String
  createdAt: String
  updatedAt: String
  author: ProfileRecord
}

export schema TagRow = {
  name: String
}

export schema CountRow = {
  count: Number
}

export schema UserKey = { id: UserId }
export schema ArticleKey = { id: ArticleId }
export schema CommentKey = { id: CommentId }

export schema ArticleOwnership = {
  id: ArticleId
  authorId: UserId
}

export schema CommentOwnership = {
  id: CommentId
  articleId: ArticleId
  authorId: UserId
}

// Internal records use "" for absent bio/image; the JSON boundary turns "" into null.
emailPattern: RegExp = /^[^\s@]+@[^\s@]+\.[^\s@]+$/

isValidEmail = (value: String) => value |> test(emailPattern)

export slugify = (title: String) =>
  title
  |> toLowerCase
  |> trim
  |> replace(/[^a-z0-9]+/g, "-")
  |> replace(/^-+|-+$/g, "")
  |> match
    | "" => "article"
    | slug => slug

// Validation helpers shared by the auth and content services.
export validateNonBlank = (text: String, field: String): Effect<String, ValidationError> =>
  Schema.decodeUnknownEffect(RequiredText)(text |> trim)
  |> mapError(() => ValidationError({ field, message: "can't be blank" }))

export validateEmailText = (text: String, field: String): Effect<String, ValidationError> =>
  effect {
    trimmed <- validateNonBlank(text, field)
    => value <- match trimmed |> isValidEmail
      | true => Effect.succeed(trimmed)
      | false => Effect.fail(ValidationError({ field, message: "is invalid" }))
  }

export validatePasswordText = (text: String, field: String): Effect<String, ValidationError> =>
  match
    | text #= "" => Effect.fail(ValidationError({ field, message: "can't be blank" }))
    | (text |> String.length) < 8 => Effect.fail(ValidationError({ field, message: "is too short" }))
    | (text |> String.length) > 128 => Effect.fail(ValidationError({ field, message: "is too long" }))
    | _ => Effect.succeed(text)

export updateRequiredText = (value: JSNullish<String>, current: String, field: String) =>
  match value
    | Failure(Undefined) => Effect.succeed(current)
    | Failure(Null) => Effect.fail(ValidationError({ field, message: "can't be blank" }))
    | Success(text) => validateNonBlank(text, field)

// Decode a required field from an optional/nullable JSON property.
export requireNonBlank = (value: JSNullish<String>, field: String): Effect<String, ValidationError> =>
  match value
    | Success(text) => validateNonBlank(text, field)
    | Failure(Null) => Effect.fail(ValidationError({ field, message: "can't be blank" }))
    | Failure(Undefined) => Effect.fail(ValidationError({ field, message: "can't be blank" }))

export requireEmail = (value: JSNullish<String>, field: String): Effect<String, ValidationError> =>
  match value
    | Success(text) => validateEmailText(text, field)
    | Failure(Null) => Effect.fail(ValidationError({ field, message: "can't be blank" }))
    | Failure(Undefined) => Effect.fail(ValidationError({ field, message: "can't be blank" }))

export requirePassword = (value: JSNullish<String>, field: String): Effect<String, ValidationError> =>
  match value
    | Success(text) => validatePasswordText(text, field)
    | Failure(Null) => Effect.fail(ValidationError({ field, message: "can't be blank" }))
    | Failure(Undefined) => Effect.fail(ValidationError({ field, message: "can't be blank" }))

export requirePresent = (value: JSNullish<String>, field: String): Effect<String, ValidationError> =>
  match value
    | Success(text) when text #! "" => Effect.succeed(text)
    | _ => Effect.fail(ValidationError({ field, message: "can't be blank" }))
