import { Effect, Schema } from "effect";
import { Command } from "effect/ui";
import { request } from "./api.js";
import { AppMessage } from "./messages.js";
import {
  emptyArticle,
  emptyProfile,
  errorMessage,
  decodeArticle,
  decodeArticles,
  decodeComment,
  decodeComments,
  decodeProfile,
  decodeTags,
  decodeUser
} from "./types.js";

const fail = (status: number, body: string) =>
  AppMessage.ActionFailed({ message: errorMessage(status, body) });

const pageFailed = (routeKey: string, status: number, body: string) =>
  AppMessage.PageFailed({ routeKey, message: errorMessage(status, body) });

const loadPage = (args: {
  readonly routeKey: string;
  readonly kind: string;
  readonly slug: string;
  readonly username: string;
  readonly tag: string;
  readonly feed: string;
  readonly page: number;
  readonly token: string;
}): Effect.Effect<AppMessage> =>
  Effect.gen(function* () {
    const offset = (args.page - 1) * 10;
    if (args.kind === "home" || args.kind === "tag") {
      const path =
        args.kind === "tag"
          ? `/api/articles?tag=${encodeURIComponent(args.tag)}&limit=10&offset=${offset}`
          : args.feed === "following"
            ? `/api/articles/feed?limit=10&offset=${offset}`
            : `/api/articles?limit=10&offset=${offset}`;
      const listRes = yield* request("GET", path, args.token);
      if (!listRes.ok) return pageFailed(args.routeKey, listRes.status, listRes.body);
      const list = decodeArticles(listRes.body) ?? { articles: [], articlesCount: 0 };
      const tagsRes = yield* request("GET", "/api/tags", args.token);
      const tags = tagsRes.ok ? (decodeTags(tagsRes.body) ?? []) : [];
      return AppMessage.PageLoaded({
        page: {
          routeKey: args.routeKey,
          articles: list.articles,
          articlesCount: list.articlesCount,
          tags,
          article: emptyArticle(),
          comments: [],
          profile: emptyProfile()
        }
      });
    }

    if (args.kind === "article") {
      const articleRes = yield* request("GET", `/api/articles/${encodeURIComponent(args.slug)}`, args.token);
      if (!articleRes.ok) return pageFailed(args.routeKey, articleRes.status, articleRes.body);
      const article = decodeArticle(articleRes.body);
      if (article === undefined) return pageFailed(args.routeKey, 500, "");
      const commentsRes = yield* request(
        "GET",
        `/api/articles/${encodeURIComponent(args.slug)}/comments`,
        args.token
      );
      const comments = commentsRes.ok ? (decodeComments(commentsRes.body) ?? []) : [];
      return AppMessage.PageLoaded({
        page: {
          routeKey: args.routeKey,
          articles: [],
          articlesCount: 0,
          tags: [],
          article,
          comments,
          profile: emptyProfile()
        }
      });
    }

    if (args.kind === "editor") {
      const articleRes = yield* request("GET", `/api/articles/${encodeURIComponent(args.slug)}`, args.token);
      if (!articleRes.ok) return pageFailed(args.routeKey, articleRes.status, articleRes.body);
      const article = decodeArticle(articleRes.body);
      if (article === undefined) return pageFailed(args.routeKey, 500, "");
      return AppMessage.PageLoaded({
        page: {
          routeKey: args.routeKey,
          articles: [],
          articlesCount: 0,
          tags: [],
          article,
          comments: [],
          profile: emptyProfile()
        }
      });
    }

    if (args.kind === "profile" || args.kind === "favorites") {
      const profileRes = yield* request(
        "GET",
        `/api/profiles/${encodeURIComponent(args.username)}`,
        args.token
      );
      if (!profileRes.ok) return pageFailed(args.routeKey, profileRes.status, profileRes.body);
      const profile = decodeProfile(profileRes.body);
      if (profile === undefined) return pageFailed(args.routeKey, 500, "");
      const query =
        args.kind === "favorites"
          ? `favorited=${encodeURIComponent(args.username)}`
          : `author=${encodeURIComponent(args.username)}`;
      const listRes = yield* request(
        "GET",
        `/api/articles?${query}&limit=10&offset=${offset}`,
        args.token
      );
      if (!listRes.ok) return pageFailed(args.routeKey, listRes.status, listRes.body);
      const list = decodeArticles(listRes.body) ?? { articles: [], articlesCount: 0 };
      return AppMessage.PageLoaded({
        page: {
          routeKey: args.routeKey,
          articles: list.articles,
          articlesCount: list.articlesCount,
          tags: [],
          article: emptyArticle(),
          comments: [],
          profile
        }
      });
    }

    return AppMessage.PageLoaded({
      page: {
        routeKey: args.routeKey,
        articles: [],
        articlesCount: 0,
        tags: [],
        article: emptyArticle(),
        comments: [],
        profile: emptyProfile()
      }
    });
  });

export const LoadPage = Command.make(
  "LoadPage",
  {
    args: {
      routeKey: Schema.String,
      kind: Schema.String,
      slug: Schema.String,
      username: Schema.String,
      tag: Schema.String,
      feed: Schema.String,
      page: Schema.Number,
      token: Schema.String
    }
  },
  (args) => loadPage(args)
);

export const LoadCurrentUser = Command.make(
  "LoadCurrentUser",
  { args: { token: Schema.String } },
  ({ token }) =>
    request("GET", "/api/user", token).pipe(
      Effect.map((result) => {
        if (!result.ok) return AppMessage.CurrentUserFailed();
        const user = decodeUser(result.body);
        if (user === undefined) return AppMessage.CurrentUserFailed();
        return AppMessage.CurrentUserLoaded({ user });
      })
    )
);

export const Login = Command.make(
  "Login",
  { args: { email: Schema.String, password: Schema.String } },
  ({ email, password }) =>
    request("POST", "/api/users/login", "", { user: { email, password } }).pipe(
      Effect.map((result) => {
        if (!result.ok) return AppMessage.AuthFailed({ message: errorMessage(result.status, result.body) });
        const user = decodeUser(result.body);
        if (user === undefined) return AppMessage.AuthFailed({ message: "Invalid response from server." });
        return AppMessage.AuthSucceeded({ user, token: user.token });
      })
    )
);

export const Register = Command.make(
  "Register",
  { args: { username: Schema.String, email: Schema.String, password: Schema.String } },
  ({ username, email, password }) =>
    request("POST", "/api/users", "", { user: { username, email, password } }).pipe(
      Effect.map((result) => {
        if (!result.ok) return AppMessage.AuthFailed({ message: errorMessage(result.status, result.body) });
        const user = decodeUser(result.body);
        if (user === undefined) return AppMessage.AuthFailed({ message: "Invalid response from server." });
        return AppMessage.AuthSucceeded({ user, token: user.token });
      })
    )
);

export const UpdateSettings = Command.make(
  "UpdateSettings",
  {
    args: {
      token: Schema.String,
      username: Schema.String,
      email: Schema.String,
      bio: Schema.String,
      image: Schema.String,
      password: Schema.String
    }
  },
  ({ token, username, email, bio, image, password }) => {
    const user: Record<string, string> = { username, email, bio, image };
    if (password !== "") user.password = password;
    return request("PUT", "/api/user", token, { user }).pipe(
      Effect.map((result) => {
        if (!result.ok)
          return AppMessage.SettingsFailed({ message: errorMessage(result.status, result.body) });
        const updated = decodeUser(result.body);
        if (updated === undefined)
          return AppMessage.SettingsFailed({ message: "Invalid response from server." });
        return AppMessage.SettingsSucceeded({ user: updated });
      })
    );
  }
);

export const SaveArticle = Command.make(
  "SaveArticle",
  {
    args: {
      token: Schema.String,
      slug: Schema.String,
      title: Schema.String,
      description: Schema.String,
      body: Schema.String,
      tagList: Schema.Array(Schema.String)
    }
  },
  ({ token, slug, title, description, body, tagList }) => {
    const path = slug === "" ? "/api/articles" : `/api/articles/${encodeURIComponent(slug)}`;
    const method = slug === "" ? "POST" : "PUT";
    return request(method, path, token, {
      article: { title, description, body, tagList }
    }).pipe(
      Effect.map((result) => {
        if (!result.ok) return AppMessage.ArticleFailed({ message: errorMessage(result.status, result.body) });
        const article = decodeArticle(result.body);
        if (article === undefined) return AppMessage.ArticleFailed({ message: "Invalid response from server." });
        return AppMessage.ArticleSaved({ article });
      })
    );
  }
);

export const DeleteArticle = Command.make(
  "DeleteArticle",
  { args: { token: Schema.String, slug: Schema.String } },
  ({ token, slug }) =>
    request("DELETE", `/api/articles/${encodeURIComponent(slug)}`, token).pipe(
      Effect.map((result) =>
        result.ok ? AppMessage.ArticleDeleted() : fail(result.status, result.body)
      )
    )
);

export const ToggleFavorite = Command.make(
  "ToggleFavorite",
  { args: { token: Schema.String, slug: Schema.String, favorited: Schema.Boolean } },
  ({ token, slug, favorited }) =>
    request(
      favorited ? "DELETE" : "POST",
      `/api/articles/${encodeURIComponent(slug)}/favorite`,
      token
    ).pipe(
      Effect.map((result) => {
        if (!result.ok) return fail(result.status, result.body);
        const article = decodeArticle(result.body);
        if (article === undefined) return AppMessage.ActionFailed({ message: "Invalid response from server." });
        return AppMessage.FavoriteUpdated({ article });
      })
    )
);

export const ToggleFollow = Command.make(
  "ToggleFollow",
  { args: { token: Schema.String, username: Schema.String, following: Schema.Boolean } },
  ({ token, username, following }) =>
    request(
      following ? "DELETE" : "POST",
      `/api/profiles/${encodeURIComponent(username)}/follow`,
      token
    ).pipe(
      Effect.map((result) => {
        if (!result.ok) return fail(result.status, result.body);
        const profile = decodeProfile(result.body);
        if (profile === undefined) return AppMessage.ActionFailed({ message: "Invalid response from server." });
        return AppMessage.FollowUpdated({ profile });
      })
    )
);

export const AddComment = Command.make(
  "AddComment",
  { args: { token: Schema.String, slug: Schema.String, body: Schema.String } },
  ({ token, slug, body }) =>
    request("POST", `/api/articles/${encodeURIComponent(slug)}/comments`, token, {
      comment: { body }
    }).pipe(
      Effect.map((result) => {
        if (!result.ok) return AppMessage.CommentFailed({ message: errorMessage(result.status, result.body) });
        const comment = decodeComment(result.body);
        if (comment === undefined) return AppMessage.CommentFailed({ message: "Invalid response from server." });
        return AppMessage.CommentAdded({ comment });
      })
    )
);

export const DeleteComment = Command.make(
  "DeleteComment",
  { args: { token: Schema.String, slug: Schema.String, id: Schema.Number } },
  ({ token, slug, id }) =>
    request("DELETE", `/api/articles/${encodeURIComponent(slug)}/comments/${id}`, token).pipe(
      Effect.map((result) =>
        result.ok
          ? AppMessage.CommentDeleted({ id })
          : AppMessage.CommentFailed({ message: errorMessage(result.status, result.body) })
      )
    )
);
