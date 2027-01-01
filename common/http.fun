// Endpoint metadata drives both HttpRouter registration and the browser client.
import { Schema } from "effect"
import { HttpApi, HttpApiEndpoint, HttpApiGroup, HttpApiSchema } from "effect/http-api"
import { CommentId } from "./ids.fun"
import { ArticleBody, ArticleListResponse, ArticleResponse, CommentResponse, CommentsResponse, ErrorResponse, LoginUserBody, NewCommentBody, ProfileResponse, RegisterUserBody, TagsResponse, UpdateUserBody, UserResponse } from "./contract.fun"

schema AuthHeader = String |> check(isPattern(/^Token [A-Za-z0-9_-]+$/))
schema PathSegment = String |> check(isPattern(/^(?!\.{1,2}$).+$/))
schema PageLimit = Int |> check(isBetween({ minimum: 1, maximum: 100 }))
schema PageOffset = Int |> check(isGreaterThanOrEqualTo(0))

member = { authorization: AuthHeader }
viewer = { authorization: Schema.optionalKey(AuthHeader) }
bySlug = { slug: PathSegment }
byName = { username: PathSegment }
pagination = { limit: PageLimit, offset: PageOffset }
filters = {
  ...pagination
  tag: Schema.optionalKey(Schema.String)
  author: Schema.optionalKey(Schema.String)
  favorited: Schema.optionalKey(Schema.String)
}
detail = ArticleResponse.check(Schema.makeFilter((value: ArticleResponse) => value.article.body |> isSome))
errors = [
  ErrorResponse |> HttpApiSchema.status(401),
  ErrorResponse |> HttpApiSchema.status(403),
  ErrorResponse |> HttpApiSchema.status(404),
  ErrorResponse |> HttpApiSchema.status(409),
  ErrorResponse |> HttpApiSchema.status(422),
  ErrorResponse |> HttpApiSchema.status(500)
]

register = HttpApiEndpoint.post("register", "/api/users", {
  payload: RegisterUserBody
  success: UserResponse |> HttpApiSchema.status(201)
  error: errors
})
login = HttpApiEndpoint.post("login", "/api/users/login", {
  payload: LoginUserBody
  success: UserResponse
  error: errors
})
currentUser = HttpApiEndpoint.get("currentUser", "/api/user", {
  headers: member
  success: UserResponse
  error: errors
})
updateUser = HttpApiEndpoint.put("updateUser", "/api/user", {
  headers: member
  payload: UpdateUserBody
  success: UserResponse
  error: errors
})
getProfile = HttpApiEndpoint.get("getProfile", "/api/profiles/:username", {
  params: byName
  headers: viewer
  success: ProfileResponse
  error: errors
})
followProfile = HttpApiEndpoint.post("followProfile", "/api/profiles/:username/follow", {
  params: byName
  headers: member
  success: ProfileResponse
  error: errors
})
unfollowProfile = HttpApiEndpoint.delete("unfollowProfile", "/api/profiles/:username/follow", {
  params: byName
  headers: member
  success: ProfileResponse
  error: errors
})
feed = HttpApiEndpoint.get("feed", "/api/articles/feed", {
  headers: member
  query: pagination
  success: ArticleListResponse
  error: errors
})
listArticles = HttpApiEndpoint.get("listArticles", "/api/articles", {
  headers: viewer
  query: filters
  success: ArticleListResponse
  error: errors
})
createArticle = HttpApiEndpoint.post("createArticle", "/api/articles", {
  headers: member
  payload: ArticleBody
  success: detail |> HttpApiSchema.status(201)
  error: errors
})
getArticle = HttpApiEndpoint.get("getArticle", "/api/articles/:slug", {
  params: bySlug
  headers: viewer
  success: detail
  error: errors
})
updateArticle = HttpApiEndpoint.put("updateArticle", "/api/articles/:slug", {
  params: bySlug
  headers: member
  payload: ArticleBody
  success: detail
  error: errors
})
deleteArticle = HttpApiEndpoint.delete("deleteArticle", "/api/articles/:slug", {
  params: bySlug
  headers: member
  success: HttpApiSchema.NoContent
  error: errors
})
favorite = HttpApiEndpoint.post("favorite", "/api/articles/:slug/favorite", {
  params: bySlug
  headers: member
  success: detail
  error: errors
})
unfavorite = HttpApiEndpoint.delete("unfavorite", "/api/articles/:slug/favorite", {
  params: bySlug
  headers: member
  success: detail
  error: errors
})
listComments = HttpApiEndpoint.get("listComments", "/api/articles/:slug/comments", {
  params: bySlug
  headers: viewer
  success: CommentsResponse
  error: errors
})
createComment = HttpApiEndpoint.post("createComment", "/api/articles/:slug/comments", {
  params: bySlug
  headers: member
  payload: NewCommentBody
  success: CommentResponse |> HttpApiSchema.status(201)
  error: errors
})
deleteComment = HttpApiEndpoint.delete("deleteComment", "/api/articles/:slug/comments/:id", {
  params: { slug: PathSegment, id: CommentId }
  headers: member
  success: HttpApiSchema.NoContent
  error: errors
})
tags = HttpApiEndpoint.get("tags", "/api/tags", {
  success: TagsResponse
  error: errors
})

conduit = HttpApiGroup.make("conduit").add(
  register,
  login,
  currentUser,
  updateUser,
  getProfile,
  followProfile,
  unfollowProfile,
  feed,
  listArticles,
  createArticle,
  getArticle,
  updateArticle,
  deleteArticle,
  favorite,
  unfavorite,
  listComments,
  createComment,
  deleteComment,
  tags
)
export endpoints = conduit.endpoints
export ConduitApi = HttpApi.make("Conduit").add(conduit)
