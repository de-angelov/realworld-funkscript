// Raw JSON request shapes at the HTTP boundary and their runtime schemas.
// Kept in a separate module because these schemas are derived from local
// TypeScript interfaces with `from ts<...>`.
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

export schema RegisterUserBody = {
  user: RegisterUserFields
}

export schema LoginUserFields = from ts<LoginUserRaw>

export schema LoginUserBody = {
  user: LoginUserFields
}

export schema UpdateUserFields = from ts<UpdateUserRaw>

export schema UpdateUserBody = {
  user: UpdateUserFields
}

export schema NewArticleFields = from ts<NewArticleRaw>

export schema NewArticleBody = {
  article: NewArticleFields
}

export schema UpdateArticleFields = from ts<UpdateArticleRaw>

export schema UpdateArticleBody = {
  article: UpdateArticleFields
}

export schema NewCommentFields = from ts<NewCommentRaw>

export schema NewCommentBody = {
  comment: NewCommentFields
}
