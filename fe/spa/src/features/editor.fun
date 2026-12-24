import { Effect, Option } from "effect"
import { Command } from "effect/ui"
import { makeClient, errorMessage, memberHeaders } from "../api.fun"
import { ArticleFailed, ArticleSaved, EditorEvent, EditorField, EditorMessage } from "../messages.fun"
import { AppModel, AppUpdate, Loading } from "../model.fun"
import { articleCommand } from "../routes.fun"
import { SessionToken, Article } from "../../../../common/contract.fun"

schema SaveTarget =
  | CreateArticle
  | EditArticle(slug: String)

schema SaveArticleArgs = {
  token: SessionToken
  target: SaveTarget
  title: String
  description: String
  body: String
  tagList: Array<String>
}

SaveArticle = Command.make("SaveArticle", { args: SaveArticleArgs }, (args) =>
  headers = memberHeaders(args.token)
  payload = { article: {
    title: args.title
    description: args.description
    body: args.body
    tagList: args.tagList
  } }
  => Effect.flatMap(makeClient, (api) =>
    match args.target
      | CreateArticle => api.createArticle({ headers, payload })
      | EditArticle(slug) => api.updateArticle({ headers, params: { slug }, payload })
  )
  |> Effect.match({
    onFailure: (cause) => EditorEvent(ArticleFailed(errorMessage(cause)))
    onSuccess: (response) => EditorEvent(ArticleSaved(response.article))
  })
)

parseTagInput = (raw: String): Array<String> =>
  raw
  |> split(/[,\s]+/)
  |> map((tag) => tag |> trim)
  |> filter((tag) => tag #! "")

addTags = (existing: Array<String>, raw: String): Array<String> =>
  added = parseTagInput(raw)
  extra = added |> filter((tag) => not (existing |> contains(tag)))
  => [...existing, ...extra]

submitArticle = (step: AppUpdate, token: SessionToken, target: SaveTarget) =>
  model = step.model
  command = SaveArticle.make({
    token
    target
    title: model.editorTitle
    description: model.editorDescription
    body: model.editorBody
    tagList: addTags(model.editorTags, model.editorTagInput)
  })
  => step.evolve({ errors: [] }).run(command)

handleSubmittedArticle = (step: AppUpdate) =>
  route = step.model.route
  => match step.model.auth
    | CheckingSession => step.model
    | Guest => step.model
    | SignedIn(user) => match route
      | { _tag: "Editor" } => submitArticle(step, user.token, CreateArticle)
      | { _tag: "EditArticle" } => submitArticle(step, user.token, EditArticle(route.params.slug))
      | _ => step.model

handleArticleSaved = (step: AppUpdate, article: Article) =>
  model = step.model
  => step.set({
    ...model
    errors: []
    pageState: Loading
  }).run(Command.asNoop(articleCommand(article.slug)))

handleAddedEditorTag = (step: AppUpdate) =>
  step.set({
    ...step.model
    editorTags: addTags(step.model.editorTags, step.model.editorTagInput)
    editorTagInput: ""
  })

handleRemovedEditorTag = (step: AppUpdate, tag: String) =>
  step.set({
    ...step.model
    editorTags: step.model.editorTags |> filter((item) => item #! tag)
  })

export fillEditor = (model: AppModel, article: Article): AppModel => ({
  ...model
  editorTitle: article.title
  editorDescription: article.description
  editorBody: Option.getOrElse(article.body, () => "")
  editorTagInput: ""
  editorTags: article.tagList
})

updateEditorField = (step: AppUpdate, field: EditorField, value: String) =>
  match field
    | "editorTitle" => step.evolve({ editorTitle: value, errors: [] })
    | "editorDescription" => step.evolve({ editorDescription: value, errors: [] })
    | "editorBody" => step.evolve({ editorBody: value, errors: [] })
    | "editorTagInput" => step.evolve({ editorTagInput: value, errors: [] })

export updateEditor = (step: AppUpdate, message: EditorMessage) =>
  match message
    | EditorFieldChanged(field, value) => updateEditorField(step, field, value)
    | AddedEditorTag => handleAddedEditorTag(step)
    | RemovedEditorTag(tag) => handleRemovedEditorTag(step, tag)
    | SubmittedArticle => handleSubmittedArticle(step)
    | ArticleSaved(article) => handleArticleSaved(step, article)
    | ArticleFailed(failure) => step.evolve({ errors: [failure] })
