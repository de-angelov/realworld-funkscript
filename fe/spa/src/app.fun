import { Option } from "effect"
import { Router } from "effect/ui"
import { Html } from "effect/ui/html"
import { fillSettingsFromUser, initApp, updateAccount } from "./features/account.fun"
import { updateArticle } from "./features/article.fun"
import { fillEditor, updateEditor } from "./features/editor.fun"
import { updateSocial } from "./features/social.fun"
import { AppMessage, ChangedRoute } from "./messages.fun"
import { AppModel, AppProps, AppUpdate, Loading, Ready, LoadError } from "./model.fun"
import { loadCommandFor } from "./page-load.fun"
import { AppRoute, loginCommand, requiresAuth } from "./routes.fun"
import { PageData } from "./types.fun"
import { Navbar, PageContent } from "./views.fun"

handleRouteCommand = (step: AppUpdate, base: AppModel) =>
  match loadCommandFor(base)
    | None => step.set({ ...base, pageState: Ready })
    | Some(command) => step.set(base).run(command)

handleChangedRoute = (step: AppUpdate, route: AppRoute) =>
  model = step.model
  base: AppModel = {
    ...model
    route
    requestId: model.requestId + 1
    articles: []
    articlesCount: 0
    tags: []
    errors: []
    pageState: Loading
    article: Option.none()
    profile: Option.none()
    comments: []
  }
  => match model.auth
    | CheckingSession => step.set(base)
    | Guest when requiresAuth(route) => step.set(base).run(loginCommand())
    | SignedIn(user) => match route
      | { _tag: "Settings" } => step.set(fillSettingsFromUser({ ...base, pageState: Ready }, user))
      | { _tag: "Editor" } => step.set({
        ...base
        pageState: Ready
        editorSlug: ""
        editorTitle: ""
        editorDescription: ""
        editorBody: ""
        editorTagInput: ""
        editorTags: []
      })
      | _ => handleRouteCommand(step, base)
    | Guest => handleRouteCommand(step, base)

applyPage = (model: AppModel, page: PageData): AppModel =>
  base: AppModel = { ...model, pageState: Ready, errors: [] }
  => match page
    | FeedData(list, tags) => { ...base, ...list, tags }
    | ProfileData(profile, list) => { ...base, ...list, profile: Option.some(profile) }
    | ArticleData(article, comments) => { ...base, article: Option.some(article), comments }
    | EditorData(article) => fillEditor({ ...base, article: Option.some(article) }, article)

export updateApp = (step: AppUpdate, message: AppMessage) =>
  match message
    | ChangedRoute(route) => handleChangedRoute(step, route)
    | PageLoaded(id, page) when id #= step.model.requestId => step.set(applyPage(step.model, page))
    | PageLoaded(_, _) => step.model
    | PageFailed(id, failure) when id #= step.model.requestId => step.evolve({ pageState: LoadError(failure) })
    | PageFailed(_, _) => step.model
    | AccountEvent(message) => updateAccount(step, message)
    | EditorEvent(message) => updateEditor(step, message)
    | ArticleEvent(message) => updateArticle(step, message)
    | SocialEvent(message) => updateSocial(step, message)
    | Ignored => step.model

export App = Html.component({
  name: "App"
  props: AppProps
  model: AppModel
  message: AppMessage
}).make({
  init: initApp
  update: updateApp
  subscriptions: ({ model }) => [
    Router.subscription(AppRoute, model.route, (route) => ChangedRoute(route))
  ]
  view: (h, model) => h.div(Navbar(h, model), PageContent(h, model))
})
