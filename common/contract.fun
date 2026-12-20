// Shared RealWorld Conduit HTTP contract: request and response wire schemas.
// Used by the backend API, the SSR frontend, and the Effect UI SPA.

ts {
  export interface RegisterUserRaw {
    username?: string | null | undefined;
    email?: string | null | undefined;
    password?: string | null | undefined;
  }
  export interface LoginUserRaw {
    email?: string | null | undefined;
    password?: string | null | undefined;
  }
  export interface UpdateUserRaw {
    username?: string | null | undefined;
    email?: string | null | undefined;
    password?: string | null | undefined;
    bio?: string | null | undefined;
    image?: string | null | undefined;
  }
  export interface NewArticleRaw {
    title?: string | null | undefined;
    description?: string | null | undefined;
    body?: string | null | undefined;
    tagList?: ReadonlyArray<string> | null | undefined;
  }
  export interface UpdateArticleRaw {
    title?: string | null | undefined;
    description?: string | null | undefined;
    body?: string | null | undefined;
    tagList?: ReadonlyArray<string> | null | undefined;
  }
  export interface NewCommentRaw {
    body?: string | null | undefined;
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
