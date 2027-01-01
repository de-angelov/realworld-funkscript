// RealWorld JSON API routes under /api.
import { Effect, Layer, Option, Record, Schema } from "effect"
import { HttpRouter, HttpServerRequest, HttpServerResponse } from "effect/http"
import { Auth } from "./auth.fun"
import { Articles } from "./articles.fun"
import { Comments } from "./comments.fun"
import { Profiles } from "./profiles.fun"
import { ArticleRecord, ArticleSummary, CommentParams, CommentRecord, ProfileRecord, SlugParams, UserRow, UsernameParams, commentIdOf, parseIntParam, viewerIdOf } from "./domain.fun"
import { endpoints } from "../../common/http.fun"
import { SessionToken, Profile, UserResponse, LoginUserBody, ArticleBody, NewCommentBody, RegisterUserBody, UpdateUserBody } from "../../common/contract.fun"
import { AppError, Conflict, CryptoError, DatabaseError, Forbidden, InvalidCredentials, NotFound, Unauthorized, ValidationError } from "./errors.fun"

// SQLite stores an absent bio or image as an empty string.
storedText = (value: String): Option<String> =>
  match value
    | "" => Option.none()
    | text => Option.some(text)

authorJson = (author: ProfileRecord) =>
  Schema.encodeSync(Profile)({
    username: author.username
    bio: storedText(author.bio)
    image: storedText(author.image)
    following: author.following
  })

userJson = (user: UserRow, token: SessionToken) =>
  Schema.encodeSync(UserResponse)({
    user: {
      email: user.email
      token
      username: user.username
      bio: storedText(user.bio)
      image: storedText(user.image)
    }
  })

articleSummaryJson = (a: ArticleSummary) => ({
  slug: a.slug
  title: a.title
  description: a.description
  tagList: a.tagList
  createdAt: a.createdAt
  updatedAt: a.updatedAt
  favorited: a.favorited
  favoritesCount: a.favoritesCount
  author: authorJson(a.author)
})

articleJson = (a: ArticleRecord) => ({
  article: { ...articleSummaryJson(a), body: a.body }
})

articleListJson = (articles: Array<ArticleSummary>, count: Number) => ({
  articles: articles |> map(articleSummaryJson)
  articlesCount: count
})

commentJson = (c: CommentRecord) => ({
  id: c.id
  createdAt: c.createdAt
  updatedAt: c.updatedAt
  body: c.body
  author: authorJson(c.author)
})

errorsJson = (field: String, message: String) => ({
  errors: Record.singleton(field, [message])
})

schema ArticleListQuery = {
  tag: String = ""
  author: String = ""
  favorited: String = ""
  limit: String = "20"
  offset: String = "0"
}

schema FeedQuery = {
  limit: String = "20"
  offset: String = "0"
}

jsonResponse = (body: Unknown, status: Number) =>
  HttpServerResponse.jsonUnsafe(body, { status })

emptyResponse = () => HttpServerResponse.empty({ status: 204 })

invalidBody = () => ValidationError({ field: "body", message: "is invalid" })

invalidParams = () => ValidationError({ field: "params", message: "is invalid" })

handleErrors = <R>(operation: Effect<HttpServerResponse.HttpServerResponse, AppError, R>) =>
  operation
  |> catch
    | ValidationError(cause) => jsonResponse(errorsJson(cause.field, cause.message), 422) |>> sync
    | Conflict(cause) => jsonResponse(errorsJson(cause.field, cause.message), 409) |>> sync
    | Unauthorized(cause) => jsonResponse(errorsJson("token", cause.message), 401) |>> sync
    | InvalidCredentials(_) => jsonResponse(errorsJson("credentials", "invalid"), 401) |>> sync
    | NotFound(cause) => jsonResponse(errorsJson(cause.resource, "not found"), 404) |>> sync
    | Forbidden(cause) => jsonResponse(errorsJson(cause.resource, "forbidden"), 403) |>> sync
    | DatabaseError(_) => jsonResponse(errorsJson("server", "unexpected error"), 500) |>> sync
    | CryptoError(_) => jsonResponse(errorsJson("server", "unexpected error"), 500) |>> sync

bearerToken = (request: HttpServerRequest.HttpServerRequest): Option<SessionToken> =>
  authorization: JSNullish<String> = request.headers.authorization
  match authorization
    | Some(header) when header |> startsWith("Token ") =>
        Schema.decodeUnknownOption(SessionToken)(header |> slice(6) |> trim)
    | _ => Option.none()

clampLimit = (value: String) =>
  parsed = parseIntParam(value, 20)
  match
    | parsed < 1 => 20
    | parsed > 100 => 100
    | _ => parsed

clampOffset = (value: String) =>
  parsed = parseIntParam(value, 0)
  match
    | parsed < 0 => 0
    | _ => parsed

// --- Request helpers ---

requireSession =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    token <- Effect.fromOption(bearerToken(request), () => Unauthorized({ message: "is missing" }))
    user <- Auth.requireUser(Option.some(token))
    => { user, token }
  }

currentMember =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    => user <- Auth.requireUser(bearerToken(request))
  }

currentViewerId =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    viewer <- Auth.optionalUser(bearerToken(request))
    => viewerIdOf(viewer)
  }

slugParam =
  HttpRouter.schemaPathParams(SlugParams)
  |> map((params) => params.slug)
  |> mapError(invalidParams)

usernameParam =
  HttpRouter.schemaPathParams(UsernameParams)
  |> map((params) => params.username)
  |> mapError(invalidParams)

// --- Users and authentication ---

registerHandler =
  effect {
    body <- HttpServerRequest.schemaBodyJson(RegisterUserBody) |> mapError(invalidBody)
    session <- Auth.register(body.user)
    => jsonResponse(userJson(session.user, session.token), 201)
  }
  |> handleErrors

loginHandler =
  effect {
    body <- HttpServerRequest.schemaBodyJson(LoginUserBody) |> mapError(invalidBody)
    session <- Auth.login(body.user)
    => jsonResponse(userJson(session.user, session.token), 200)
  }
  |> handleErrors

currentUserHandler =
  effect {
    session <- requireSession
    => jsonResponse(userJson(session.user, session.token), 200)
  }
  |> handleErrors

updateUserHandler =
  effect {
    session <- requireSession
    body <- HttpServerRequest.schemaBodyJson(UpdateUserBody) |> mapError(invalidBody)
    updated <- Auth.updateUser(session.user, body.user)
    => jsonResponse(userJson(updated, session.token), 200)
  }
  |> handleErrors

// --- Profiles ---

getProfileHandler =
  effect {
    username <- usernameParam
    viewerId <- currentViewerId
    profile <- Profiles.get(username, viewerId)
    => jsonResponse({ profile: authorJson(profile) }, 200)
  }
  |> handleErrors

followProfileHandler =
  effect {
    username <- usernameParam
    user <- currentMember
    profile <- Profiles.follow(username, user.id)
    => jsonResponse({ profile: authorJson(profile) }, 200)
  }
  |> handleErrors

unfollowProfileHandler =
  effect {
    username <- usernameParam
    user <- currentMember
    profile <- Profiles.unfollow(username, user.id)
    => jsonResponse({ profile: authorJson(profile) }, 200)
  }
  |> handleErrors

// --- Articles, feed, tags, favorites ---

listArticlesHandler =
  effect {
    viewerId <- currentViewerId
    query <- HttpServerRequest.schemaSearchParams(ArticleListQuery) |> mapError(invalidParams)
    result <- Articles.list(viewerId, {
      tag: query.tag
      author: query.author
      favorited: query.favorited
      limit: clampLimit(query.limit)
      offset: clampOffset(query.offset)
    })
    => jsonResponse(articleListJson(result.articles, result.articlesCount), 200)
  }
  |> handleErrors

feedHandler =
  effect {
    user <- currentMember
    query <- HttpServerRequest.schemaSearchParams(FeedQuery) |> mapError(invalidParams)
    result <- Articles.feed(user.id, clampLimit(query.limit), clampOffset(query.offset))
    => jsonResponse(articleListJson(result.articles, result.articlesCount), 200)
  }
  |> handleErrors

createArticleHandler =
  effect {
    user <- currentMember
    body <- HttpServerRequest.schemaBodyJson(ArticleBody) |> mapError(invalidBody)
    article <- Articles.create(user, body.article)
    => jsonResponse(articleJson(article), 201)
  }
  |> handleErrors

getArticleHandler =
  effect {
    slug <- slugParam
    viewerId <- currentViewerId
    article <- Articles.get(slug, viewerId)
    => jsonResponse(articleJson(article), 200)
  }
  |> handleErrors

updateArticleHandler =
  effect {
    slug <- slugParam
    user <- currentMember
    body <- HttpServerRequest.schemaBodyJson(ArticleBody) |> mapError(invalidBody)
    article <- Articles.update(user, slug, body.article)
    => jsonResponse(articleJson(article), 200)
  }
  |> handleErrors

deleteArticleHandler =
  effect {
    slug <- slugParam
    user <- currentMember
    _ <- Articles.remove(user, slug)
    => emptyResponse()
  }
  |> handleErrors

favoriteHandler =
  effect {
    slug <- slugParam
    user <- currentMember
    article <- Articles.favorite(user.id, slug)
    => jsonResponse(articleJson(article), 200)
  }
  |> handleErrors

unfavoriteHandler =
  effect {
    slug <- slugParam
    user <- currentMember
    article <- Articles.unfavorite(user.id, slug)
    => jsonResponse(articleJson(article), 200)
  }
  |> handleErrors

tagsHandler =
  effect {
    tags <- Articles.tags()
    => jsonResponse({ tags }, 200)
  }
  |> handleErrors

// --- Comments ---

listCommentsHandler =
  effect {
    slug <- slugParam
    viewerId <- currentViewerId
    comments <- Comments.list(slug, viewerId)
    => jsonResponse({ comments: comments |> map(commentJson) }, 200)
  }
  |> handleErrors

createCommentHandler =
  effect {
    slug <- slugParam
    user <- currentMember
    body <- HttpServerRequest.schemaBodyJson(NewCommentBody) |> mapError(invalidBody)
    bodyField: JSNullish<String> = body.comment.body
    comment <- Comments.create(user, slug, bodyField)
    => jsonResponse({ comment: commentJson(comment) }, 201)
  }
  |> handleErrors

deleteCommentHandler =
  effect {
    params <- HttpRouter.schemaPathParams(CommentParams) |> mapError(invalidParams)
    user <- currentMember
    commentId <- commentIdOf(params.id)
    _ <- Comments.remove(user, params.slug, commentId)
    => emptyResponse()
  }
  |> handleErrors

apiNotFoundHandler = jsonResponse(errorsJson("route", "not found"), 404)

schema ApiMethod = "GET" | "POST" | "PUT" | "DELETE"

route = <E, R>(endpoint: { method: ApiMethod, path: HttpRouter.PathInput }, handler: Effect<HttpServerResponse.HttpServerResponse, E, R>) =>
  HttpRouter.add(endpoint.method, endpoint.path, handler)

export apiRoutes = Layer.mergeAll(
  route(endpoints.register, registerHandler),
  route(endpoints.login, loginHandler),
  route(endpoints.currentUser, currentUserHandler),
  route(endpoints.updateUser, updateUserHandler),
  route(endpoints.getProfile, getProfileHandler),
  route(endpoints.followProfile, followProfileHandler),
  route(endpoints.unfollowProfile, unfollowProfileHandler),
  route(endpoints.feed, feedHandler),
  route(endpoints.listArticles, listArticlesHandler),
  route(endpoints.createArticle, createArticleHandler),
  route(endpoints.getArticle, getArticleHandler),
  route(endpoints.updateArticle, updateArticleHandler),
  route(endpoints.deleteArticle, deleteArticleHandler),
  route(endpoints.favorite, favoriteHandler),
  route(endpoints.unfavorite, unfavoriteHandler),
  route(endpoints.listComments, listCommentsHandler),
  route(endpoints.createComment, createCommentHandler),
  route(endpoints.deleteComment, deleteCommentHandler),
  route(endpoints.tags, tagsHandler),
  HttpRouter.add("*", "/api/*", apiNotFoundHandler)
)
