import { AppModel, isCurrentUser, isSignedIn } from "../model.fun"
import { AppRoute, favoritesHref, homeHref, isFollowingFeed, pageOfRoute, profileHref, tagHref } from "../routes.fun"
import { ArticleListResponse, Profile } from "../../../../common/contract.fun"
import { DefaultEmpty, EmptyFeedMode, FeedTab, FollowingEmpty, FollowingFeed, GlobalFeed, TagFeed } from "../../../../common/view.fun"
import { AppH, ArticleFeed, ErrorBanner, FollowButton, Pagination, avatarSrc } from "./shared.fun"

feedTabOf = (following: Boolean): FeedTab =>
  match following
    | true => FollowingFeed
    | false => GlobalFeed

feedParam = (following: Boolean): String =>
  match following
    | true => "following"
    | false => "global"

emptyKindFor = (feed: FeedTab): EmptyFeedMode =>
  match feed
    | FollowingFeed => FollowingEmpty
    | GlobalFeed | TagFeed => DefaultEmpty

YourFeedTab = (h: AppH, authenticated: Boolean, activeFeed: FeedTab) =>
  match authenticated
    | false => ""
    | true =>
        h.li.class("nav-item").children(
          h.a
            .class(match activeFeed | FollowingFeed => "nav-link active" | GlobalFeed | TagFeed => "nav-link")
            .attr("href", homeHref("following", 1))
            .children("Your Feed")
        )

GlobalFeedTab = (h: AppH, activeFeed: FeedTab) =>
  h.li.class("nav-item").children(
    h.a
      .class(match activeFeed | GlobalFeed => "nav-link active" | FollowingFeed | TagFeed => "nav-link")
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

export HomeView = (h: AppH, model: AppModel, list: ArticleListResponse, tags: Array<String>, activeTag: String) =>
  route = model.route
  feedFollowing = isFollowingFeed(route)
  page = pageOfRoute(route)
  activeFeed = match activeTag #! ""
    | true => TagFeed
    | false => feedTabOf(feedFollowing)
  feed = feedParam(feedFollowing)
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
              YourFeedTab(h, isSignedIn(model.auth), activeFeed),
              GlobalFeedTab(h, activeFeed),
              TagTab(h, activeTag)
            )
          ),
          ArticleFeed(h, list.articles, emptyKindFor(activeFeed)),
          Pagination(h, page, list.articlesCount, baseHref)
        ),
        h.div.class("col-md-3").children(
          h.div.class("sidebar").children(
            h.p("Popular Tags"),
            h.div.class("tag-list").children(
              tags |> map((tag) =>
                h.a.class("tag-pill tag-default").attr("href", tagHref(tag, 1)).children(tag)
              )
            )
          )
        )
      )
    )
  )

ProfileAction = (h: AppH, model: AppModel, profile: Profile) =>
  match isCurrentUser(model.auth, profile.username)
    | true =>
        h.a
          .class("btn btn-sm btn-outline-secondary action-btn")
          .attr("href", AppRoute.Settings.href())
          .children("Edit Profile Settings")
    | false => FollowButton(h, profile.username, profile.following)

bioBlock = (h: AppH, bio: Option<String>) =>
  match bio
    | Some(text) when (text |> trim) #! "" => h.p(text)
    | _ => ""

export ProfileView = (h: AppH, model: AppModel, profile: Profile, list: ArticleListResponse) =>
  favoritesTab = match model.route
    | Favorites(_) => true
    | _ => false
  page = pageOfRoute(model.route)
  baseHref = (targetPage: Number): String =>
    match favoritesTab
      | true => favoritesHref(profile.username, targetPage)
      | false => profileHref(profile.username, targetPage)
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
          ArticleFeed(h, list.articles, DefaultEmpty),
          Pagination(h, page, list.articlesCount, baseHref)
        )
      )
    )
  )
