// Helper run by tests/api.test.mjs against a freshly spawned server.
export async function runApiSpec(B) {
let failures = 0;
const failuresList = [];
const check = (cond, msg, extra) => { if (!cond) { failures++; failuresList.push(msg + (extra === undefined ? '' : ' ' + JSON.stringify(extra))); } };
const api = async (path, opts = {}) => {
  const res = await fetch(B + path, opts);
  const text = await res.text();
  let json = null; try { json = text ? JSON.parse(text) : null; } catch {}
  return { status: res.status, json, text };
};
const uid = Date.now();
const reg = async (u, e, p = 'password123') => api('/api/users', { method: 'POST', headers: {'content-type':'application/json'}, body: JSON.stringify({ user: { username: u, email: e, password: p } }) });

// auth
let r = await reg(`u_${uid}`, `u_${uid}@test.com`);
check(r.status === 201 && r.json.user.bio === null && r.json.user.image === null && Object.keys(r.json.user).length === 5, 'register', r);
const token = r.json.user.token;
r = await api('/api/users/login', { method: 'POST', headers: {'content-type':'application/json'}, body: JSON.stringify({ user: { email: `u_${uid}@test.com`, password: 'password123' } }) });
check(r.status === 200 && r.json.user.username === `u_${uid}`, 'login', r);
const H = { authorization: `Token ${token}`, 'content-type': 'application/json' };
r = await api('/api/user', { headers: H });
check(r.status === 200 && r.json.user.bio === null, 'get user');
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { bio: 'Updated bio' } }) });
check(r.status === 200 && r.json.user.bio === 'Updated bio', 'update bio', r);
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { image: '  icon  ' } }) });
check(r.status === 200 && r.json.user.bio === 'Updated bio' && r.json.user.image === 'icon', 'omission preserves bio and trims image', r);
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { username: null, bio: 'wrong' } }) });
check(r.status === 422, 'null username rejected', r);
r = await api('/api/user', { headers: H });
check(r.json.user.bio === 'Updated bio', 'invalid edit leaves bio intact', r);
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { bio: '' } }) });
check(r.status === 200 && r.json.user.bio === null, 'empty bio null', r);
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { bio: null } }) });
check(r.status === 200 && r.json.user.bio === null, 'null bio', r);
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { image: 'https://x/y.jpg' } }) });
check(r.status === 200 && r.json.user.image === 'https://x/y.jpg', 'update image', r);
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { image: '' } }) });
check(r.json.user.image === null, 'empty image null');
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { email: '' } }) });
check(r.status === 422, 'empty email 422');
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { email: null } }) });
check(r.status === 422, 'null email 422');
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { password: 'short7c' } }) });
check(r.status === 422, 'short password 422');
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { password: 'bonjour1' } }) });
check(r.status === 200, '8 char password ok', r);
r = await api('/api/user', { method: 'PUT', headers: H, body: JSON.stringify({ user: { username: `u_${uid}_upd`, email: `u_${uid}_upd@test.com`, bio: 'Updated bio' } }) });
check(r.status === 200 && r.json.user.username === `u_${uid}_upd` && r.json.user.email === `u_${uid}_upd@test.com`, 'update username email', r);
const tokenUpd = r.json.user.token;

// auth errors
for (const [body, field, msg] of [
  [{ username: '', email: `e_${uid}@test.com`, password: 'password123' }, 'username', "can't be blank"],
  [{ username: `e_${uid}`, email: '', password: 'password123' }, 'email', "can't be blank"],
  [{ username: `ep_${uid}`, email: `ep_${uid}@test.com`, password: '' }, 'password', "can't be blank"],
  [{ username: `em_${uid}`, email: `em_${uid}_bad`, password: 'password123' }, 'email', 'is invalid'],
]) {
  r = await api('/api/users', { method: 'POST', headers: {'content-type':'application/json'}, body: JSON.stringify({ user: body }) });
  check(r.status === 422 && r.json.errors[field][0] === msg, 'register validation ' + field, r);
}
r = await api('/api/users', { method: 'POST', headers: {'content-type':'application/json'}, body: JSON.stringify({ user: { username: `u_${uid}_upd`, email: `other_${uid}@test.com`, password: 'password123' } }) });
check(r.status === 409 && r.json.errors.username[0] === 'has already been taken', 'dup username 409', r);
r = await api('/api/users', { method: 'POST', headers: {'content-type':'application/json'}, body: JSON.stringify({ user: { username: `other_${uid}`, email: `u_${uid}_upd@test.com`, password: 'password123' } }) });
check(r.status === 409 && r.json.errors.email[0] === 'has already been taken', 'dup email 409', r);
r = await api('/api/users/login', { method: 'POST', headers: {'content-type':'application/json'}, body: JSON.stringify({ user: { email: `u_${uid}_upd@test.com`, password: 'wrongpassword' } }) });
check(r.status === 401 && r.json.errors.credentials[0] === 'invalid', 'wrong password 401', r);
r = await api('/api/user');
check(r.status === 401 && r.json.errors.token[0] === 'is missing', 'no auth 401');
r = await api('/api/articles/feed');
check(r.status === 401 && r.json.errors.token[0] === 'is missing', 'feed no auth 401');

// second user for authz
let r2 = await reg(`v_${uid}`, `v_${uid}@test.com`);
const token2 = r2.json.user.token;
const H2 = { authorization: `Token ${token2}`, 'content-type': 'application/json' };

// articles
r = await api('/api/articles', { method: 'POST', headers: H, body: JSON.stringify({ article: { title: `Test Article ${uid}`, description: 'Test description', body: 'Test body content', tagList: [`d_${uid}`, `t_${uid}`] } }) });
check(r.status === 201 && r.json.article.slug && r.json.article.tagList[0] === `d_${uid}` && r.json.article.tagList[1] === `t_${uid}` && Object.keys(r.json.article).length === 10 && Object.keys(r.json.article.author).length === 4, 'create article', r);
const slug = r.json.article.slug;
const createdAt = r.json.article.createdAt; const updatedAt = r.json.article.updatedAt;
r = await api('/api/articles');
check(r.status === 200 && r.json.articlesCount >= 1 && Object.keys(r.json).length === 2 && Object.keys(r.json.articles[0]).length === 9 && !('body' in r.json.articles[0]), 'list articles shape', r);
r = await api(`/api/articles?author=u_${uid}_upd`);
check(r.status === 200 && r.json.articles.length === 1 && r.json.articles[0].author.username === `u_${uid}_upd`, 'list by author', r);
r = await api(`/api/articles?tag=d_${uid}`);
check(r.status === 200 && r.json.articles.length === 1, 'list by tag', r);
check(r.json.articles[0].tagList.join(',') === `d_${uid},t_${uid}`, 'tag filter preserves complete tag list', r);
r = await api(`/api/tags`);
check(r.status === 200 && r.json.tags.includes(`d_${uid}`) && r.json.tags.includes(`t_${uid}`), 'tags', r);
r = await api(`/api/articles/${slug}`);
check(r.status === 200 && r.json.article.body === 'Test body content' && r.json.article.updatedAt === updatedAt, 'get article', r);
r = await api(`/api/articles/${slug}`, { method: 'PUT', headers: H, body: JSON.stringify({ article: { body: 'Updated body content' } }) });
check(r.status === 200 && r.json.article.body === 'Updated body content' && r.json.article.createdAt === createdAt && r.json.article.updatedAt !== updatedAt && r.json.article.tagList.length === 2, 'update article body', r);
const updatedAt2 = r.json.article.updatedAt;
r = await api(`/api/articles/${slug}`, { method: 'PUT', headers: H, body: JSON.stringify({ article: { body: 'Body without touching tags' } }) });
check(r.status === 200 && r.json.article.tagList.length === 2, 'update preserves tags', r);
r = await api(`/api/articles/${slug}`, { method: 'PUT', headers: H, body: JSON.stringify({ article: { tagList: [] } }) });
check(r.status === 200 && r.json.article.tagList.length === 0, 'update clears tags', r);
r = await api(`/api/articles/${slug}`, { method: 'PUT', headers: H, body: JSON.stringify({ article: { tagList: null } }) });
check(r.status === 422, 'tagList null 422', r);
r = await api(`/api/articles/${slug}`, { method: 'PUT', headers: H2, body: JSON.stringify({ article: { body: 'hijacked' } }) });
check(r.status === 403 && r.json.errors.article[0] === 'forbidden', 'update forbidden', r);
r = await api(`/api/articles/${slug}`, { method: 'DELETE', headers: H2 });
check(r.status === 403 && r.json.errors.article[0] === 'forbidden', 'delete forbidden', r);

const rejectedTags = ['rollback-test', 'reject-transaction-test'];
r = await api('/api/articles', { method: 'POST', headers: H, body: JSON.stringify({ article: { title: 'Rollback', description: 'test', body: 'test', tagList: rejectedTags } }) });
check(r.status === 500, 'failed tag insertion rejects creation', r);
r = await api('/api/articles/rollback');
check(r.status === 404, 'failed creation rolls back article', r);
const specialTags = ['z,last', 'a"first', 'two words'];
r = await api(`/api/articles/${slug}`, { method: 'PUT', headers: H, body: JSON.stringify({ article: { tagList: specialTags } }) });
check(r.status === 200 && JSON.stringify(r.json.article.tagList) === JSON.stringify(specialTags), 'ordered tags with punctuation', r);
r = await api(`/api/articles/${slug}`, { method: 'PUT', headers: H, body: JSON.stringify({ article: { body: 'wrong', tagList: rejectedTags } }) });
check(r.status === 500, 'failed tag insertion rejects update', r);
r = await api(`/api/articles/${slug}`);
check(r.json.article.body === 'Body without touching tags' && JSON.stringify(r.json.article.tagList) === JSON.stringify(specialTags), 'failed update rolls back content and tags', r);

// duplicate titles unique slug
const rA = await api('/api/articles', { method: 'POST', headers: H, body: JSON.stringify({ article: { title: `Dup Title ${uid}`, description: 'first', body: 'first' } }) });
const rB = await api('/api/articles', { method: 'POST', headers: H, body: JSON.stringify({ article: { title: `Dup Title ${uid}`, description: 'second', body: 'second' } }) });
check(rA.status === 201 && rB.status === 201 && rA.json.article.slug !== rB.json.article.slug, 'dup title unique slug', [rA.json, rB.json]);

// favorites
for (const method of ['POST', 'DELETE']) {
  r = await api(`/api/articles/unknown-slug-${uid}/favorite`, { method, headers: H });
  check(r.status === 404 && r.json?.errors?.article?.[0] === 'not found', `${method} favorite unknown article`, r);
}
r = await api(`/api/articles/${slug}/favorite`, { method: 'POST', headers: H });
check(r.status === 200 && r.json.article.favorited === true && r.json.article.favoritesCount === 1, 'favorite', r);
r = await api(`/api/articles?favorited=u_${uid}_upd`);
check(r.status === 200 && r.json.articles.length === 1 && r.json.articles[0].favoritesCount >= 1, 'filter favorited', r);
r = await api(`/api/articles/${slug}/favorite`, { method: 'DELETE', headers: H });
check(r.status === 200 && r.json.article.favorited === false && r.json.article.favoritesCount === 0, 'unfavorite', r);

// comments
r = await api(`/api/articles/${slug}/comments`, { method: 'POST', headers: H, body: JSON.stringify({ comment: { body: 'Test comment body' } }) });
check(r.status === 201 && Object.keys(r.json.comment).length === 5 && Object.keys(r.json.comment.author).length === 4 && r.json.comment.author.username === `u_${uid}_upd`, 'create comment', r);
const commentId = r.json.comment.id;
const page = await api(`/article/${slug}`);
check(page.status === 200 && page.text.includes('Test comment body'), 'SSR article with comments', page.status);
for (const invalidId of ['0', '-1', '1.5', 'not-a-number']) {
  r = await api(`/api/articles/${slug}/comments/${invalidId}`, { method: 'DELETE', headers: H });
  check(r.status === 404 && r.json?.errors?.comment?.[0] === 'not found', `reject comment ID ${invalidId}`, r);
}
r = await api(`/api/articles/${slug}/comments`, { method: 'POST', headers: H, body: JSON.stringify({ comment: { body: '   ' } }) });
check(r.status === 422 && r.json.errors.body[0] === "can't be blank", 'whitespace comment 422', r);
r = await api(`/api/articles/${slug}/comments`, { method: 'POST', headers: H2, body: JSON.stringify({ comment: { body: 'A comment' } }) });
const commentId2 = r.json.comment.id;
r = await api(`/api/articles/${slug}/comments/${commentId2}`, { method: 'DELETE', headers: H });
check(r.status === 403 && r.json.errors.comment[0] === 'forbidden', 'delete other comment 403', r);
r = await api(`/api/articles/${slug}/comments`, { method: 'POST', headers: H, body: JSON.stringify({ comment: { body: '' } }) });
check(r.status === 422 && r.json.errors.body[0] === "can't be blank", 'empty comment 422', r);
r = await api(`/api/articles/unknown-slug-${uid}/comments`, { method: 'POST', headers: H, body: JSON.stringify({ comment: { body: 'orphan' } }) });
check(r.status === 404 && r.json.errors.article[0] === 'not found', 'comment unknown article', r);
r = await api(`/api/articles/${slug}/comments/99999`, { method: 'DELETE', headers: H });
check(r.status === 404 && r.json.errors.comment[0] === 'not found', 'delete unknown comment', r);
r = await api(`/api/articles/${slug}/comments`);
check(r.status === 200 && r.json.comments.length === 2, 'list comments', r);
r = await api(`/api/articles/${slug}/comments/${commentId}`, { method: 'DELETE', headers: H });
check(r.status === 204, 'delete own comment', r);
r = await api(`/api/articles/${slug}/comments`);
check(r.status === 200 && r.json.comments.length === 1, 'selective comment delete', r);

// profiles and feed
r = await api(`/api/profiles/v_${uid}`);
check(r.status === 200 && r.json.profile.following === false && Object.keys(r.json.profile).length === 4, 'get profile', r);
r = await api(`/api/profiles/unknown-${uid}`);
check(r.status === 404 && r.json.errors.profile[0] === 'not found', 'unknown profile 404', r);
r = await api(`/api/profiles/v_${uid}/follow`, { method: 'POST' });
check(r.status === 401 && r.json.errors.token[0] === 'is missing', 'follow no auth', r);
r = await api(`/api/profiles/unknown-${uid}/follow`, { method: 'POST', headers: H });
check(r.status === 404 && r.json.errors.profile[0] === 'not found', 'follow unknown 404', r);
r = await api(`/api/profiles/v_${uid}/follow`, { method: 'POST', headers: H });
check(r.status === 200 && r.json.profile.following === true, 'follow profile', r);
r = await api('/api/articles/feed', { headers: H });
check(r.status === 200 && r.json.articlesCount === 0 && r.json.articles.length === 0, 'empty feed', r);
const rFeed = await api('/api/articles', { method: 'POST', headers: H2, body: JSON.stringify({ article: { title: `Feed Article ${uid}`, description: 'Feed test', body: 'Feed body', tagList: specialTags } }) });
r = await api('/api/articles/feed', { headers: H });
check(r.status === 200 && r.json.articlesCount === 1 && r.json.articles[0].author.username === `v_${uid}` && r.json.articles[0].author.following === true, 'feed shows followed', r);
check(JSON.stringify(r.json.articles[0].tagList) === JSON.stringify(specialTags), 'feed retains ordered tags', r);
r = await api('/api/articles/feed?limit=1', { headers: H });
check(r.status === 200 && r.json.articles.length === 1, 'feed limit');
r = await api(`/api/profiles/v_${uid}/follow`, { method: 'DELETE', headers: H });
check(r.status === 200 && r.json.profile.following === false, 'unfollow', r);

// pagination and cleanup
r = await api(`/api/articles?author=u_${uid}_upd&limit=1.5&offset=0.5`);
check(r.status === 200 && r.json.articles.length === 3, 'fractional pagination uses integer defaults', r);
check(r.json.articles.every(a => JSON.stringify(a.tagList) === JSON.stringify(a.slug === slug ? specialTags : [])), 'page keeps each article and its tags together', r);
r = await api(`/api/articles?author=u_${uid}_upd&limit=1`);
check(r.status === 200 && r.json.articles.length === 1 && r.json.articlesCount === 3, 'pagination limit', r);
r = await api(`/api/articles?author=u_${uid}_upd&limit=1&offset=1`);
check(r.status === 200 && r.json.articles.length === 1 && r.json.articles[0].slug !== undefined, 'pagination offset', r);
for (const s of [slug, rA.json.article.slug, rB.json.article.slug]) {
  r = await api('/api/articles/' + s, { method: 'DELETE', headers: H });
  check(r.status === 204, 'delete article ' + s, r);
}
r = await api('/api/articles/' + slug);
check(r.status === 404 && r.json.errors.article[0] === 'not found', 'deleted article 404', r);
r = await api('/article/' + slug);
check(r.status === 404, 'SSR missing article', r.status);
  return failuresList;
}
