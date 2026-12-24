// Typed page payloads.
import {
  Article, ArticleListResponse, Comment, Profile
} from "../../../common/contract.fun"

export schema PageData =
  | FeedData(list: ArticleListResponse, tags: Array<String>)
  | ProfileData(profile: Profile, list: ArticleListResponse)
  | ArticleData(article: Article, comments: Array<Comment>)
  | EditorData(article: Article)
