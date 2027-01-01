// Typed Effect UI routes for the Conduit SPA.
import { Command, Route, Router } from "effect/ui"
import { Schema } from "effect"

export schema AppRoute = Route.union({
  Home: Route.make("/", {
    search: {
      feed: Schema.optional(Schema.String)
      page: Schema.optional(Schema.Number)
    }
  })
  Tag: Route.make("/tag/:tag", {
    params: { tag: Schema.String }
    search: { page: Schema.optional(Schema.Number) }
  })
  Login: Route.make("/login")
  Register: Route.make("/register")
  Editor: Route.make("/editor")
  EditArticle: Route.make("/editor/:slug", { params: { slug: Schema.String } })
  Article: Route.make("/article/:slug", { params: { slug: Schema.String } })
  Favorites: Route.make("/profile/:username/favorites", {
    params: { username: Schema.String }
    search: { page: Schema.optional(Schema.Number) }
  })
  Profile: Route.make("/profile/:username", {
    params: { username: Schema.String }
    search: { page: Schema.optional(Schema.Number) }
  })
  Settings: Route.make("/settings")
  NotFound: Route.make("/*")
})

numberOr = (value: JSNullish<Number>, fallback: Number): Number =>
  match value
    | Some(n) => n
    | None => fallback

export pageOfRoute = (route: AppRoute): Number =>
  match route
    | Home({ search }) => numberOr(search.page, 1)
    | Tag({ search }) => numberOr(search.page, 1)
    | Profile({ search }) => numberOr(search.page, 1)
    | Favorites({ search }) => numberOr(search.page, 1)
    | Login | Register | Editor | EditArticle(_) | Article(_) | Settings | NotFound => 1

export isFollowingFeed = (route: AppRoute): Boolean =>
  match route
    | Home({ search }) =>
        match search.feed
          | "following" => true
          | _ => false
    | _ => false

export homeHref = (feed: String, page: Number): String =>
  match feed
    | "following" =>
        match page > 1
          | true => AppRoute.Home.href({ search: { feed: "following", page } })
          | false => AppRoute.Home.href({ search: { feed: "following" } })
    | _ => match page > 1
      | true => AppRoute.Home.href({ search: { page } })
      | false => AppRoute.Home.href()

export tagHref = (tag: String, page: Number): String =>
  match page > 1
    | true => AppRoute.Tag.href({ params: { tag }, search: { page } })
    | false => AppRoute.Tag.href({ params: { tag } })

export profileHref = (username: String, page: Number): String =>
  match page > 1
    | true => AppRoute.Profile.href({ params: { username }, search: { page } })
    | false => AppRoute.Profile.href({ params: { username } })

export favoritesHref = (username: String, page: Number): String =>
  match page > 1
    | true => AppRoute.Favorites.href({ params: { username }, search: { page } })
    | false => AppRoute.Favorites.href({ params: { username } })

export navigate = (route: AppRoute) => Command.asNoop(Router.push(AppRoute, route))

export homeCommand = () => navigate(AppRoute.Home())

export loginCommand = () => navigate(AppRoute.Login())

export articleCommand = (slug: String) => navigate(AppRoute.Article({ params: { slug } }))

export profileCommand = (username: String) => navigate(AppRoute.Profile({ params: { username } }))

export requiresAuth = (route: AppRoute): Boolean =>
  match route
    | Settings | Editor | EditArticle(_) => true
    | Home(_) => isFollowingFeed(route)
    | Tag(_) | Article(_) | Profile(_) | Favorites(_) | Login | Register | NotFound => false
