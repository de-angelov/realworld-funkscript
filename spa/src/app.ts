import { Command, Router } from "effect/ui";
import { Html } from "effect/ui/html";
import { Schema } from "effect";
import { LoadCurrentUser, Login, Register, UpdateSettings, SaveArticle, DeleteArticle, ToggleFavorite, ToggleFollow, AddComment, DeleteComment, LoadPage } from "./commands.js";
import { AppMessage, type FieldName } from "./messages.js";
import { AppModel, initialModel, type AppModel as AppModelType } from "./model.js";
import { AppNavigation, AppRoute, favoritesHref, homeHref, profileHref, routeKeyOf, tagHref, type AppRouteType } from "./routes.js";
import { Article, Comment, Profile, User, emptyArticle, emptyProfile, emptyUser } from "./types.js";
import { readStoredToken, storeToken } from "./api.js";

const avatarSrc = (image: string): string => {
  if (image === "") return "/default-avatar.svg";
  if (image.startsWith("http://") || image.startsWith("https://") || image.startsWith("/")) return image;
  return "/default-avatar.svg";
};

const requiresAuth = (route: AppRouteType): boolean => {
  switch (route._tag) {
    case "Settings":
    case "Editor":
    case "EditArticle":
      return true;
    case "Home":
      return route.search.feed === "following";
    default:
      return false;
  }
};

const pageArgs = (route: AppRouteType, token: string) => {
  switch (route._tag) {
    case "Home":
      return {
        kind: "home",
        slug: "",
        username: "",
        tag: "",
        feed: route.search.feed === "following" ? "following" : "global",
        page: route.search.page ?? 1
      };
    case "Tag":
      return {
        kind: "tag",
        slug: "",
        username: "",
        tag: route.params.tag,
        feed: "global",
        page: route.search.page ?? 1
      };
    case "Article":
      return { kind: "article", slug: route.params.slug, username: "", tag: "", feed: "global", page: 1 };
    case "EditArticle":
      return { kind: "editor", slug: route.params.slug, username: "", tag: "", feed: "global", page: 1 };
    case "Profile":
      return {
        kind: "profile",
        slug: "",
        username: route.params.username,
        tag: "",
        feed: "global",
        page: route.search.page ?? 1
      };
    case "Favorites":
      return {
        kind: "favorites",
        slug: "",
        username: route.params.username,
        tag: "",
        feed: "global",
        page: route.search.page ?? 1
      };
    default:
      return null;
  }
};

const loadForRoute = (route: AppRouteType, token: string) => {
  const args = pageArgs(route, token);
  if (args === null) return undefined;
  return LoadPage.make({ routeKey: routeKeyOf(route), token, ...args });
};

const updateProfileFields = (profile: Profile, updated: Profile): Profile =>
  profile.username === updated.username
    ? {
        username: updated.username,
        bio: updated.bio,
        image: updated.image,
        following: updated.following
      }
    : profile;

const updateAuthor = (profile: Profile, updated: Profile): Profile => updateProfileFields(profile, updated);

const updateArticleAuthor = (article: Article, updated: Profile): Article =>
  article.author.username === updated.username
    ? { ...article, author: updateAuthor(article.author, updated) }
    : article;

const favoriteStateOf = (model: AppModelType, slug: string): boolean => {
  if (model.article.slug === slug) return model.article.favorited;
  const found = model.articles.find((article) => article.slug === slug);
  return found !== undefined && found.favorited;
};

const followingStateOf = (model: AppModelType, username: string): boolean => {
  if (model.profile.username === username) return model.profile.following;
  if (model.article.author.username === username) return model.article.author.following;
  const found = model.articles.find((article) => article.author.username === username);
  return found !== undefined && found.author.following;
};

const parseTagInput = (raw: string): ReadonlyArray<string> =>
  raw
    .split(/[,\s]+/)
    .map((tag) => tag.trim())
    .filter((tag) => tag !== "");

const routeSubscription = (route: AppRouteType) =>
  Router.subscription(AppRoute, route, (next) => AppMessage.ChangedRoute({ route: next }));

const AppDef = Html.component({
  name: "App",
  props: Schema.Struct({ route: AppRoute }),
  model: AppModel,
  message: AppMessage
});

const setField = (model: AppModelType, field: FieldName, value: string): AppModelType => {
  switch (field) {
    case "loginEmail":
      return { ...model, loginEmail: value, errors: [] };
    case "loginPassword":
      return { ...model, loginPassword: value, errors: [] };
    case "registerUsername":
      return { ...model, registerUsername: value, errors: [] };
    case "registerEmail":
      return { ...model, registerEmail: value, errors: [] };
    case "registerPassword":
      return { ...model, registerPassword: value, errors: [] };
    case "settingsUsername":
      return { ...model, settingsUsername: value, errors: [] };
    case "settingsEmail":
      return { ...model, settingsEmail: value, errors: [] };
    case "settingsBio":
      return { ...model, settingsBio: value, errors: [] };
    case "settingsImage":
      return { ...model, settingsImage: value, errors: [] };
    case "settingsPassword":
      return { ...model, settingsPassword: value, errors: [] };
    case "editorTitle":
      return { ...model, editorTitle: value, errors: [] };
    case "editorDescription":
      return { ...model, editorDescription: value, errors: [] };
    case "editorBody":
      return { ...model, editorBody: value, errors: [] };
    case "editorTagInput":
      return { ...model, editorTagInput: value, errors: [] };
    case "commentBody":
      return { ...model, commentBody: value, errors: [] };
  }
};

const fillSettingsFromUser = (model: AppModelType, user: User): AppModelType => ({
  ...model,
  settingsUsername: user.username,
  settingsEmail: user.email,
  settingsBio: user.bio,
  settingsImage: user.image,
  settingsPassword: ""
});

export const App = AppDef.make({
  init: ($) => {
    const route = $.props.route;
    const token = readStoredToken();
    const model = initialModel(route, token);
    if (token === "") {
      const authReady: AppModelType = { ...model, authReady: true };
      if (requiresAuth(route)) {
        return $.set({ ...authReady, loading: false }).run(
          AppNavigation.Login.push().pipe(Command.asNoop)
        );
      }
      const cmd = loadForRoute(route, "");
      return cmd === undefined
        ? $.set({ ...authReady, loading: false })
        : $.set(authReady).run(cmd);
    }
    return $.set(model).run(LoadCurrentUser.make({ token }));
  },
  update: ($, message) => {
    switch (message._tag) {
      case "ChangedRoute": {
        const route = message.route;
        const base = {
          route,
          errors: [] as ReadonlyArray<string>,
          loading: true
        };
        if (route._tag === "Editor") {
          return $.evolve({
            ...base,
            loading: false,
            editorSlug: "",
            editorTitle: "",
            editorDescription: "",
            editorBody: "",
            editorTagInput: "",
            editorTags: []
          });
        }
        if (route._tag === "Settings" && $.model.authenticated) {
          const next = fillSettingsFromUser({ ...$.model, ...base, loading: false }, $.model.user);
          return $.evolve(next);
        }
        if (!$.model.authReady) {
          return $.evolve(base);
        }
        if (requiresAuth(route) && !$.model.authenticated) {
          return $.evolve({ ...base, loading: false }).run(
            AppNavigation.Login.push().pipe(Command.asNoop)
          );
        }
        if (route._tag === "Login" || route._tag === "Register" || route._tag === "Settings" || route._tag === "NotFound") {
          return $.evolve({ ...base, loading: false });
        }
        const cmd = loadForRoute(route, $.model.token);
        if (cmd === undefined) return $.evolve({ ...base, loading: false });
        return $.evolve(base).run(cmd);
      }
      case "PageLoaded": {
        const page = message.page;
        if (page.routeKey !== routeKeyOf($.model.route)) return $.model;
        const base: AppModelType = {
          ...$.model,
          loading: false,
          errors: [],
          articles: page.articles,
          articlesCount: page.articlesCount,
          tags: page.tags,
          article: page.article,
          comments: page.comments,
          profile: page.profile
        };
        if ($.model.route._tag === "EditArticle") {
          return $.evolve({
            ...base,
            editorSlug: page.article.slug,
            editorTitle: page.article.title,
            editorDescription: page.article.description,
            editorBody: page.article.body,
            editorTagInput: "",
            editorTags: page.article.tagList
          });
        }
        return $.evolve(base);
      }
      case "PageFailed": {
        if (message.routeKey !== routeKeyOf($.model.route)) return $.model;
        return $.evolve({ loading: false, errors: [message.message] });
      }
      case "CurrentUserLoaded": {
        storeToken(message.user.token);
        const base = {
          ...$.model,
          token: message.user.token,
          user: message.user,
          authenticated: true,
          authReady: true,
          loading: false
        };
        const next = $.model.route._tag === "Settings" ? fillSettingsFromUser(base, message.user) : base;
        const cmd = loadForRoute($.model.route, message.user.token);
        if (cmd === undefined) return $.evolve(next);
        return $.evolve(next).run(cmd);
      }
      case "CurrentUserFailed": {
        storeToken("");
        const base: AppModelType = {
          ...$.model,
          token: "",
          user: emptyUser(),
          authenticated: false,
          authReady: true,
          loading: false
        };
        if (requiresAuth($.model.route)) {
          return $.evolve(base).run(AppNavigation.Login.push().pipe(Command.asNoop));
        }
        const cmd = loadForRoute($.model.route, "");
        if (cmd === undefined) return $.evolve(base);
        return $.evolve(base).run(cmd);
      }
      case "FieldChanged": {
        return $.evolve(setField($.model, message.field, message.value));
      }
      case "SubmittedLogin":
        return $.evolve({ errors: [] }).run(
          Login.make({ email: $.model.loginEmail, password: $.model.loginPassword })
        );
      case "SubmittedRegister":
        return $.evolve({ errors: [] }).run(
          Register.make({
            username: $.model.registerUsername,
            email: $.model.registerEmail,
            password: $.model.registerPassword
          })
        );
      case "SubmittedSettings":
        return $.evolve({ errors: [] }).run(
          UpdateSettings.make({
            token: $.model.token,
            username: $.model.settingsUsername,
            email: $.model.settingsEmail,
            bio: $.model.settingsBio,
            image: $.model.settingsImage,
            password: $.model.settingsPassword
          })
        );
      case "SubmittedArticle": {
        const extra = parseTagInput($.model.editorTagInput);
        const tags = [...$.model.editorTags];
        for (const tag of extra) {
          if (!tags.includes(tag)) tags.push(tag);
        }
        return $.evolve({ errors: [] }).run(
          SaveArticle.make({
            token: $.model.token,
            slug: $.model.editorSlug,
            title: $.model.editorTitle,
            description: $.model.editorDescription,
            body: $.model.editorBody,
            tagList: tags
          })
        );
      }
      case "SubmittedComment":
        return $.evolve({ errors: [] }).run(
          AddComment.make({
            token: $.model.token,
            slug: $.model.article.slug,
            body: $.model.commentBody
          })
        );
      case "ClickedFavorite": {
        if (!$.model.authenticated) {
          return $.run(AppNavigation.Login.push().pipe(Command.asNoop));
        }
        return $.run(
          ToggleFavorite.make({
            token: $.model.token,
            slug: message.slug,
            favorited: favoriteStateOf($.model, message.slug)
          })
        );
      }
      case "ClickedFollow": {
        if (!$.model.authenticated) {
          return $.run(AppNavigation.Login.push().pipe(Command.asNoop));
        }
        return $.run(
          ToggleFollow.make({
            token: $.model.token,
            username: message.username,
            following: followingStateOf($.model, message.username)
          })
        );
      }
      case "ClickedDeleteArticle":
        return $.run(DeleteArticle.make({ token: $.model.token, slug: message.slug }));
      case "ClickedDeleteComment":
        return $.run(
          DeleteComment.make({ token: $.model.token, slug: $.model.article.slug, id: message.id })
        );
      case "AddedEditorTag": {
        const tags = [...$.model.editorTags];
        for (const tag of parseTagInput($.model.editorTagInput)) {
          if (!tags.includes(tag)) tags.push(tag);
        }
        return $.evolve({ editorTags: tags, editorTagInput: "" });
      }
      case "RemovedEditorTag":
        return $.evolve({
          editorTags: $.model.editorTags.filter((tag) => tag !== message.tag)
        });
      case "AuthSucceeded": {
        storeToken(message.token);
        return $.evolve({
          token: message.token,
          user: message.user,
          authenticated: true,
          authReady: true,
          errors: [],
          loading: true,
          loginPassword: "",
          registerPassword: ""
        }).run(AppNavigation.Home.push().pipe(Command.asNoop));
      }
      case "AuthFailed":
        return $.evolve({ errors: [message.message] });
      case "SettingsSucceeded": {
        const token = message.user.token === "" ? $.model.token : message.user.token;
        if (message.user.token !== "") storeToken(message.user.token);
        return $.evolve({
          user: { ...message.user, token },
          token,
          errors: []
        }).run(
          AppNavigation.Profile.push({ params: { username: message.user.username } }).pipe(
            Command.asNoop
          )
        );
      }
      case "SettingsFailed":
        return $.evolve({ errors: [message.message] });
      case "ArticleSaved":
        return $.evolve({ errors: [], article: message.article, loading: true }).run(
          AppNavigation.Article.push({ params: { slug: message.article.slug } }).pipe(Command.asNoop)
        );
      case "ArticleFailed":
        return $.evolve({ errors: [message.message] });
      case "ArticleDeleted":
        return $.evolve({ errors: [] }).run(AppNavigation.Home.push().pipe(Command.asNoop));
      case "FavoriteUpdated": {
        const article = message.article;
        return $.evolve({
          article: $.model.article.slug === article.slug ? article : $.model.article,
          articles: $.model.articles.map((item) => (item.slug === article.slug ? article : item)),
          errors: []
        });
      }
      case "FollowUpdated": {
        const profile = message.profile;
        return $.evolve({
          profile: updateProfileFields($.model.profile, profile),
          article: updateArticleAuthor($.model.article, profile),
          articles: $.model.articles.map((item) => updateArticleAuthor(item, profile)),
          errors: []
        });
      }
      case "CommentAdded":
        return $.evolve({
          comments: [...$.model.comments, message.comment],
          commentBody: "",
          errors: []
        });
      case "CommentFailed":
        return $.evolve({ errors: [message.message] });
      case "CommentDeleted":
        return $.evolve({
          comments: $.model.comments.filter((comment) => comment.id !== message.id),
          errors: []
        });
      case "ActionFailed":
        return $.evolve({ errors: [message.message] });
      case "LoggedOut": {
        storeToken("");
        return $.evolve({
          token: "",
          user: emptyUser(),
          authenticated: false,
          authReady: true,
          errors: []
        }).run(AppNavigation.Home.push().pipe(Command.asNoop));
      }
    }
  },
  subscriptions: ({ model }) => [routeSubscription(model.route)],
  view: (h, model) => {
    return h.div(
      Navbar(h, model),
      PageContent(h, model)
    );
  }
});

// --- View helpers ---

function Navbar(h: Html.H<AppMessage>, model: AppModelType) {
  const links = model.authenticated
    ? [
        h.li.class("nav-item").children(
          h.a.class("nav-link").attr("href", "/editor").children(
            h.i.class("ion-compose"),
            " New Article"
          )
        ),
        h.li.class("nav-item").children(
          h.a.class("nav-link").attr("href", "/settings").children(
            h.i.class("ion-gear-a"),
            " Settings"
          )
        ),
        h.li.class("nav-item").children(
          h.a
            .class("nav-link")
            .attr("href", profileHref(model.user.username, 1))
            .children(
              h.img.class("user-pic").attr("src", avatarSrc(model.user.image)),
              model.user.username
            )
        )
      ]
    : [
        h.li.class("nav-item").children(
          h.a.class("nav-link").attr("href", AppRoute.Login.href()).children("Sign in")
        ),
        h.li.class("nav-item").children(
          h.a.class("nav-link").attr("href", AppRoute.Register.href()).children("Sign up")
        )
      ];

  return h.nav.class("navbar navbar-light").children(
    h.div.class("container").children(
      h.a.class("navbar-brand").attr("href", AppRoute.Home.href()).children("conduit"),
      h.ul.class("nav navbar-nav pull-xs-right").children(
        h.li.class("nav-item").children(
          h.a.class("nav-link").attr("href", AppRoute.Home.href()).children("Home")
        ),
        ...links
      )
    )
  );
}

function ErrorMessages(h: Html.H<AppMessage>, errors: ReadonlyArray<string>) {
  return errors.length === 0
    ? null
    : h.ul.class("error-messages").children(errors.map((message) => h.li(message)));
}

function FavoriteButton(
  h: Html.H<AppMessage>,
  article: Article,
  label: string
) {
  return h
    .button
    .attr("type", "button")
    .class(article.favorited ? "btn btn-sm btn-primary" : "btn btn-sm btn-outline-primary")
    .on("click", AppMessage.ClickedFavorite({ slug: article.slug }))
    .children(
      article.favorited ? `Unfavorite ${label}` : `Favorite ${label}`,
      " ",
      h.span.class("counter").children(`(${article.favoritesCount})`)
    );
}

function FollowButton(
  h: Html.H<AppMessage>,
  username: string,
  following: boolean
) {
  return h
    .button
    .attr("type", "button")
    .class(following ? "btn btn-sm btn-secondary" : "btn btn-sm btn-outline-secondary")
    .on("click", AppMessage.ClickedFollow({ username }))
    .children(following ? `Unfollow ${username}` : `Follow ${username}`);
}

function ArticlePreview(h: Html.H<AppMessage>, article: Article) {
  return h.div.class("article-preview").children(
    h.div.class("article-meta").children(
      h.a.attr("href", profileHref(article.author.username, 1)).children(
        h.img.attr("src", avatarSrc(article.author.image))
      ),
      h.div.class("info").children(
        h.a.class("author").attr("href", profileHref(article.author.username, 1)).children(article.author.username),
        h.span.class("date").children(article.createdAt)
      ),
      h.div.class("pull-xs-right").children(FavoriteButton(h, article, "Article"))
    ),
    h.a.class("preview-link").attr("href", AppRoute.Article.href({ params: { slug: article.slug } })).children(
      h.h1(article.title),
      h.p(article.description),
      h.span("Read more..."),
      h.ul.class("tag-list").children(
        article.tagList.map((tag) => h.li.class("tag-default tag-pill tag-outline").children(tag))
      )
    )
  );
}

function Pagination(
  h: Html.H<AppMessage>,
  currentPage: number,
  totalCount: number,
  hrefFor: (page: number) => string
) {
  const totalPages = Math.ceil(totalCount / 10);
  if (totalPages <= 1) return null;
  const pages = Array.from({ length: totalPages }, (_, index) => index + 1);
  return h.nav.class("pagination").children(
    pages.map((page) =>
      h.div.class(page === currentPage ? "page-item active" : "page-item").children(
        h.a.class("page-link").attr("href", hrefFor(page)).children(String(page))
      )
    )
  );
}

function ArticleFeed(
  h: Html.H<AppMessage>,
  model: AppModelType,
  emptyKind: "following" | "default"
) {
  if (model.loading) {
    return h.div.class("loading-message").children("Loading articles...");
  }
  if (model.articles.length === 0) {
    return emptyKind === "following"
      ? h.div.class("empty-feed-message").children(
          "Your feed is empty. ",
          h.a.attr("href", "/").children("Browse the Global Feed"),
          " to discover authors to follow."
        )
      : h.div.class("empty-feed-message").children("No articles are here... yet.");
  }
  return h.div.children(model.articles.map((article) => ArticlePreview(h, article)));
}

function ErrorBanner(h: Html.H<AppMessage>, model: AppModelType) {
  return ErrorMessages(h, model.errors);
}

function HomeView(h: Html.H<AppMessage>, model: AppModelType, activeTag: string) {
  const route = model.route;
  const feedFollowing =
    route._tag === "Home" ? route.search.feed === "following" : false;
  const page =
    route._tag === "Home" || route._tag === "Tag" ? route.search.page ?? 1 : 1;
  const activeFeed = activeTag !== "" ? "tag" : feedFollowing ? "following" : "global";
  const baseHref = (targetPage: number): string =>
    activeTag !== ""
      ? tagHref(activeTag, targetPage)
      : homeHref(feedFollowing ? "following" : "global", targetPage);
  const feedTabs = [];
  if (model.authenticated) {
    feedTabs.push(
      h.li.class("nav-item").children(
        h.a
          .class(activeFeed === "following" ? "nav-link active" : "nav-link")
          .attr("href", homeHref("following", 1))
          .children("Your Feed")
      )
    );
  }
  feedTabs.push(
    h.li.class("nav-item").children(
      h.a
        .class(activeFeed === "global" ? "nav-link active" : "nav-link")
        .attr("href", homeHref("global", 1))
        .children("Global Feed")
    )
  );
  if (activeTag !== "") {
    feedTabs.push(
      h.li.class("nav-item").children(
        h.a.class("nav-link active").attr("href", tagHref(activeTag, 1)).children(`#${activeTag}`)
      )
    );
  }

  const empty = ArticleFeed(
    h,
    model,
    activeFeed === "following" ? "following" : "default"
  );

  return h.div.children(
    h.div.class("banner").children(
      h.div.class("container").children(
        h.h1.class("logo-font").children("conduit"),
        h.p("A place to share your knowledge.")
      )
    ),
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-9").children(
          h.div.class("feed-toggle").children(
            h.ul.class("nav nav-pills outline-active").children(feedTabs)
          ),
          empty,
          Pagination(h, page, model.articlesCount, baseHref)
        ),
        h.div.class("col-md-3").children(
          h.div.class("sidebar").children(
            h.p("Popular Tags"),
            h.div.class("tag-list").children(
              model.tags.map((tag) =>
                h.a.class("tag-pill tag-default").attr("href", tagHref(tag, 1)).children(tag)
              )
            )
          )
        )
      )
    )
  );
}

function LoginView(h: Html.H<AppMessage>, model: AppModelType) {
  return h.div.class("auth-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-6 offset-md-3 col-xs-12").children(
          h.h1.class("text-xs-center").children("Sign in"),
          h.p.class("text-xs-center").children(
            h.a.attr("href", AppRoute.Register.href()).children("Need an account?")
          ),
          ErrorBanner(h, model),
          h.form
            .on("submit", AppMessage.SubmittedLogin())
            .children(
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control form-control-lg")
                  .attr("name", "email")
                  .attr("type", "email")
                  .attr("placeholder", "Email")
                  .attr("autocomplete", "email")
                  .attr("required", "")
                  .value(model.loginEmail)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "loginEmail", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control form-control-lg")
                  .attr("name", "password")
                  .attr("type", "password")
                  .attr("placeholder", "Password")
                  .attr("autocomplete", "current-password")
                  .attr("required", "")
                  .value(model.loginPassword)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "loginPassword", value })
                  )
              ),
              h.button
                .class("btn btn-lg btn-primary pull-xs-right")
                .attr("type", "submit")
                .children("Sign in")
            )
        )
      )
    )
  );
}

function RegisterView(h: Html.H<AppMessage>, model: AppModelType) {
  return h.div.class("auth-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-6 offset-md-3 col-xs-12").children(
          h.h1.class("text-xs-center").children("Sign up"),
          h.p.class("text-xs-center").children(
            h.a.attr("href", AppRoute.Login.href()).children("Have an account?")
          ),
          ErrorBanner(h, model),
          h.form
            .on("submit", AppMessage.SubmittedRegister())
            .children(
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control form-control-lg")
                  .attr("name", "username")
                  .attr("type", "text")
                  .attr("placeholder", "Username")
                  .attr("autocomplete", "username")
                  .attr("required", "")
                  .value(model.registerUsername)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "registerUsername", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control form-control-lg")
                  .attr("name", "email")
                  .attr("type", "email")
                  .attr("placeholder", "Email")
                  .attr("autocomplete", "email")
                  .attr("required", "")
                  .value(model.registerEmail)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "registerEmail", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control form-control-lg")
                  .attr("name", "password")
                  .attr("type", "password")
                  .attr("placeholder", "Password")
                  .attr("autocomplete", "new-password")
                  .attr("required", "")
                  .value(model.registerPassword)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "registerPassword", value })
                  )
              ),
              h.button
                .class("btn btn-lg btn-primary pull-xs-right")
                .attr("type", "submit")
                .children("Sign up")
            )
        )
      )
    )
  );
}

function SettingsView(h: Html.H<AppMessage>, model: AppModelType) {
  return h.div.class("settings-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-6 offset-md-3 col-xs-12").children(
          h.h1.class("text-xs-center").children("Your Settings"),
          ErrorBanner(h, model),
          h.form
            .on("submit", AppMessage.SubmittedSettings())
            .children(
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control")
                  .attr("name", "image")
                  .attr("type", "text")
                  .attr("placeholder", "URL of profile picture")
                  .value(model.settingsImage)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "settingsImage", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control form-control-lg")
                  .attr("name", "username")
                  .attr("type", "text")
                  .attr("placeholder", "Username")
                  .attr("required", "")
                  .value(model.settingsUsername)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "settingsUsername", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.textarea
                  .class("form-control form-control-lg")
                  .attr("name", "bio")
                  .attr("rows", "8")
                  .attr("placeholder", "Short bio about you")
                  .value(model.settingsBio)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "settingsBio", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control form-control-lg")
                  .attr("name", "email")
                  .attr("type", "email")
                  .attr("placeholder", "Email")
                  .attr("required", "")
                  .value(model.settingsEmail)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "settingsEmail", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control form-control-lg")
                  .attr("name", "password")
                  .attr("type", "password")
                  .attr("placeholder", "New Password")
                  .value(model.settingsPassword)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "settingsPassword", value })
                  )
              ),
              h.button
                .class("btn btn-lg btn-primary pull-xs-right")
                .attr("type", "submit")
                .children("Update Settings")
            )
        )
      )
    ),
    h.hr,
    h.form
      .class("container page")
      .on("submit", AppMessage.LoggedOut())
      .children(
        h.button.class("btn btn-outline-danger").attr("type", "submit").children("Or click here to logout")
      )
  );
}

function EditorView(h: Html.H<AppMessage>, model: AppModelType, editing: boolean) {
  const heading = editing ? "Edit Article" : "New Article";
  return h.div.class("editor-page").children(
    h.div.class("container page").children(
      h.div.class("row").children(
        h.div.class("col-md-10 offset-md-1 col-xs-12").children(
          ErrorBanner(h, model),
          h.form
            .on("submit", AppMessage.SubmittedArticle())
            .children(
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control form-control-lg")
                  .attr("name", "title")
                  .attr("type", "text")
                  .attr("placeholder", "Article Title")
                  .attr("required", "")
                  .value(model.editorTitle)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "editorTitle", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control")
                  .attr("name", "description")
                  .attr("type", "text")
                  .attr("placeholder", "What's this article about?")
                  .attr("required", "")
                  .value(model.editorDescription)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "editorDescription", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.textarea
                  .class("form-control")
                  .attr("name", "body")
                  .attr("rows", "8")
                  .attr("placeholder", "Write your article (in markdown)")
                  .attr("required", "")
                  .value(model.editorBody)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "editorBody", value })
                  )
              ),
              h.fieldset.class("form-group").children(
                h.input
                  .class("form-control")
                  .attr("type", "text")
                  .attr("placeholder", "Enter tags")
                  .value(model.editorTagInput)
                  .on("input", ({ value }) =>
                    AppMessage.FieldChanged({ field: "editorTagInput", value })
                  )
                  .on(
                    "keydown",
                    ({ key }) => (key === "Enter" ? AppMessage.AddedEditorTag() : undefined),
                    { preventDefault: true }
                  ),
                h.div.class("tag-list").children(
                  model.editorTags.map((tag) =>
                    h.span.class("tag-pill tag-default").children(
                      tag,
                      " ",
                      h.i
                        .class("ion-close-round")
                        .on("click", AppMessage.RemovedEditorTag({ tag }))
                        .children("×")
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
  );
}

function ArticleView(h: Html.H<AppMessage>, model: AppModelType) {
  const article = model.article;
  const isAuthor = model.authenticated && model.user.username === article.author.username;
  const paragraphs = article.body.split("\n");
  return h.div.class("article-page").children(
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
            isAuthor
              ? [
                  h.a
                    .class("btn btn-sm btn-outline-secondary")
                    .attr("href", AppRoute.EditArticle.href({ params: { slug: article.slug } }))
                    .children("Edit Article"),
                  h.button
                    .attr("type", "button")
                    .class("btn btn-sm btn-outline-danger")
                    .on("click", AppMessage.ClickedDeleteArticle({ slug: article.slug }))
                    .children("Delete Article")
                ]
              : [FollowButton(h, article.author.username, article.author.following)],
            FavoriteButton(h, article, "Article")
          )
        )
      )
    ),
    h.div.class("container page").children(
      ErrorBanner(h, model),
      h.div.class("row article-content").children(
        h.div.class("col-md-12").children(
          paragraphs.map((paragraph) => h.p(paragraph)),
          h.ul.class("tag-list").children(
            article.tagList.map((tag) => h.li.class("tag-default tag-pill tag-outline").children(tag))
          )
        )
      ),
      h.hr,
      h.div.class("row").children(
        h.div.class("col-xs-12 col-md-8 offset-md-2").children(
          model.authenticated
            ? h.div.class("card comment-form").children(
                h.div.class("card-block").children(
                  h.form
                    .on("submit", AppMessage.SubmittedComment())
                    .children(
                      h.textarea
                        .class("form-control")
                        .attr("name", "body")
                        .attr("placeholder", "Write a comment...")
                        .attr("rows", "3")
                        .attr("required", "")
                        .value(model.commentBody)
                        .on("input", ({ value }) =>
                          AppMessage.FieldChanged({ field: "commentBody", value })
                        ),
                      h.div.class("card-footer").children(
                        h.button
                          .class("btn btn-sm btn-primary")
                          .attr("type", "submit")
                          .children("Post Comment")
                      )
                    )
                )
              )
            : h.p.children(
                h.a.attr("href", AppRoute.Login.href()).children("Sign in"),
                " or ",
                h.a.attr("href", AppRoute.Register.href()).children("sign up"),
                " to add comments on this article."
              ),
          model.comments.map((comment) => CommentCard(h, comment, model, article.slug))
        )
      )
    )
  );
}

function CommentCard(
  h: Html.H<AppMessage>,
  comment: Comment,
  model: AppModelType,
  slug: string
) {
  const isAuthor = model.authenticated && model.user.username === comment.author.username;
  return h.div.class("card").children(
    h.div.class("card-block").children(h.p.class("card-text").children(comment.body)),
    h.div.class("card-footer").children(
      h.a.class("comment-author").attr("href", profileHref(comment.author.username, 1)).children(
        h.img.class("comment-author-img").attr("src", avatarSrc(comment.author.image))
      ),
      h.a.class("comment-author").attr("href", profileHref(comment.author.username, 1)).children(comment.author.username),
      h.span.class("date-posted").children(comment.createdAt),
      isAuthor
        ? h.span.class("mod-options").children(
            h.i
              .class("ion-trash-a")
              .on("click", AppMessage.ClickedDeleteComment({ id: comment.id }))
              .children("×")
          )
        : null
    )
  );
}

function ProfileView(
  h: Html.H<AppMessage>,
  model: AppModelType,
  profile: Profile,
  favoritesTab: boolean
) {
  const route = model.route;
  const page =
    route._tag === "Profile" || route._tag === "Favorites" ? route.search.page ?? 1 : 1;
  const isOwner = model.authenticated && model.user.username === profile.username;
  const baseHref = (targetPage: number): string =>
    favoritesTab
      ? favoritesHref(profile.username, targetPage)
      : profileHref(profile.username, targetPage);
  const articleBlock =
    model.loading
      ? h.div.class("loading-message").children("Loading articles...")
      : model.articles.length === 0
        ? h.div.class("empty-feed-message").children("No articles are here... yet.")
        : h.div.children(model.articles.map((article) => ArticlePreview(h, article)));

  return h.div.class("profile-page").children(
    h.div.class("user-info").children(
      h.div.class("container").children(
        h.div.class("row").children(
          h.div.class("col-xs-12 col-md-10 offset-md-1").children(
            h.img.class("user-img").attr("src", avatarSrc(profile.image)),
            h.h4(profile.username),
            profile.bio.trim() === "" ? null : h.p(profile.bio),
            isOwner
              ? h.a.class("btn btn-sm btn-outline-secondary action-btn").attr("href", "/settings").children("Edit Profile Settings")
              : FollowButton(h, profile.username, profile.following)
          )
        )
      )
    ),
    h.div.class("container").children(
      h.div.class("row").children(
        h.div.class("col-xs-12 col-md-10 offset-md-1").children(
          h.div.class("articles-toggle").children(
            h.ul.class("nav nav-pills outline-active").children(
              h.li.class("nav-item").children(
                h.a
                  .class(favoritesTab ? "nav-link" : "nav-link active")
                  .attr("href", profileHref(profile.username, 1))
                  .children("My Articles")
              ),
              h.li.class("nav-item").children(
                h.a
                  .class(favoritesTab ? "nav-link active" : "nav-link")
                  .attr("href", favoritesHref(profile.username, 1))
                  .children("Favorited Articles")
              )
            )
          ),
          ErrorBanner(h, model),
          articleBlock,
          Pagination(h, page, model.articlesCount, baseHref)
        )
      )
    )
  );
}

function NotFoundView(h: Html.H<AppMessage>, model: AppModelType) {
  return h.div.class("container page").children(
    h.div.class("row").children(
      h.div.class("col-md-8 offset-md-2").children(
        h.h1("Something went wrong"),
        h.p("The page you requested could not be found."),
        h.a.attr("href", "/").children("Back to home")
      )
    )
  );
}

function PageContent(h: Html.H<AppMessage>, model: AppModelType) {
  const route = model.route;
  switch (route._tag) {
    case "Home":
      return HomeView(h, model, "");
    case "Tag":
      return HomeView(h, model, route.params.tag);
    case "Login":
      return LoginView(h, model);
    case "Register":
      return RegisterView(h, model);
    case "Settings":
      return SettingsView(h, model);
    case "Editor":
      return EditorView(h, model, false);
    case "EditArticle":
      return EditorView(h, model, true);
    case "Article":
      return model.article.slug === ""
        ? h.div.class("container page").children(h.div.class("loading-message").children("Loading article..."))
        : ArticleView(h, model);
    case "Profile":
      return model.profile.username === ""
        ? h.div.class("container page").children(h.div.class("loading-message").children("Loading profile..."))
        : ProfileView(h, model, model.profile, false);
    case "Favorites":
      return model.profile.username === ""
        ? h.div.class("container page").children(h.div.class("loading-message").children("Loading profile..."))
        : ProfileView(h, model, model.profile, true);
    case "NotFound":
      return NotFoundView(h, model);
  }
}
