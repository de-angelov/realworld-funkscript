// SPA model schema and initial state.
import { Option } from "effect"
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

export isSignedIn = (auth: AuthState): Boolean =>
  match auth
    | SignedIn(_) => true
    | CheckingSession | Guest => false

export tokenOf = (auth: AuthState): Option<SessionToken> =>
  match auth
    | SignedIn(user) => Option.some(user.token)
    | CheckingSession | Guest => Option.none()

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

export initialModel = (route: AppRoute): AppModel => {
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
}

export schema AppUpdate = Component.Update<AppModel, AppMessage, Never, AppProps>
