import { Effect, Option } from "effect"
import { Command } from "effect/ui"
import { ApiResult, encodePart, request } from "./api.fun"
import { AppMessage, Ignored, PageFailed, PageLoaded } from "./messages.fun"
import { AppModel, AuthState, tokenOf } from "./model.fun"
import { AppRoute, isFollowingFeed, pageOfRoute } from "./routes.fun"
import { ArticleData, EditorData, FeedData, ProfileData, decodeArticle, decodeArticles, decodeComments, decodeProfile, decodeTags, errorMessage } from "./types.fun"

schema LoadPageArgs = {
  route: AppRoute
  auth: AuthState
  requestId: Number
}

failed = (id: Number, result: ApiResult) =>
  PageFailed(id, errorMessage(result.status, result.body))

invalid = (id: Number) => PageFailed(id, "Invalid response from server.")

export feedResult = (id: Number, result: ApiResult, tags: Array<String>): AppMessage =>
  match result.ok
    | false => failed(id, result)
    | true => match decodeArticles(result.body)
      | None => invalid(id)
      | Some(list) => PageLoaded(id, FeedData(list, tags))

loadFeed = (id: Number, token: String, path: String, offset: Number): Effect<AppMessage> =>
  effect {
    { listRes, tagsRes } <- par (2) {
      listRes <- request("GET", "{path}limit=10&offset={offset}", token, "")
      tagsRes <- request("GET", "/api/tags", token, "")
    }
    // Tags are optional navigation. A missing feed is a page error.
    tags = match tagsRes.ok
      | true => decodeTags(tagsRes.body) |> getOrElse(() => [])
      | false => []
    => feedResult(id, listRes, tags)
  }

loadEditor = (id: Number, token: String, path: String): Effect<AppMessage> =>
  effect {
    result <- request("GET", path, token, "")
    => match result.ok
      | false => failed(id, result)
      | true => match decodeArticle(result.body)
        | None => invalid(id)
        | Some(article) => PageLoaded(id, EditorData(article))
  }

loadArticle = (id: Number, token: String, path: String): Effect<AppMessage> =>
  effect {
    { detail, discussion } <- par (2) {
      detail <- request("GET", path, token, "")
      discussion <- request("GET", "{path}/comments", token, "")
    }
    => match (detail.ok, discussion.ok)
      | (false, _) => failed(id, detail)
      | (true, false) => failed(id, discussion)
      | (true, true) => match (decodeArticle(detail.body), decodeComments(discussion.body))
        | (Some(article), Some(comments)) => PageLoaded(id, ArticleData(article, comments))
        | _ => invalid(id)
  }

loadProfile = (id: Number, token: String, name: String, query: String, offset: Number): Effect<AppMessage> =>
  effect {
    { detail, articles } <- par (2) {
      detail <- request("GET", "/api/profiles/{name}", token, "")
      articles <- request("GET", "/api/articles?{query}={name}&limit=10&offset={offset}", token, "")
    }
    => match (detail.ok, articles.ok)
      | (false, _) => failed(id, detail)
      | (true, false) => failed(id, articles)
      | (true, true) => match (decodeProfile(detail.body), decodeArticles(articles.body))
        | (Some(profile), Some(list)) => PageLoaded(id, ProfileData(profile, list))
        | _ => invalid(id)
  }

homeFeedPath = (route: AppRoute): String =>
  match isFollowingFeed(route)
    | true => "/api/articles/feed?"
    | false => "/api/articles?"

loadPage = (args: LoadPageArgs): Effect<AppMessage> =>
  route = args.route
  token = tokenOf(args.auth)
  id = args.requestId
  offset = (pageOfRoute(route) - 1) * 10
  => match route
    | { _tag: "Home" } => loadFeed(id, token, homeFeedPath(route), offset)
    | { _tag: "Tag" } => loadFeed(id, token, "/api/articles?tag={encodePart(route.params.tag)}&", offset)
    | { _tag: "Article" } => loadArticle(id, token, "/api/articles/{encodePart(route.params.slug)}")
    | { _tag: "EditArticle" } => loadEditor(id, token, "/api/articles/{encodePart(route.params.slug)}")
    | { _tag: "Profile" } => loadProfile(id, token, encodePart(route.params.username), "author", offset)
    | { _tag: "Favorites" } => loadProfile(id, token, encodePart(route.params.username), "favorited", offset)
    | { _tag: "Login" } | { _tag: "Register" } | { _tag: "Editor" } | { _tag: "Settings" } | { _tag: "NotFound" } => Effect.succeed(Ignored)

LoadPage = Command.make("LoadPage", { args: LoadPageArgs }, (args) => loadPage(args))

export loadCommandFor = (model: AppModel) =>
  match model.route._tag
    | "Home" | "Tag" | "Article" | "EditArticle" | "Profile" | "Favorites" =>
        Option.some(LoadPage.make({ route: model.route, auth: model.auth, requestId: model.requestId }))
    | "Login" | "Register" | "Editor" | "Settings" | "NotFound" => Option.none()
