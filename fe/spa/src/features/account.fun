import { Command, Component } from "effect/ui"
import { callApi, memberHeaders, clearStoredToken, readStoredToken, storeToken } from "../api.fun"
import { AccountEvent, AccountField, AccountMessage, AppMessage, AuthFailed, AuthSucceeded, CurrentUserFailed, CurrentUserLoaded, SettingsFailed, SettingsSucceeded } from "../messages.fun"
import { AppModel, AppProps, AppUpdate, initialModel, Guest, SignedIn, Ready, Loading, tokenOf } from "../model.fun"
import { loadCommandFor } from "../page-load.fun"
import { AppRoute, homeCommand, loginCommand, profileCommand, requiresAuth } from "../routes.fun"
import { SessionToken, User } from "../../../../common/contract.fun"

schema AppInit = Component.Init<AppModel, AppMessage, Never, AppProps>

schema UpdateSettingsArgs = {
  token: SessionToken
  username: String
  email: String
  bio: String
  image: String
  password: String
}

schema RegisterArgs = UpdateSettingsArgs |> pick(["username", "email", "password"])

schema LoginArgs = RegisterArgs |> pick(["email", "password"])

LoadCurrentUser = Command.make("LoadCurrentUser", { args: schema { token: SessionToken } }, (args) =>
  callApi(
    (api) => api.currentUser({ headers: memberHeaders(args.token) }),
    (response) => AccountEvent(CurrentUserLoaded(response.user)),
    (_) => AccountEvent(CurrentUserFailed)
  )
)

Login = Command.make("Login", { args: LoginArgs }, (args) =>
  callApi(
    (api) => api.login({ payload: { user: args } }),
    (response) => AccountEvent(AuthSucceeded(response.user)),
    (message) => AccountEvent(AuthFailed(message))
  )
)

Register = Command.make("Register", { args: RegisterArgs }, (args) =>
  callApi(
    (api) => api.register({ payload: { user: args } }),
    (response) => AccountEvent(AuthSucceeded(response.user)),
    (message) => AccountEvent(AuthFailed(message))
  )
)

UpdateSettings = Command.make("UpdateSettings", { args: UpdateSettingsArgs }, (args) =>
  base = {
    username: args.username
    email: args.email
    bio: args.bio
    image: args.image
  }
  user = match args.password
    | "" => base
    | password => { ...base, password }
  => callApi(
    (api) => api.updateUser({ headers: memberHeaders(args.token), payload: { user } }),
    (response) => AccountEvent(SettingsSucceeded(response.user)),
    (message) => AccountEvent(SettingsFailed(message))
  )
)

export fillSettingsFromUser = (model: AppModel, user: User): AppModel => ({
  ...model
  settings: {
    username: user.username
    email: user.email
    bio: user.bio |> getOrElse(() => "")
    image: user.image |> getOrElse(() => "")
    password: ""
  }
})

initEmptyToken = (step: AppInit, route: AppRoute, model: AppModel) =>
  ready = { ...model, auth: Guest }
  => match requiresAuth(route)
    | true =>
        step.set({ ...ready, pageState: Ready }).run(loginCommand())
    | false => match loadCommandFor(ready)
      | Some(command) => step.set(ready).run(command)
      | None => step.set({ ...ready, pageState: Ready })

export initApp = (step: AppInit) =>
  route = step.props.route
  token = readStoredToken()
  model = initialModel(route)
  => match token
    | None => initEmptyToken(step, route, model)
    | Some(value) => step.set(model).run(LoadCurrentUser.make({ token: value }))

handleCurrentUserLoaded = (step: AppUpdate, user: User) =>
  storeToken(user.token)
  model = step.model
  base = {
    ...model
    auth: SignedIn(user)
    pageState: Ready
  }
  next =
    match model.route
      | Settings => fillSettingsFromUser(base, user)
      | _ => base
  => match loadCommandFor(next)
    | None => step.set(next)
    | Some(command) => step.set({ ...next, pageState: Loading }).run(command)

handleCurrentUserFailed = (step: AppUpdate) =>
  clearStoredToken()
  model = step.model
  base = {
    ...model
    auth: Guest
    pageState: Ready
  }
  => match requiresAuth(model.route)
    | true => step.set(base).run(loginCommand())
    | false => match loadCommandFor(base)
      | None => step.set(base)
      | Some(command) => step.set({ ...base, pageState: Loading }).run(command)

handleAuthSucceeded = (step: AppUpdate, user: User) =>
  storeToken(user.token)
  next = {
    ...step.model
    auth: SignedIn(user)
    errors: []
    pageState: Loading
    login.password: ""
    register.password: ""
  }
  => step.set(next).run(homeCommand())

handleSettingsSucceeded = (step: AppUpdate, user: User) =>
  model = step.model
  storeToken(user.token)
  => step.set({
    ...model
    auth: SignedIn(user)
    errors: []
  }).run(profileCommand(user.username))

handleSubmittedLogin = (step: AppUpdate) =>
  step.evolve({ errors: [] }).run(Login.make(step.model.login))

handleSubmittedRegister = (step: AppUpdate) =>
  step.evolve({ errors: [] }).run(Register.make(step.model.register))

handleSubmittedSettings = (step: AppUpdate) =>
  model = step.model
  => match tokenOf(model.auth)
    | None => model
    | Some(token) => step.evolve({ errors: [] }).run(UpdateSettings.make({ token, ...model.settings }))

handleLoggedOut = (step: AppUpdate) =>
  model = step.model
  clearStoredToken()
  next = {
    ...model
    auth: Guest
    requestId: model.requestId + 1
    errors: []
  }
  => step.set(next).run(homeCommand())

updateAccountField = (step: AppUpdate, field: AccountField, value: String) =>
  model = step.model
  => match field
    | "loginEmail" => step.set({ ...model, login.email: value, errors: [] })
    | "loginPassword" => step.set({ ...model, login.password: value, errors: [] })
    | "registerUsername" => step.set({ ...model, register.username: value, errors: [] })
    | "registerEmail" => step.set({ ...model, register.email: value, errors: [] })
    | "registerPassword" => step.set({ ...model, register.password: value, errors: [] })
    | "settingsUsername" => step.set({ ...model, settings.username: value, errors: [] })
    | "settingsEmail" => step.set({ ...model, settings.email: value, errors: [] })
    | "settingsBio" => step.set({ ...model, settings.bio: value, errors: [] })
    | "settingsImage" => step.set({ ...model, settings.image: value, errors: [] })
    | "settingsPassword" => step.set({ ...model, settings.password: value, errors: [] })

export updateAccount = (step: AppUpdate, message: AccountMessage) =>
  match message
    | AccountFieldChanged(field, value) => updateAccountField(step, field, value)
    | CurrentUserLoaded(user) => handleCurrentUserLoaded(step, user)
    | CurrentUserFailed => handleCurrentUserFailed(step)
    | SubmittedLogin => handleSubmittedLogin(step)
    | SubmittedRegister => handleSubmittedRegister(step)
    | SubmittedSettings => handleSubmittedSettings(step)
    | AuthSucceeded(user) => handleAuthSucceeded(step, user)
    | AuthFailed(failure) => step.evolve({ errors: [failure] })
    | SettingsFailed(failure) => step.evolve({ errors: [failure] })
    | SettingsSucceeded(user) => handleSettingsSucceeded(step, user)
    | LoggedOut => handleLoggedOut(step)
