// Effect UI Commands wrapping the Conduit JSON API.
import { Effect, Option, Schema } from "effect"
import { Command } from "effect/ui"
import { AppRoute, routeKeyOf } from "./routes.fun"
import { encodePart, request, toJson } from "./api.fun"
import {
  AddedEditorTag,
  AppMessage,
  ArticleDeleted,
  ArticleFailed,
  ArticleSaved,
  AuthFailed,
  AuthSucceeded,
  CommentAdded,
  CommentDeleted,
  CommentFailed,
  CurrentUserFailed,
  CurrentUserLoaded,
  FavoriteUpdated,
  FollowUpdated,
  PageFailed,
  PageLoaded,
  SettingsFailed,
  SettingsSucceeded,
  ActionFailed
} from "./messages.fun"
import {
  Article,
  ArticleListData,
  Profile,
  User,
  decodeArticle,
  decodeArticles,
  decodeComment,
  decodeComments,
  decodeProfile,
  decodeTags,
  decodeUser,
  emptyArticle,
  emptyProfile,
  errorMessage
} from "./types.fun"

export schema LoadPageArgs = {
  routeKey: String
  kind: String
  slug: String
  username: String
  tag: String
  feed: String
  page: Number
  token: String
}

schema CurrentUserArgs = { token: String }
schema LoginArgs = { email: String, password: String }
schema RegisterArgs = { username: String, email: String, password: String }
schema UpdateSettingsArgs = {
  token: String
  username: String
  email: String
  bio: String
  image: String
  password: String
}
schema SaveArticleArgs = {
  token: String
  slug: String
  title: String
  description: String
  body: String
  tagList: Array<String>
}
schema DeleteArticleArgs = { token: String, slug: String }
schema ToggleFavoriteArgs = { token: String, slug: String, favorited: Boolean }
schema ToggleFollowArgs = { token: String, username: String, following: Boolean }
schema AddCommentArgs = { token: String, slug: String, body: String }
schema DeleteCommentArgs = { token: String, slug: String, id: Number }
schema EmptyArgs = {}

fail = (status: Number, body: String) => ActionFailed(errorMessage(status, body))

pageFailed = (routeKey: String, status: Number, body: String) =>
  PageFailed(routeKey, errorMessage(status, body))

emptyPage = (routeKey: String) =>
  PageLoaded({
    routeKey
    articles: []
    articlesCount: 0
    tags: []
    article: emptyArticle()
    comments: []
    profile: emptyProfile()
  })

tagsFromResult = (ok: Boolean, body: String): Array<String> =>
  match ok
    | true => decodeTags(body) |> Option.getOrElse(() => [])
    | false => []

listFromResult = (body: String): ArticleListData =>
  decodeArticles(body)
  |> Option.getOrElse(() => ({ articles: [], articlesCount: 0 }))

listPathFor = (args: LoadPageArgs) =>
  offset = (args.page - 1) * 10
  match args.kind
    | "tag" => "/api/articles?tag={encodePart(args.tag)}&limit=10&offset={offset}"
    | _ => match args.feed #= "following"
        | true => "/api/articles/feed?limit=10&offset={offset}"
        | false => "/api/articles?limit=10&offset={offset}"

loadListPage = (args: LoadPageArgs): Effect<AppMessage> =>
  effect {
    listRes <- request("GET", listPathFor(args), args.token, "")
    tagsRes <- request("GET", "/api/tags", args.token, "")
    message = match listRes.ok
      | false => pageFailed(args.routeKey, listRes.status, listRes.body)
      | true =>
          list = listFromResult(listRes.body)
          PageLoaded({
            routeKey: args.routeKey
            articles: list.articles
            articlesCount: list.articlesCount
            tags: tagsFromResult(tagsRes.ok, tagsRes.body)
            article: emptyArticle()
            comments: []
            profile: emptyProfile()
          })
    => message
  }

commentsFor = (args: LoadPageArgs, article: Article) =>
  effect {
    commentsRes <- request(
      "GET",
      "/api/articles/{encodePart(args.slug)}/comments",
      args.token,
      ""
    )
    comments = match commentsRes.ok
      | true => decodeComments(commentsRes.body) |> Option.getOrElse(() => [])
      | false => []
    message = PageLoaded({
      routeKey: args.routeKey
      articles: []
      articlesCount: 0
      tags: []
      article
      comments
      profile: emptyProfile()
    })
    => message
  }

loadArticlePage = (args: LoadPageArgs): Effect<AppMessage> =>
  effect {
    articleRes <- request("GET", "/api/articles/{encodePart(args.slug)}", args.token, "")
    message <- match articleRes.ok
      | false => Effect.sync(() => pageFailed(args.routeKey, articleRes.status, articleRes.body))
      | true => match decodeArticle(articleRes.body)
          | None => Effect.sync(() => pageFailed(args.routeKey, 500, ""))
          | Some(article) => commentsFor(args, article)
    => message
  }

loadEditorPage = (args: LoadPageArgs): Effect<AppMessage> =>
  effect {
    articleRes <- request("GET", "/api/articles/{encodePart(args.slug)}", args.token, "")
    message = match articleRes.ok
      | false => pageFailed(args.routeKey, articleRes.status, articleRes.body)
      | true => match decodeArticle(articleRes.body)
          | None => pageFailed(args.routeKey, 500, "")
          | Some(article) =>
              PageLoaded({
                routeKey: args.routeKey
                articles: []
                articlesCount: 0
                tags: []
                article
                comments: []
                profile: emptyProfile()
              })
    => message
  }

profileListPath = (args: LoadPageArgs) =>
  offset = (args.page - 1) * 10
  match args.kind
    | "favorites" => "/api/articles?favorited={encodePart(args.username)}&limit=10&offset={offset}"
    | _ => "/api/articles?author={encodePart(args.username)}&limit=10&offset={offset}"

profileWithArticles = (args: LoadPageArgs, profile: Profile) =>
  effect {
    listRes <- request("GET", profileListPath(args), args.token, "")
    message = match listRes.ok
      | false => pageFailed(args.routeKey, listRes.status, listRes.body)
      | true =>
          list = listFromResult(listRes.body)
          PageLoaded({
            routeKey: args.routeKey
            articles: list.articles
            articlesCount: list.articlesCount
            tags: []
            article: emptyArticle()
            comments: []
            profile
          })
    => message
  }

loadProfilePage = (args: LoadPageArgs): Effect<AppMessage> =>
  effect {
    profileRes <- request("GET", "/api/profiles/{encodePart(args.username)}", args.token, "")
    message <- match profileRes.ok
      | false => Effect.sync(() => pageFailed(args.routeKey, profileRes.status, profileRes.body))
      | true => match decodeProfile(profileRes.body)
          | None => Effect.sync(() => pageFailed(args.routeKey, 500, ""))
          | Some(profile) => profileWithArticles(args, profile)
    => message
  }

loadPage = (args: LoadPageArgs): Effect<AppMessage> =>
  match args.kind
    | "home" => loadListPage(args)
    | "tag" => loadListPage(args)
    | "article" => loadArticlePage(args)
    | "editor" => loadEditorPage(args)
    | "profile" => loadProfilePage(args)
    | "favorites" => loadProfilePage(args)
    | _ => Effect.sync(() => emptyPage(args.routeKey))

export LoadPage = Command.make("LoadPage", { args: LoadPageArgs }, (args) => loadPage(args))

numberOr = (value: JSNullish<Number>, fallback: Number): Number =>
  match value
    | Success(n) => n
    | Failure(_) => fallback

loadArgs = (route: AppRoute, token: String, kind: String, slug: String, username: String, tag: String, feed: String, page: Number) =>
  LoadPage.make({
    routeKey: routeKeyOf(route)
    kind
    slug
    username
    tag
    feed
    page
    token
  })

export loadCommandFor = (route: AppRoute, token: String) =>
  match route
    | { _tag: "Home" } =>
        Option.some(loadArgs(
          route,
          token,
          "home",
          "",
          "",
          "",
          match route.search.feed | "following" => "following" | _ => "global",
          numberOr(route.search.page, 1)
        ))
    | { _tag: "Tag" } =>
        Option.some(loadArgs(
          route,
          token,
          "tag",
          "",
          "",
          route.params.tag,
          "global",
          numberOr(route.search.page, 1)
        ))
    | { _tag: "Article" } =>
        Option.some(loadArgs(route, token, "article", route.params.slug, "", "", "global", 1))
    | { _tag: "EditArticle" } =>
        Option.some(loadArgs(route, token, "editor", route.params.slug, "", "", "global", 1))
    | { _tag: "Profile" } =>
        Option.some(loadArgs(
          route,
          token,
          "profile",
          "",
          route.params.username,
          "",
          "global",
          numberOr(route.search.page, 1)
        ))
    | { _tag: "Favorites" } =>
        Option.some(loadArgs(
          route,
          token,
          "favorites",
          "",
          route.params.username,
          "",
          "global",
          numberOr(route.search.page, 1)
        ))
    | _ => Option.none()

export LoadCurrentUser = Command.make("LoadCurrentUser", { args: CurrentUserArgs }, (args) =>
  effect {
    result <- request("GET", "/api/user", args.token, "")
    message = match result.ok
      | false => CurrentUserFailed
      | true => match decodeUser(result.body)
          | Some(user) => CurrentUserLoaded(user)
          | None => CurrentUserFailed
    => message
  }
)

authResult = (ok: Boolean, status: Number, body: String): AppMessage =>
  match ok
    | false => AuthFailed(errorMessage(status, body))
    | true => match decodeUser(body)
        | Some(user) => AuthSucceeded(user, user.token)
        | None => AuthFailed("Invalid response from server.")

export Login = Command.make("Login", { args: LoginArgs }, (args) =>
  effect {
    result <- request(
      "POST",
      "/api/users/login",
      "",
      toJson({ user: { email: args.email, password: args.password } })
    )
    => authResult(result.ok, result.status, result.body)
  }
)

export Register = Command.make("Register", { args: RegisterArgs }, (args) =>
  effect {
    result <- request(
      "POST",
      "/api/users",
      "",
      toJson({ user: { username: args.username, email: args.email, password: args.password } })
    )
    => authResult(result.ok, result.status, result.body)
  }
)

export UpdateSettings = Command.make("UpdateSettings", { args: UpdateSettingsArgs }, (args) =>
  effect {
    bodyJson = ts { JSON.stringify({
      user: {
        username: args.username,
        email: args.email,
        bio: args.bio,
        image: args.image,
        ...(args.password === "" ? {} : { password: args.password })
      }
    }) }
    result <- request("PUT", "/api/user", args.token, bodyJson)
    message = match result.ok
      | false => SettingsFailed(errorMessage(result.status, result.body))
      | true => match decodeUser(result.body)
          | Some(user) => SettingsSucceeded(user)
          | None => SettingsFailed("Invalid response from server.")
    => message
  }
)

export SaveArticle = Command.make("SaveArticle", { args: SaveArticleArgs }, (args) =>
  effect {
    slugPart = encodePart(args.slug)
    path = match args.slug #= ""
      | true => "/api/articles"
      | false => "/api/articles/{slugPart}"
    method = match args.slug #= ""
      | true => "POST"
      | false => "PUT"
    result <- request(
      method,
      path,
      args.token,
      toJson({
        article: {
          title: args.title
          description: args.description
          body: args.body
          tagList: args.tagList
        }
      })
    )
    message = match result.ok
      | false => ArticleFailed(errorMessage(result.status, result.body))
      | true => match decodeArticle(result.body)
          | Some(article) => ArticleSaved(article)
          | None => ArticleFailed("Invalid response from server.")
    => message
  }
)

export DeleteArticle = Command.make("DeleteArticle", { args: DeleteArticleArgs }, (args) =>
  effect {
    result <- request("DELETE", "/api/articles/{encodePart(args.slug)}", args.token, "")
    message = match result.ok
      | true => ArticleDeleted
      | false => fail(result.status, result.body)
    => message
  }
)

export ToggleFavorite = Command.make("ToggleFavorite", { args: ToggleFavoriteArgs }, (args) =>
  effect {
    method = match args.favorited
      | true => "DELETE"
      | false => "POST"
    result <- request(method, "/api/articles/{encodePart(args.slug)}/favorite", args.token, "")
    message = match result.ok
      | false => fail(result.status, result.body)
      | true => match decodeArticle(result.body)
          | Some(article) => FavoriteUpdated(article)
          | None => ActionFailed("Invalid response from server.")
    => message
  }
)

export ToggleFollow = Command.make("ToggleFollow", { args: ToggleFollowArgs }, (args) =>
  effect {
    method = match args.following
      | true => "DELETE"
      | false => "POST"
    result <- request(
      method,
      "/api/profiles/{encodePart(args.username)}/follow",
      args.token,
      ""
    )
    message = match result.ok
      | false => fail(result.status, result.body)
      | true => match decodeProfile(result.body)
          | Some(profile) => FollowUpdated(profile)
          | None => ActionFailed("Invalid response from server.")
    => message
  }
)

export AddComment = Command.make("AddComment", { args: AddCommentArgs }, (args) =>
  effect {
    result <- request(
      "POST",
      "/api/articles/{encodePart(args.slug)}/comments",
      args.token,
      toJson({ comment: { body: args.body } })
    )
    message = match result.ok
      | false => CommentFailed(errorMessage(result.status, result.body))
      | true => match decodeComment(result.body)
          | Some(comment) => CommentAdded(comment)
          | None => CommentFailed("Invalid response from server.")
    => message
  }
)

export DeleteComment = Command.make("DeleteComment", { args: DeleteCommentArgs }, (args) =>
  effect {
    result <- request(
      "DELETE",
      "/api/articles/{encodePart(args.slug)}/comments/{args.id}",
      args.token,
      ""
    )
    message = match result.ok
      | true => CommentDeleted(args.id)
      | false => CommentFailed(errorMessage(result.status, result.body))
    => message
  }
)
