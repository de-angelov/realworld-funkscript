// Page results and decoders for the shared RealWorld API contract.
import { Array as Arr, Option, Record, Schema } from "effect"
import {
  Article, ArticleListResponse, ArticleResponse, Comment, CommentResponse,
  CommentsResponse, ErrorResponse, Profile, ProfileResponse, TagsResponse,
  User, UserResponse
} from "../../../common/contract.fun"

export schema PageData =
  | FeedData(list: ArticleListResponse, tags: Array<String>)
  | ProfileData(profile: Profile, list: ArticleListResponse)
  | ArticleData(article: Article, comments: Array<Comment>)
  | EditorData(article: Article)

export decodeUser = (body: String): Option<User> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(UserResponse))(body)
  |> Option.map((decoded) => decoded.user)

export decodeProfile = (body: String): Option<Profile> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(ProfileResponse))(body)
  |> Option.map((decoded) => decoded.profile)

export decodeArticle = (body: String): Option<Article> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(ArticleResponse))(body)
  |> Option.map((decoded) => decoded.article)
  |> Option.filter((article) => Option.isSome(article.body))

export decodeArticles = Schema.decodeUnknownOption(Schema.fromJsonString(ArticleListResponse))

export decodeComment = (body: String): Option<Comment> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(CommentResponse))(body)
  |> Option.map((decoded) => decoded.comment)

export decodeComments = (body: String): Option<Array<Comment>> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(CommentsResponse))(body)
  |> Option.map((decoded) => decoded.comments)

export decodeTags = (body: String): Option<Array<String>> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(TagsResponse))(body)
  |> Option.map((decoded) => decoded.tags)

parseErrors = (body: String): Array<String> =>
  Schema.decodeUnknownOption(Schema.fromJsonString(ErrorResponse))(body)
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
