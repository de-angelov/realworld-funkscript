import { Option } from "effect"
import { ArticleEvent, ClickedDeleteArticle, ClickedDeleteComment, CommentBodyChanged, SubmittedComment } from "../messages.fun"
import { AppModel } from "../model.fun"
import { AppRoute, profileHref } from "../routes.fun"
import { Article, Comment } from "../../../../common/contract.fun"
import { AppH, ErrorBanner, FavoriteButton, FollowButton, avatarSrc } from "./shared.fun"

ArticleAuthorActions = (h: AppH, model: AppModel, article: Article) =>
  isAuthor = match model.auth
    | SignedIn(user) => user.username #= article.author.username
    | _ => false
  => match isAuthor
    | true => [
        h.a
          .class("btn btn-sm btn-outline-secondary")
          .attr("href", AppRoute.EditArticle.href({ params: { slug: article.slug } }))
          .children("Edit Article"),
        h.button
          .attr("type", "button")
          .class("btn btn-sm btn-outline-danger")
          .on("click", ArticleEvent(ClickedDeleteArticle(article.slug)))
          .children("Delete Article")
      ]
    | false => [FollowButton(h, article.author.username, article.author.following)]

CommentModOptions = (h: AppH, comment: Comment, model: AppModel) =>
  isAuthor = match model.auth
    | SignedIn(user) => user.username #= comment.author.username
    | _ => false
  => match isAuthor
    | true =>
        h.span.class("mod-options").children(
          h.i.class("ion-trash-a").on("click", ArticleEvent(ClickedDeleteComment(comment.id))).children("×")
        )
    | false => ""

CommentCard = (h: AppH, comment: Comment, model: AppModel) =>
  h.div.class("card").children(
    h.div.class("card-block").children(h.p.class("card-text").children(comment.body)),
    h.div.class("card-footer").children(
      h.a.class("comment-author").attr("href", profileHref(comment.author.username, 1)).children(
        h.img.class("comment-author-img").attr("src", avatarSrc(comment.author.image))
      ),
      h.a.class("comment-author").attr("href", profileHref(comment.author.username, 1)).children(comment.author.username),
      h.span.class("date-posted").children(comment.createdAt),
      CommentModOptions(h, comment, model)
    )
  )

CommentForm = (h: AppH, model: AppModel) =>
  match model.auth
    | SignedIn(_) =>
        h.div.class("card comment-form").children(
          h.div.class("card-block").children(
            h.form.on("submit", ArticleEvent(SubmittedComment)).children(
              h.textarea
                .class("form-control")
                .attr("name", "body")
                .attr("placeholder", "Write a comment...")
                .attr("rows", "3")
                .attr("required", "")
                .value(model.commentBody)
                .on("input", (event) => ArticleEvent(CommentBodyChanged(event.value))),
              h.div.class("card-footer").children(
                h.button.class("btn btn-sm btn-primary").attr("type", "submit").children("Post Comment")
              )
            )
          )
        )
    | Guest | CheckingSession =>
        h.p.children(
          h.a.attr("href", AppRoute.Login.href()).children("Sign in"),
          " or ",
          h.a.attr("href", AppRoute.Register.href()).children("sign up"),
          " to add comments on this article."
        )

export ArticleView = (h: AppH, model: AppModel, article: Article, comments: Array<Comment>) =>
  paragraphs = Option.getOrElse(article.body, () => "") |> split("\n")
  => h.div.class("article-page").children(
    h.div.class("banner").children(
      h.div.class("container").children(
        h.h1(article.title),
        h.div.class("article-meta").children(
          h.a.attr("href", profileHref(article.author.username, 1)).children(
            h.img.attr("src", avatarSrc(article.author.image))
          ),
          h.div.class("info").children(
            h.a.class("author").attr("href", profileHref(article.author.username, 1)).children(article.author.username),
            h.span.class("date").children(article.createdAt)
          ),
          h.div.class("article-actions").children(
            ArticleAuthorActions(h, model, article),
            FavoriteButton(h, article, "Article")
          )
        )
      )
    ),
    h.div.class("container page").children(
      ErrorBanner(h, model),
      h.div.class("row article-content").children(
        h.div.class("col-md-12").children(
          paragraphs |> map((paragraph) => h.p(paragraph)),
          h.ul.class("tag-list").children(
            article.tagList |> map((tag) => h.li.class("tag-default tag-pill tag-outline").children(tag))
          )
        )
      ),
      h.hr,
      h.div.class("row").children(
        h.div.class("col-xs-12 col-md-8 offset-md-2").children(
          CommentForm(h, model),
          comments |> map((comment) => CommentCard(h, comment, model))
        )
      )
    )
  )
