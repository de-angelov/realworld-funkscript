import { Schema } from "effect";
import { UiSchema } from "effect/ui";
import { AppRoute } from "./routes.js";
import { Article, Comment, PageData, Profile, User } from "./types.js";

export const FieldName = Schema.Literals([
  "loginEmail",
  "loginPassword",
  "registerUsername",
  "registerEmail",
  "registerPassword",
  "settingsUsername",
  "settingsEmail",
  "settingsBio",
  "settingsImage",
  "settingsPassword",
  "editorTitle",
  "editorDescription",
  "editorBody",
  "editorTagInput",
  "commentBody"
]);
export type FieldName = typeof FieldName.Type;

export const AppMessage = UiSchema.TaggedEnum({
  ChangedRoute: { route: AppRoute },
  PageLoaded: { page: PageData },
  PageFailed: { routeKey: Schema.String, message: Schema.String },
  CurrentUserLoaded: { user: User },
  CurrentUserFailed: {},
  FieldChanged: { field: FieldName, value: Schema.String },
  SubmittedLogin: {},
  SubmittedRegister: {},
  SubmittedSettings: {},
  SubmittedArticle: {},
  SubmittedComment: {},
  ClickedFavorite: { slug: Schema.String },
  ClickedFollow: { username: Schema.String },
  ClickedDeleteArticle: { slug: Schema.String },
  ClickedDeleteComment: { id: Schema.Number },
  AddedEditorTag: {},
  RemovedEditorTag: { tag: Schema.String },
  AuthSucceeded: { user: User, token: Schema.String },
  AuthFailed: { message: Schema.String },
  SettingsSucceeded: { user: User },
  SettingsFailed: { message: Schema.String },
  ArticleSaved: { article: Article },
  ArticleFailed: { message: Schema.String },
  ArticleDeleted: {},
  FavoriteUpdated: { article: Article },
  FollowUpdated: { profile: Profile },
  CommentAdded: { comment: Comment },
  CommentFailed: { message: Schema.String },
  CommentDeleted: { id: Schema.Number },
  ActionFailed: { message: Schema.String },
  LoggedOut: {}
});

export type AppMessage = typeof AppMessage.Type;
