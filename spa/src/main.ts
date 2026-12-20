import "./styles.css";
import { Effect, Layer } from "effect";
import { Router } from "effect/ui";
import { BrowserHost, BrowserRouter } from "effect/ui/html";
import { App } from "./app.js";
import { AppRoute } from "./routes.js";

const container = document.getElementById("app");
if (container !== null) {
  const app = BrowserHost.mount(App, Router.props(AppRoute), container).pipe(
    Layer.provide(BrowserRouter.layer({ routes: AppRoute }))
  );
  Effect.runFork(Layer.launch(app));
}
