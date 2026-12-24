import assert from "node:assert/strict";
import test from "node:test";
import { Schema } from "effect";
import { createServer } from "vite";

test("feed decoding and out-of-order page responses", async (t) => {
  const server = await createServer({
    configFile: "fe/spa/vite.config.ts",
    server: { middlewareMode: true, hmr: false, watch: null },
    optimizeDeps: { noDiscovery: true },
  });
  t.after(() => server.close());
  const { feedResult } = await server.ssrLoadModule("/src/page-load.fun");
  const { Profile } = await server.ssrLoadModule(`/@fs/${process.cwd()}/common/contract.fun`);
  for (const bio of [null, "", "hello"]) {
    const json = { username: "sam", bio, image: null, following: false };
    const profile = Schema.decodeUnknownSync(Profile)(json);
    assert.equal(profile.bio._tag, bio === null ? "None" : "Some");
    assert.deepEqual(Schema.encodeSync(Profile)(profile), json);
  }
  const { decodeArticle, decodeArticles, decodeComment } = await server.ssrLoadModule("/src/types.fun");
  const summary = {
    slug: "sample", title: "Sample", description: "desc", tagList: [],
    createdAt: "today", updatedAt: "today", favorited: false, favoritesCount: 0,
    author: { username: "sam", bio: null, image: null, following: false }
  };
  assert.equal(decodeArticles(JSON.stringify({ articles: [summary], articlesCount: 1 }))._tag, "Some");
  const detail = (article) => decodeArticle(JSON.stringify({ article }));
  assert.equal(detail(summary)._tag, "None");
  assert.equal(detail({ ...summary, body: "text" })._tag, "Some");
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
  const respond = (id, body) => updateApp(step, feedResult(id, { ok: true, status: 200, body }, ["js"]));
  const empty = JSON.stringify({ articles: [], articlesCount: 0 });

  assert.equal(respond(2, "{").pageState._tag, "LoadError");
  assert.equal(respond(2, "{}").pageState._tag, "LoadError");
  const ready = respond(2, empty);
  assert.equal(ready.pageState._tag, "Ready");
  assert.deepEqual(ready.articles, []);
  assert.deepEqual(ready.tags, ["js"]);
  assert.equal(respond(2, '{"articles":[],"articlesCount":12}').articlesCount, 12);
  assert.equal(respond(1, empty), model);
  assert.equal(respond(1, "{}"), model);
});
