import { Command } from "effect/ui"
import { ConduitClient, callApi, memberHeaders } from "../api.fun"
import { ArticleFailed, ArticleSaved, EditorEvent, EditorField, EditorMessage } from "../messages.fun"
import { AppModel, AppUpdate, Loading } from "../model.fun"
import { articleCommand } from "../routes.fun"
import { SessionToken, Article } from "../../../../common/contract.fun"
import { parseTags } from "../../../../common/view.fun"

schema SaveTarget =
  | CreateArticle
  | UpdateArticle(slug: String)

SaveArticle = Command.make("SaveArticle", {
  args: schema {
    token: SessionToken
    target: SaveTarget
    title: String
    description: String
    body: String
    tagList: Array<String>
  }
}, (args) =>
  headers = memberHeaders(args.token)
  payload = { article: {
    title: args.title
    description: args.description
    body: args.body
    tagList: args.tagList
  } }
  send = (api: ConduitClient) =>
    match args.target
      | CreateArticle => api.createArticle({ headers, payload })
      | UpdateArticle(slug) => api.updateArticle({ headers, params: { slug }, payload })
  => callApi(
    send,
    (response) => EditorEvent(ArticleSaved(response.article)),
    (message) => EditorEvent(ArticleFailed(message))
  )
)

addTags = (existing: Array<String>, raw: String): Array<String> =>
  extra = parseTags(raw) |> filter((tag) => not (existing |> contains(tag)))
  => [...existing, ...extra]

submitArticle = (step: AppUpdate, token: SessionToken, target: SaveTarget) =>
  editor = step.model.editor
  command = SaveArticle.make({
    token
    target
    title: editor.title
    description: editor.description
    body: editor.body
    tagList: addTags(editor.tags, editor.tagInput)
  })
  => step.evolve({ errors: [] }).run(command)

handleSubmittedArticle = (step: AppUpdate) =>
  route = step.model.route
  => match step.model.auth
    | CheckingSession => step.model
    | Guest => step.model
    | SignedIn(user) => match route
      | Editor => submitArticle(step, user.token, CreateArticle)
      | EditArticle({ params }) => submitArticle(step, user.token, UpdateArticle(params.slug))
      | _ => step.model

handleArticleSaved = (step: AppUpdate, article: Article) =>
  step.set({
    ...step.model
    errors: []
    pageState: Loading
  }).run(articleCommand(article.slug))

handleAddedEditorTag = (step: AppUpdate) =>
  editor = step.model.editor
  => step.set({
    ...step.model
    editor: {
      ...editor
      tags: addTags(editor.tags, editor.tagInput)
      tagInput: ""
    }
  })

handleRemovedEditorTag = (step: AppUpdate, tag: String) =>
  editor = step.model.editor
  => step.set({
    ...step.model
    editor: {
      ...editor
      tags: editor.tags |> filter((item) => item #! tag)
    }
  })

export fillEditor = (model: AppModel, article: Article): AppModel => ({
  ...model
  editor: {
    title: article.title
    description: article.description
    body: article.body |> getOrElse(() => "")
    tagInput: ""
    tags: article.tagList
  }
})

updateEditorField = (step: AppUpdate, field: EditorField, value: String) =>
  model = step.model
  => match field
    | "title" => step.set({ ...model, editor.title: value, errors: [] })
    | "description" => step.set({ ...model, editor.description: value, errors: [] })
    | "body" => step.set({ ...model, editor.body: value, errors: [] })
    | "tagInput" => step.set({ ...model, editor.tagInput: value, errors: [] })

export updateEditor = (step: AppUpdate, message: EditorMessage) =>
  match message
    | EditorFieldChanged(field, value) => updateEditorField(step, field, value)
    | AddedEditorTag => handleAddedEditorTag(step)
    | RemovedEditorTag(tag) => handleRemovedEditorTag(step, tag)
    | SubmittedArticle => handleSubmittedArticle(step)
    | ArticleSaved(article) => handleArticleSaved(step, article)
    | ArticleFailed(failure) => step.evolve({ errors: [failure] })
