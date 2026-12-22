// SPA model schema and initial state.
import { Component } from "effect/ui"
import { AppMessage } from "./messages.fun"
import { AppRoute } from "./routes.fun"
import { Article, Comment, Profile, User, emptyArticle, emptyProfile, emptyUser } from "./types.fun"

export schema AppModel = {
  route: AppRoute
  token: String
  user: User
  authenticated: Boolean
  authReady: Boolean
  loading: Boolean
  errors: Array<String>
  articles: Array<Article>
  articlesCount: Number
  tags: Array<String>
  article: Article
  comments: Array<Comment>
  profile: Profile
  loginEmail: String
  loginPassword: String
  registerUsername: String
  registerEmail: String
  registerPassword: String
  settingsUsername: String
  settingsEmail: String
  settingsBio: String
  settingsImage: String
  settingsPassword: String
  editorSlug: String
  editorTitle: String
  editorDescription: String
  editorBody: String
  editorTagInput: String
  editorTags: Array<String>
  commentBody: String
}

export schema AppProps = {
  route: AppRoute
}

export initialModel = (route: AppRoute, token: String): AppModel => ({
  route
  token
  user: emptyUser()
  authenticated: false
  authReady: false
  loading: true
  errors: []
  articles: []
  articlesCount: 0
  tags: []
  article: emptyArticle()
  comments: []
  profile: emptyProfile()
  loginEmail: ""
  loginPassword: ""
  registerUsername: ""
  registerEmail: ""
  registerPassword: ""
  settingsUsername: ""
  settingsEmail: ""
  settingsBio: ""
  settingsImage: ""
  settingsPassword: ""
  editorSlug: ""
  editorTitle: ""
  editorDescription: ""
  editorBody: ""
  editorTagInput: ""
  editorTags: []
  commentBody: ""
})

export schema AppUpdate = Component.Update<AppModel, AppMessage, Never, AppProps>
