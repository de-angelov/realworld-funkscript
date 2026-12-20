// RealWorld JSON API routes under /api.
import { Effect, Layer, Option, Schema, String } from "effect"
import { HttpRouter, HttpServerRequest, HttpServerResponse } from "effect/http"
import { Auth } from "./auth.js"
import { Articles } from "./articles.js"
import { Comments } from "./comments.js"
import { Profiles } from "./profiles.js"
import {
  ArticleQuery,
  ArticleRecord,
  ArticleSummary,
  CommentRecord,
  LoginUserBody,
  NewArticleBody,
  NewCommentBody,
  ProfileRecord,
  RegisterUserBody,
  UserRow,
  UpdateArticleBody,
  UpdateUserBody,
} from "./domain.js"
import {
  AppError,
  Conflict,
  CryptoError,
  DatabaseError,
  Forbidden,
  InvalidCredentials,
  NotFound,
  Unauthorized,
  ValidationError,
} from "./errors.js"

// JSON serialization boundary: RealWorld represents absent bio/image as null.
userJson = (user: UserRow, token: String) =>
  ts { ({ user: { email: user.email, token, username: user.username, bio: user.bio === "" ? null : user.bio, image: user.image === "" ? null : user.image } }) }

profileJson = (p: ProfileRecord) =>
  ts { ({ profile: { username: p.username, bio: p.bio === "" ? null : p.bio, image: p.image === "" ? null : p.image, following: p.following } }) }

articleJson = (a: ArticleRecord) =>
  ts { ({ article: { slug: a.slug, title: a.title, description: a.description, body: a.body, tagList: a.tagList, createdAt: a.createdAt, updatedAt: a.updatedAt, favorited: a.favorited, favoritesCount: a.favoritesCount, author: { username: a.author.username, bio: a.author.bio === "" ? null : a.author.bio, image: a.author.image === "" ? null : a.author.image, following: a.author.following } } }) }

articleListJson = (articles: Array<ArticleSummary>, count: Number) =>
  ts { ({ articles: articles.map((a) => ({ slug: a.slug, title: a.title, description: a.description, tagList: a.tagList, createdAt: a.createdAt, updatedAt: a.updatedAt, favorited: a.favorited, favoritesCount: a.favoritesCount, author: { username: a.author.username, bio: a.author.bio === "" ? null : a.author.bio, image: a.author.image === "" ? null : a.author.image, following: a.author.following } })), articlesCount: count }) }

commentResponseJson = (c: CommentRecord) =>
  ts { ({ comment: { id: c.id, createdAt: c.createdAt, updatedAt: c.updatedAt, body: c.body, author: { username: c.author.username, bio: c.author.bio === "" ? null : c.author.bio, image: c.author.image === "" ? null : c.author.image, following: c.author.following } } }) }

commentsResponseJson = (comments: Array<CommentRecord>) =>
  ts { ({ comments: comments.map((c) => ({ id: c.id, createdAt: c.createdAt, updatedAt: c.updatedAt, body: c.body, author: { username: c.author.username, bio: c.author.bio === "" ? null : c.author.bio, image: c.author.image === "" ? null : c.author.image, following: c.author.following } })) }) }

tagsResponseJson = (tags: Array<String>) =>
  ts { ({ tags }) }

errorsJson = (field: String, message: String) =>
  ts { ({ errors: { [field]: [message] } }) }

schema SlugParams = { slug: String }
schema UsernameParams = { username: String }
schema CommentParams = { slug: String, id: String }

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

bearerToken = (request: HttpServerRequest.HttpServerRequest): Option<String> =>
  authorization: JSNullish<String> = request.headers.authorization
  match authorization
    | Success(header) when header |> String.startsWith("Token ") =>
        Option.some(header |> String.slice(6) |> String.trim)
    | _ => Option.none()

viewerIdOf = (user: Option<{ id: Number }>) =>
  match user
    | Some(account) => account.id
    | None => 0

parseIntParam = (value: String, fallback: Number) =>
  Schema.decodeUnknownOption(Schema.NumberFromString)(value)
  |> Option.getOrElse(() => fallback)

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

commentIdOf = (raw: String) =>
  match Schema.decodeUnknownOption(Schema.NumberFromString)(raw)
    | Some(value) => Effect.succeed(value)
    | None => Effect.fail(NotFound({ resource: "comment" }))

// --- Users and authentication ---

registerHandler =
  effect {
    body <- HttpServerRequest.schemaBodyJson(RegisterUserBody) |> Effect.mapError(invalidBody)
    session <- Auth.register(body.user)
    response = jsonResponse(userJson(session.user, session.token), 201)
    => response
  }
  |> handleErrors

loginHandler =
  effect {
    body <- HttpServerRequest.schemaBodyJson(LoginUserBody) |> Effect.mapError(invalidBody)
    session <- Auth.login(body.user)
    response = jsonResponse(userJson(session.user, session.token), 200)
    => response
  }
  |> handleErrors

currentUserHandler =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    token = bearerToken(request)
    user <- Auth.requireUser(token)
    tokenText = token |> Option.getOrElse(() => "")
    response = jsonResponse(userJson(user, tokenText), 200)
    => response
  }
  |> handleErrors

updateUserHandler =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    token = bearerToken(request)
    user <- Auth.requireUser(token)
    body <- HttpServerRequest.schemaBodyJson(UpdateUserBody) |> Effect.mapError(invalidBody)
    updated <- Auth.updateUser(user, body.user)
    tokenText = token |> Option.getOrElse(() => "")
    response = jsonResponse(userJson(updated, tokenText), 200)
    => response
  }
  |> handleErrors

// --- Profiles ---

getProfileHandler =
  effect {
    params <- HttpRouter.schemaPathParams(UsernameParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    viewer <- Auth.optionalUser(bearerToken(request))
    profile <- Profiles.get(params.username, viewerIdOf(viewer))
    response = jsonResponse(profileJson(profile), 200)
    => response
  }
  |> handleErrors

followProfileHandler =
  effect {
    params <- HttpRouter.schemaPathParams(UsernameParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    profile <- Profiles.follow(params.username, user.id)
    response = jsonResponse(profileJson(profile), 200)
    => response
  }
  |> handleErrors

unfollowProfileHandler =
  effect {
    params <- HttpRouter.schemaPathParams(UsernameParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    profile <- Profiles.unfollow(params.username, user.id)
    response = jsonResponse(profileJson(profile), 200)
    => response
  }
  |> handleErrors

// --- Articles, feed, tags, favorites ---

listArticlesHandler =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    viewer <- Auth.optionalUser(bearerToken(request))
    query <- HttpServerRequest.schemaSearchParams(ArticleListQuery) |> Effect.mapError(invalidParams)
    result <- Articles.list(viewerIdOf(viewer), {
      tag: query.tag
      author: query.author
      favorited: query.favorited
      limit: clampLimit(query.limit)
      offset: clampOffset(query.offset)
    })
    response = jsonResponse(articleListJson(result.articles, result.articlesCount), 200)
    => response
  }
  |> handleErrors

feedHandler =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    query <- HttpServerRequest.schemaSearchParams(FeedQuery) |> Effect.mapError(invalidParams)
    result <- Articles.feed(user.id, clampLimit(query.limit), clampOffset(query.offset))
    response = jsonResponse(articleListJson(result.articles, result.articlesCount), 200)
    => response
  }
  |> handleErrors

createArticleHandler =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    body <- HttpServerRequest.schemaBodyJson(NewArticleBody) |> Effect.mapError(invalidBody)
    article <- Articles.create(user, body.article)
    response = jsonResponse(articleJson(article), 201)
    => response
  }
  |> handleErrors

getArticleHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    viewer <- Auth.optionalUser(bearerToken(request))
    article <- Articles.get(params.slug, viewerIdOf(viewer))
    response = jsonResponse(articleJson(article), 200)
    => response
  }
  |> handleErrors

updateArticleHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    body <- HttpServerRequest.schemaBodyJson(UpdateArticleBody) |> Effect.mapError(invalidBody)
    article <- Articles.update(user, params.slug, body.article)
    response = jsonResponse(articleJson(article), 200)
    => response
  }
  |> handleErrors

deleteArticleHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    _ <- Articles.remove(user, params.slug)
    => emptyResponse()
  }
  |> handleErrors

favoriteHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    article <- Articles.favorite(user.id, params.slug)
    response = jsonResponse(articleJson(article), 200)
    => response
  }
  |> handleErrors

unfavoriteHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    article <- Articles.unfavorite(user.id, params.slug)
    response = jsonResponse(articleJson(article), 200)
    => response
  }
  |> handleErrors

tagsHandler =
  effect {
    tags <- Articles.tags()
    response = jsonResponse(tagsResponseJson(tags), 200)
    => response
  }
  |> handleErrors

// --- Comments ---

listCommentsHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    viewer <- Auth.optionalUser(bearerToken(request))
    comments <- Comments.list(params.slug, viewerIdOf(viewer))
    response = jsonResponse(commentsResponseJson(comments), 200)
    => response
  }
  |> handleErrors

createCommentHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    body <- HttpServerRequest.schemaBodyJson(NewCommentBody) |> Effect.mapError(invalidBody)
    bodyField: JSNullish<String> = body.comment.body
    comment <- Comments.create(user, params.slug, bodyField)
    response = jsonResponse(commentResponseJson(comment), 201)
    => response
  }
  |> handleErrors

deleteCommentHandler =
  effect {
    params <- HttpRouter.schemaPathParams(CommentParams) |> Effect.mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    commentId <- commentIdOf(params.id)
    _ <- Comments.remove(user, params.slug, commentId)
    => emptyResponse()
  }
  |> handleErrors

apiNotFoundHandler = jsonResponse(errorsJson("route", "not found"), 404)

export apiRoutes = Layer.mergeAll(
  HttpRouter.add("POST", "/api/users", registerHandler),
  HttpRouter.add("POST", "/api/users/login", loginHandler),
  HttpRouter.add("GET", "/api/user", currentUserHandler),
  HttpRouter.add("PUT", "/api/user", updateUserHandler),
  HttpRouter.add("GET", "/api/profiles/:username", getProfileHandler),
  HttpRouter.add("POST", "/api/profiles/:username/follow", followProfileHandler),
  HttpRouter.add("DELETE", "/api/profiles/:username/follow", unfollowProfileHandler),
  HttpRouter.add("GET", "/api/articles/feed", feedHandler),
  HttpRouter.add("GET", "/api/articles", listArticlesHandler),
  HttpRouter.add("POST", "/api/articles", createArticleHandler),
  HttpRouter.add("GET", "/api/articles/:slug", getArticleHandler),
  HttpRouter.add("PUT", "/api/articles/:slug", updateArticleHandler),
  HttpRouter.add("DELETE", "/api/articles/:slug", deleteArticleHandler),
  HttpRouter.add("POST", "/api/articles/:slug/favorite", favoriteHandler),
  HttpRouter.add("DELETE", "/api/articles/:slug/favorite", unfavoriteHandler),
  HttpRouter.add("GET", "/api/articles/:slug/comments", listCommentsHandler),
  HttpRouter.add("POST", "/api/articles/:slug/comments", createCommentHandler),
  HttpRouter.add("DELETE", "/api/articles/:slug/comments/:id", deleteCommentHandler),
  HttpRouter.add("GET", "/api/tags", tagsHandler),
  HttpRouter.add("*", "/api/*", apiNotFoundHandler)
)
