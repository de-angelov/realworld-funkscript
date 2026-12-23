// Browser entrypoint for the Conduit SPA.
import "./styles.css"
import { Console, Effect } from "effect"
import { Router } from "effect/ui"
import { BrowserHost, BrowserRouter } from "effect/ui/html"
import { App } from "./app.fun"
import { elementById } from "./api.fun"
import { AppRoute } from "./routes.fun"

start =
  match elementById("app")
    | Some(container) =>
        BrowserHost.mount(App, Router.props(AppRoute), container)
        |> provide(BrowserRouter.layer({ routes: AppRoute }))
        |> launch
    | None => Console.error("Cannot mount the RealWorld SPA. The #app element is missing.")

export main = Effect.runFork(start)
