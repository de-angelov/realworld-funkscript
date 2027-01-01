# ![RealWorld Example App](logo.png)

> ### FunkScript codebase containing real world examples (CRUD, auth, advanced patterns, etc) that adheres to the [RealWorld](https://github.com/gothinkster/realworld) spec and API.

This is a full-stack implementation of the RealWorld **Conduit** demo app written in [FunkScript](https://github.com/de-angelov/FunkScript). Both the JSON API and the server-rendered frontend live in the same Effect application and share one SQLite database.

## Stack

- **FunkScript** (`.fun`, `.funx`) compiled to readable TypeScript
- **Effect 4** — services, layers, typed errors, Schema, HTTP router and server
- **SQLite** via `@effect/sql-sqlite-node` (no external database required)
- **@kitajs/html** — server-rendered JSX pages with HTML escaping
- **PBKDF2-SHA256** password hashing with Effect's `Kdf` and `SecureRandom`
- **Playwright-free vanilla JS** progressive enhancement for the article tag editor

## Features

- Register, login, logout, session cookies and profile settings
- Articles with unique slugs, tags, favorites, pagination and feeds
- Comments with author-only deletion
- Public profiles, follow/unfollow and "Your Feed"
- Complete RealWorld JSON API under `/api`
- Server-rendered pages matching the RealWorld routes and selectors

## Run it

Requires Node.js 22.19 or newer.

```bash
npm install
npm run dev      # build and start on http://localhost:3000
```

Or step by step:

```bash
npm run build    # compile .fun/.funx to TypeScript, then to js-dist/*.js
npm start
```

Open <http://localhost:3000>.

### Configuration

| Variable        | Default          | Description                               |
| --------------- | ---------------- | ----------------------------------------- |
| `PORT`          | `3000`           | HTTP port                                 |
| `HOST`          | `127.0.0.1`      | Bind address                              |
| `DATABASE_PATH` | `conduit.sqlite` | SQLite database file (created on startup) |

## Separate Effect UI SPA

There is also a separate client-side SPA frontend built with the
[Effect UI](https://effect.website) framework (`effect/ui`), under `fe/spa/`. It is written in FunkScript
(`.fun` with the `funkscript/vite` plugin), consumes the same `/api` backend,
keeps its session token in `localStorage`, and implements the full RealWorld SPA
routes and selectors.

```bash
# terminal 1: API backend (port 3000)
npm run dev

# terminal 2: Effect UI SPA (port 5173, proxies /api to port 3000)
npm run spa:dev
```

Or build and serve the SPA bundle with `vite preview`:

```bash
npm run spa:build
npm run spa:preview
```

See [`fe/spa/README.md`](fe/spa/README.md) for the SPA architecture and scripts.

## Verify and test

```bash
npm run check    # FunkScript type check + idiomatic checks
npm run verify   # check + server build + SPA typecheck + SPA build
npm test         # build + API conformance tests against a temp DB + SPA page tests
```

## Frontend routes

| Route                          | Page                                   |
| ------------------------------ | -------------------------------------- |
| `/`                            | Global feed (`?feed=following` for feed) |
| `/tag/:tag`                    | Articles filtered by tag               |
| `/login`, `/register`          | Authentication forms                   |
| `/editor`, `/editor/:slug`     | Create / edit an article               |
| `/article/:slug`               | Article detail, favorites and comments |
| `/profile/:username`           | Profile and authored articles          |
| `/profile/:username/favorites` | Favorited articles                     |
| `/settings`                    | Profile settings and logout            |

## Backend API

All RealWorld endpoints are implemented under `/api`:

- `POST /api/users`, `POST /api/users/login`
- `GET /api/user`, `PUT /api/user`
- `GET /api/profiles/:username`, `POST/DELETE /api/profiles/:username/follow`
- `GET /api/articles`, `GET /api/articles/feed`, `POST /api/articles`
- `GET/PUT/DELETE /api/articles/:slug`
- `POST/DELETE /api/articles/:slug/favorite`
- `GET/POST /api/articles/:slug/comments`, `DELETE /api/articles/:slug/comments/:id`
- `GET /api/tags`

Authenticated API requests use `Authorization: Token <token>`. Validation and domain errors follow the RealWorld error format (`{ "errors": { "field": ["message"] } }`).

## Project layout

```text
common/
  contract.fun    Shared HTTP request/response schemas and types (BE + FE + SSR)
  http.fun        Shared Effect HttpApi endpoint definitions
  ids.fun         Branded positive integer ID schemas
  view.fun        Shared view and tag formatting helpers (SSR + SPA)
be/
  src/            FunkScript backend: API routes, services, SQLite, auth
    api.fun       /api JSON HTTP routes and error mapping
    domain.fun    Domain records and validation helpers
    errors.fun    Tagged domain errors
    password.fun  PBKDF2 password hashing service
    database.fun  SQLite schema and data-access service
    auth.fun      Registration, login, sessions, settings updates
    articles.fun  Article CRUD, tags, favorites, feeds
    profiles.fun  Profiles and follow relationships
    comments.fun  Article comments and ownership rules
    main.fun      Layer composition and HTTP server entrypoint
  tests/          API conformance tests (spawns built backend on port 3199)
fe/
  ssr/            Server-rendered frontend (Funkscript .funx pages + routes)
    pages.funx    HTML pages rendered with @kitajs/html
    web.fun       Page routes and form actions
    public/       SSR styles.css, app.js, default-avatar.svg
  spa/            Separate Effect UI SPA (FunkScript .fun + Vite)
    src/          main.fun, app.fun, views.fun, page-load.fun, model.fun, messages.fun, routes.fun, types.fun, api.fun, features/, views/
    public/       default-avatar.svg
    README.md     SPA architecture and scripts
```

## Trace an article request

- [Article summaries](be/src/domain.fun) derive their fields from full articles with `pick` and `omit`. Omitting the body keeps the same tag decoder and ID checks for list queries. [Article writes](be/src/database.fun) explicitly select the fields each SQL statement accepts.
- [Shared ID schemas](common/ids.fun) check positive integer IDs and brand them by resource. Both HTTP interfaces use `commentIdOf` before deleting a comment.
- [SSR handlers](fe/ssr/web.fun) call service accessors directly. `renderArticle` uses `par (2)` to read the article and comments together. Writes still follow the ownership checks in [the comments service](be/src/comments.fun).
- [SPA page loading](fe/spa/src/page-load.fun) fetches independent resources in pairs. Each result carries a request ID so revisiting a route ignores late successes and failures. Malformed article lists show an error. A valid empty feed still renders normally.

## Notes

- The JSON API and the SSR forms share the same Effect services, so all validation, authorization and persistence rules live in one place.
- SQLite stores absent `bio` and `image` values as `""`. The [shared response schema](common/contract.fun) encodes `None` as JSON `null` and decodes it back to `None`. Updates preserve the distinction between an omitted field and an explicit clear.
- Sessions are stored in SQLite with a seven-day expiry. This is a demo app and does not include rate limiting or password reset.
