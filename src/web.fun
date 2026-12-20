// Server-rendered Conduit pages and form actions.
import { Effect, FileSystem, Layer, Option, Schema, String } from "effect"
import { HttpRouter, HttpServerRequest, HttpServerResponse } from "effect/http"
import { Auth } from "./auth.js"
import { Articles } from "./articles.js"
import { Comments } from "./comments.js"
import { Profiles } from "./profiles.js"
import { UpdateUserFields, UserRow } from "./domain.js"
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
import {
  articlePage,
  editorPage,
  errorPage,
  homePage,
  loginPage,
  profilePage,
  registerPage,
  settingsPage,
} from "./pages.funx"

schema LoginForm = {
  email: String = ""
  password: String = ""
}

schema RegisterForm = {
  username: String = ""
  email: String = ""
  password: String = ""
}

schema SettingsForm = {
  username: String = ""
  email: String = ""
  bio: String = ""
  image: String = ""
  password: String = ""
}

schema EditorForm = {
  title: String = ""
  description: String = ""
  body: String = ""
  tagList: String = ""
}

schema CommentFormFields = {
  body: String = ""
}

schema ReturnForm = {
  returnTo: String = ""
}

schema HomeQuery = {
  feed: String = ""
  page: String = ""
}

schema PageQuery = {
  page: String = ""
}

schema TagParams = { tag: String }
schema SlugParams = { slug: String }
schema UsernameParams = { username: String }
schema CommentParams = { slug: String, id: String }

htmlResponse = (body: String) =>
  HttpServerResponse.text(body, { contentType: "text/html; charset=utf-8" })

htmlStatus = (body: String, status: Number) =>
  HttpServerResponse.setStatus(htmlResponse(body), status)

redirectTo = (location: String) =>
  HttpServerResponse.redirect(location, { status: 303 })

withAuthCookie = (location: String, token: String) =>
  HttpServerResponse.setCookieUnsafe(redirectTo(location), "conduit_token", token, {
    httpOnly: true
    sameSite: "lax"
    path: "/"
    maxAge: "7 days"
  })

expireAuthCookie = (location: String) =>
  HttpServerResponse.expireCookieUnsafe(redirectTo(location), "conduit_token", { path: "/" })

invalidForm = () => ValidationError({ field: "form", message: "Invalid form submission." })

invalidParams = () => ValidationError({ field: "params", message: "Invalid request." })

cookieToken = (request: HttpServerRequest.HttpServerRequest): Option<String> =>
  Schema.decodeUnknownOption(Schema.NonEmptyString)(request.cookies.conduit_token)

viewerIdOf = (user: Option<UserRow>) =>
  match user
    | Some(account) => account.id
    | None => 0

parseIntParam = (value: String, fallback: Number) =>
  Schema.decodeUnknownOption(Schema.NumberFromString)(value)
  |> Option.getOrElse(() => fallback)

clampPage = (value: String) =>
  parsed = parseIntParam(value, 1)
  match
    | parsed < 1 => 1
    | _ => parsed

parseTags = (raw: String) =>
  raw
  |> String.split(/[,\s]+/)
  |> Array.map((tag) => tag |> String.trim)
  |> Array.filter((tag) => tag #! "")

safeReturnTo = (candidate: String, fallback: String) =>
  safe = (candidate |> String.startsWith("/")) and not (candidate |> String.startsWith("//"))
  match safe
    | true => candidate
    | false => fallback

handleWebErrors = <R>(operation: Effect<HttpServerResponse.HttpServerResponse, AppError, R>) =>
  operation
  |> catch
    | NotFound(_) => htmlStatus(errorPage(Option.none(), "The page you requested could not be found."), 404) |>> sync
    | Forbidden(_) => htmlStatus(errorPage(Option.none(), "You are not allowed to do that."), 403) |>> sync
    | Unauthorized(_) => redirectTo("/login") |>> sync
    | ValidationError(cause) => htmlStatus(errorPage(Option.none(), cause.message), 400) |>> sync
    | Conflict(cause) => htmlStatus(errorPage(Option.none(), cause.message), 409) |>> sync
    | InvalidCredentials(_) => htmlStatus(errorPage(Option.none(), "Invalid credentials."), 401) |>> sync
    | DatabaseError(_) => htmlStatus(errorPage(Option.none(), "Unexpected server error."), 500) |>> sync
    | CryptoError(_) => htmlStatus(errorPage(Option.none(), "Unexpected server error."), 500) |>> sync

renderArticle = (slug: String, viewer: Option<UserRow>, errors: Array<String>) =>
  effect {
    articles <- Articles
    commentsService <- Comments
    id = viewerIdOf(viewer)
    article <- articles.get(slug, id)
    comments <- commentsService.list(slug, id)
    => htmlResponse(articlePage(viewer, article, comments, errors))
  }

// --- Home and tags ---

homeHandler =
  effect {
    auth <- Auth
    articles <- Articles
    request <- HttpServerRequest.HttpServerRequest
    query <- HttpServerRequest.schemaSearchParams(HomeQuery) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    wantFollowing = query.feed #= "following"
    response <- match viewer
      | None when wantFollowing => Effect.sync(() => redirectTo("/login"))
      | _ =>
          effect {
            page = clampPage(query.page)
            offset = (page - 1) * 10
            result <- match viewer
              | Some(account) when wantFollowing =>
                  articles.feed(account.id, 10, offset)
              | _ =>
                  articles.list(viewerIdOf(viewer), {
                    tag: ""
                    author: ""
                    favorited: ""
                    limit: 10
                    offset
                  })
            activeFeed = match viewer
              | Some(_) when wantFollowing => "following"
              | _ => "global"
            basePath = match activeFeed
              | "following" => "/?feed=following"
              | _ => ""
            tags <- articles.tags()
            => htmlResponse(homePage(viewer, result, tags, activeFeed, "", page, basePath))
          }
    => response
  }
  |> handleWebErrors

tagHandler =
  effect {
    auth <- Auth
    articles <- Articles
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(TagParams) |> Effect.mapError(invalidParams)
    query <- HttpServerRequest.schemaSearchParams(PageQuery) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    page = clampPage(query.page)
    offset = (page - 1) * 10
    result <- articles.list(viewerIdOf(viewer), {
      tag: params.tag
      author: ""
      favorited: ""
      limit: 10
      offset
    })
    tags <- articles.tags()
    => htmlResponse(homePage(viewer, result, tags, "tag", params.tag, page, "/tag/{params.tag}"))
  }
  |> handleWebErrors

// --- Authentication ---

loginPageHandler =
  effect {
    auth <- Auth
    request <- HttpServerRequest.HttpServerRequest
    viewer <- auth.optionalUser(cookieToken(request))
    => htmlResponse(loginPage(viewer, []))
  }
  |> handleWebErrors

registerPageHandler =
  effect {
    auth <- Auth
    request <- HttpServerRequest.HttpServerRequest
    viewer <- auth.optionalUser(cookieToken(request))
    => htmlResponse(registerPage(viewer, []))
  }
  |> handleWebErrors

loginSubmitHandler =
  effect {
    auth <- Auth
    form <- HttpServerRequest.schemaBodyUrlParams(LoginForm) |> Effect.mapError(invalidForm)
    session <- auth.login({ email: form.email, password: form.password })
    => withAuthCookie("/", session.token)
  }
  |> catch
    | InvalidCredentials(_) =>
        htmlStatus(loginPage(Option.none(), ["Invalid email or password."]), 401) |>> sync
    | ValidationError(cause) =>
        htmlStatus(loginPage(Option.none(), [cause.message]), 422) |>> sync
  |> handleWebErrors

registerSubmitHandler =
  effect {
    auth <- Auth
    form <- HttpServerRequest.schemaBodyUrlParams(RegisterForm) |> Effect.mapError(invalidForm)
    session <- auth.register({ username: form.username, email: form.email, password: form.password })
    => withAuthCookie("/", session.token)
  }
  |> catch
    | ValidationError(cause) =>
        htmlStatus(registerPage(Option.none(), [cause.message]), 422) |>> sync
    | Conflict(cause) =>
        htmlStatus(registerPage(Option.none(), ["{cause.field} {cause.message}"]), 409) |>> sync
  |> handleWebErrors

logoutAction = expireAuthCookie("/")

// --- Settings ---

settingsPageHandler =
  effect {
    auth <- Auth
    request <- HttpServerRequest.HttpServerRequest
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | Some(user) => Effect.sync(() => htmlResponse(settingsPage(user, [])))
      | None => Effect.sync(() => redirectTo("/login"))
    => response
  }
  |> handleWebErrors

settingsSubmitHandler =
  effect {
    auth <- Auth
    request <- HttpServerRequest.HttpServerRequest
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | None => Effect.sync(() => redirectTo("/login"))
      | Some(user) =>
          effect {
            form <- HttpServerRequest.schemaBodyUrlParams(SettingsForm) |> Effect.mapError(invalidForm)
            fields: UpdateUserFields = match form.password
              | "" => ts { ({ username: form.username, email: form.email, bio: form.bio, image: form.image }) }
              | password => ({ username: form.username, email: form.email, bio: form.bio, image: form.image, password })
            updated <- auth.updateUser(user, fields)
            => redirectTo("/profile/{updated.username}")
          }
          |> catch
            | ValidationError(cause) =>
                htmlStatus(settingsPage(user, [cause.message]), 422) |>> sync
            | Conflict(cause) =>
                htmlStatus(settingsPage(user, ["{cause.field} {cause.message}"]), 409) |>> sync
    => response
  }
  |> handleWebErrors

// --- Editor ---

newEditorHandler =
  effect {
    auth <- Auth
    request <- HttpServerRequest.HttpServerRequest
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | Some(user) => Effect.sync(() => htmlResponse(editorPage(user, Option.none(), [])))
      | None => Effect.sync(() => redirectTo("/login"))
    => response
  }
  |> handleWebErrors

editEditorHandler =
  effect {
    auth <- Auth
    articles <- Articles
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | Some(user) =>
          effect {
            article <- articles.get(params.slug, user.id)
            page <- match article.author.username #= user.username
              | true => Effect.sync(() => editorPage(user, Option.some(article), []))
              | false => Effect.fail(Forbidden({ resource: "article" }))
            => htmlResponse(page)
          }
      | None => Effect.sync(() => redirectTo("/login"))
    => response
  }
  |> handleWebErrors

createArticleSubmit =
  effect {
    auth <- Auth
    articles <- Articles
    request <- HttpServerRequest.HttpServerRequest
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | None => Effect.sync(() => redirectTo("/login"))
      | Some(user) =>
          effect {
            form <- HttpServerRequest.schemaBodyUrlParams(EditorForm) |> Effect.mapError(invalidForm)
            article <- articles.create(user, {
              title: form.title
              description: form.description
              body: form.body
              tagList: parseTags(form.tagList)
            })
            => redirectTo("/article/{article.slug}")
          }
          |> catch
            | ValidationError(cause) =>
                htmlStatus(editorPage(user, Option.none(), [cause.message]), 422) |>> sync
    => response
  }
  |> handleWebErrors

updateArticleSubmit =
  effect {
    auth <- Auth
    articles <- Articles
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | None => Effect.sync(() => redirectTo("/login"))
      | Some(user) =>
          effect {
            form <- HttpServerRequest.schemaBodyUrlParams(EditorForm) |> Effect.mapError(invalidForm)
            article <- articles.update(user, params.slug, {
              title: form.title
              description: form.description
              body: form.body
              tagList: parseTags(form.tagList)
            })
            => redirectTo("/article/{article.slug}")
          }
          |> catch
            | ValidationError(cause) =>
                effect {
                  existing <- articles.get(params.slug, user.id)
                  => htmlStatus(editorPage(user, Option.some(existing), [cause.message]), 422)
                }
    => response
  }
  |> handleWebErrors

deleteArticleSubmit =
  effect {
    auth <- Auth
    articles <- Articles
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | None => Effect.sync(() => redirectTo("/login"))
      | Some(user) =>
          effect {
            _ <- articles.remove(user, params.slug)
            => redirectTo("/")
          }
    => response
  }
  |> handleWebErrors

// --- Articles, favorites, comments ---

articleHandler =
  effect {
    auth <- Auth
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    response <- renderArticle(params.slug, viewer, [])
    => response
  }
  |> handleWebErrors

favoriteToggleHandler =
  effect {
    auth <- Auth
    articles <- Articles
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | None => Effect.sync(() => redirectTo("/login"))
      | Some(user) =>
          effect {
            form <- HttpServerRequest.schemaBodyUrlParams(ReturnForm) |> Effect.mapError(invalidForm)
            current <- articles.get(params.slug, user.id)
            _ <- match current.favorited
              | true => articles.unfavorite(user.id, params.slug)
              | false => articles.favorite(user.id, params.slug)
            => redirectTo(safeReturnTo(form.returnTo, "/article/{params.slug}"))
          }
    => response
  }
  |> handleWebErrors

createCommentSubmit =
  effect {
    auth <- Auth
    commentsService <- Comments
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(SlugParams) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | None => Effect.sync(() => redirectTo("/login"))
      | Some(user) =>
          effect {
            form <- HttpServerRequest.schemaBodyUrlParams(CommentFormFields) |> Effect.mapError(invalidForm)
            bodyField: JSNullish<String> = form.body
            _ <- commentsService.create(user, params.slug, bodyField)
            => redirectTo("/article/{params.slug}")
          }
          |> catch
            | ValidationError(cause) => renderArticle(params.slug, Option.some(user), [cause.message])
    => response
  }
  |> handleWebErrors

deleteCommentSubmit =
  effect {
    auth <- Auth
    commentsService <- Comments
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(CommentParams) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | None => Effect.sync(() => redirectTo("/login"))
      | Some(user) =>
          effect {
            commentId <- match Schema.decodeUnknownOption(Schema.NumberFromString)(params.id)
              | Some(value) => Effect.succeed(value)
              | None => Effect.fail(NotFound({ resource: "comment" }))
            _ <- commentsService.remove(user, params.slug, commentId)
            => redirectTo("/article/{params.slug}")
          }
    => response
  }
  |> handleWebErrors

// --- Profiles ---

profileHandler =
  effect {
    auth <- Auth
    profiles <- Profiles
    articles <- Articles
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(UsernameParams) |> Effect.mapError(invalidParams)
    query <- HttpServerRequest.schemaSearchParams(PageQuery) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    page = clampPage(query.page)
    offset = (page - 1) * 10
    profile <- profiles.get(params.username, viewerIdOf(viewer))
    result <- articles.list(viewerIdOf(viewer), {
      tag: ""
      author: params.username
      favorited: ""
      limit: 10
      offset
    })
    => htmlResponse(profilePage(viewer, profile, result, false, page))
  }
  |> handleWebErrors

favoritesProfileHandler =
  effect {
    auth <- Auth
    profiles <- Profiles
    articles <- Articles
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(UsernameParams) |> Effect.mapError(invalidParams)
    query <- HttpServerRequest.schemaSearchParams(PageQuery) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    page = clampPage(query.page)
    offset = (page - 1) * 10
    profile <- profiles.get(params.username, viewerIdOf(viewer))
    result <- articles.list(viewerIdOf(viewer), {
      tag: ""
      author: ""
      favorited: params.username
      limit: 10
      offset
    })
    => htmlResponse(profilePage(viewer, profile, result, true, page))
  }
  |> handleWebErrors

followToggleHandler =
  effect {
    auth <- Auth
    profiles <- Profiles
    request <- HttpServerRequest.HttpServerRequest
    params <- HttpRouter.schemaPathParams(UsernameParams) |> Effect.mapError(invalidParams)
    viewer <- auth.optionalUser(cookieToken(request))
    response <- match viewer
      | None => Effect.sync(() => redirectTo("/login"))
      | Some(user) =>
          effect {
            form <- HttpServerRequest.schemaBodyUrlParams(ReturnForm) |> Effect.mapError(invalidForm)
            profile <- profiles.get(params.username, user.id)
            _ <- match profile.following
              | true => profiles.unfollow(params.username, user.id)
              | false => profiles.follow(params.username, user.id)
            => redirectTo(safeReturnTo(form.returnTo, "/profile/{params.username}"))
          }
    => response
  }
  |> handleWebErrors

// --- Static assets and fallback ---

serveFile = (path: String, contentType: String) =>
  effect {
    fs <- FileSystem.FileSystem
    body <- fs.readFileString(path) |> Effect.orDie
    => HttpServerResponse.text(body, { contentType })
  }

faviconHandler =
  effect {
    fs <- FileSystem.FileSystem
    body <- fs.readFile("favicon.ico") |> Effect.orDie
    => HttpServerResponse.uint8Array(body, { contentType: "image/x-icon" })
  }

healthHandler = HttpServerResponse.jsonUnsafe({ status: "ok" })

notFoundHandler = htmlStatus(errorPage(Option.none(), "The page you requested could not be found."), 404)

export webRoutes = Layer.mergeAll(
  HttpRouter.add("GET", "/", homeHandler),
  HttpRouter.add("GET", "/tag/:tag", tagHandler),
  HttpRouter.add("GET", "/login", loginPageHandler),
  HttpRouter.add("POST", "/login", loginSubmitHandler),
  HttpRouter.add("GET", "/register", registerPageHandler),
  HttpRouter.add("POST", "/register", registerSubmitHandler),
  HttpRouter.add("POST", "/logout", logoutAction),
  HttpRouter.add("GET", "/settings", settingsPageHandler),
  HttpRouter.add("POST", "/settings", settingsSubmitHandler),
  HttpRouter.add("GET", "/editor", newEditorHandler),
  HttpRouter.add("POST", "/editor", createArticleSubmit),
  HttpRouter.add("GET", "/editor/:slug", editEditorHandler),
  HttpRouter.add("POST", "/editor/:slug", updateArticleSubmit),
  HttpRouter.add("POST", "/editor/:slug/delete", deleteArticleSubmit),
  HttpRouter.add("GET", "/article/:slug", articleHandler),
  HttpRouter.add("POST", "/article/:slug/favorite", favoriteToggleHandler),
  HttpRouter.add("POST", "/article/:slug/comments", createCommentSubmit),
  HttpRouter.add("POST", "/article/:slug/comments/:id/delete", deleteCommentSubmit),
  HttpRouter.add("GET", "/profile/:username/favorites", favoritesProfileHandler),
  HttpRouter.add("GET", "/profile/:username", profileHandler),
  HttpRouter.add("POST", "/profile/:username/follow", followToggleHandler),
  HttpRouter.add("GET", "/styles.css", serveFile("public/styles.css", "text/css; charset=utf-8")),
  HttpRouter.add("GET", "/app.js", serveFile("public/app.js", "text/javascript; charset=utf-8")),
  HttpRouter.add("GET", "/default-avatar.svg", serveFile("public/default-avatar.svg", "image/svg+xml")),
  HttpRouter.add("GET", "/favicon.ico", faviconHandler),
  HttpRouter.add("GET", "/health", healthHandler),
  HttpRouter.add("*", "/*", notFoundHandler)
)
