// Root Effect UI component: model updates, commands, and rendering.
import { Command, Component, Router } from "effect/ui"
import { Html } from "effect/ui/html"
import {
  AddComment,
  DeleteArticle,
  DeleteComment,
  LoadCurrentUser,
  Login,
  Register,
  SaveArticle,
  ToggleFavorite,
  ToggleFollow,
  UpdateSettings,
  loadCommandFor
} from "./commands.fun"
import { readStoredToken, storeToken, storeTokenIfPresent } from "./api.fun"
import {
  AppMessage,
  AddedEditorTag,
  ActionFailed,
  ArticleDeleted,
  ArticleFailed,
  ArticleSaved,
  AuthFailed,
  AuthSucceeded,
  ChangedRoute,
  ClickedDeleteArticle,
  ClickedDeleteComment,
  ClickedFavorite,
  ClickedFollow,
  CommentAdded,
  CommentDeleted,
  CommentFailed,
  CurrentUserFailed,
  CurrentUserLoaded,
  FavoriteUpdated,
  FieldChanged,
  FollowUpdated,
  Ignored,
  LoggedOut,
  PageFailed,
  PageLoaded,
  RemovedEditorTag,
  SettingsFailed,
  SettingsSucceeded,
  SubmittedArticle,
  SubmittedComment,
  SubmittedLogin,
  SubmittedRegister,
  SubmittedSettings
} from "./messages.fun"
import { AppModel, AppProps, initialModel } from "./model.fun"
import { AppRoute, articleCommand, homeCommand, loginCommand, profileCommand, routeKeyOf } from "./routes.fun"
import { Article, Comment, PageData, Profile, User, emptyUser } from "./types.fun"
import { Navbar, PageContent } from "./views.fun"

ts {
  export type AppUpdate = Component.Update<AppModel, AppMessage, never, AppProps>;
  export type AppInit = Component.Init<AppModel, AppMessage, never, AppProps>;
}

requiresAuth = (route: AppRoute): Boolean =>
  match route
    | { _tag: "Settings" } => true
    | { _tag: "Editor" } => true
    | { _tag: "EditArticle" } => true
    | { _tag: "Home" } =>
        match route.search.feed
          | "following" => true
          | _ => false
    | _ => false

isInfoRoute = (route: AppRoute): Boolean =>
  match route._tag
    | "Login" => true
    | "Register" => true
    | "Settings" => true
    | "NotFound" => true
    | _ => false

updateProfileFields = (profile: Profile, updated: Profile): Profile =>
  match profile.username #= updated.username
    | true => {
        username: updated.username
        bio: updated.bio
        image: updated.image
        following: updated.following
    }
    | false => profile

updateArticleAuthor = (article: Article, updated: Profile): Article =>
  match article.author.username #= updated.username
    | true => { ...article, author: updateProfileFields(article.author, updated) }
    | false => article

favoriteStateOf = (model: AppModel, slug: String): Boolean =>
  match model.article.slug #= slug
    | true => model.article.favorited
    | false => model.articles
        |> findFirst((article) => article.slug #= slug)
        |> match
            | Some(article) => article.favorited
            | None => false

articleAuthorFollowing = (articles: Array<Article>, username: String): Boolean =>
  articles
  |> findFirst((article) => article.author.username #= username)
  |> match
    | Some(article) => article.author.following
    | None => false

followingFromModel = (model: AppModel, username: String): Boolean =>
  match model.article.author.username #= username
    | true => model.article.author.following
    | false => articleAuthorFollowing(model.articles, username)

followingStateOf = (model: AppModel, username: String): Boolean =>
  match model.profile.username #= username
    | true => model.profile.following
    | false => followingFromModel(model, username)

parseTagInput = (raw: String): Array<String> =>
  raw
  |> split(/[,\s]+/)
  |> map((tag) => tag |> trim)
  |> filter((tag) => tag #! "")

addTags = (existing: Array<String>, raw: String): Array<String> =>
  added = parseTagInput(raw)
  extra = added |> filter((tag) => not (existing |> contains(tag)))
  => [ ...existing, ...extra ]

setField = (model: AppModel, field: String, value: String): AppModel =>
  match field
    | "loginEmail" => { ...model, loginEmail: value, errors: [] }
    | "loginPassword" => { ...model, loginPassword: value, errors: [] }
    | "registerUsername" => { ...model, registerUsername: value, errors: [] }
    | "registerEmail" => { ...model, registerEmail: value, errors: [] }
    | "registerPassword" => { ...model, registerPassword: value, errors: [] }
    | "settingsUsername" => { ...model, settingsUsername: value, errors: [] }
    | "settingsEmail" => { ...model, settingsEmail: value, errors: [] }
    | "settingsBio" => { ...model, settingsBio: value, errors: [] }
    | "settingsImage" => { ...model, settingsImage: value, errors: [] }
    | "settingsPassword" => { ...model, settingsPassword: value, errors: [] }
    | "editorTitle" => { ...model, editorTitle: value, errors: [] }
    | "editorDescription" => { ...model, editorDescription: value, errors: [] }
    | "editorBody" => { ...model, editorBody: value, errors: [] }
    | "editorTagInput" => { ...model, editorTagInput: value, errors: [] }
    | "commentBody" => { ...model, commentBody: value, errors: [] }
    | _ => model

fillSettingsFromUser = (model: AppModel, user: User): AppModel => ({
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
        step
          .set({ ...ready, loading: false })
          .run(Command.asNoop(loginCommand()))
    | false => match loadCommandFor(route, "")
        | Some(command) => step.set(ready).run(command)
        | None => step.set({ ...ready, loading: false })

initApp = (step: AppInit) =>
  route = step.props.route
  token = readStoredToken()
  model = initialModel(route, token)
  => match token
    | "" => initEmptyToken(step, route, model)
    | _ => step.set(model).run(LoadCurrentUser.make({ token }))

handleRouteCommand = (step: AppUpdate, route: AppRoute, base: AppModel) =>
  match loadCommandFor(route, step.model.token)
    | None => step.set({ ...base, loading: false })
    | Some(command) => step.set(base).run(command)

handleRouteInfo = (step: AppUpdate, route: AppRoute, base: AppModel) =>
  match isInfoRoute(route)
    | true => step.set({ ...base, loading: false })
    | false => handleRouteCommand(step, route, base)

handleRouteReady = (step: AppUpdate, route: AppRoute, base: AppModel, needsLogin: Boolean) =>
  match needsLogin
    | true => step.set({ ...base, loading: false }).run(loginCommand())
    | false => handleRouteInfo(step, route, base)

handleRouteLoad = (step: AppUpdate, route: AppRoute) =>
  model = step.model
  base = { ...model, route, errors: [], loading: true }
  needsLogin = requiresAuth(route) and not model.authenticated
  => match model.authReady
    | false => step.set(base)
    | true => handleRouteReady(step, route, base, needsLogin)

handleChangedRoute = (step: AppUpdate, route: AppRoute) =>
  model = step.model
  => match route
    | { _tag: "Editor" } =>
        step.set({
          ...model
          route
          errors: []
          loading: false
          editorSlug: ""
          editorTitle: ""
          editorDescription: ""
          editorBody: ""
          editorTagInput: ""
          editorTags: []
        })
    | { _tag: "Settings" } when model.authenticated =>
        step.set(fillSettingsFromUser({ ...model, route, errors: [], loading: false }, model.user))
    | _ => handleRouteLoad(step, route)

handlePageLoaded = (step: AppUpdate, page: PageData) =>
  model = step.model
  valid = page.routeKey #= routeKeyOf(model.route)
  => match valid
    | false => model
    | true =>
        base = {
          ...model
          loading: false
          errors: []
          articles: page.articles
          articlesCount: page.articlesCount
          tags: page.tags
          article: page.article
          comments: page.comments
          profile: page.profile
        }
        match model.route
          | { _tag: "EditArticle" } =>
              step.set({
                ...base
                editorSlug: page.article.slug
                editorTitle: page.article.title
                editorDescription: page.article.description
                editorBody: page.article.body
                editorTagInput: ""
                editorTags: page.article.tagList
              })
          | _ => step.set(base)

handlePageFailed = (step: AppUpdate, routeKey: String, message: String) =>
  model = step.model
  valid = routeKey #= routeKeyOf(model.route)
  => match valid
    | false => model
    | true => step.set({ ...model, loading: false, errors: [message] })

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
  next = match model.route
    | { _tag: "Settings" } => fillSettingsFromUser(base, user)
    | _ => base
  => match loadCommandFor(model.route, user.token)
    | None => step.set(next)
    | Some(command) => step.set(next).run(command)

handleCurrentUserFailed = (step: AppUpdate) =>
  storeToken("")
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
  token = match user.token #= ""
    | true => model.token
    | false => user.token
  storeTokenIfPresent(user.token)
  nextUser = { ...user, token }
  => step
    .set({ ...model, user: nextUser, token, errors: [] })
    .run(Command.asNoop(profileCommand(user.username)))

handleArticleSaved = (step: AppUpdate, article: Article) =>
  model = step.model
  => step
    .set({ ...model, errors: [], article, loading: true })
    .run(Command.asNoop(articleCommand(article.slug)))

handleFavoriteUpdated = (step: AppUpdate, article: Article) =>
  model = step.model
  nextArticle = match model.article.slug #= article.slug
    | true => article
    | false => model.article
  nextArticles = model.articles |> map((item) =>
    match item.slug #= article.slug
      | true => article
      | false => item
  )
  => step.set({ ...model, article: nextArticle, articles: nextArticles, errors: [] })

handleFollowUpdated = (step: AppUpdate, profile: Profile) =>
  model = step.model
  nextProfile = updateProfileFields(model.profile, profile)
  nextArticle = updateArticleAuthor(model.article, profile)
  nextArticles = model.articles |> map((item) => updateArticleAuthor(item, profile))
  => step.set({ ...model, profile: nextProfile, article: nextArticle, articles: nextArticles, errors: [] })

handleCommentAdded = (step: AppUpdate, comment: Comment) =>
  model = step.model
  => step.set({ ...model, comments: [ ...model.comments, comment ], commentBody: "", errors: [] })

handleCommentDeleted = (step: AppUpdate, id: Number) =>
  model = step.model
  => step.set({ ...model, comments: model.comments |> filter((comment) => comment.id #! id), errors: [] })

handleSubmittedLogin = (step: AppUpdate) =>
  step.evolve({ errors: [] }).run(Login.make({ email: step.model.loginEmail, password: step.model.loginPassword }))

handleSubmittedRegister = (step: AppUpdate) =>
  model = step.model
  command = Register.make({ username: model.registerUsername, email: model.registerEmail, password: model.registerPassword })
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

handleSubmittedArticle = (step: AppUpdate) =>
  model = step.model
  command = SaveArticle.make({
    token: model.token
    slug: model.editorSlug
    title: model.editorTitle
    description: model.editorDescription
    body: model.editorBody
    tagList: addTags(model.editorTags, model.editorTagInput)
  })
  => step.evolve({ errors: [] }).run(command)

handleSubmittedComment = (step: AppUpdate) =>
  model = step.model
  command = AddComment.make({ token: model.token, slug: model.article.slug, body: model.commentBody })
  => step.evolve({ errors: [] }).run(command)

handleClickedFavorite = (step: AppUpdate, slug: String) =>
  match step.model.authenticated
    | false => step.run(Command.asNoop(loginCommand()))
    | true =>
        step.run(ToggleFavorite.make({
          token: step.model.token
          slug
          favorited: favoriteStateOf(step.model, slug)
        }))

handleClickedFollow = (step: AppUpdate, username: String) =>
  match step.model.authenticated
    | false => step.run(Command.asNoop(loginCommand()))
    | true =>
        step.run(ToggleFollow.make({
          token: step.model.token
          username
          following: followingStateOf(step.model, username)
        }))

handleClickedDeleteArticle = (step: AppUpdate, slug: String) =>
  step.run(DeleteArticle.make({ token: step.model.token, slug }))

handleClickedDeleteComment = (step: AppUpdate, id: Number) =>
  step.run(DeleteComment.make({ token: step.model.token, slug: step.model.article.slug, id }))

handleAddedEditorTag = (step: AppUpdate) =>
  step.set({
    ...step.model
    editorTags: addTags(step.model.editorTags, step.model.editorTagInput)
    editorTagInput: ""
  })

handleRemovedEditorTag = (step: AppUpdate, tag: String) =>
  step.set({
    ...step.model
    editorTags: step.model.editorTags |> filter((item) => item #! tag)
  })

handleLoggedOut = (step: AppUpdate) =>
  model = step.model
  storeToken("")
  next = {
    ...model
    token: ""
    user: emptyUser()
    authenticated: false
    authReady: true
    errors: []
  }
  => step.set(next).run(Command.asNoop(homeCommand()))

updateApp = (step: AppUpdate, message: AppMessage) =>
  match message
    | ChangedRoute(route) => handleChangedRoute(step, route)
    | PageLoaded(page) => handlePageLoaded(step, page)
    | PageFailed(routeKey, failure) => handlePageFailed(step, routeKey, failure)
    | CurrentUserLoaded(user) => handleCurrentUserLoaded(step, user)
    | CurrentUserFailed => handleCurrentUserFailed(step)
    | FieldChanged(field, value) => step.set(setField(step.model, field, value))
    | SubmittedLogin => handleSubmittedLogin(step)
    | SubmittedRegister => handleSubmittedRegister(step)
    | SubmittedSettings => handleSubmittedSettings(step)
    | SubmittedArticle => handleSubmittedArticle(step)
    | SubmittedComment => handleSubmittedComment(step)
    | ClickedFavorite(slug) => handleClickedFavorite(step, slug)
    | ClickedFollow(username) => handleClickedFollow(step, username)
    | ClickedDeleteArticle(slug) => handleClickedDeleteArticle(step, slug)
    | ClickedDeleteComment(id) => handleClickedDeleteComment(step, id)
    | AddedEditorTag => handleAddedEditorTag(step)
    | RemovedEditorTag(tag) => handleRemovedEditorTag(step, tag)
    | { _tag: "AuthSucceeded", user, token } => handleAuthSucceeded(step, user, token)
    | AuthFailed(failure) => step.set({ ...step.model, errors: [failure] })
    | SettingsSucceeded(user) => handleSettingsSucceeded(step, user)
    | SettingsFailed(failure) => step.set({ ...step.model, errors: [failure] })
    | ArticleSaved(article) => handleArticleSaved(step, article)
    | ArticleFailed(failure) => step.set({ ...step.model, errors: [failure] })
    | ArticleDeleted => step.run(Command.asNoop(homeCommand()))
    | FavoriteUpdated(article) => handleFavoriteUpdated(step, article)
    | FollowUpdated(profile) => handleFollowUpdated(step, profile)
    | CommentAdded(comment) => handleCommentAdded(step, comment)
    | CommentFailed(failure) => step.set({ ...step.model, errors: [failure] })
    | CommentDeleted(id) => handleCommentDeleted(step, id)
    | ActionFailed(failure) => step.set({ ...step.model, errors: [failure] })
    | Ignored => step.model
    | LoggedOut => handleLoggedOut(step)

export App = Html.component({
  name: "App",
  props: AppProps,
  model: AppModel,
  message: AppMessage
}).make({
  init: initApp,
  update: updateApp,
  subscriptions: ({ model }) => [
    Router.subscription(AppRoute, model.route, (route) => ChangedRoute(route))
  ],
  view: (h, model) => h.div(Navbar(h, model), PageContent(h, model))
})
