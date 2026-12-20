// View helpers for the Conduit SPA using the Effect UI HTML vocabulary.
import { Html } from "effect/ui/html"
import { AppRoute, homeHref, profileHref, favoritesHref, tagHref } from "./routes.fun"
import { AppModel } from "./model.fun"
import {
  AddedEditorTag,
  AppMessage,
  ClickedDeleteArticle,
  ClickedDeleteComment,
  ClickedFavorite,
  ClickedFollow,
  FieldChanged,
  Ignored,
  LoggedOut,
  RemovedEditorTag,
  SubmittedArticle,
  SubmittedComment,
  SubmittedLogin,
  SubmittedRegister,
  SubmittedSettings
} from "./messages.fun"
import { Article, Comment, Profile, User } from "./types.fun"

ts {
  export type AppH = Html.H<AppMessage>
}

textOr = (value: JSNullish<String>, fallback: String): String =>
  match value
    | Success(text) => text
    | Failure(_) => fallback

numberOr = (value: JSNullish<Number>, fallback: Number): Number =>
  match value
    | Success(n) => n
    | Failure(_) => fallback

isFollowingRoute = (route: AppRoute): Boolean =>
  match route
    | { _tag: "Home" } =>
        match route.search.feed
          | "following" => true
          | _ => false
    | _ => false

feedName = (following: Boolean): String =>
  match following
    | true => "following"
    | false => "global"

emptyKindFor = (feed: String): String =>
  match feed #= "following"
    | true => "following"
    | false => "default"

pageOfRoute = (route: AppRoute): Number =>
  match route
    | { _tag: "Home" } => numberOr(route.search.page, 1)
    | { _tag: "Tag" } => numberOr(route.search.page, 1)
    | { _tag: "Profile" } => numberOr(route.search.page, 1)
    | { _tag: "Favorites" } => numberOr(route.search.page, 1)
    | _ => 1

feedOfRoute = (route: AppRoute): String =>
  match route
    | { _tag: "Home" } => match route.search.feed
        | "following" => "following"
        | _ => "global"
    | _ => "global"

export avatarSrc = (image: String): String =>
  absolute = (image |> startsWith("http://")) or (image |> startsWith("https://"))
  local = image |> startsWith("/")
  valid = absolute or local
  match valid
    | true => image
    | false => "/default-avatar.svg"

ErrorMessages = (h: AppH, errors: Array<String>) =>
  match errors.length
    | 0 => ""
    | _ => h.ul.class("error-messages").children(errors |> map((message) => h.li(message)))

favoriteLabel = (favorited: Boolean, label: String) =>
  match favorited
    | true => "Unfavorite {label}"
    | false => "Favorite {label}"

FavoriteButton = (h: AppH, article: Article, label: String) =>
  h.button
    .attr("type", "button")
    .class(match article.favorited | true => "btn btn-sm btn-primary" | false => "btn btn-sm btn-outline-primary")
    .on("click", ClickedFavorite(article.slug))
    .children(favoriteLabel(article.favorited, label), " ", h.span.class("counter").children("({article.favoritesCount})"))

FollowButton = (h: AppH, username: String, following: Boolean) =>
  h.button
    .attr("type", "button")
    .class(match following | true => "btn btn-sm btn-secondary" | false => "btn btn-sm btn-outline-secondary")
    .on("click", ClickedFollow(username))
    .children(match following | true => "Unfollow {username}" | false => "Follow {username}")

ArticlePreview = (h: AppH, article: Article) =>
  h.div.class("article-preview").children(
    h.div.class("article-meta").children(
      h.a.attr("href", profileHref(article.author.username, 1)).children(
        h.img.attr("src", avatarSrc(article.author.image))
      ),
      h.div.class("info").children(
        h.a.class("author").attr("href", profileHref(article.author.username, 1)).children(article.author.username),
        h.span.class("date").children(article.createdAt)
      ),
      h.div.class("pull-xs-right").children(FavoriteButton(h, article, "Article"))
    ),
    h.a
      .class("preview-link")
      .attr("href", AppRoute.Article.href({ params: { slug: article.slug } }))
      .children(
        h.h1(article.title),
        h.p(article.description),
        h.span("Read more..."),
        h.ul.class("tag-list").children(
          article.tagList |> map((tag) => h.li.class("tag-default tag-pill tag-outline").children(tag))
        )
    )
  )

Pagination = (h: AppH, currentPage: Number, totalCount: Number, hrefFor: (page: Number) => String) =>
  totalPages = Math.ceil(totalCount / 10)
  => match totalPages <= 1
    | true => ""
    | false =>
        pages = Array.makeBy(totalPages, (index) => index + 1)
        h.nav.class("pagination").children(
          pages |> map((page) =>
            h.div
              .class(match page #= currentPage | true => "page-item active" | false => "page-item")
              .children(
                h.a.class("page-link").attr("href", hrefFor(page)).children("{page}")
            )
          )
        )

EmptyFeed = (h: AppH, kind: String) =>
  match kind
    | "following" =>
        h.div.class("empty-feed-message").children(
          "Your feed is empty. ",
          h.a.attr("href", "/").children("Browse the Global Feed"),
          " to discover authors to follow."
        )
    | _ => h.div.class("empty-feed-message").children("No articles are here... yet.")

FeedArticles = (h: AppH, model: AppModel, emptyKind: String) =>
  match model.articles.length
    | 0 => EmptyFeed(h, emptyKind)
    | _ => h.div.children(model.articles |> map((article) => ArticlePreview(h, article)))

ArticleFeed = (h: AppH, model: AppModel, emptyKind: String) =>
  match model.loading
    | true => h.div.class("loading-message").children("Loading articles...")
    | false => FeedArticles(h, model, emptyKind)

ErrorBanner = (h: AppH, model: AppModel) => ErrorMessages(h, model.errors)

YourFeedTab = (h: AppH, authenticated: Boolean, activeFeed: String) =>
  match authenticated
    | false => ""
    | true =>
        h.li.class("nav-item").children(
          h.a
            .class(match activeFeed | "following" => "nav-link active" | _ => "nav-link")
            .attr("href", homeHref("following", 1))
            .children("Your Feed")
        )

GlobalFeedTab = (h: AppH, activeFeed: String) =>
  h.li.class("nav-item").children(
    h.a
      .class(match activeFeed | "global" => "nav-link active" | _ => "nav-link")
      .attr("href", homeHref("global", 1))
      .children("Global Feed")
  )

TagTab = (h: AppH, activeTag: String) =>
  match activeTag
    | "" => ""
    | tag =>
        h.li.class("nav-item").children(
          h.a.class("nav-link active").attr("href", tagHref(tag, 1)).children("#{tag}")
        )

export HomeView = (h: AppH, model: AppModel, activeTag: String) =>
  route = model.route
  feedFollowing = isFollowingRoute(route)
  page = pageOfRoute(route)
  activeFeed = match activeTag #! ""
    | true => "tag"
    | false => feedName(feedFollowing)
  feed = feedName(feedFollowing)
  baseHref = (targetPage: Number): String =>
    match activeTag #! ""
      | true => tagHref(activeTag, targetPage)
      | false => homeHref(feed, targetPage)
  => h.div.children(
    h.div.class("banner").children(
      h.div.class("container").children(
        h.h1.class("logo-font").children("conduit"),
        h.p("A place to share your knowledge.")
      )
    ),
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-9").children(
          h.div.class("feed-toggle").children(
            h.ul.class("nav nav-pills outline-active").children(
              YourFeedTab(h, model.authenticated, activeFeed),
              GlobalFeedTab(h, activeFeed),
              TagTab(h, activeTag)
            )
          ),
          ArticleFeed(h, model, emptyKindFor(activeFeed)),
          Pagination(h, page, model.articlesCount, baseHref)
        ),
        h.div.class("col-md-3").children(
          h.div.class("sidebar").children(
            h.p("Popular Tags"),
            h.div.class("tag-list").children(
              model.tags |> map((tag) =>
                h.a.class("tag-pill tag-default").attr("href", tagHref(tag, 1)).children(tag)
              )
            )
          )
        )
      )
    )
  )

export LoginView = (h: AppH, model: AppModel) =>
  h.div.class("auth-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-6 offset-md-3 col-xs-12").children(
          h.h1.class("text-xs-center").children("Sign in"),
          h.p.class("text-xs-center").children(
            h.a.attr("href", AppRoute.Register.href()).children("Need an account?")
          ),
          ErrorBanner(h, model),
          h.form.on("submit", SubmittedLogin).children(
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "email")
                .attr("type", "email")
                .attr("placeholder", "Email")
                .attr("autocomplete", "email")
                .attr("required", "")
                .value(model.loginEmail)
                .on("input", (event) => FieldChanged("loginEmail", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "password")
                .attr("type", "password")
                .attr("placeholder", "Password")
                .attr("autocomplete", "current-password")
                .attr("required", "")
                .value(model.loginPassword)
                .on("input", (event) => FieldChanged("loginPassword", event.value))
            ),
            h.button.class("btn btn-lg btn-primary pull-xs-right").attr("type", "submit").children("Sign in")
          )
        )
      )
    )
  )

export RegisterView = (h: AppH, model: AppModel) =>
  h.div.class("auth-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-6 offset-md-3 col-xs-12").children(
          h.h1.class("text-xs-center").children("Sign up"),
          h.p.class("text-xs-center").children(
            h.a.attr("href", AppRoute.Login.href()).children("Have an account?")
          ),
          ErrorBanner(h, model),
          h.form.on("submit", SubmittedRegister).children(
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "username")
                .attr("type", "text")
                .attr("placeholder", "Username")
                .attr("autocomplete", "username")
                .attr("required", "")
                .value(model.registerUsername)
                .on("input", (event) => FieldChanged("registerUsername", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "email")
                .attr("type", "email")
                .attr("placeholder", "Email")
                .attr("autocomplete", "email")
                .attr("required", "")
                .value(model.registerEmail)
                .on("input", (event) => FieldChanged("registerEmail", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "password")
                .attr("type", "password")
                .attr("placeholder", "Password")
                .attr("autocomplete", "new-password")
                .attr("required", "")
                .value(model.registerPassword)
                .on("input", (event) => FieldChanged("registerPassword", event.value))
            ),
            h.button.class("btn btn-lg btn-primary pull-xs-right").attr("type", "submit").children("Sign up")
          )
        )
      )
    )
  )

export SettingsView = (h: AppH, model: AppModel) =>
  h.div.class("settings-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-6 offset-md-3 col-xs-12").children(
          h.h1.class("text-xs-center").children("Your Settings"),
          ErrorBanner(h, model),
          h.form.on("submit", SubmittedSettings).children(
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control")
                .attr("name", "image")
                .attr("type", "text")
                .attr("placeholder", "URL of profile picture")
                .value(model.settingsImage)
                .on("input", (event) => FieldChanged("settingsImage", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "username")
                .attr("type", "text")
                .attr("placeholder", "Username")
                .attr("required", "")
                .value(model.settingsUsername)
                .on("input", (event) => FieldChanged("settingsUsername", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.textarea
                .class("form-control form-control-lg")
                .attr("name", "bio")
                .attr("rows", "8")
                .attr("placeholder", "Short bio about you")
                .value(model.settingsBio)
                .on("input", (event) => FieldChanged("settingsBio", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "email")
                .attr("type", "email")
                .attr("placeholder", "Email")
                .attr("required", "")
                .value(model.settingsEmail)
                .on("input", (event) => FieldChanged("settingsEmail", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "password")
                .attr("type", "password")
                .attr("placeholder", "New Password")
                .value(model.settingsPassword)
                .on("input", (event) => FieldChanged("settingsPassword", event.value))
            ),
            h.button.class("btn btn-lg btn-primary pull-xs-right").attr("type", "submit").children("Update Settings")
          )
        )
      )
    ),
    h.hr,
    h.form.class("container page").on("submit", LoggedOut).children(
      h.button.class("btn btn-outline-danger").attr("type", "submit").children("Or click here to logout")
    )
  )

export EditorView = (h: AppH, model: AppModel, editing: Boolean) =>
  heading = match editing | true => "Edit Article" | false => "New Article"
  => h.div.class("editor-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-10 offset-md-1 col-xs-12").children(
          ErrorBanner(h, model),
          h.form.on("submit", SubmittedArticle).children(
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "title")
                .attr("type", "text")
                .attr("placeholder", "Article Title")
                .attr("required", "")
                .value(model.editorTitle)
                .on("input", (event) => FieldChanged("editorTitle", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control")
                .attr("name", "description")
                .attr("type", "text")
                .attr("placeholder", "What's this article about?")
                .attr("required", "")
                .value(model.editorDescription)
                .on("input", (event) => FieldChanged("editorDescription", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.textarea
                .class("form-control")
                .attr("name", "body")
                .attr("rows", "8")
                .attr("placeholder", "Write your article (in markdown)")
                .attr("required", "")
                .value(model.editorBody)
                .on("input", (event) => FieldChanged("editorBody", event.value))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control")
                .attr("type", "text")
                .attr("placeholder", "Enter tags")
                .value(model.editorTagInput)
                .on("input", (event) => FieldChanged("editorTagInput", event.value))
                .on("keydown", (event) => match event.key #= "Enter" | true => AddedEditorTag | false => Ignored, { preventDefault: true }),
              h.div.class("tag-list").children(
                model.editorTags |> map((tag) =>
                  h.span.class("tag-pill tag-default").children(
                    tag,
                    " ",
                    h.i.class("ion-close-round").on("click", RemovedEditorTag(tag)).children("×")
                  )
                )
              )
            ),
            h.button
              .class("btn btn-lg pull-xs-right btn-primary")
              .attr("type", "submit")
              .children("Publish Article")
          )
        )
      )
    )
  )

ArticleAuthorActions = (h: AppH, model: AppModel, article: Article) =>
  isAuthor = match model.authenticated
    | true => model.user.username #= article.author.username
    | false => false
  => match isAuthor
    | true => [
        h.a
          .class("btn btn-sm btn-outline-secondary")
          .attr("href", AppRoute.EditArticle.href({ params: { slug: article.slug } }))
          .children("Edit Article"),
        h.button
          .attr("type", "button")
          .class("btn btn-sm btn-outline-danger")
          .on("click", ClickedDeleteArticle(article.slug))
          .children("Delete Article")
      ]
    | false => [FollowButton(h, article.author.username, article.author.following)]

CommentModOptions = (h: AppH, comment: Comment, model: AppModel) =>
  isAuthor = match model.authenticated
    | true => model.user.username #= comment.author.username
    | false => false
  => match isAuthor
    | true =>
        h.span.class("mod-options").children(
          h.i.class("ion-trash-a").on("click", ClickedDeleteComment(comment.id)).children("×")
        )
    | false => ""

CommentCard = (h: AppH, comment: Comment, model: AppModel) =>
  h.div.class("card").children(
    h.div.class("card-block").children(h.p.class("card-text").children(comment.body)),
    h.div.class("card-footer").children(
      h.a.class("comment-author").attr("href", profileHref(comment.author.username, 1)).children(
        h.img.class("comment-author-img").attr("src", avatarSrc(comment.author.image))
      ),
      h.a.class("comment-author").attr("href", profileHref(comment.author.username, 1)).children(comment.author.username),
      h.span.class("date-posted").children(comment.createdAt),
      CommentModOptions(h, comment, model)
    )
  )

CommentForm = (h: AppH, model: AppModel) =>
  match model.authenticated
    | true =>
        h.div.class("card comment-form").children(
          h.div.class("card-block").children(
            h.form.on("submit", SubmittedComment).children(
              h.textarea
                .class("form-control")
                .attr("name", "body")
                .attr("placeholder", "Write a comment...")
                .attr("rows", "3")
                .attr("required", "")
                .value(model.commentBody)
                .on("input", (event) => FieldChanged("commentBody", event.value)),
              h.div.class("card-footer").children(
                h.button.class("btn btn-sm btn-primary").attr("type", "submit").children("Post Comment")
              )
            )
          )
        )
    | false =>
        h.p.children(
          h.a.attr("href", AppRoute.Login.href()).children("Sign in"),
          " or ",
          h.a.attr("href", AppRoute.Register.href()).children("sign up"),
          " to add comments on this article."
        )

export ArticleView = (h: AppH, model: AppModel) =>
  article = model.article
  paragraphs = article.body |> split("\n")
  => h.div.class("article-page").children(
    h.div.class("banner").children(
      h.div.class("container").children(
        h.h1(article.title),
        h.div.class("article-meta").children(
          h.a.attr("href", profileHref(article.author.username, 1)).children(
            h.img.attr("src", avatarSrc(article.author.image))
          ),
          h.div.class("info").children(
            h.a.class("author").attr("href", profileHref(article.author.username, 1)).children(article.author.username),
            h.span.class("date").children(article.createdAt)
          ),
          h.div.class("article-actions").children(
            ArticleAuthorActions(h, model, article),
            FavoriteButton(h, article, "Article")
          )
        )
      )
    ),
    h.div.class("container page").children(
      ErrorBanner(h, model),
      h.div.class("row article-content").children(
        h.div.class("col-md-12").children(
          paragraphs |> map((paragraph) => h.p(paragraph)),
          h.ul.class("tag-list").children(
            article.tagList |> map((tag) => h.li.class("tag-default tag-pill tag-outline").children(tag))
          )
        )
      ),
      h.hr,
      h.div.class("row").children(
        h.div.class("col-xs-12 col-md-8 offset-md-2").children(
          CommentForm(h, model),
          model.comments |> map((comment) => CommentCard(h, comment, model))
        )
      )
    )
  )

ProfileAction = (h: AppH, model: AppModel, profile: Profile) =>
  isOwner = match model.authenticated
    | true => model.user.username #= profile.username
    | false => false
  => match isOwner
    | true =>
        h.a
          .class("btn btn-sm btn-outline-secondary action-btn")
          .attr("href", "/settings")
          .children("Edit Profile Settings")
    | false => FollowButton(h, profile.username, profile.following)

bioBlock = (h: AppH, bio: String) =>
  trimmed = bio |> trim
  match trimmed #= ""
    | true => ""
    | false => h.p(bio)

export ProfileView = (h: AppH, model: AppModel, profile: Profile, favoritesTab: Boolean) =>
  page = pageOfRoute(model.route)
  baseHref = (targetPage: Number): String =>
    match favoritesTab
      | true => favoritesHref(profile.username, targetPage)
      | false => profileHref(profile.username, targetPage)
  articleBlock = match model.loading
    | true => h.div.class("loading-message").children("Loading articles...")
    | false => match model.articles.length
        | 0 => h.div.class("empty-feed-message").children("No articles are here... yet.")
        | _ => h.div.children(model.articles |> map((article) => ArticlePreview(h, article)))
  => h.div.class("profile-page").children(
    h.div.class("user-info").children(
      h.div.class("container").children(
        h.div.class("row").children(
          h.div.class("col-xs-12 col-md-10 offset-md-1").children(
            h.img.class("user-img").attr("src", avatarSrc(profile.image)),
            h.h4(profile.username),
            bioBlock(h, profile.bio),
            ProfileAction(h, model, profile)
          )
        )
      )
    ),
    h.div.class("container").children(
      h.div.class("row").children(
        h.div.class("col-xs-12 col-md-10 offset-md-1").children(
          h.div.class("articles-toggle").children(
            h.ul.class("nav nav-pills outline-active").children(
              h.li.class("nav-item").children(
                h.a
                  .class(match favoritesTab | true => "nav-link" | false => "nav-link active")
                  .attr("href", profileHref(profile.username, 1))
                  .children("My Articles")
              ),
              h.li.class("nav-item").children(
                h.a
                  .class(match favoritesTab | true => "nav-link active" | false => "nav-link")
                  .attr("href", favoritesHref(profile.username, 1))
                  .children("Favorited Articles")
              )
            )
          ),
          ErrorBanner(h, model),
          articleBlock,
          Pagination(h, page, model.articlesCount, baseHref)
        )
      )
    )
  )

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
  match model.authenticated
    | true => AuthedNav(h, model.user)
    | false => GuestNav(h)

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

export PageContent = (h: AppH, model: AppModel) =>
  route = model.route
  match route
    | { _tag: "Home" } => HomeView(h, model, "")
    | { _tag: "Tag" } => HomeView(h, model, route.params.tag)
    | { _tag: "Login" } => LoginView(h, model)
    | { _tag: "Register" } => RegisterView(h, model)
    | { _tag: "Settings" } => SettingsView(h, model)
    | { _tag: "Editor" } => EditorView(h, model, false)
    | { _tag: "EditArticle" } => EditorView(h, model, true)
    | { _tag: "Article" } => match model.article.slug #= ""
        | true => h.div.class("container page").children(h.div.class("loading-message").children("Loading article..."))
        | false => ArticleView(h, model)
    | { _tag: "Profile" } => match model.profile.username #= ""
        | true => h.div.class("container page").children(h.div.class("loading-message").children("Loading profile..."))
        | false => ProfileView(h, model, model.profile, false)
    | { _tag: "Favorites" } => match model.profile.username #= ""
        | true => h.div.class("container page").children(h.div.class("loading-message").children("Loading profile..."))
        | false => ProfileView(h, model, model.profile, true)
    | { _tag: "NotFound" } => NotFoundView(h, model)
