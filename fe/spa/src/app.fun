import { Router } from "effect/ui"
import { Html } from "effect/ui/html"
import { fillSettingsFromUser, initApp, updateAccount } from "./features/account.fun"
import { updateArticle } from "./features/article.fun"
import { fillEditor, updateEditor } from "./features/editor.fun"
import { updateSocial } from "./features/social.fun"
import { AppMessage, ChangedRoute } from "./messages.fun"
import { AppModel, AppProps, AppUpdate } from "./model.fun"
import { loadCommandFor } from "./page-load.fun"
import { AppRoute, loginCommand, requiresAuth, routeKeyOf } from "./routes.fun"
import { PageData, emptyArticle } from "./types.fun"
import { Navbar, PageContent } from "./views.fun"

handleRouteCommand = (step: AppUpdate, route: AppRoute, base: AppModel) =>
  match loadCommandFor(route, step.model.token)
    | None => step.set({ ...base, loading: false })
    | Some(command) => step.set(base).run(command)

handleRouteLoad = (step: AppUpdate, route: AppRoute) =>
  model = step.model
  base = {
    ...model
    route
    errors: []
    loading: true
  }
  needsLogin = requiresAuth(route) and not model.authenticated
  => match
    | not model.authReady => step.set(base)
    | needsLogin => step.set({ ...base, loading: false }).run(loginCommand())
    | _ => handleRouteCommand(step, route, base)

handleChangedRoute = (step: AppUpdate, route: AppRoute) =>
  model = step.model
  => match route
    | { _tag: "Editor" } =>
        step.set(fillEditor({
          ...model
          route
          errors: []
          loading: false
        }, emptyArticle()))
    | { _tag: "Settings" } when model.authenticated =>
        step.set(fillSettingsFromUser({
          ...model
          route
          errors: []
          loading: false
        }, model.user))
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
              step.set(fillEditor(base, page.article))
          | _ => step.set(base)

handlePageFailed = (step: AppUpdate, routeKey: String, message: String) =>
  model = step.model
  valid = routeKey #= routeKeyOf(model.route)
  => match valid
    | false => model
    | true => step.set({
      ...model
      loading: false
      errors: [message]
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
