// Typed page payloads.
import { Schema } from "effect"
import { Article, ArticleListResponse, Comment, Profile } from "../../../common/contract.fun"
import { AppRoute } from "./routes.fun"

export schema RouteValue = AppRoute |> Schema.annotate({})

export schema PageData =
  | FeedData(list: ArticleListResponse, tags: Array<String>)
  | ProfileData(profile: Profile, list: ArticleListResponse)
  | ArticleData(article: Article, comments: Array<Comment>)
  | EditorData(article: Article)
