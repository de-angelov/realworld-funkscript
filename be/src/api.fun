// RealWorld JSON API routes under /api.
import { Effect, Layer, Option, Record, Schema } from "effect"
import { HttpRouter, HttpServerRequest, HttpServerResponse } from "effect/http"
import { Auth } from "./auth.fun"
import { Articles } from "./articles.fun"
import { Comments } from "./comments.fun"
import { Profiles } from "./profiles.fun"
import { ArticleQuery, ArticleRecord, ArticleSummary, CommentRecord, ProfileRecord, UserRow, commentIdOf, viewerIdOf } from "./domain.fun"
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

profileJson = (p: ProfileRecord) => ({
  profile: authorJson(p)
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

commentResponseJson = (c: CommentRecord) => ({
  comment: commentJson(c)
})

commentsResponseJson = (comments: Array<CommentRecord>) => ({
  comments: comments |> map((c) => commentJson(c))
})

tagsResponseJson = (tags: Array<String>) => ({ tags })

errorsJson = (field: String, message: String) => ({
  errors: Record.singleton(field, [message])
})

schema SlugParams = {
  slug: String
}

schema UsernameParams = {
  username: String
}

schema CommentParams = {
  slug: String
  id: String
}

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
    | Success(header) when header |> startsWith("Token ") =>
        Schema.decodeUnknownOption(SessionToken)(header |> slice(6) |> trim)
    | _ => Option.none()

parseIntParam = (value: String, fallback: Number) =>
  decoded = Schema.decodeUnknownOption(Schema.NumberFromString.check(Schema.isInt()))(value)
  => decoded |> Option.getOrElse(() => fallback)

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
    request <- HttpServerRequest.HttpServerRequest
    token <- Effect.fromOption(bearerToken(request), () => Unauthorized({ message: "is missing" }))
    user <- Auth.requireUser(Option.some(token))
    => jsonResponse(userJson(user, token), 200)
  }
  |> handleErrors

updateUserHandler =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    token <- Effect.fromOption(bearerToken(request), () => Unauthorized({ message: "is missing" }))
    user <- Auth.requireUser(Option.some(token))
    body <- HttpServerRequest.schemaBodyJson(UpdateUserBody) |> mapError(invalidBody)
    updated <- Auth.updateUser(user, body.user)
    => jsonResponse(userJson(updated, token), 200)
  }
  |> handleErrors

// --- Profiles ---

getProfileHandler =
  effect {
    params <- HttpRouter.schemaPathParams(UsernameParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    viewer <- Auth.optionalUser(bearerToken(request))
    profile <- Profiles.get(params.username, viewerIdOf(viewer))
    => jsonResponse(profileJson(profile), 200)
  }
  |> handleErrors

followProfileHandler =
  effect {
    params <- HttpRouter.schemaPathParams(UsernameParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    profile <- Profiles.follow(params.username, user.id)
    => jsonResponse(profileJson(profile), 200)
  }
  |> handleErrors

unfollowProfileHandler =
  effect {
    params <- HttpRouter.schemaPathParams(UsernameParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    profile <- Profiles.unfollow(params.username, user.id)
    => jsonResponse(profileJson(profile), 200)
  }
  |> handleErrors

// --- Articles, feed, tags, favorites ---

listArticlesHandler =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    viewer <- Auth.optionalUser(bearerToken(request))
    query <- HttpServerRequest.schemaSearchParams(ArticleListQuery)
    |> mapError(invalidParams)
    result <- Articles.list(viewerIdOf(viewer), {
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
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    query <- HttpServerRequest.schemaSearchParams(FeedQuery) |> mapError(invalidParams)
    result <- Articles.feed(user.id, clampLimit(query.limit), clampOffset(query.offset))
    => jsonResponse(articleListJson(result.articles, result.articlesCount), 200)
  }
  |> handleErrors

createArticleHandler =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    body <- HttpServerRequest.schemaBodyJson(ArticleBody) |> mapError(invalidBody)
    article <- Articles.create(user, body.article)
    => jsonResponse(articleJson(article), 201)
  }
  |> handleErrors

getArticleHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    viewer <- Auth.optionalUser(bearerToken(request))
    article <- Articles.get(params.slug, viewerIdOf(viewer))
    => jsonResponse(articleJson(article), 200)
  }
  |> handleErrors

updateArticleHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    body <- HttpServerRequest.schemaBodyJson(ArticleBody) |> mapError(invalidBody)
    article <- Articles.update(user, params.slug, body.article)
    => jsonResponse(articleJson(article), 200)
  }
  |> handleErrors

deleteArticleHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    _ <- Articles.remove(user, params.slug)
    => emptyResponse()
  }
  |> handleErrors

favoriteHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    article <- Articles.favorite(user.id, params.slug)
    => jsonResponse(articleJson(article), 200)
  }
  |> handleErrors

unfavoriteHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    article <- Articles.unfavorite(user.id, params.slug)
    => jsonResponse(articleJson(article), 200)
  }
  |> handleErrors

tagsHandler =
  effect {
    tags <- Articles.tags()
    => jsonResponse(tagsResponseJson(tags), 200)
  }
  |> handleErrors

// --- Comments ---

listCommentsHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    viewer <- Auth.optionalUser(bearerToken(request))
    comments <- Comments.list(params.slug, viewerIdOf(viewer))
    => jsonResponse(commentsResponseJson(comments), 200)
  }
  |> handleErrors

createCommentHandler =
  effect {
    params <- HttpRouter.schemaPathParams(SlugParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    body <- HttpServerRequest.schemaBodyJson(NewCommentBody) |> mapError(invalidBody)
    bodyField: JSNullish<String> = body.comment.body
    comment <- Comments.create(user, params.slug, bodyField)
    => jsonResponse(commentResponseJson(comment), 201)
  }
  |> handleErrors

deleteCommentHandler =
  effect {
    params <- HttpRouter.schemaPathParams(CommentParams) |> mapError(invalidParams)
    request <- HttpServerRequest.HttpServerRequest
    user <- Auth.requireUser(bearerToken(request))
    commentId <- commentIdOf(params.id)
    _ <- Comments.remove(user, params.slug, commentId)
    => emptyResponse()
  }
  |> handleErrors

apiNotFoundHandler = jsonResponse(errorsJson("route", "not found"), 404)

export apiRoutes = Layer.mergeAll(
  HttpRouter.add(endpoints.register.method, endpoints.register.path, registerHandler),
  HttpRouter.add(endpoints.login.method, endpoints.login.path, loginHandler),
  HttpRouter.add(endpoints.currentUser.method, endpoints.currentUser.path, currentUserHandler),
  HttpRouter.add(endpoints.updateUser.method, endpoints.updateUser.path, updateUserHandler),
  HttpRouter.add(endpoints.getProfile.method, endpoints.getProfile.path, getProfileHandler),
  HttpRouter.add(endpoints.followProfile.method, endpoints.followProfile.path, followProfileHandler),
  HttpRouter.add(endpoints.unfollowProfile.method, endpoints.unfollowProfile.path, unfollowProfileHandler),
  HttpRouter.add(endpoints.feed.method, endpoints.feed.path, feedHandler),
  HttpRouter.add(endpoints.listArticles.method, endpoints.listArticles.path, listArticlesHandler),
  HttpRouter.add(endpoints.createArticle.method, endpoints.createArticle.path, createArticleHandler),
  HttpRouter.add(endpoints.getArticle.method, endpoints.getArticle.path, getArticleHandler),
  HttpRouter.add(endpoints.updateArticle.method, endpoints.updateArticle.path, updateArticleHandler),
  HttpRouter.add(endpoints.deleteArticle.method, endpoints.deleteArticle.path, deleteArticleHandler),
  HttpRouter.add(endpoints.favorite.method, endpoints.favorite.path, favoriteHandler),
  HttpRouter.add(endpoints.unfavorite.method, endpoints.unfavorite.path, unfavoriteHandler),
  HttpRouter.add(endpoints.listComments.method, endpoints.listComments.path, listCommentsHandler),
  HttpRouter.add(endpoints.createComment.method, endpoints.createComment.path, createCommentHandler),
  HttpRouter.add(endpoints.deleteComment.method, endpoints.deleteComment.path, deleteCommentHandler),
  HttpRouter.add(endpoints.tags.method, endpoints.tags.path, tagsHandler),
  HttpRouter.add("*", "/api/*", apiNotFoundHandler)
)
