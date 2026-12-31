// SPA model schema and initial state.
import { Option, Schema } from "effect"
import { Component } from "effect/ui"
import { AppMessage } from "./messages.fun"
import { AppRoute } from "./routes.fun"
import { PageData } from "./types.fun"
import { SessionToken, User } from "../../../common/contract.fun"

export schema AuthState =
  | CheckingSession
  | Guest
  | SignedIn(user: User)

export schema PageState =
  | Loading
  | Ready
  | Loaded(page: PageData)
  | LoadError(message: String)

export tokenOf = (auth: AuthState): Option<SessionToken> =>
  match auth
    | SignedIn(user) => Option.some(user.token)
    | CheckingSession => Option.none()
    | Guest => Option.none()

export schema AppModel = {
  route: AppRoute
  auth: AuthState
  requestId: Number
  pageState: PageState
  errors: Array<String>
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
  editorTitle: ""
  editorDescription: ""
  editorBody: ""
  editorTagInput: ""
  editorTags: []
  commentBody: ""
})

export schema AppUpdate = Component.Update<AppModel, AppMessage, Never, AppProps>

export AppModelSchema = Schema.Struct({
  route: AppRoute
  auth: AuthState
  requestId: Schema.Number
  pageState: PageState
  errors: Schema.Array(Schema.String)
  loginEmail: Schema.String
  loginPassword: Schema.String
  registerUsername: Schema.String
  registerEmail: Schema.String
  registerPassword: Schema.String
  settingsUsername: Schema.String
  settingsEmail: Schema.String
  settingsBio: Schema.String
  settingsImage: Schema.String
  settingsPassword: Schema.String
  editorTitle: Schema.String
  editorDescription: Schema.String
  editorBody: Schema.String
  editorTagInput: Schema.String
  editorTags: Schema.Array(Schema.String)
  commentBody: Schema.String
})
