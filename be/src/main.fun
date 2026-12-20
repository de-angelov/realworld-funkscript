// Entry point: compose routes and services, then launch the HTTP server.
import { createServer } from "node:http"
import { Config, Layer } from "effect"
import { HttpRouter } from "effect/http"
import { NodeFileSystem, NodeHttpServer, NodeRuntime } from "@effect/platform-node"
import { apiRoutes } from "./api.fun"
import { webRoutes } from "../../fe/ssr/web.fun"
import { AuthLive } from "./auth.fun"
import { ArticlesLive } from "./articles.fun"
import { ProfilesLive } from "./profiles.fun"
import { CommentsLive } from "./comments.fun"

serverConfig = Config.all({
  host: Config.String("HOST") |> withDefault("127.0.0.1")
  port: Config.Port("PORT") |> withDefault(3000)
})

routes = Layer.mergeAll(apiRoutes, webRoutes)

services = Layer.mergeAll(AuthLive, ArticlesLive, ProfilesLive, CommentsLive, NodeFileSystem.layer)

serverLayer =
  HttpRouter.serve(routes)
  |> provide(services)

appLayer = serverLayer |> provide(NodeHttpServer.layerConfig(createServer, serverConfig))

export main = Layer.launch(appLayer) |> NodeRuntime.runMain
