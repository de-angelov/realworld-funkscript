import { Command } from "effect/ui"
import { encodePart, request } from "../api.fun"
import { FavoriteUpdated, FollowUpdated, SocialActionFailed, SocialEvent, SocialMessage } from "../messages.fun"
import { AppModel, AppUpdate } from "../model.fun"
import { loginCommand } from "../routes.fun"
import { Article, Profile, decodeArticle, decodeProfile, errorMessage } from "../types.fun"

schema ToggleFavoriteArgs = {
  token: String
  slug: String
  favorited: Boolean
}

schema ToggleFollowArgs = {
  token: String
  username: String
  following: Boolean
}

ToggleFavorite = Command.make("ToggleFavorite", { args: ToggleFavoriteArgs }, (args) =>
  effect {
    method =
      match args.favorited
        | true => "DELETE"
        | false => "POST"
    result <- request(method, "/api/articles/{encodePart(args.slug)}/favorite", args.token, "")
    message =
      match result.ok
        | false => SocialActionFailed(errorMessage(result.status, result.body))
        | true => match decodeArticle(result.body)
          | Some(article) => FavoriteUpdated(article)
          | None => SocialActionFailed("Invalid response from server.")
    => SocialEvent(message)
  }
)

ToggleFollow = Command.make("ToggleFollow", { args: ToggleFollowArgs }, (args) =>
  effect {
    method =
      match args.following
        | true => "DELETE"
        | false => "POST"
    result <- request(method, "/api/profiles/{encodePart(args.username)}/follow", args.token, "")
    message =
      match result.ok
        | false => SocialActionFailed(errorMessage(result.status, result.body))
        | true => match decodeProfile(result.body)
          | Some(profile) => FollowUpdated(profile)
          | None => SocialActionFailed("Invalid response from server.")
    => SocialEvent(message)
  }
)

updateProfileFields = (profile: Profile, updated: Profile): Profile =>
  match profile.username #= updated.username
    | true => {
      username: updated.username
      bio: updated.bio
      image: updated.image
      following: updated.following
    }
    | false => profile

updateArticleAuthor = (article: Article, updated: Profile): Article =>
  match article.author.username #= updated.username
    | true => {
      ...article
      author: updateProfileFields(article.author, updated)
    }
    | false => article

favoriteStateOf = (model: AppModel, slug: String): Boolean =>
  match model.article.slug #= slug
    | true => model.article.favorited
    | false =>
      model.articles
      |> findFirst((article) => article.slug #= slug)
      |> match
        | Some(article) => article.favorited
        | None => false

articleAuthorFollowing = (articles: Array<Article>, username: String): Boolean =>
  articles
  |> findFirst((article) => article.author.username #= username)
  |> match
    | Some(article) => article.author.following
    | None => false

followingFromModel = (model: AppModel, username: String): Boolean =>
  match model.article.author.username #= username
    | true => model.article.author.following
    | false => articleAuthorFollowing(model.articles, username)

followingStateOf = (model: AppModel, username: String): Boolean =>
  match model.profile.username #= username
    | true => model.profile.following
    | false => followingFromModel(model, username)

handleFavoriteUpdated = (step: AppUpdate, article: Article) =>
  model = step.model
  nextArticle =
    match model.article.slug #= article.slug
      | true => article
      | false => model.article
  nextArticles =
    model.articles
    |> map((item) =>
      match item.slug #= article.slug
        | true => article
        | false => item
    )
  => step.set({
    ...model
    article: nextArticle
    articles: nextArticles
    errors: []
  })

handleFollowUpdated = (step: AppUpdate, profile: Profile) =>
  model = step.model
  nextProfile = updateProfileFields(model.profile, profile)
  nextArticle = updateArticleAuthor(model.article, profile)
  nextArticles = model.articles |> map((item) => updateArticleAuthor(item, profile))
  => step.set({
    ...model
    profile: nextProfile
    article: nextArticle
    articles: nextArticles
    errors: []
  })

handleClickedFavorite = (step: AppUpdate, slug: String) =>
  match step.model.authenticated
    | false => step.run(Command.asNoop(loginCommand()))
    | true =>
        step.run(ToggleFavorite.make({
          token: step.model.token
          slug
          favorited: favoriteStateOf(step.model, slug)
        }))

handleClickedFollow = (step: AppUpdate, username: String) =>
  match step.model.authenticated
    | false => step.run(Command.asNoop(loginCommand()))
    | true =>
        step.run(ToggleFollow.make({
          token: step.model.token
          username
          following: followingStateOf(step.model, username)
        }))

export updateSocial = (step: AppUpdate, message: SocialMessage) =>
  match message
    | ClickedFavorite(slug) => handleClickedFavorite(step, slug)
    | ClickedFollow(username) => handleClickedFollow(step, username)
    | FavoriteUpdated(article) => handleFavoriteUpdated(step, article)
    | FollowUpdated(profile) => handleFollowUpdated(step, profile)
    | SocialActionFailed(failure) => step.evolve({ errors: [failure] })
