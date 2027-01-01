import { Effect, Option } from "effect"
import { Command } from "effect/ui"
import { SessionToken } from "../../../common/contract.fun"
import { ConduitClient, callApi, makeClient, errorMessage, memberHeaders, viewerHeaders } from "./api.fun"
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

recoverPage = <E>(id: Number) => (operation: Effect<AppMessage, E>): Effect<AppMessage> =>
  effect {
    outcome <- operation |> result
    => match outcome
      | Success({ success }) => success
      | Failure({ failure }) => PageFailed(id, errorMessage(failure))
  }

// Tags are optional navigation. A missing feed is a page error.
loadOptionalTags = (api: ConduitClient): Effect<Array<String>> =>
  effect {
    outcome <- api.tags() |> Effect.result
    => match outcome
      | Success({ success }) => success.tags
      | Failure(_) => []
  }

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
      tags <- loadOptionalTags(api)
    }
    => PageLoaded(id, FeedData(loaded.list, loaded.tags))
  }
  |> recoverPage(id)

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
  |> recoverPage(id)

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
  |> recoverPage(id)

export loadPage = (args: LoadPageArgs): Effect<AppMessage> =>
  route = args.route
  token = tokenOf(args.auth)
  id = args.requestId
  offset = (pageOfRoute(route) - 1) * 10
  => match route
    | Home(_) when isFollowingFeed(route) => match token
      | Some(session) => loadFeed(id, token, Following(session), offset)
      | None => PageFailed(id, "Sign in to view your feed.") |>> sync
    | Home(_) => loadFeed(id, token, Global, offset)
    | Tag({ params }) => loadFeed(id, token, Tagged(params.tag), offset)
    | Article({ params }) => loadArticle(id, token, params.slug)
    | EditArticle({ params }) =>
        callApi(
          (api) => api.getArticle({ headers: viewerHeaders(token), params: { slug: params.slug } }),
          (response) => PageLoaded(id, EditorData(response.article)),
          (message) => PageFailed(id, message)
        )
    | Profile({ params }) => loadProfile(id, token, params.username, "author", offset)
    | Favorites({ params }) => loadProfile(id, token, params.username, "favorited", offset)
    | Login | Register | Editor | Settings | NotFound => Effect.succeed(Ignored)

LoadPage = Command.make("LoadPage", { args: LoadPageArgs }, (args) => loadPage(args))

export loadCommandFor = (model: AppModel) =>
  match model.route
    | Home(_) | Tag(_) | Article(_) | EditArticle(_) | Profile(_) | Favorites(_) =>
        Option.some(LoadPage.make({ route: model.route, auth: model.auth, requestId: model.requestId }))
    | Login | Register | Editor | Settings | NotFound => Option.none()
