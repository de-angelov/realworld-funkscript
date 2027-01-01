import { Option } from "effect"
import { Html } from "effect/ui/html"
import { AppMessage, ClickedFavorite, ClickedFollow, SocialEvent } from "../messages.fun"
import { AppModel } from "../model.fun"
import { AppRoute, profileHref, tagHref } from "../routes.fun"
import { Article } from "../../../../common/contract.fun"

export schema AppH = Html.H<AppMessage>

export avatarSrc = (source: Option<String>): String =>
  image = Option.getOrElse(source, () => "/default-avatar.svg")
  absolute = (image |> startsWith("http://")) or (image |> startsWith("https://"))
  local = image |> startsWith("/")
  valid = absolute or local
  match valid
    | true => image
    | false => "/default-avatar.svg"

export ErrorMessages = (h: AppH, errors: Array<String>) =>
  match errors.length
    | 0 => ""
    | _ => h.ul.class("error-messages").children(errors |> map((message) => h.li(message)))

favoriteLabel = (favorited: Boolean, label: String) =>
  match favorited
    | true => "Unfavorite {label}"
    | false => "Favorite {label}"

export FavoriteButton = (h: AppH, article: Article, label: String) =>
  h.button
    .attr("type", "button")
    .class(match article.favorited | true => "btn btn-sm btn-primary" | false => "btn btn-sm btn-outline-primary")
    .on("click", SocialEvent(ClickedFavorite(article.slug, article.favorited)))
    .children(favoriteLabel(article.favorited, label), " ", h.span.class("counter").children("({article.favoritesCount})"))

export FollowButton = (h: AppH, username: String, following: Boolean) =>
  h.button
    .attr("type", "button")
    .class(match following | true => "btn btn-sm btn-secondary" | false => "btn btn-sm btn-outline-secondary")
    .on("click", SocialEvent(ClickedFollow(username, following)))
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

export Pagination = (h: AppH, currentPage: Number, totalCount: Number, hrefFor: (page: Number) => String) =>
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
          h.a.attr("href", AppRoute.Home.href()).children("Browse the Global Feed"),
          " to discover authors to follow."
        )
    | _ => h.div.class("empty-feed-message").children("No articles are here... yet.")

export ArticleFeed = (h: AppH, articles: Array<Article>, emptyKind: String) =>
  match articles.length
    | 0 => EmptyFeed(h, emptyKind)
    | _ => h.div.children(articles |> map((article) => ArticlePreview(h, article)))

export ErrorBanner = (h: AppH, model: AppModel) => ErrorMessages(h, model.errors)
