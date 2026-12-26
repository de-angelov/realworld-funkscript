import test from 'node:test';
import assert from 'node:assert/strict';
import { LoginUserFieldsFromUnknown, RegisterUserFieldsFromUnknown, UpdateUserFieldsFromUnknown } from '../../js-dist/common/contract.js';
import { ArticleOwnershipFromUnknown } from '../../js-dist/be/src/domain.js';

test('account inputs only decode fields accepted by each endpoint', () => {
  const credentials = { email: 'ada@example.org', password: 'secret' };
  const registration = { ...credentials, username: 'ada' };
  const update = { ...registration, bio: null };
  assert.deepEqual(LoginUserFieldsFromUnknown(update), credentials);
  assert.deepEqual(RegisterUserFieldsFromUnknown(update), registration);
  assert.deepEqual(UpdateUserFieldsFromUnknown(update), update);
  assert.deepEqual(UpdateUserFieldsFromUnknown({}), {});
});

test('article ownership keeps positive ID checks and excludes article content', () => {
  const owner = { id: 1, authorId: 2 };
  assert.deepEqual(ArticleOwnershipFromUnknown({ ...owner, body: 'content' }), owner);
  assert.throws(() => ArticleOwnershipFromUnknown({ ...owner, id: 0 }));
  assert.throws(() => ArticleOwnershipFromUnknown({ ...owner, authorId: -1 }));
});
