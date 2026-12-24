// SPA model schema and initial state.
import { Option } from "effect"
import { Component } from "effect/ui"
import { AppMessage } from "./messages.fun"
import { AppRoute } from "./routes.fun"
import { Article, Comment, Profile, User } from "../../../common/contract.fun"

export schema AuthState =
  | CheckingSession
  | Guest
  | SignedIn(user: User)

export schema PageState =
  | Loading
  | Ready
  | LoadError(message: String)

export tokenOf = (auth: AuthState): String =>
  match auth
    | SignedIn(user) => user.token
    | CheckingSession => ""
    | Guest => ""

export schema AppModel = {
  route: AppRoute
  auth: AuthState
  requestId: Number
  pageState: PageState
  errors: Array<String>
  articles: Array<Article>
  articlesCount: Number
  tags: Array<String>
  article: Option<Article>
  comments: Array<Comment>
  profile: Option<Profile>
  loginEmail: String
  loginPassword: String
  registerUsername: String
  registerEmail: String
  registerPassword: String
  settingsUsername: String
  settingsEmail: String
  settingsBio: String
  settingsImage: String
  settingsPassword: String
  editorSlug: String
  editorTitle: String
  editorDescription: String
  editorBody: String
  editorTagInput: String
  editorTags: Array<String>
  commentBody: String
}

export schema AppProps = {
  route: AppRoute
}

export initialModel = (route: AppRoute): AppModel => ({
  route
  auth: CheckingSession
  requestId: 0
  pageState: Loading
  errors: []
  articles: []
  articlesCount: 0
  tags: []
  article: Option.none()
  comments: []
  profile: Option.none()
  loginEmail: ""
  loginPassword: ""
  registerUsername: ""
  registerEmail: ""
  registerPassword: ""
  settingsUsername: ""
  settingsEmail: ""
  settingsBio: ""
  settingsImage: ""
  settingsPassword: ""
  editorSlug: ""
  editorTitle: ""
  editorDescription: ""
  editorBody: ""
  editorTagInput: ""
  editorTags: []
  commentBody: ""
})

export schema AppUpdate = Component.Update<AppModel, AppMessage, Never, AppProps>
