import { Option } from "effect"
import { Command } from "effect/ui"
import { encodePart, request, toJson } from "../api.fun"
import { ArticleFailed, ArticleSaved, EditorEvent, EditorField, EditorMessage } from "../messages.fun"
import { AppModel, AppUpdate, Loading, tokenOf } from "../model.fun"
import { articleCommand } from "../routes.fun"
import { Article } from "../../../../common/contract.fun"
import { decodeArticle, errorMessage } from "../types.fun"

schema SaveArticleArgs = {
  token: String
  slug: String
  title: String
  description: String
  body: String
  tagList: Array<String>
}

SaveArticle = Command.make("SaveArticle", { args: SaveArticleArgs }, (args) =>
  effect {
    slugPart = encodePart(args.slug)
    path =
      match args.slug #= ""
        | true => "/api/articles"
        | false => "/api/articles/{slugPart}"
    method =
      match args.slug #= ""
        | true => "POST"
        | false => "PUT"
    result <- request(method, path, args.token, toJson({
      article: {
        title: args.title
        description: args.description
        body: args.body
        tagList: args.tagList
      }
    }))
    message =
      match result.ok
        | false => ArticleFailed(errorMessage(result.status, result.body))
        | true => match decodeArticle(result.body)
          | Some(article) => ArticleSaved(article)
          | None => ArticleFailed("Invalid response from server.")
    => EditorEvent(message)
  }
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

handleSubmittedArticle = (step: AppUpdate) =>
  model = step.model
  command = SaveArticle.make({
    token: tokenOf(model.auth)
    slug: model.editorSlug
    title: model.editorTitle
    description: model.editorDescription
    body: model.editorBody
    tagList: addTags(model.editorTags, model.editorTagInput)
  })
  => step.evolve({ errors: [] }).run(command)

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
  editorSlug: article.slug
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
