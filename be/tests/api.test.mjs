// Runs the RealWorld API conformance checks against the built server and a fresh SQLite DB.
import test from 'node:test';
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { runApiSpec } from './api-spec.mjs';

const PORT = 3199;
const B = `http://127.0.0.1:${PORT}`;

const waitForServer = async () => {
  for (let i = 0; i < 300; i++) {
    try {
      const res = await fetch(`${B}/health`);
      if (res.ok) return;
    } catch {}
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  throw new Error('server did not start');
};

test('RealWorld API conformance', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'conduit-test-'));
  const server = spawn(process.execPath, ['js-dist/be/src/main.js'], {
    env: { ...process.env, PORT: String(PORT), DATABASE_PATH: join(dir, 'conduit.sqlite'), HOST: '127.0.0.1' },
    stdio: 'ignore',
  });
  try {
    await waitForServer();
    // A real SQLite failure after an article write must roll back both tables.
    const db = new DatabaseSync(join(dir, 'conduit.sqlite'));
    try {
      db.exec(`CREATE TRIGGER reject_test_tag BEFORE INSERT ON tags
        WHEN NEW.name = 'reject-transaction-test'
        BEGIN SELECT RAISE(ABORT, 'test tag rejected'); END;`);
    } finally {
      db.close();
    }
    const failures = await runApiSpec(B);
    assert.deepEqual(failures, [], `API check failures:\n${failures.join('\n')}`);
  } finally {
    server.kill('SIGTERM');
    await new Promise((resolve) => {
      if (server.exitCode !== null) return resolve();
      server.once('exit', resolve);
      setTimeout(resolve, 1000);
    });
    rmSync(dir, { recursive: true, force: true });
  }
});
