// Entry point: compose routes and services, then launch the HTTP server.
import { createServer } from "node:http"
import { Config, Layer } from "effect"
import { HttpRouter } from "effect/http"
import { NodeFileSystem, NodeHttpServer, NodeRuntime } from "@effect/platform-node"
import { apiRoutes } from "./api.js"
import { webRoutes } from "./web.js"
import { AuthLive } from "./auth.js"
import { ArticlesLive } from "./articles.js"
import { ProfilesLive } from "./profiles.js"
import { CommentsLive } from "./comments.js"

serverConfig = Config.all({
  host: Config.String("HOST") |> withDefault("127.0.0.1")
  port: Config.Port("PORT") |> withDefault(3000)
})

routes = Layer.mergeAll(apiRoutes, webRoutes)

services = Layer.mergeAll(AuthLive, ArticlesLive, ProfilesLive, CommentsLive, NodeFileSystem.layer)

serverLayer =
  HttpRouter.serve(routes)
  |> provide(services)

appLayer = Layer.provide(serverLayer, NodeHttpServer.layerConfig(createServer, serverConfig))

export main = Layer.launch(appLayer) |> NodeRuntime.runMain
