import assert from "node:assert/strict";
import test from "node:test";
import { Effect, Schema } from "effect";
import { createServer } from "vite";

test("typed HTTP client, page state and out-of-order responses", async (t) => {
  const server = await createServer({
    configFile: "fe/spa/vite.config.ts",
    server: { middlewareMode: true, hmr: false, watch: null },
    optimizeDeps: { noDiscovery: true },
  });
  t.after(() => server.close());
  const { loadPage } = await server.ssrLoadModule("/src/page-load.fun");
  const { Profile, CommentResponse } = await server.ssrLoadModule(`/@fs/${process.cwd()}/common/contract.fun`);
  for (const bio of [null, "", "hello"]) {
    const json = { username: "sam", bio, image: null, following: false };
    const profile = Schema.decodeUnknownSync(Profile)(json);
    assert.equal(profile.bio._tag, bio === null ? "None" : "Some");
    assert.deepEqual(Schema.encodeSync(Profile)(profile), json);
  }
  const { makeClient, errorMessage, memberHeaders } = await server.ssrLoadModule("/src/api.fun");
  const decodeComment = Schema.decodeUnknownOption(Schema.fromJsonString(CommentResponse));
  globalThis.location = new URL("https://conduit.test/");
  t.after(() => { delete globalThis.location; });
  let reply;
  const calls = [];
  t.mock.method(globalThis, "fetch", async (input, init) => {
    const url = new URL(input);
    calls.push({ url, init });
    return url.pathname === "/api/tags" ? Response.json({ tags: ["js"] }) : reply();
  });
  const api = await Effect.runPromise(makeClient);
  const headers = memberHeaders("abc123");
  const run = Effect.runPromise;
  const check = (operation) => run(Effect.result(operation));
  const summary = {
    slug: "sample", title: "Sample", description: "desc", tagList: [],
    createdAt: "today", updatedAt: "today", favorited: false, favoritesCount: 0,
    author: { username: "sam", bio: null, image: null, following: false }
  };
  reply = () => Response.json({ articles: [summary], articlesCount: 1 });
  const query = { tag: "a & b", limit: 10, offset: 0 };
  const page = await run(api.listArticles({ headers: {}, query }));
  assert.equal(page.articles[0].body._tag, "None");
  assert.equal(calls.at(-1).url.searchParams.get("tag"), "a & b");
  assert.equal(new Headers(calls.at(-1).init.headers).has("authorization"), false);
  const detail = (article) => {
    reply = () => Response.json({ article });
    return check(api.getArticle({ headers, params: { slug: "a/b" } }));
  };
  assert.equal((await detail(summary))._tag, "Failure");
  assert.equal((await detail({ ...summary, body: "text" }))._tag, "Success");
  assert.equal(calls.at(-1).url.pathname, "/api/articles/a%2Fb");
  assert.equal(new Headers(calls.at(-1).init.headers).get("authorization"), "Token abc123");
  reply = () => new Response(null, { status: 204 });
  await run(api.deleteComment({ headers, params: { slug: "post", id: 1 } }));
  assert.equal(calls.at(-1).url.pathname, "/api/articles/post/comments/1");
  assert.equal(calls.at(-1).init.method, "DELETE");
  const before = calls.length;
  assert.equal((await check(api.deleteComment({ headers, params: { slug: "post", id: 0 } })))._tag, "Failure");
  assert.equal((await check(api.feed({ headers: {}, query: { limit: 10, offset: 0 } })))._tag, "Failure");
  assert.equal(calls.length, before);
  reply = () => Response.json({ errors: { bio: ["is invalid"] } }, { status: 422 });
  const failed = await check(api.updateUser({ headers, payload: { user: { bio: null } } }));
  assert.equal(failed._tag, "Failure");
  assert.equal(errorMessage(failed.failure), "is invalid");
  assert.deepEqual(await new Response(calls.at(-1).init.body).json(), { user: { bio: null } });
  const comment = (id) => decodeComment(JSON.stringify({ comment: {
    id, body: "hello", createdAt: "today", updatedAt: "today",
    author: { username: "sam", bio: null, image: null, following: false }
  } }));
  assert.equal(comment(1)._tag, "Some");
  for (const id of [0, -1, 1.5, "1"]) assert.equal(comment(id)._tag, "None");
  const { updateApp } = await server.ssrLoadModule("/src/app.fun");
  const { initialModel } = await server.ssrLoadModule("/src/model.fun");
  const { AppRoute } = await server.ssrLoadModule("/src/routes.fun");
  const model = { ...initialModel(AppRoute.Home()), requestId: 2 };
  const step = { model, set: (next) => next, evolve: (patch) => ({ ...model, ...patch }) };
  const respond = async (requestId, body) => {
    reply = () => new Response(body, { headers: { "content-type": "application/json" } });
    const message = await run(loadPage({ requestId, route: model.route, auth: model.auth }));
    return updateApp(step, message);
  };
  const empty = JSON.stringify({ articles: [], articlesCount: 0 });

  assert.equal((await respond(2, "{")).pageState._tag, "LoadError");
  assert.equal((await respond(2, "{}")).pageState._tag, "LoadError");
  const ready = await respond(2, empty);
  assert.equal(ready.pageState._tag, "Loaded");
  assert.deepEqual(ready.pageState.page.list.articles, []);
  assert.deepEqual(ready.pageState.page.tags, ["js"]);
  assert.equal((await respond(2, '{"articles":[],"articlesCount":12}')).pageState.page.list.articlesCount, 12);
  const messages = await server.ssrLoadModule("/src/messages.fun");
  const { ArticleData } = await server.ssrLoadModule("/src/types.fun");
  const article = (await detail({ ...summary, body: "text" })).success.article;
  const opened = updateApp(step, messages.PageLoaded(2, ArticleData(article, [])));
  assert.equal(opened.pageState.page._tag, "ArticleData");
  assert.equal("list" in opened.pageState.page, false);
  const showing = { model: opened, evolve: (patch) => ({ ...opened, ...patch }) };
  const added = (slug) => messages.ArticleEvent(messages.CommentAdded(slug, comment(1).value.comment));
  assert.equal(updateApp(showing, added("other")), opened);
  assert.equal(updateApp(showing, added("sample")).pageState.page.comments.length, 1);
  assert.equal(updateApp(step, added("sample")), model);
  assert.equal(await respond(1, empty), model);
  assert.equal(await respond(1, "{}"), model);
});
