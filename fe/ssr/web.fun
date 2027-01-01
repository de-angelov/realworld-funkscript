// Server-rendered Conduit pages and form actions.
import { Effect, FileSystem, Layer, Option, Schema } from "effect"
import { HttpRouter, HttpServerRequest, HttpServerResponse } from "effect/http"
import { Auth } from "../../be/src/auth.fun"
import { Articles } from "../../be/src/articles.fun"
import { Comments } from "../../be/src/comments.fun"
import { Profiles } from "../../be/src/profiles.fun"
import { UserRow, commentIdOf, viewerIdOf } from "../../be/src/domain.fun"
import { UpdateUserFields } from "../../common/contract.fun"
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
} from "../../be/src/errors.fun"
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

parseIntParam = (value: String, fallback: Number) =>
  decoded = Schema.decodeUnknownOption(Schema.NumberFromString.check(Schema.isInt()))(value)
  => decoded |> Option.getOrElse(() => fallback)

clampPage = (value: String) =>
  parsed = parseIntParam(value, 1)
  match
    | parsed < 1 => 1
    | _ => parsed

parseTags = (raw: String) =>
  raw
  |> split(/[,\s]+/)
  |> map((tag) => tag |> trim)
  |> filter((tag) => tag #! "")

safeReturnTo = (candidate: String, fallback: String) =>
  safe = (candidate |> startsWith("/")) and not (candidate |> startsWith("//"))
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

currentViewer =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    => viewer <- Auth.optionalUser(cookieToken(request))
  }

requireViewer =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    => user <- Auth.requireUser(cookieToken(request))
  }

slugParam =
  HttpRouter.schemaPathParams(SlugParams)
  |> map((params) => params.slug)
  |> mapError(invalidParams)

usernameParam =
  HttpRouter.schemaPathParams(UsernameParams)
  |> map((params) => params.username)
  |> mapError(invalidParams)

renderArticle = (slug: String, viewer: Option<UserRow>, errors: Array<String>) =>
  effect {
    id = viewerIdOf(viewer)
    loaded <- par (2) {
      article <- Articles.get(slug, id)
      comments <- Comments.list(slug, id)
    }
    => htmlResponse(articlePage(viewer, loaded.article, loaded.comments, errors))
  }

// --- Home and tags ---

homeHandler =
  effect {
    query <- HttpServerRequest.schemaSearchParams(HomeQuery) |> mapError(invalidParams)
    viewer <- currentViewer
    wantFollowing = query.feed #= "following"
    => response <- match viewer
      | None when wantFollowing => redirectTo("/login") |>> sync
      | _ =>
          effect {
            page = clampPage(query.page)
            offset = (page - 1) * 10
            articles <- Articles
            loaded <- par (2) {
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
              tags <- articles.tags()
            }
            activeFeed = match viewer
              | Some(_) when wantFollowing => "following"
              | _ => "global"
            basePath = match activeFeed
              | "following" => "/?feed=following"
              | _ => ""
            => htmlResponse(homePage(viewer, loaded.result, loaded.tags, activeFeed, "", page, basePath))
          }
  }
  |> handleWebErrors

tagHandler =
  effect {
    params <- HttpRouter.schemaPathParams(TagParams) |> mapError(invalidParams)
    query <- HttpServerRequest.schemaSearchParams(PageQuery) |> mapError(invalidParams)
    viewer <- currentViewer
    page = clampPage(query.page)
    offset = (page - 1) * 10
    loaded <- par (2) {
      result <- Articles.list(viewerIdOf(viewer), {
        tag: params.tag
        author: ""
        favorited: ""
        limit: 10
        offset
      })
      tags <- Articles.tags()
    }
    => htmlResponse(homePage(viewer, loaded.result, loaded.tags, "tag", params.tag, page, "/tag/{params.tag}"))
  }
  |> handleWebErrors

// --- Authentication ---

loginPageHandler =
  effect {
    viewer <- currentViewer
    => htmlResponse(loginPage(viewer, []))
  }
  |> handleWebErrors

registerPageHandler =
  effect {
    viewer <- currentViewer
    => htmlResponse(registerPage(viewer, []))
  }
  |> handleWebErrors

loginSubmitHandler =
  effect {
    form <- HttpServerRequest.schemaBodyUrlParams(LoginForm) |> mapError(invalidForm)
    session <- Auth.login({ email: form.email, password: form.password })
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
    form <- HttpServerRequest.schemaBodyUrlParams(RegisterForm) |> mapError(invalidForm)
    session <- Auth.register({ username: form.username, email: form.email, password: form.password })
    => withAuthCookie("/", session.token)
  }
  |> catch
    | ValidationError(cause) =>
        htmlStatus(registerPage(Option.none(), [cause.message]), 422) |>> sync
    | Conflict(cause) =>
        htmlStatus(registerPage(Option.none(), ["{cause.field} {cause.message}"]), 409) |>> sync
  |> handleWebErrors

logoutAction =
  effect {
    request <- HttpServerRequest.HttpServerRequest
    auth <- Auth
    _ <- match cookieToken(request)
      | Some(token) => auth.logout(token)
      | None => Effect.void
    => expireAuthCookie("/")
  }
  |> handleWebErrors

// --- Settings ---

settingsPageHandler =
  effect {
    user <- requireViewer
    => htmlResponse(settingsPage(user, []))
  }
  |> handleWebErrors

settingsSubmitHandler =
  effect {
    user <- requireViewer
    => response <-
      effect {
        form <- HttpServerRequest.schemaBodyUrlParams(SettingsForm) |> mapError(invalidForm)
        fields: UpdateUserFields = match form.password
          | "" => ({ username: form.username, email: form.email, bio: form.bio, image: form.image })
          | password => ({ username: form.username, email: form.email, bio: form.bio, image: form.image, password })
        updated <- Auth.updateUser(user, fields)
        => redirectTo("/profile/{updated.username}")
      }
      |> catch
        | ValidationError(cause) =>
            htmlStatus(settingsPage(user, [cause.message]), 422) |>> sync
        | Conflict(cause) =>
            htmlStatus(settingsPage(user, ["{cause.field} {cause.message}"]), 409) |>> sync
  }
  |> handleWebErrors

// --- Editor ---

newEditorHandler =
  effect {
    user <- requireViewer
    => htmlResponse(editorPage(user, Option.none(), []))
  }
  |> handleWebErrors

editEditorHandler =
  effect {
    slug <- slugParam
    user <- requireViewer
    articles <- Articles
    article <- articles.get(slug, Option.some(user.id))
    |> Effect.filterOrFail((item) => item.author.username #= user.username, () => Forbidden({ resource: "article" }))
    => htmlResponse(editorPage(user, Option.some(article), []))
  }
  |> handleWebErrors

createArticleSubmit =
  effect {
    user <- requireViewer
    => response <-
      effect {
        form <- HttpServerRequest.schemaBodyUrlParams(EditorForm) |> mapError(invalidForm)
        article <- Articles.create(user, {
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
  }
  |> handleWebErrors

updateArticleSubmit =
  effect {
    slug <- slugParam
    user <- requireViewer
    => response <-
      effect {
        form <- HttpServerRequest.schemaBodyUrlParams(EditorForm) |> mapError(invalidForm)
        article <- Articles.update(user, slug, {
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
              existing <- Articles.get(slug, Option.some(user.id))
              => htmlStatus(editorPage(user, Option.some(existing), [cause.message]), 422)
            }
  }
  |> handleWebErrors

deleteArticleSubmit =
  effect {
    slug <- slugParam
    user <- requireViewer
    _ <- Articles.remove(user, slug)
    => redirectTo("/")
  }
  |> handleWebErrors

// --- Articles, favorites, comments ---

articleHandler =
  effect {
    slug <- slugParam
    viewer <- currentViewer
    => response <- renderArticle(slug, viewer, [])
  }
  |> handleWebErrors

favoriteToggleHandler =
  effect {
    slug <- slugParam
    user <- requireViewer
    form <- HttpServerRequest.schemaBodyUrlParams(ReturnForm) |> mapError(invalidForm)
    articles <- Articles
    current <- articles.get(slug, Option.some(user.id))
    _ <- match current.favorited
      | true => articles.unfavorite(user.id, slug)
      | false => articles.favorite(user.id, slug)
    => redirectTo(safeReturnTo(form.returnTo, "/article/{slug}"))
  }
  |> handleWebErrors

createCommentSubmit =
  effect {
    slug <- slugParam
    user <- requireViewer
    => response <-
      effect {
        form <- HttpServerRequest.schemaBodyUrlParams(CommentFormFields) |> mapError(invalidForm)
        bodyField: JSNullish<String> = form.body
        _ <- Comments.create(user, slug, bodyField)
        => redirectTo("/article/{slug}")
      }
      |> catch
        | ValidationError(cause) => renderArticle(slug, Option.some(user), [cause.message])
  }
  |> handleWebErrors

deleteCommentSubmit =
  effect {
    params <- HttpRouter.schemaPathParams(CommentParams) |> mapError(invalidParams)
    user <- requireViewer
    commentId <- commentIdOf(params.id)
    _ <- Comments.remove(user, params.slug, commentId)
    => redirectTo("/article/{params.slug}")
  }
  |> handleWebErrors

// --- Profiles ---

renderProfile = (favoritesTab: Boolean) =>
  effect {
    username <- usernameParam
    query <- HttpServerRequest.schemaSearchParams(PageQuery) |> mapError(invalidParams)
    viewer <- currentViewer
    page = clampPage(query.page)
    offset = (page - 1) * 10
    id = viewerIdOf(viewer)
    articleQuery = match favoritesTab
      | true => { tag: "", author: "", favorited: username, limit: 10, offset }
      | false => { tag: "", author: username, favorited: "", limit: 10, offset }
    loaded <- par (2) {
      profile <- Profiles.get(username, id)
      result <- Articles.list(id, articleQuery)
    }
    => htmlResponse(profilePage(viewer, loaded.profile, loaded.result, favoritesTab, page))
  }
  |> handleWebErrors

profileHandler = renderProfile(false)

favoritesProfileHandler = renderProfile(true)

followToggleHandler =
  effect {
    username <- usernameParam
    user <- requireViewer
    form <- HttpServerRequest.schemaBodyUrlParams(ReturnForm) |> mapError(invalidForm)
    profiles <- Profiles
    profile <- profiles.get(username, Option.some(user.id))
    _ <- match profile.following
      | true => profiles.unfollow(username, user.id)
      | false => profiles.follow(username, user.id)
    => redirectTo(safeReturnTo(form.returnTo, "/profile/{username}"))
  }
  |> handleWebErrors

// --- Static assets and fallback ---

serveFile = (path: String, contentType: String) =>
  effect {
    fs <- FileSystem.FileSystem
    body <- fs.readFileString(path) |> orDie
    => HttpServerResponse.text(body, { contentType })
  }

faviconHandler =
  effect {
    fs <- FileSystem.FileSystem
    body <- fs.readFile("favicon.ico") |> orDie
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
  HttpRouter.add("GET", "/styles.css", serveFile("fe/ssr/public/styles.css", "text/css; charset=utf-8")),
  HttpRouter.add("GET", "/app.js", serveFile("fe/ssr/public/app.js", "text/javascript; charset=utf-8")),
  HttpRouter.add("GET", "/default-avatar.svg", serveFile("fe/ssr/public/default-avatar.svg", "image/svg+xml")),
  HttpRouter.add("GET", "/favicon.ico", faviconHandler),
  HttpRouter.add("GET", "/health", healthHandler),
  HttpRouter.add("*", "/*", notFoundHandler)
)
