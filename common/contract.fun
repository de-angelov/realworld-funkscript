// Shared RealWorld Conduit HTTP contract: request and response wire schemas.
// Used by the backend API, the SSR frontend, and the Effect UI SPA.

import { Schema } from "effect"
import { CommentId } from "./ids.fun"

export schema RegisterUserFields = {
  username?: JSNullish<String>
  email?: JSNullish<String>
  password?: JSNullish<String>
}

export schema RegisterUserBody = { user: RegisterUserFields }

export schema LoginUserFields = {
  email?: JSNullish<String>
  password?: JSNullish<String>
}

export schema LoginUserBody = { user: LoginUserFields }

export schema UpdateUserFields = {
  username?: JSNullish<String>
  email?: JSNullish<String>
  password?: JSNullish<String>
  bio?: JSNullish<String>
  image?: JSNullish<String>
}

export schema UpdateUserBody = { user: UpdateUserFields }

export schema NewArticleFields = {
  title?: JSNullish<String>
  description?: JSNullish<String>
  body?: JSNullish<String>
  tagList?: JSNullish<Array<String>>
}

export schema NewArticleBody = { article: NewArticleFields }

export schema UpdateArticleFields = {
  title?: JSNullish<String>
  description?: JSNullish<String>
  body?: JSNullish<String>
  tagList?: JSNullish<Array<String>>
}

export schema UpdateArticleBody = { article: UpdateArticleFields }

export schema NewCommentFields = {
  body?: JSNullish<String>
}

export schema NewCommentBody = { comment: NewCommentFields }

// Required response keys use JSON null for absence. PATCH fields above keep omission distinct.
export schema NullableText = String |> Schema.OptionFromNullOr

export schema Profile = {
  username: String
  bio: NullableText
  image: NullableText
  following: Boolean
}

export schema User = {
  username: String
  email: String
  bio: NullableText
  image: NullableText
  token: String
}

export schema Article = {
  slug: String
  title: String
  description: String
  body: Option<String>
  tagList: Array<String>
  createdAt: String
  updatedAt: String
  favorited: Boolean
  favoritesCount: Number
  author: Profile
}

export schema Comment = {
  id: CommentId
  body: String
  createdAt: String
  updatedAt: String
  author: Profile
}

export schema UserResponse = { user: User }
export schema ProfileResponse = { profile: Profile }
export schema ArticleResponse = { article: Article }
export schema ArticleListResponse = {
  articles: Array<Article>
  articlesCount: Number
}
export schema CommentResponse = { comment: Comment }
export schema CommentsResponse = { comments: Array<Comment> }
export schema TagsResponse = { tags: Array<String> }
export schema ErrorResponse = { errors: Record<String, Array<String>> }
