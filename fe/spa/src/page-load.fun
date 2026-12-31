import { Effect, Option } from "effect"
import { Command } from "effect/ui"
import { SessionToken } from "../../../common/contract.fun"
import { makeClient, errorMessage, memberHeaders, viewerHeaders } from "./api.fun"
import { AppMessage, Ignored, PageFailed, PageLoaded } from "./messages.fun"
import { AppModel, AuthState, tokenOf } from "./model.fun"
import { AppRoute, isFollowingFeed, pageOfRoute } from "./routes.fun"
import { ArticleData, EditorData, FeedData, ProfileData } from "./types.fun"

schema LoadPageArgs = {
  route: AppRoute
  auth: AuthState
  requestId: Number
}

schema Feed =
  | Global
  | Following(token: SessionToken)
  | Tagged(tag: String)

loadFeed = (id: Number, token: Option<SessionToken>, feed: Feed, offset: Number): Effect<AppMessage> =>
  query = { limit: 10, offset }
  headers = viewerHeaders(token)
  => effect {
    api <- makeClient
    articles = match feed
      | Global => api.listArticles({ headers, query })
      | Following(session) => api.feed({ headers: memberHeaders(session), query })
      | Tagged(tag) => api.listArticles({ headers, query: { ...query, tag } })
    loaded <- par (2) {
      list <- articles
      // Tags are optional navigation. A missing feed is a page error.
      tags <- api.tags() |> Effect.match({
        onFailure: (_) => []
        onSuccess: (response) => response.tags
      })
    }
    => PageLoaded(id, FeedData(loaded.list, loaded.tags))
  }
  |> Effect.catch((cause) => Effect.sync(() => PageFailed(id, errorMessage(cause))))

loadArticle = (id: Number, token: Option<SessionToken>, slug: String): Effect<AppMessage> =>
  request = { headers: viewerHeaders(token), params: { slug } }
  => effect {
    api <- makeClient
    loaded <- par (2) {
      detail <- api.getArticle(request)
      discussion <- api.listComments(request)
    }
    => PageLoaded(id, ArticleData(loaded.detail.article, loaded.discussion.comments))
  }
  |> Effect.catch((cause) => Effect.sync(() => PageFailed(id, errorMessage(cause))))

schema ProfileTab = "author" | "favorited"

loadProfile = (id: Number, token: Option<SessionToken>, username: String, tab: ProfileTab, offset: Number): Effect<AppMessage> =>
  headers = viewerHeaders(token)
  query = match tab
    | "author" => { author: username, limit: 10, offset }
    | "favorited" => { favorited: username, limit: 10, offset }
  => effect {
    api <- makeClient
    loaded <- par (2) {
      detail <- api.getProfile({ headers, params: { username } })
      list <- api.listArticles({ headers, query })
    }
    => PageLoaded(id, ProfileData(loaded.detail.profile, loaded.list))
  }
  |> Effect.catch((cause) => Effect.sync(() => PageFailed(id, errorMessage(cause))))

export loadPage = (args: LoadPageArgs): Effect<AppMessage> =>
  route = args.route
  token = tokenOf(args.auth)
  id = args.requestId
  offset = (pageOfRoute(route) - 1) * 10
  => match route
    | { _tag: "Home" } when isFollowingFeed(route) => match token
      | Some(session) => loadFeed(id, token, Following(session), offset)
      | None => Effect.sync(() => PageFailed(id, "Sign in to view your feed."))
    | { _tag: "Home" } => loadFeed(id, token, Global, offset)
    | { _tag: "Tag" } => loadFeed(id, token, Tagged(route.params.tag), offset)
    | { _tag: "Article" } => loadArticle(id, token, route.params.slug)
    | { _tag: "EditArticle" } =>
        Effect.flatMap(makeClient, (api) => api.getArticle({ headers: viewerHeaders(token), params: { slug: route.params.slug } }))
        |> Effect.match({
          onSuccess: (response) => PageLoaded(id, EditorData(response.article))
          onFailure: (cause) => PageFailed(id, errorMessage(cause))
        })
    | { _tag: "Profile" } => loadProfile(id, token, route.params.username, "author", offset)
    | { _tag: "Favorites" } => loadProfile(id, token, route.params.username, "favorited", offset)
    | { _tag: "Login" } | { _tag: "Register" } | { _tag: "Editor" } | { _tag: "Settings" } | { _tag: "NotFound" } => Effect.succeed(Ignored)

LoadPage = Command.make("LoadPage", { args: LoadPageArgs }, (args) => loadPage(args))

export loadCommandFor = (model: AppModel) =>
  match model.route._tag
    | "Home" | "Tag" | "Article" | "EditArticle" | "Profile" | "Favorites" =>
        Option.some(LoadPage.make({ route: model.route, auth: model.auth, requestId: model.requestId }))
    | "Login" | "Register" | "Editor" | "Settings" | "NotFound" => Option.none()
