# Conduit SPA (Effect UI)

A separate single-page frontend for the Conduit RealWorld app, built with the
[Effect UI](https://effect.website) framework shipped in `effect/ui`
(`Component`, `Command`, `Router`, FunkScript `schema` declarations, and the HTML
vocabulary/host in `effect/ui/html`).

It is written entirely in FunkScript using the `funkscript/vite` plugin and
talks to the existing FunkScript backend JSON API (`/api`), stores the
session token in `localStorage` under `jwtToken`, and implements all RealWorld
routes and selectors:

- `/` — Global Feed and `?feed=following` Your Feed
- `/tag/:tag` — tag feed with pagination
- `/login`, `/register` — authentication
- `/article/:slug` — article detail, favorites, follow, comments
- `/editor`, `/editor/:slug` — create/edit/delete articles with tag editor
- `/profile/:username`, `/profile/:username/favorites` — profiles and follows
- `/settings` — profile settings and logout

## Source layout

```text
fe/spa/
  index.html
  vite.config.ts  Vite + funkscript/vite plugin
  src/
    main.fun      Mounts the root component with BrowserHost + BrowserRouter
    app.fun       Root component: route changes and feature message dispatch
    features/     Account, editor, article and social updates with private commands
    views.fun     Navigation and route-to-page selection
    views/        Page views and shared HTML components
    model.fun     AppModel / AppProps schemas and initial state
    messages.fun  Tagged messages grouped by feature
    page-load.fun Loads page data from the typed route and reports it to the root
    api.fun       Effect HttpApiClient and session token helpers
    routes.fun    Typed Route.union, href helpers, and navigation commands
    types.fun     Page data variants for feeds, profiles, articles and editing
    styles.css    Conduit theme
  public/
    default-avatar.svg
../common/
  contract.fun    Shared request and response schemas
  http.fun        Endpoint definitions for the API router and typed client
```

Trace a page interaction from its view to the corresponding feature update.
The feature starts its own commands and handles their results. The root handles
route changes, page loads, and shared state used across views.

## HTTP contract

Define methods, paths, parameters, headers, payloads and response statuses in
[common/http.fun](../../common/http.fun). The server registers handlers with
each endpoint’s method and path. It keeps RealWorld validation and error mapping
in the handlers. The SPA calls the generated client with structured parameters.
Effect encodes the request and decodes the response, including empty 204 replies.
For example, fetching an article uses `api.getArticle({ headers, params: { slug } })`.

A guest has no session token. Member actions use a validated `SessionToken`.
Only the loaded page owns its data. A new navigation discards the old payload
and stale page completions are ignored.

## Run

Start the API backend from the repository root (default port 3000):

```bash
npm run dev
```

Then in another terminal start the SPA dev server (port 5173, proxies `/api` to
`http://127.0.0.1:3000`):

```bash
npm run spa:dev
```

Open <http://localhost:5173>.

For a production build:

```bash
npm run spa:build
npm run spa:preview   # serves fe/spa/dist on port 4173 and proxies /api to backend
```

Type-check the SPA:

```bash
npm run spa:typecheck
```
