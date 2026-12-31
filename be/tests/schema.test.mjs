import test from 'node:test';
import assert from 'node:assert/strict';
import { Schema } from 'effect';
import { LoginUserFields, RegisterUserFields, UpdateUserFields } from '../../js-dist/common/contract.js';
import { ArticleOwnership } from '../../js-dist/be/src/domain.js';

const decodeLoginUserFields = Schema.decodeUnknownSync(LoginUserFields);
const decodeRegisterUserFields = Schema.decodeUnknownSync(RegisterUserFields);
const decodeUpdateUserFields = Schema.decodeUnknownSync(UpdateUserFields);
const decodeArticleOwnership = Schema.decodeUnknownSync(ArticleOwnership);

test('account inputs only decode fields accepted by each endpoint', () => {
  const credentials = { email: 'ada@example.org', password: 'secret' };
  const registration = { ...credentials, username: 'ada' };
  const update = { ...registration, bio: null };
  assert.deepEqual(decodeLoginUserFields(update), credentials);
  assert.deepEqual(decodeRegisterUserFields(update), registration);
  assert.deepEqual(decodeUpdateUserFields(update), update);
  assert.deepEqual(decodeUpdateUserFields({}), {});
});

test('article ownership keeps positive ID checks and excludes article content', () => {
  const owner = { id: 1, authorId: 2 };
  assert.deepEqual(decodeArticleOwnership({ ...owner, body: 'content' }), owner);
  assert.throws(() => decodeArticleOwnership({ ...owner, id: 0 }));
  assert.throws(() => decodeArticleOwnership({ ...owner, authorId: -1 }));
});
