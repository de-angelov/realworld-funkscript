import { Effect, Option } from "effect"
import { Command } from "effect/ui"
import { encodePart, request } from "./api.fun"
import { AppMessage, Ignored, PageFailed, PageLoaded } from "./messages.fun"
import { AppRoute, isFollowingFeed, pageOfRoute, routeKeyOf } from "./routes.fun"
import { Article, ArticleListData, PageData, Profile, decodeArticle, decodeArticles, decodeComments, decodeProfile, decodeTags, errorMessage } from "./types.fun"

schema LoadPageArgs = {
  route: AppRoute
  token: String
}

emptyPage = (routeKey: String): PageData => ({
  routeKey
  articles: []
  articlesCount: 0
  tags: []
  article: Option.none()
  comments: []
  profile: Option.none()
})

pageFailed = (routeKey: String, status: Number, body: String) =>
  PageFailed(routeKey, errorMessage(status, body))

tagsFromResult = (ok: Boolean, body: String): Array<String> =>
  match ok
    | true => decodeTags(body) |> getOrElse(() => [])
    | false => []

listFromResult = (body: String): ArticleListData =>
  decodeArticles(body) |> getOrElse(() => ({ articles: [], articlesCount: 0 }))

loadFeed = (routeKey: String, token: String, path: String, page: Number): Effect<AppMessage> =>
  effect {
    offset = (page - 1) * 10
    { listRes, tagsRes } <- par (2) {
      listRes <- request("GET", "{path}limit=10&offset={offset}", token, "")
      tagsRes <- request("GET", "/api/tags", token, "")
    }
    => match listRes.ok
      | false => pageFailed(routeKey, listRes.status, listRes.body)
      | true =>
          list = listFromResult(listRes.body)
          PageLoaded({
            ...emptyPage(routeKey)
            ...list
            tags: tagsFromResult(tagsRes.ok, tagsRes.body)
          })
  }

loadComments = (routeKey: String, token: String, article: Article, path: String): Effect<AppMessage> =>
  effect {
    result <- request("GET", "{path}/comments", token, "")
    comments =
      match result.ok
        | true => decodeComments(result.body) |> getOrElse(() => [])
        | false => []
    => PageLoaded({
      ...emptyPage(routeKey)
      article: Option.some(article)
      comments
    })
  }

articlePage = (routeKey: String, token: String, article: Article, path: String, includeComments: Boolean): Effect<AppMessage> =>
  match includeComments
    | true => loadComments(routeKey, token, article, path)
    | false => Effect.sync(() => PageLoaded({ ...emptyPage(routeKey), article: Option.some(article) }))

loadArticle = (routeKey: String, token: String, slug: String, includeComments: Boolean): Effect<AppMessage> =>
  effect {
    path = "/api/articles/{encodePart(slug)}"
    result <- request("GET", path, token, "")
    => message <- match result.ok
      | false => Effect.sync(() => pageFailed(routeKey, result.status, result.body))
      | true => match decodeArticle(result.body)
        | None => Effect.sync(() => pageFailed(routeKey, 500, ""))
        | Some(article) => articlePage(routeKey, token, article, path, includeComments)
  }

loadProfileArticles = (routeKey: String, token: String, profile: Profile, path: String): Effect<AppMessage> =>
  effect {
    result <- request("GET", path, token, "")
    => match result.ok
      | false => pageFailed(routeKey, result.status, result.body)
      | true => PageLoaded({
        ...emptyPage(routeKey)
        ...listFromResult(result.body)
        profile: Option.some(profile)
      })
  }

loadProfile = (routeKey: String, token: String, username: String, page: Number, favorites: Boolean): Effect<AppMessage> =>
  effect {
    name = encodePart(username)
    offset = (page - 1) * 10
    key = match favorites | true => "favorited" | false => "author"
    result <- request("GET", "/api/profiles/{name}", token, "")
    => message <- match result.ok
      | false => Effect.sync(() => pageFailed(routeKey, result.status, result.body))
      | true => match decodeProfile(result.body)
        | None => Effect.sync(() => pageFailed(routeKey, 500, ""))
        | Some(profile) => loadProfileArticles(routeKey, token, profile, "/api/articles?{key}={name}&limit=10&offset={offset}")
  }

homeFeedPath = (route: AppRoute): String =>
  match isFollowingFeed(route)
    | true => "/api/articles/feed?"
    | false => "/api/articles?"

loadPage = (route: AppRoute, token: String): Effect<AppMessage> =>
  routeKey = routeKeyOf(route)
  page = pageOfRoute(route)
  => match route
    | { _tag: "Home" } => loadFeed(routeKey, token, homeFeedPath(route), page)
    | { _tag: "Tag" } => loadFeed(routeKey, token, "/api/articles?tag={encodePart(route.params.tag)}&", page)
    | { _tag: "Article" } => loadArticle(routeKey, token, route.params.slug, true)
    | { _tag: "EditArticle" } => loadArticle(routeKey, token, route.params.slug, false)
    | { _tag: "Profile" } => loadProfile(routeKey, token, route.params.username, page, false)
    | { _tag: "Favorites" } => loadProfile(routeKey, token, route.params.username, page, true)
    | _ => Effect.succeed(Ignored)

LoadPage = Command.make("LoadPage", { args: LoadPageArgs }, (args) => loadPage(args.route, args.token))

export loadCommandFor = (route: AppRoute, token: String) =>
  match route._tag
    | "Home" | "Tag" | "Article" | "EditArticle" | "Profile" | "Favorites" => Option.some(LoadPage.make({ route, token }))
    | _ => Option.none()
