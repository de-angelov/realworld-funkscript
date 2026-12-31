import { Schema } from "effect"
import { CommentId } from "../../../common/ids.fun"
import { AppRoute } from "./routes.fun"
import { Article, Comment, Profile, User } from "../../../common/contract.fun"
import { PageData } from "./types.fun"

export schema AccountField = "loginEmail" | "loginPassword" | "registerUsername" | "registerEmail" | "registerPassword" | "settingsUsername" | "settingsEmail" | "settingsBio" | "settingsImage" | "settingsPassword"

export schema AccountMessage =
  | AccountFieldChanged(field: AccountField, value: String)
  | CurrentUserLoaded(user: User)
  | CurrentUserFailed
  | SubmittedLogin
  | SubmittedRegister
  | SubmittedSettings
  | AuthSucceeded(user: User)
  | AuthFailed(message: String)
  | SettingsSucceeded(user: User)
  | SettingsFailed(message: String)
  | LoggedOut

export schema EditorField = "editorTitle" | "editorDescription" | "editorBody" | "editorTagInput"

export schema EditorMessage =
  | EditorFieldChanged(field: EditorField, value: String)
  | AddedEditorTag
  | RemovedEditorTag(tag: String)
  | SubmittedArticle
  | ArticleSaved(article: Article)
  | ArticleFailed(message: String)

export schema ArticleMessage =
  | CommentBodyChanged(body: String)
  | SubmittedComment
  | ClickedDeleteArticle(slug: String)
  | ClickedDeleteComment(id: CommentId)
  | ArticleDeleted
  | CommentAdded(slug: String, comment: Comment)
  | CommentDeleted(slug: String, id: CommentId)
  | ArticleActionFailed(message: String)

export schema SocialMessage =
  | ClickedFavorite(slug: String, favorited: Boolean)
  | ClickedFollow(username: String, following: Boolean)
  | FavoriteUpdated(article: Article)
  | FollowUpdated(profile: Profile)
  | SocialActionFailed(message: String)

export schema AppMessage =
  | ChangedRoute(route: AppRoute)
  | PageLoaded(requestId: Number, page: PageData)
  | PageFailed(requestId: Number, message: String)
  | AccountEvent(message: AccountMessage)
  | EditorEvent(message: EditorMessage)
  | ArticleEvent(message: ArticleMessage)
  | SocialEvent(message: SocialMessage)
  | Ignored

export AppMessageSchema = Schema.Union([
  Schema.TaggedStruct("ChangedRoute", { route: AppRoute })
  Schema.TaggedStruct("PageLoaded", { requestId: Schema.Number, page: PageData })
  Schema.TaggedStruct("PageFailed", { requestId: Schema.Number, message: Schema.String })
  Schema.TaggedStruct("AccountEvent", { message: AccountMessage })
  Schema.TaggedStruct("EditorEvent", { message: EditorMessage })
  Schema.TaggedStruct("ArticleEvent", { message: ArticleMessage })
  Schema.TaggedStruct("SocialEvent", { message: SocialMessage })
  Schema.TaggedStruct("Ignored", {})
])
