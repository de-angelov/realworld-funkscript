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

export isCurrentUser = (auth: AuthState, username: String): Boolean =>
  match auth
    | SignedIn(user) => user.username #= username
    | CheckingSession | Guest => false

export tokenOf = (auth: AuthState): Option<SessionToken> =>
  match auth
    | SignedIn(user) => Option.some(user.token)
    | CheckingSession | Guest => Option.none()

export schema LoginForm = {
  email: String
  password: String
}

export schema RegisterForm = {
  username: String
  email: String
  password: String
}

export schema SettingsForm = {
  username: String
  email: String
  bio: String
  image: String
  password: String
}

export schema EditorForm = {
  title: String
  description: String
  body: String
  tagInput: String
  tags: Array<String>
}

export emptyLoginForm: LoginForm = { email: "", password: "" }
export emptyRegisterForm: RegisterForm = { username: "", email: "", password: "" }
export emptySettingsForm: SettingsForm = { username: "", email: "", bio: "", image: "", password: "" }
export emptyEditorForm: EditorForm = { title: "", description: "", body: "", tagInput: "", tags: [] }

export schema AppModel = {
  route: AppRoute
  auth: AuthState
  requestId: Number
  pageState: PageState
  errors: Array<String>
  login: LoginForm
  register: RegisterForm
  settings: SettingsForm
  editor: EditorForm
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
  login: emptyLoginForm
  register: emptyRegisterForm
  settings: emptySettingsForm
  editor: emptyEditorForm
  commentBody: ""
}

export schema AppUpdate = Component.Update<AppModel, AppMessage, Never, AppProps>
