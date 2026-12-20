import { Schema } from "effect";
import { Route, Router } from "effect/ui";

export const AppRoute = Route.union({
  Home: Route.make("/", {
    search: {
      feed: Schema.optional(Schema.String),
      page: Schema.optional(Schema.Number)
    }
  }),
  Tag: Route.make("/tag/:tag", {
    params: { tag: Schema.String },
    search: { page: Schema.optional(Schema.Number) }
  }),
  Login: Route.make("/login"),
  Register: Route.make("/register"),
  Editor: Route.make("/editor"),
  EditArticle: Route.make("/editor/:slug", { params: { slug: Schema.String } }),
  Article: Route.make("/article/:slug", { params: { slug: Schema.String } }),
  Favorites: Route.make("/profile/:username/favorites", {
    params: { username: Schema.String },
    search: { page: Schema.optional(Schema.Number) }
  }),
  Profile: Route.make("/profile/:username", {
    params: { username: Schema.String },
    search: { page: Schema.optional(Schema.Number) }
  }),
  Settings: Route.make("/settings"),
  NotFound: Route.make("/*")
});

export type AppRouteType = typeof AppRoute.Type;
export const AppNavigation = Router.navigable(AppRoute);

export const routeKeyOf = (route: AppRouteType): string => AppRoute.print(route);

export const homeHref = (feed: string, page: number): string => {
  if (feed === "following") {
    return page > 1
      ? AppRoute.Home.href({ search: { feed: "following", page } })
      : AppRoute.Home.href({ search: { feed: "following" } });
  }
  return page > 1 ? AppRoute.Home.href({ search: { page } }) : AppRoute.Home.href();
};

export const tagHref = (tag: string, page: number): string =>
  page > 1
    ? AppRoute.Tag.href({ params: { tag }, search: { page } })
    : AppRoute.Tag.href({ params: { tag } });

export const profileHref = (username: string, page: number): string =>
  page > 1
    ? AppRoute.Profile.href({ params: { username }, search: { page } })
    : AppRoute.Profile.href({ params: { username } });

export const favoritesHref = (username: string, page: number): string =>
  page > 1
    ? AppRoute.Favorites.href({ params: { username }, search: { page } })
    : AppRoute.Favorites.href({ params: { username } });
