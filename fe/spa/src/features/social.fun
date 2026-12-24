import { Effect } from "effect"
import { Command } from "effect/ui"
import { makeClient, errorMessage, memberHeaders } from "../api.fun"
import { FavoriteUpdated, FollowUpdated, SocialActionFailed, SocialEvent, SocialMessage } from "../messages.fun"
import { ArticleData, FeedData, ProfileData } from "../types.fun"
import { Loaded, AppUpdate } from "../model.fun"
import { loginCommand } from "../routes.fun"
import { SessionToken, Article, Profile } from "../../../../common/contract.fun"

schema ToggleFavoriteArgs = {
  token: SessionToken
  slug: String
  favorited: Boolean
}

schema ToggleFollowArgs = {
  token: SessionToken
  username: String
  following: Boolean
}

ToggleFavorite = Command.make("ToggleFavorite", { args: ToggleFavoriteArgs }, (args) =>
  request = { headers: memberHeaders(args.token), params: { slug: args.slug } }
  => Effect.flatMap(makeClient, (api) =>
    match args.favorited
      | true => api.unfavorite(request)
      | false => api.favorite(request)
  )
  |> Effect.match({
    onFailure: (cause) => SocialEvent(SocialActionFailed(errorMessage(cause)))
    onSuccess: (response) => SocialEvent(FavoriteUpdated(response.article))
  })
)

ToggleFollow = Command.make("ToggleFollow", { args: ToggleFollowArgs }, (args) =>
  request = { headers: memberHeaders(args.token), params: { username: args.username } }
  => Effect.flatMap(makeClient, (api) =>
    match args.following
      | true => api.unfollowProfile(request)
      | false => api.followProfile(request)
  )
  |> Effect.match({
    onFailure: (cause) => SocialEvent(SocialActionFailed(errorMessage(cause)))
    onSuccess: (response) => SocialEvent(FollowUpdated(response.profile))
  })
)

updateProfileFields = (profile: Profile, updated: Profile): Profile =>
  match profile.username #= updated.username
    | true => updated
    | false => profile

updateArticleAuthor = (article: Article, updated: Profile): Article =>
  match article.author.username #= updated.username
    | true => {
      ...article
      author: updated
    }
    | false => article

handleFavoriteUpdated = (step: AppUpdate, article: Article) =>
  update = (current: Article) => match current.slug #= article.slug
    | true => article
    | false => current
  => match step.model.pageState
    | Loaded(page) =>
        next = match page
          | FeedData(list, tags) => FeedData({ ...list, articles: list.articles |> map(update) }, tags)
          | ProfileData(profile, list) => ProfileData(profile, { ...list, articles: list.articles |> map(update) })
          | ArticleData(current, comments) => ArticleData(update(current), comments)
          | EditorData(_) => page
        => step.evolve({ pageState: Loaded(next), errors: [] })
    | _ => step.model

handleFollowUpdated = (step: AppUpdate, profile: Profile) =>
  update = (article: Article) => updateArticleAuthor(article, profile)
  => match step.model.pageState
    | Loaded(page) =>
        next = match page
          | FeedData(list, tags) => FeedData({ ...list, articles: list.articles |> map(update) }, tags)
          | ProfileData(current, list) => ProfileData(updateProfileFields(current, profile), { ...list, articles: list.articles |> map(update) })
          | ArticleData(article, comments) => ArticleData(update(article), comments)
          | EditorData(_) => page
        => step.evolve({ pageState: Loaded(next), errors: [] })
    | _ => step.model

handleClickedFavorite = (step: AppUpdate, slug: String, favorited: Boolean) =>
  match step.model.auth
    | Guest => step.run(Command.asNoop(loginCommand()))
    | CheckingSession => step.model
    | SignedIn(user) =>
        step.run(ToggleFavorite.make({
          token: user.token
          slug
          favorited
        }))

handleClickedFollow = (step: AppUpdate, username: String, following: Boolean) =>
  match step.model.auth
    | Guest => step.run(Command.asNoop(loginCommand()))
    | CheckingSession => step.model
    | SignedIn(user) =>
        step.run(ToggleFollow.make({
          token: user.token
          username
          following
        }))

export updateSocial = (step: AppUpdate, message: SocialMessage) =>
  match message
    | ClickedFavorite(slug, favorited) => handleClickedFavorite(step, slug, favorited)
    | ClickedFollow(username, following) => handleClickedFollow(step, username, following)
    | FavoriteUpdated(article) => handleFavoriteUpdated(step, article)
    | FollowUpdated(profile) => handleFollowUpdated(step, profile)
    | SocialActionFailed(failure) => step.evolve({ errors: [failure] })
