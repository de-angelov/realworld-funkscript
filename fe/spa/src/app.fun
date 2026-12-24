import { Option } from "effect"
import { Router } from "effect/ui"
import { Html } from "effect/ui/html"
import { fillSettingsFromUser, initApp, updateAccount } from "./features/account.fun"
import { updateArticle } from "./features/article.fun"
import { fillEditor, updateEditor } from "./features/editor.fun"
import { updateSocial } from "./features/social.fun"
import { AppMessage, ChangedRoute } from "./messages.fun"
import { AppModel, AppProps, AppUpdate, Loading, Ready, LoadError, tokenOf } from "./model.fun"
import { loadCommandFor } from "./page-load.fun"
import { AppRoute, loginCommand, requiresAuth, routeKeyOf } from "./routes.fun"
import { PageData } from "./types.fun"
import { Navbar, PageContent } from "./views.fun"

handleRouteCommand = (step: AppUpdate, route: AppRoute, base: AppModel) =>
  match loadCommandFor(route, tokenOf(step.model.auth))
    | None => step.set({ ...base, pageState: Ready })
    | Some(command) => step.set(base).run(command)

handleChangedRoute = (step: AppUpdate, route: AppRoute) =>
  model = step.model
  base: AppModel = {
    ...model
    route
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
      | _ => handleRouteCommand(step, route, base)
    | Guest => handleRouteCommand(step, route, base)

handlePageLoaded = (step: AppUpdate, page: PageData) =>
  model = step.model
  valid = page.routeKey #= routeKeyOf(model.route)
  => match valid
    | false => model
    | true =>
        base = {
          ...model
          pageState: Ready
          errors: []
          articles: page.articles
          articlesCount: page.articlesCount
          tags: page.tags
          article: page.article
          comments: page.comments
          profile: page.profile
        }
        match page.article
          | Some(article) when model.route._tag #= "EditArticle" => step.set(fillEditor(base, article))
          | _ => step.set(base)

handlePageFailed = (step: AppUpdate, routeKey: String, message: String) =>
  model = step.model
  valid = routeKey #= routeKeyOf(model.route)
  => match valid
    | false => model
    | true => step.set({
      ...model
      pageState: LoadError(message)
    })

updateApp = (step: AppUpdate, message: AppMessage) =>
  match message
    | ChangedRoute(route) => handleChangedRoute(step, route)
    | PageLoaded(page) => handlePageLoaded(step, page)
    | PageFailed(routeKey, failure) => handlePageFailed(step, routeKey, failure)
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
