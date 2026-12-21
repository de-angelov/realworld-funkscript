// Shared RealWorld Conduit HTTP contract: request and response wire schemas.
// Used by the backend API, the SSR frontend, and the Effect UI SPA.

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

export schema RawProfile = {
  username: String
  bio: JSNullish<String>
  image: JSNullish<String>
  following: Boolean
}

export schema RawUser = {
  username: String
  email: String
  bio: JSNullish<String>
  image: JSNullish<String>
  token: String
}

export schema RawArticle = {
  slug: String
  title: String
  description: String
  body: Option<String>
  tagList: Array<String>
  createdAt: String
  updatedAt: String
  favorited: Boolean
  favoritesCount: Number
  author: RawProfile
}

export schema RawComment = {
  id: Number
  body: String
  createdAt: String
  updatedAt: String
  author: RawProfile
}

export schema RawUserResponse = { user: RawUser }
export schema RawProfileResponse = { profile: RawProfile }
export schema RawArticleResponse = { article: RawArticle }
export schema RawArticleListResponse = {
  articles: Array<RawArticle>
  articlesCount: Number
}
export schema RawCommentResponse = { comment: RawComment }
export schema RawCommentsResponse = { comments: Array<RawComment> }
export schema RawTagsResponse = { tags: Array<String> }
export schema RawErrorResponse = { errors: Record<String, Array<String>> }
