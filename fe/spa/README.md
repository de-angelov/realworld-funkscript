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
    app.fun       App root component: update, init, subscriptions, component
    views.fun     HTML view helpers for every Conduit page
    model.fun     AppModel / AppProps schemas and initial state
    messages.fun  Tagged message union (FunkScript schema variants)
    commands.fun  Effect UI Commands wrapping the JSON API
    api.fun       fetch wrapper and localStorage token helpers
    routes.fun    Typed Route.union, href helpers, and navigation commands
    types.fun     API response decoders and normalized domain records
    styles.css    Conduit theme
  public/
    default-avatar.svg
../common/
  contract.fun    Shared HTTP request/response schemas also used by backend/SSR
```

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
