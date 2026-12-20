// Browser entrypoint for the Conduit SPA.
import "./styles.css"
import { Effect, Layer } from "effect"
import { Router } from "effect/ui"
import { BrowserHost, BrowserRouter } from "effect/ui/html"
import { App } from "./app.fun"
import { elementById } from "./api.fun"
import { AppRoute } from "./routes.fun"

container = elementById("app")

appLayer =
  BrowserHost.mount(App, Router.props(AppRoute), container)
  |> Layer.provide(BrowserRouter.layer({ routes: AppRoute }))

export main = Layer.launch(appLayer) |> Effect.runFork
