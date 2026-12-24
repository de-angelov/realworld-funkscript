import { CommentId } from "../../../../common/ids.fun"
import { Command } from "effect/ui"
import { encodePart, request, toJson } from "../api.fun"
import { ArticleActionFailed, ArticleDeleted, ArticleEvent, ArticleMessage, CommentAdded, CommentDeleted } from "../messages.fun"
import { AppUpdate, tokenOf } from "../model.fun"
import { homeCommand } from "../routes.fun"
import { Comment } from "../../../../common/contract.fun"
import { decodeComment, errorMessage } from "../types.fun"

schema DeleteArticleArgs = {
  token: String
  slug: String
}

schema AddCommentArgs = {
  token: String
  slug: String
  body: String
}

schema DeleteCommentArgs = {
  token: String
  slug: String
  id: CommentId
}

DeleteArticle = Command.make("DeleteArticle", { args: DeleteArticleArgs }, (args) =>
  effect {
    result <- request("DELETE", "/api/articles/{encodePart(args.slug)}", args.token, "")
    message =
      match result.ok
        | true => ArticleDeleted
        | false => ArticleActionFailed(errorMessage(result.status, result.body))
    => ArticleEvent(message)
  }
)

AddComment = Command.make("AddComment", { args: AddCommentArgs }, (args) =>
  effect {
    result <- request("POST", "/api/articles/{encodePart(args.slug)}/comments", args.token, toJson({ comment: { body: args.body } }))
    message =
      match result.ok
        | false => ArticleActionFailed(errorMessage(result.status, result.body))
        | true => match decodeComment(result.body)
          | Some(comment) => CommentAdded(comment)
          | None => ArticleActionFailed("Invalid response from server.")
    => ArticleEvent(message)
  }
)

DeleteComment = Command.make("DeleteComment", { args: DeleteCommentArgs }, (args) =>
  effect {
    result <- request("DELETE", "/api/articles/{encodePart(args.slug)}/comments/{args.id}", args.token, "")
    message =
      match result.ok
        | true => CommentDeleted(args.id)
        | false => ArticleActionFailed(errorMessage(result.status, result.body))
    => ArticleEvent(message)
  }
)

handleCommentAdded = (step: AppUpdate, comment: Comment) =>
  model = step.model
  => step.set({
    ...model
    comments: [...model.comments, comment]
    commentBody: ""
    errors: []
  })

handleCommentDeleted = (step: AppUpdate, id: CommentId) =>
  model = step.model
  => step.set({
    ...model
    comments: model.comments |> filter((comment) => comment.id #! id)
    errors: []
  })

handleSubmittedComment = (step: AppUpdate) =>
  model = step.model
  => match model.article
    | None => model
    | Some(article) => step.evolve({ errors: [] }).run(AddComment.make({
      token: tokenOf(model.auth)
      slug: article.slug
      body: model.commentBody
    }))

handleClickedDeleteArticle = (step: AppUpdate, slug: String) =>
  step.run(DeleteArticle.make({ token: tokenOf(step.model.auth), slug }))

handleClickedDeleteComment = (step: AppUpdate, id: CommentId) =>
  match step.model.article
    | None => step.model
    | Some(article) => step.run(DeleteComment.make({
      token: tokenOf(step.model.auth)
      slug: article.slug
      id
    }))

export updateArticle = (step: AppUpdate, message: ArticleMessage) =>
  match message
    | CommentBodyChanged(body) => step.evolve({ commentBody: body, errors: [] })
    | SubmittedComment => handleSubmittedComment(step)
    | ClickedDeleteArticle(slug) => handleClickedDeleteArticle(step, slug)
    | ClickedDeleteComment(id) => handleClickedDeleteComment(step, id)
    | ArticleDeleted => step.run(Command.asNoop(homeCommand()))
    | CommentAdded(comment) => handleCommentAdded(step, comment)
    | CommentDeleted(id) => handleCommentDeleted(step, id)
    | ArticleActionFailed(failure) => step.evolve({ errors: [failure] })
