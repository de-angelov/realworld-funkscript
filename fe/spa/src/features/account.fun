import { Command, Component } from "effect/ui"
import { clearStoredToken, readStoredToken, request, storeToken, storeTokenIfPresent, toJson } from "../api.fun"
import { AccountEvent, AccountField, AccountMessage, AppMessage, AuthFailed, AuthSucceeded, CurrentUserFailed, CurrentUserLoaded, SettingsFailed, SettingsSucceeded } from "../messages.fun"
import { AppModel, AppProps, AppUpdate, initialModel } from "../model.fun"
import { loadCommandFor } from "../page-load.fun"
import { AppRoute, homeCommand, loginCommand, profileCommand, requiresAuth } from "../routes.fun"
import { User, decodeUser, emptyUser, errorMessage } from "../types.fun"

schema AppInit = Component.Init<AppModel, AppMessage, Never, AppProps>

schema CurrentUserArgs = {
  token: String
}

schema LoginArgs = {
  email: String
  password: String
}

schema RegisterArgs = {
  username: String
  email: String
  password: String
}

schema UpdateSettingsArgs = {
  token: String
  username: String
  email: String
  bio: String
  image: String
  password: String
}

LoadCurrentUser = Command.make("LoadCurrentUser", { args: CurrentUserArgs }, (args) =>
  effect {
    result <- request("GET", "/api/user", args.token, "")
    message =
      match result.ok
        | false => CurrentUserFailed
        | true => match decodeUser(result.body)
          | Some(user) => CurrentUserLoaded(user)
          | None => CurrentUserFailed
    => AccountEvent(message)
  }
)

authResult = (ok: Boolean, status: Number, body: String): AccountMessage =>
  match ok
    | false => AuthFailed(errorMessage(status, body))
    | true => match decodeUser(body)
      | Some(user) => AuthSucceeded(user, user.token)
      | None => AuthFailed("Invalid response from server.")

Login = Command.make("Login", { args: LoginArgs }, (args) =>
  effect {
    result <- request("POST", "/api/users/login", "", toJson({ user: { email: args.email, password: args.password } }))
    => AccountEvent(authResult(result.ok, result.status, result.body))
  }
)

Register = Command.make("Register", { args: RegisterArgs }, (args) =>
  effect {
    result <- request("POST", "/api/users", "", toJson({
      user: {
        username: args.username
        email: args.email
        password: args.password
      }
    }))
    => AccountEvent(authResult(result.ok, result.status, result.body))
  }
)

UpdateSettings = Command.make("UpdateSettings", { args: UpdateSettingsArgs }, (args) =>
  effect {
    base = {
      username: args.username
      email: args.email
      bio: args.bio
      image: args.image
    }
    user =
      match args.password
        | "" => base
        | password => { ...base, password }
    bodyJson = toJson({ user })
    result <- request("PUT", "/api/user", args.token, bodyJson)
    message =
      match result.ok
        | false => SettingsFailed(errorMessage(result.status, result.body))
        | true => match decodeUser(result.body)
          | Some(user) => SettingsSucceeded(user)
          | None => SettingsFailed("Invalid response from server.")
    => AccountEvent(message)
  }
)

export fillSettingsFromUser = (model: AppModel, user: User): AppModel => ({
  ...model
  settingsUsername: user.username
  settingsEmail: user.email
  settingsBio: user.bio
  settingsImage: user.image
  settingsPassword: ""
})

initEmptyToken = (step: AppInit, route: AppRoute, model: AppModel) =>
  ready = { ...model, authReady: true }
  => match requiresAuth(route)
    | true =>
        step.set({ ...ready, loading: false }).run(Command.asNoop(loginCommand()))
    | false => match loadCommandFor(route, "")
      | Some(command) => step.set(ready).run(command)
      | None => step.set({ ...ready, loading: false })

export initApp = (step: AppInit) =>
  route = step.props.route
  token = readStoredToken()
  model = initialModel(route, token)
  => match token
    | "" => initEmptyToken(step, route, model)
    | _ => step.set(model).run(LoadCurrentUser.make({ token }))

handleCurrentUserLoaded = (step: AppUpdate, user: User) =>
  storeToken(user.token)
  model = step.model
  base = {
    ...model
    token: user.token
    user
    authenticated: true
    authReady: true
    loading: false
  }
  next =
    match model.route
      | { _tag: "Settings" } => fillSettingsFromUser(base, user)
      | _ => base
  => match loadCommandFor(model.route, user.token)
    | None => step.set(next)
    | Some(command) => step.set(next).run(command)

handleCurrentUserFailed = (step: AppUpdate) =>
  clearStoredToken()
  model = step.model
  base = {
    ...model
    token: ""
    user: emptyUser()
    authenticated: false
    authReady: true
    loading: false
  }
  => match requiresAuth(model.route)
    | true => step.set(base).run(Command.asNoop(loginCommand()))
    | false => match loadCommandFor(model.route, "")
      | None => step.set(base)
      | Some(command) => step.set(base).run(command)

handleAuthSucceeded = (step: AppUpdate, user: User, token: String) =>
  storeToken(token)
  model = step.model
  next = {
    ...model
    token
    user
    authenticated: true
    authReady: true
    errors: []
    loading: true
    loginPassword: ""
    registerPassword: ""
  }
  => step.set(next).run(Command.asNoop(homeCommand()))

handleSettingsSucceeded = (step: AppUpdate, user: User) =>
  model = step.model
  token =
    match user.token #= ""
      | true => model.token
      | false => user.token
  storeTokenIfPresent(user.token)
  nextUser = { ...user, token }
  => step.set({
    ...model
    user: nextUser
    token
    errors: []
  }).run(Command.asNoop(profileCommand(user.username)))

handleSubmittedLogin = (step: AppUpdate) =>
  step.evolve({ errors: [] }).run(Login.make({
    email: step.model.loginEmail
    password: step.model.loginPassword
  }))

handleSubmittedRegister = (step: AppUpdate) =>
  model = step.model
  command = Register.make({
    username: model.registerUsername
    email: model.registerEmail
    password: model.registerPassword
  })
  => step.evolve({ errors: [] }).run(command)

handleSubmittedSettings = (step: AppUpdate) =>
  model = step.model
  command = UpdateSettings.make({
    token: model.token
    username: model.settingsUsername
    email: model.settingsEmail
    bio: model.settingsBio
    image: model.settingsImage
    password: model.settingsPassword
  })
  => step.evolve({ errors: [] }).run(command)

handleLoggedOut = (step: AppUpdate) =>
  model = step.model
  clearStoredToken()
  next = {
    ...model
    token: ""
    user: emptyUser()
    authenticated: false
    authReady: true
    errors: []
  }
  => step.set(next).run(Command.asNoop(homeCommand()))

updateAccountField = (step: AppUpdate, field: AccountField, value: String) =>
  match field
    | "loginEmail" => step.evolve({ loginEmail: value, errors: [] })
    | "loginPassword" => step.evolve({ loginPassword: value, errors: [] })
    | "registerUsername" => step.evolve({ registerUsername: value, errors: [] })
    | "registerEmail" => step.evolve({ registerEmail: value, errors: [] })
    | "registerPassword" => step.evolve({ registerPassword: value, errors: [] })
    | "settingsUsername" => step.evolve({ settingsUsername: value, errors: [] })
    | "settingsEmail" => step.evolve({ settingsEmail: value, errors: [] })
    | "settingsBio" => step.evolve({ settingsBio: value, errors: [] })
    | "settingsImage" => step.evolve({ settingsImage: value, errors: [] })
    | "settingsPassword" => step.evolve({ settingsPassword: value, errors: [] })

export updateAccount = (step: AppUpdate, message: AccountMessage) =>
  match message
    | AccountFieldChanged(field, value) => updateAccountField(step, field, value)
    | CurrentUserLoaded(user) => handleCurrentUserLoaded(step, user)
    | CurrentUserFailed => handleCurrentUserFailed(step)
    | SubmittedLogin => handleSubmittedLogin(step)
    | SubmittedRegister => handleSubmittedRegister(step)
    | SubmittedSettings => handleSubmittedSettings(step)
    | AuthSucceeded(user, token) => handleAuthSucceeded(step, user, token)
    | AuthFailed(failure) => step.evolve({ errors: [failure] })
    | SettingsFailed(failure) => step.evolve({ errors: [failure] })
    | SettingsSucceeded(user) => handleSettingsSucceeded(step, user)
    | LoggedOut => handleLoggedOut(step)
