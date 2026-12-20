import { Option, Schema } from "effect";

const NullableString = Schema.NullOr(Schema.String);

const RawProfile = Schema.Struct({
  username: Schema.String,
  bio: NullableString,
  image: NullableString,
  following: Schema.Boolean
});

const RawUser = Schema.Struct({
  username: Schema.String,
  email: Schema.String,
  bio: NullableString,
  image: NullableString,
  token: Schema.String
});

const RawArticle = Schema.Struct({
  slug: Schema.String,
  title: Schema.String,
  description: Schema.String,
  body: Schema.optional(Schema.String),
  tagList: Schema.Array(Schema.String),
  createdAt: Schema.String,
  updatedAt: Schema.String,
  favorited: Schema.Boolean,
  favoritesCount: Schema.Number,
  author: RawProfile
});

const RawComment = Schema.Struct({
  id: Schema.Number,
  body: Schema.String,
  createdAt: Schema.String,
  updatedAt: Schema.String,
  author: RawProfile
});

const RawUserResponse = Schema.Struct({ user: RawUser });
const RawProfileResponse = Schema.Struct({ profile: RawProfile });
const RawArticleResponse = Schema.Struct({ article: RawArticle });
const RawArticleListResponse = Schema.Struct({
  articles: Schema.Array(RawArticle),
  articlesCount: Schema.Number
});
const RawCommentResponse = Schema.Struct({ comment: RawComment });
const RawCommentsResponse = Schema.Struct({ comments: Schema.Array(RawComment) });
const RawTagsResponse = Schema.Struct({ tags: Schema.Array(Schema.String) });
const RawErrorResponse = Schema.Struct({
  errors: Schema.Record(Schema.String, Schema.Array(Schema.String))
});

// Normalized records used by the SPA model (nullable API fields become "").
export const Profile = Schema.Struct({
  username: Schema.String,
  bio: Schema.String,
  image: Schema.String,
  following: Schema.Boolean
});
export type Profile = typeof Profile.Type;

export const User = Schema.Struct({
  username: Schema.String,
  email: Schema.String,
  bio: Schema.String,
  image: Schema.String,
  token: Schema.String
});
export type User = typeof User.Type;

export const Article = Schema.Struct({
  slug: Schema.String,
  title: Schema.String,
  description: Schema.String,
  body: Schema.String,
  tagList: Schema.Array(Schema.String),
  createdAt: Schema.String,
  updatedAt: Schema.String,
  favorited: Schema.Boolean,
  favoritesCount: Schema.Number,
  author: Profile
});
export type Article = typeof Article.Type;

export const Comment = Schema.Struct({
  id: Schema.Number,
  body: Schema.String,
  createdAt: Schema.String,
  updatedAt: Schema.String,
  author: Profile
});
export type Comment = typeof Comment.Type;

export const PageData = Schema.Struct({
  routeKey: Schema.String,
  articles: Schema.Array(Article),
  articlesCount: Schema.Number,
  tags: Schema.Array(Schema.String),
  article: Article,
  comments: Schema.Array(Comment),
  profile: Profile
});
export type PageData = typeof PageData.Type;

export const emptyProfile = (): Profile => ({
  username: "",
  bio: "",
  image: "",
  following: false
});

export const emptyUser = (): User => ({
  username: "",
  email: "",
  bio: "",
  image: "",
  token: ""
});

export const emptyArticle = (): Article => ({
  slug: "",
  title: "",
  description: "",
  body: "",
  tagList: [],
  createdAt: "",
  updatedAt: "",
  favorited: false,
  favoritesCount: 0,
  author: emptyProfile()
});

const text = (value: string | null | undefined): string => value ?? "";

export const toProfile = (raw: typeof RawProfile.Type): Profile => ({
  username: raw.username,
  bio: text(raw.bio),
  image: text(raw.image),
  following: raw.following
});

export const toUser = (raw: typeof RawUser.Type): User => ({
  username: raw.username,
  email: raw.email,
  bio: text(raw.bio),
  image: text(raw.image),
  token: raw.token
});

export const toArticle = (raw: typeof RawArticle.Type): Article => ({
  slug: raw.slug,
  title: raw.title,
  description: raw.description,
  body: raw.body ?? "",
  tagList: raw.tagList,
  createdAt: raw.createdAt,
  updatedAt: raw.updatedAt,
  favorited: raw.favorited,
  favoritesCount: raw.favoritesCount,
  author: toProfile(raw.author)
});

export const toComment = (raw: typeof RawComment.Type): Comment => ({
  id: raw.id,
  body: raw.body,
  createdAt: raw.createdAt,
  updatedAt: raw.updatedAt,
  author: toProfile(raw.author)
});

export const decodeUser = (body: string): User | undefined => {
  const result = Schema.decodeUnknownOption(Schema.fromJsonString(RawUserResponse))(body);
  return Option.isSome(result) ? toUser(result.value.user) : undefined;
};

export const decodeProfile = (body: string): Profile | undefined => {
  const result = Schema.decodeUnknownOption(Schema.fromJsonString(RawProfileResponse))(body);
  return Option.isSome(result) ? toProfile(result.value.profile) : undefined;
};

export const decodeArticle = (body: string): Article | undefined => {
  const result = Schema.decodeUnknownOption(Schema.fromJsonString(RawArticleResponse))(body);
  return Option.isSome(result) ? toArticle(result.value.article) : undefined;
};

export const decodeArticles = (
  body: string
): { articles: ReadonlyArray<Article>; articlesCount: number } | undefined => {
  const result = Schema.decodeUnknownOption(Schema.fromJsonString(RawArticleListResponse))(body);
  return Option.isSome(result)
    ? {
        articles: result.value.articles.map(toArticle),
        articlesCount: result.value.articlesCount
      }
    : undefined;
};

export const decodeComment = (body: string): Comment | undefined => {
  const result = Schema.decodeUnknownOption(Schema.fromJsonString(RawCommentResponse))(body);
  return Option.isSome(result) ? toComment(result.value.comment) : undefined;
};

export const decodeComments = (body: string): ReadonlyArray<Comment> | undefined => {
  const result = Schema.decodeUnknownOption(Schema.fromJsonString(RawCommentsResponse))(body);
  return Option.isSome(result) ? result.value.comments.map(toComment) : undefined;
};

export const decodeTags = (body: string): ReadonlyArray<string> | undefined => {
  const result = Schema.decodeUnknownOption(Schema.fromJsonString(RawTagsResponse))(body);
  return Option.isSome(result) ? result.value.tags : undefined;
};

export const parseErrors = (body: string): ReadonlyArray<string> => {
  const result = Schema.decodeUnknownOption(Schema.fromJsonString(RawErrorResponse))(body);
  return Option.isSome(result) ? Object.values(result.value.errors).flat() : [];
};

export const errorMessage = (status: number, body: string): string => {
  const messages = parseErrors(body);
  if (messages.length > 0) return messages.join(", ");
  if (status === 0) return "Network error. Please try again.";
  if (status === 401) return "Invalid email or password.";
  if (status === 403) return "You are not allowed to do that.";
  if (status === 404) return "Not found.";
  if (status === 409) return "That resource already exists.";
  return `Request failed (${status}).`;
};
