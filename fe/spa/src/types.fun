// Shared domain records and API JSON decoders for the Conduit SPA.
import { Array as Arr, Effect, Option, Record, Schema } from "effect"
import {
  RawArticle,
  RawArticleListResponse,
  RawArticleResponse,
  RawComment,
  RawCommentResponse,
  RawCommentsResponse,
  RawErrorResponse,
  RawProfile,
  RawProfileResponse,
  RawTagsResponse,
  RawUser,
  RawUserResponse
} from "../../../common/contract.fun"


export schema Profile = {
  username: String
  bio: Option<String>
  image: Option<String>
  following: Boolean
}

export schema User = {
  username: String
  email: String
  bio: Option<String>
  image: Option<String>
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
  id: Number
  body: String
  createdAt: String
  updatedAt: String
  author: Profile
}

export schema PageData = {
  routeKey: String
  articles: Array<Article>
  articlesCount: Number
  tags: Array<String>
  article: Option<Article>
  comments: Array<Comment>
  profile: Option<Profile>
}

export schema ArticleListData = {
  articles: Array<Article>
  articlesCount: Number
}

optionalText = (value: JSNullish<String>): Option<String> =>
  match value
    | Success(text) => Option.some(text)
    | Failure(_) => Option.none()

export toProfile = (raw: RawProfile): Profile => ({
  username: raw.username
  bio: optionalText(raw.bio)
  image: optionalText(raw.image)
  following: raw.following
})

export toUser = (raw: RawUser): User => ({
  username: raw.username
  email: raw.email
  bio: optionalText(raw.bio)
  image: optionalText(raw.image)
  token: raw.token
})

export toArticle = (raw: RawArticle): Article => ({
  slug: raw.slug
  title: raw.title
  description: raw.description
  body: raw.body
  tagList: raw.tagList
  createdAt: raw.createdAt
  updatedAt: raw.updatedAt
  favorited: raw.favorited
  favoritesCount: raw.favoritesCount
  author: toProfile(raw.author)
})

export toComment = (raw: RawComment): Comment => ({
  id: raw.id
  body: raw.body
  createdAt: raw.createdAt
  updatedAt: raw.updatedAt
  author: toProfile(raw.author)
})

export decodeUser = (body: String): Option<User> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(RawUserResponse))(body)
  |> Option.map((decoded) => toUser(decoded.user))

export decodeProfile = (body: String): Option<Profile> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(RawProfileResponse))(body)
  |> Option.map((decoded) => toProfile(decoded.profile))

export decodeArticle = (body: String): Option<Article> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(RawArticleResponse))(body)
  |> Option.map((decoded) => toArticle(decoded.article))

export decodeArticles = (body: String): Option<ArticleListData> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(RawArticleListResponse))(body)
  |> Option.map((decoded) => ({
    articles: decoded.articles |> map(toArticle)
    articlesCount: decoded.articlesCount
  }))

export decodeComment = (body: String): Option<Comment> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(RawCommentResponse))(body)
  |> Option.map((decoded) => toComment(decoded.comment))

export decodeComments = (body: String): Option<Array<Comment>> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(RawCommentsResponse))(body)
  |> Option.map((decoded) => decoded.comments |> map(toComment))

export decodeTags = (body: String): Option<Array<String>> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(RawTagsResponse))(body)
  |> Option.map((decoded) => decoded.tags)

parseErrors = (body: String): Array<String> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(RawErrorResponse))(body)
  |> match
    | Some(decoded) => Arr.flatten(Record.values(decoded.errors))
    | None => []

export errorMessage = (status: Number, body: String): String =>
  messages = parseErrors(body)
  match messages.length > 0
    | true => messages |> join(", ")
    | false => match status
        | 0 => "Network error. Please try again."
        | 401 => "Invalid email or password."
        | 403 => "You are not allowed to do that."
        | 404 => "Not found."
        | 409 => "That resource already exists."
        | _ => "Request failed ({status})."
