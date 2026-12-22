# Conduit SPA (Effect UI)

A separate single-page frontend for the Conduit RealWorld app, built with the
[Effect UI](https://effect.website) framework shipped in `effect/ui`
(`Component`, `UiSchema.TaggedEnum`, `Command`, `Router`, and the HTML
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
    api.fun       fetch wrapper and localStorage token helpers
    routes.fun    Typed Route.union, href helpers, and navigation commands
    types.fun     API response decoders and normalized domain records
    styles.css    Conduit theme
  public/
    default-avatar.svg
../common/
  contract.fun    Shared HTTP request/response schemas also used by backend/SSR
```

Trace a page interaction from its view to the corresponding feature update.
The feature starts its own commands and handles their results. The root handles
route changes, page loads, and shared state used across views.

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
