import { Effect } from "effect"
import { CommentId } from "../../../../common/ids.fun"
import { Command } from "effect/ui"
import { makeClient, errorMessage, memberHeaders } from "../api.fun"
import { ArticleActionFailed, ArticleDeleted, ArticleEvent, ArticleMessage, CommentAdded, CommentDeleted } from "../messages.fun"
import { ArticleData } from "../types.fun"
import { AppUpdate, Loaded, tokenOf } from "../model.fun"
import { homeCommand } from "../routes.fun"
import { SessionToken, Comment } from "../../../../common/contract.fun"

schema DeleteArticleArgs = {
  token: SessionToken
  slug: String
}

schema AddCommentArgs = {
  token: SessionToken
  slug: String
  body: String
}

schema DeleteCommentArgs = {
  token: SessionToken
  slug: String
  id: CommentId
}

DeleteArticle = Command.make("DeleteArticle", { args: DeleteArticleArgs }, (args) =>
  Effect.flatMap(makeClient, (api) => api.deleteArticle({ headers: memberHeaders(args.token), params: { slug: args.slug } }))
  |> Effect.match({
    onFailure: (cause) => ArticleEvent(ArticleActionFailed(errorMessage(cause)))
    onSuccess: (_) => ArticleEvent(ArticleDeleted)
  })
)

AddComment = Command.make("AddComment", { args: AddCommentArgs }, (args) =>
  Effect.flatMap(makeClient, (api) => api.createComment({ headers: memberHeaders(args.token), params: { slug: args.slug }, payload: { comment: { body: args.body } } }))
  |> Effect.match({
    onFailure: (cause) => ArticleEvent(ArticleActionFailed(errorMessage(cause)))
    onSuccess: (response) => ArticleEvent(CommentAdded(args.slug, response.comment))
  })
)

DeleteComment = Command.make("DeleteComment", { args: DeleteCommentArgs }, (args) =>
  Effect.flatMap(makeClient, (api) => api.deleteComment({ headers: memberHeaders(args.token), params: { slug: args.slug, id: args.id } }))
  |> Effect.match({
    onFailure: (cause) => ArticleEvent(ArticleActionFailed(errorMessage(cause)))
    onSuccess: (_) => ArticleEvent(CommentDeleted(args.slug, args.id))
  })
)

handleCommentAdded = (step: AppUpdate, slug: String, comment: Comment) =>
  match step.model.pageState
    | Loaded(ArticleData(article, comments)) when article.slug #= slug => step.evolve({
      pageState: Loaded(ArticleData(article, [...comments, comment]))
      commentBody: ""
      errors: []
    })
    | _ => step.model

handleCommentDeleted = (step: AppUpdate, slug: String, id: CommentId) =>
  match step.model.pageState
    | Loaded(ArticleData(article, comments)) when article.slug #= slug => step.evolve({
      pageState: Loaded(ArticleData(article, comments |> filter((comment) => comment.id #! id)))
      errors: []
    })
    | _ => step.model

handleSubmittedComment = (step: AppUpdate) =>
  model = step.model
  => match (tokenOf(model.auth), model.pageState)
    | (Some(token), Loaded(ArticleData(article, _))) => step.evolve({ errors: [] }).run(AddComment.make({
      token
      slug: article.slug
      body: model.commentBody
    }))
    | _ => model

handleClickedDeleteArticle = (step: AppUpdate, slug: String) =>
  match tokenOf(step.model.auth)
    | Some(token) => step.run(DeleteArticle.make({ token, slug }))
    | None => step.model

handleClickedDeleteComment = (step: AppUpdate, id: CommentId) =>
  match (tokenOf(step.model.auth), step.model.pageState)
    | (Some(token), Loaded(ArticleData(article, _))) => step.run(DeleteComment.make({ token, slug: article.slug, id }))
    | _ => step.model

export updateArticle = (step: AppUpdate, message: ArticleMessage) =>
  match message
    | CommentBodyChanged(body) => step.evolve({ commentBody: body, errors: [] })
    | SubmittedComment => handleSubmittedComment(step)
    | ClickedDeleteArticle(slug) => handleClickedDeleteArticle(step, slug)
    | ClickedDeleteComment(id) => handleClickedDeleteComment(step, id)
    | ArticleDeleted => step.run(Command.asNoop(homeCommand()))
    | CommentAdded(slug, comment) => handleCommentAdded(step, slug, comment)
    | CommentDeleted(slug, id) => handleCommentDeleted(step, slug, id)
    | ArticleActionFailed(failure) => step.evolve({ errors: [failure] })
