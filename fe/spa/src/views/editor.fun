import { AddedEditorTag, EditorEvent, EditorFieldChanged, Ignored, RemovedEditorTag, SubmittedArticle } from "../messages.fun"
import { AppModel } from "../model.fun"
import { AppH, ErrorBanner } from "./shared.fun"

export EditorView = (h: AppH, model: AppModel) =>
  h.div.class("editor-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-10 offset-md-1 col-xs-12").children(
          ErrorBanner(h, model),
          h.form.on("submit", EditorEvent(SubmittedArticle)).children(
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control form-control-lg")
                .attr("name", "title")
                .attr("type", "text")
                .attr("placeholder", "Article Title")
                .attr("required", "")
                .value(model.editor.title)
                .on("input", (event) => EditorEvent(EditorFieldChanged("title", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control")
                .attr("name", "description")
                .attr("type", "text")
                .attr("placeholder", "What's this article about?")
                .attr("required", "")
                .value(model.editor.description)
                .on("input", (event) => EditorEvent(EditorFieldChanged("description", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.textarea
                .class("form-control")
                .attr("name", "body")
                .attr("rows", "8")
                .attr("placeholder", "Write your article (in markdown)")
                .attr("required", "")
                .value(model.editor.body)
                .on("input", (event) => EditorEvent(EditorFieldChanged("body", event.value)))
            ),
            h.fieldset.class("form-group").children(
              h.input
                .class("form-control")
                .attr("type", "text")
                .attr("placeholder", "Enter tags")
                .value(model.editor.tagInput)
                .on("input", (event) => EditorEvent(EditorFieldChanged("tagInput", event.value)))
                .on("keydown", (event) => match event.key #= "Enter" | true => EditorEvent(AddedEditorTag) | false => Ignored, { preventDefault: true }),
              h.div.class("tag-list").children(
                model.editor.tags |> map((tag) =>
                  h.span.class("tag-pill tag-default").children(
                    tag,
                    " ",
                    h.i.class("ion-close-round").on("click", EditorEvent(RemovedEditorTag(tag))).children("×")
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
