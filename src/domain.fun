// Domain records and boundary schemas for the Conduit API.
import { ValidationError } from "./errors.js"

// Raw JSON request shapes at the HTTP boundary.
ts {
  export interface RegisterUserRaw {
    username?: string | null;
    email?: string | null;
    password?: string | null;
  }
  export interface LoginUserRaw {
    email?: string | null;
    password?: string | null;
  }
  export interface UpdateUserRaw {
    username?: string | null;
    email?: string | null;
    password?: string | null;
    bio?: string | null;
    image?: string | null;
  }
  export interface NewArticleRaw {
    title?: string | null;
    description?: string | null;
    body?: string | null;
    tagList?: string[] | null;
  }
  export interface UpdateArticleRaw {
    title?: string | null;
    description?: string | null;
    body?: string | null;
    tagList?: string[] | null;
  }
  export interface NewCommentRaw {
    body?: string | null;
  }
}

export schema RegisterUserFields = from ts<RegisterUserRaw>
export schema RegisterUserBody = { user: RegisterUserFields }

export schema LoginUserFields = from ts<LoginUserRaw>
export schema LoginUserBody = { user: LoginUserFields }

export schema UpdateUserFields = from ts<UpdateUserRaw>
export schema UpdateUserBody = { user: UpdateUserFields }

export schema NewArticleFields = from ts<NewArticleRaw>
export schema NewArticleBody = { article: NewArticleFields }

export schema UpdateArticleFields = from ts<UpdateArticleRaw>
export schema UpdateArticleBody = { article: UpdateArticleFields }

export schema NewCommentFields = from ts<NewCommentRaw>
export schema NewCommentBody = { comment: NewCommentFields }

export schema UserRow = {
  id: Number
  username: String
  email: String
  passwordHash: String
  bio: String
  image: String
}

export schema ArticleFilter = {
  viewerId: Number
  tag: String
  author: String
  favorited: String
  limit: Number
  offset: Number
}

export schema ArticleRow = {
  id: Number
  slug: String
  title: String
  description: String
  body: String
  createdAt: String
  updatedAt: String
  authorId: Number
  authorUsername: String
  authorBio: String
  authorImage: String
  favoritesCount: Number
  favorited: Number
  authorFollowing: Number
}

export schema ArticleSummaryRow = {
  id: Number
  slug: String
  title: String
  description: String
  createdAt: String
  updatedAt: String
  authorId: Number
  authorUsername: String
  authorBio: String
  authorImage: String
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
  id: Number
  username: String
  bio: String
  image: String
  following: Number
}

export schema ArticleRecord = {
  id: Number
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
  id: Number
  viewerId: Number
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
  token: String
}

export schema ArticleListResult = {
  articles: Array<ArticleSummary>
  articlesCount: Number
}

export schema CommentRow = {
  id: Number
  body: String
  createdAt: String
  updatedAt: String
  authorId: Number
  authorUsername: String
  authorBio: String
  authorImage: String
  authorFollowing: Number
}

export schema CommentRecord = {
  id: Number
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

export schema InsertedId = {
  id: Number
}

export schema ArticleOwnership = {
  id: Number
  authorId: Number
}

export schema CommentOwnership = {
  id: Number
  articleId: Number
  authorId: Number
}

// Internal records use "" for absent bio/image; the JSON boundary turns "" into null.
emailPattern: RegExp = /^[^\s@]+@[^\s@]+\.[^\s@]+$/

isValidEmail = (value: String) => value |> test(emailPattern)

export slugify = (title: String) =>
  title
  |> String.toLowerCase
  |> String.trim
  |> String.replace(/[^a-z0-9]+/g, "-")
  |> String.replace(/^-+|-+$/g, "")
  |> match
    | "" => "article"
    | slug => slug

// Validation helpers shared by the auth and content services.
export validateNonBlank = (text: String, field: String): Effect<String, ValidationError> =>
  effect {
    trimmed = text |> String.trim
    value <- match trimmed
      | "" => Effect.fail(ValidationError({ field, message: "can't be blank" }))
      | present => Effect.succeed(present)
    => value
  }

export validateEmailText = (text: String, field: String): Effect<String, ValidationError> =>
  effect {
    trimmed <- validateNonBlank(text, field)
    value <- match trimmed |> isValidEmail
      | true => Effect.succeed(trimmed)
      | false => Effect.fail(ValidationError({ field, message: "is invalid" }))
    => value
  }

export validatePasswordText = (text: String, field: String): Effect<String, ValidationError> =>
  effect {
    valid <- match
      | text #= "" => Effect.fail(ValidationError({ field, message: "can't be blank" }))
      | (text |> String.length) < 8 =>
          Effect.fail(ValidationError({ field, message: "is too short" }))
      | (text |> String.length) > 128 =>
          Effect.fail(ValidationError({ field, message: "is too long" }))
      | _ => Effect.succeed(text)
    => valid
  }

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
