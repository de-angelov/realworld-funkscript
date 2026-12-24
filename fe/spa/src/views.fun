import { AccountEvent, LoggedOut } from "./messages.fun"
import { AppModel } from "./model.fun"
import { AppRoute, profileHref } from "./routes.fun"
import { User } from "../../../common/contract.fun"
import { LoginView, RegisterView, SettingsView } from "./views/account.fun"
import { ArticleView } from "./views/article.fun"
import { EditorView } from "./views/editor.fun"
import { HomeView, ProfileView } from "./views/feed.fun"
import { AppH, ErrorMessages, avatarSrc } from "./views/shared.fun"

export NotFoundView = (h: AppH, model: AppModel) =>
  h.div.class("container page").children(
    h.div.class("row").children(
      h.div.class("col-md-8 offset-md-2").children(
        h.h1("Something went wrong"),
        h.p("The page you requested could not be found."),
        h.a.attr("href", "/").children("Back to home")
      )
    )
  )

AuthedNav = (h: AppH, user: User) => [
  h.li.class("nav-item").children(
    h.a.class("nav-link").attr("href", "/editor").children(
      h.i.class("ion-compose"),
      " New Article"
    )
  ),
  h.li.class("nav-item").children(
    h.a.class("nav-link").attr("href", "/settings").children(
      h.i.class("ion-gear-a"),
      " Settings"
    )
  ),
  h.li.class("nav-item").children(
    h.a
      .class("nav-link")
      .attr("href", profileHref(user.username, 1))
      .children(h.img.class("user-pic").attr("src", avatarSrc(user.image)), user.username)
  )
]

GuestNav = (h: AppH) => [
  h.li.class("nav-item").children(
    h.a.class("nav-link").attr("href", AppRoute.Login.href()).children("Sign in")
  ),
  h.li.class("nav-item").children(
    h.a.class("nav-link").attr("href", AppRoute.Register.href()).children("Sign up")
  )
]

NavLinks = (h: AppH, model: AppModel) =>
  match model.auth
    | SignedIn(user) => AuthedNav(h, user)
    | Guest => GuestNav(h)
    | CheckingSession => []

export Navbar = (h: AppH, model: AppModel) =>
  h.nav.class("navbar navbar-light").children(
    h.div.class("container").children(
      h.a.class("navbar-brand").attr("href", AppRoute.Home.href()).children("conduit"),
      h.ul.class("nav navbar-nav pull-xs-right").children(
        h.li.class("nav-item").children(
          h.a.class("nav-link").attr("href", AppRoute.Home.href()).children("Home")
        ),
        NavLinks(h, model)
      )
    )
  )

LoadedPage = (h: AppH, model: AppModel) =>
  route = model.route
  match route
    | { _tag: "Home" } => HomeView(h, model, "")
    | { _tag: "Tag" } => HomeView(h, model, route.params.tag)
    | { _tag: "Login" } => LoginView(h, model)
    | { _tag: "Register" } => RegisterView(h, model)
    | { _tag: "Settings" } => SettingsView(h, model)
    | { _tag: "Editor" } => EditorView(h, model, false)
    | { _tag: "EditArticle" } => EditorView(h, model, true)
    | { _tag: "Article" } => match model.article
        | Some(article) => ArticleView(h, model, article)
        | None => NotFoundView(h, model)
    | { _tag: "Profile" } => match model.profile
        | Some(profile) => ProfileView(h, model, profile, false)
        | None => NotFoundView(h, model)
    | { _tag: "Favorites" } => match model.profile
        | Some(profile) => ProfileView(h, model, profile, true)
        | None => NotFoundView(h, model)
    | { _tag: "NotFound" } => NotFoundView(h, model)

export PageContent = (h: AppH, model: AppModel) =>
  match model.pageState
    | Loading => h.div.class("container page loading-message").children("Loading...")
    | LoadError(message) => h.div.class("container page").children(ErrorMessages(h, [message]))
    | Ready => LoadedPage(h, model)
