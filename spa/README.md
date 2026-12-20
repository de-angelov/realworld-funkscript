# Conduit SPA (Effect UI)

A separate single-page frontend for the Conduit RealWorld app, built with the
[Effect UI](https://effect.website) framework shipped in `effect/ui`
(`Component`, `UiSchema.TaggedEnum`, `Command`, `Router`, and the HTML
vocabulary/host in `effect/ui/html`).

It talks to the existing Funkscript backend JSON API (`/api`), stores the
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
spa/
  index.html
  vite.config.ts
  src/
    main.ts       Mounts the root component with BrowserHost + BrowserRouter
    app.ts        App root component: model, messages, update, view
    model.ts      AppModel schema and initial state
    messages.ts   Tagged message union (Effect UI UiSchema.TaggedEnum)
    commands.ts   Effect UI Commands wrapping the JSON API
    api.ts        fetch wrapper and localStorage token helpers
    routes.ts     Typed Route.union and href helpers
    types.ts      API response schemas and normalized domain records
    styles.css    Conduit theme
  public/
    default-avatar.svg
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
npm run spa:preview   # serves spa/dist on port 4173 and proxies /api to backend
```

Type-check the SPA:

```bash
npm run spa:typecheck
```
