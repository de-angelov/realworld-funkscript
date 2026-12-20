// Tagged messages for the Conduit SPA state machine.
import { AppRoute } from "./routes.fun"
import { Article, Comment, PageData, Profile, User } from "./types.fun"

export schema AppMessage =
  | ChangedRoute(route: AppRoute)
  | PageLoaded(page: PageData)
  | PageFailed(routeKey: String, message: String)
  | CurrentUserLoaded(user: User)
  | CurrentUserFailed
  | FieldChanged(field: String, value: String)
  | SubmittedLogin
  | SubmittedRegister
  | SubmittedSettings
  | SubmittedArticle
  | SubmittedComment
  | ClickedFavorite(slug: String)
  | ClickedFollow(username: String)
  | ClickedDeleteArticle(slug: String)
  | ClickedDeleteComment(id: Number)
  | AddedEditorTag
  | RemovedEditorTag(tag: String)
  | AuthSucceeded(user: User, token: String)
  | AuthFailed(message: String)
  | SettingsSucceeded(user: User)
  | SettingsFailed(message: String)
  | ArticleSaved(article: Article)
  | ArticleFailed(message: String)
  | ArticleDeleted
  | FavoriteUpdated(article: Article)
  | FollowUpdated(profile: Profile)
  | CommentAdded(comment: Comment)
  | CommentFailed(message: String)
  | CommentDeleted(id: Number)
  | ActionFailed(message: String)
  | Ignored
  | LoggedOut
