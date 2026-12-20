// Emulator tests for the Phase 6 rules: admin flag, admin moderation of
// requests, and reports.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  GeoPoint,
  Timestamp,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
  setLogLevel,
} from 'firebase/firestore';

setLogLevel('silent');

let env;

const db = (uid) =>
  uid
    ? env.authenticatedContext(uid).firestore()
    : env.unauthenticatedContext().firestore();

const hoursFromNow = (h) => Timestamp.fromMillis(Date.now() + h * 3600 * 1000);

const profile = (overrides = {}) => ({
  displayName: 'Ayesha',
  role: 'both',
  bloodGroup: 'B+',
  available: true,
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...overrides,
});

// The user's own document as set directly in the Firebase console.
const seedUser = (uid, extra = {}) =>
  env.withSecurityRulesDisabled((ctx) =>
    setDoc(doc(ctx.firestore(), `users/${uid}`), {
      displayName: uid,
      role: 'both',
      bloodGroup: 'B+',
      available: true,
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
      ...extra,
    }),
  );

const seedRequest = (id, owner, extra = {}) =>
  env.withSecurityRulesDisabled(async (ctx) => {
    const fs = ctx.firestore();
    await setDoc(doc(fs, `requests/${id}`), {
      requesterUid: owner,
      bloodGroup: 'O-',
      units: 2,
      hospitalId: 'rawalpindi-holy-family-hospital',
      hospitalName: 'Holy Family Hospital',
      urgency: 'critical',
      status: 'open',
      verified: false,
      expiresAt: hoursFromNow(6),
      geo: { geohash: 'tmzu3b2x5', geopoint: new GeoPoint(33.64072, 73.05698) },
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
      ...extra,
    });
    await setDoc(doc(fs, `requestLocks/${owner}`), {
      requestId: id,
      createdAt: Timestamp.now(),
    });
  });

const report = (overrides = {}) => ({
  requestId: 'r1',
  reporterUid: 'carol',
  reason: 'fake',
  status: 'open',
  createdAt: serverTimestamp(),
  ...overrides,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-bloodlink',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await seedUser('admin', { admin: true });
  await seedUser('bob');
  await seedUser('carol');
  await seedRequest('r1', 'bob');
});
after(() => env.cleanup());

describe('admin flag', () => {
  test('nobody can create a profile that is already admin', async () => {
    await assertFails(setDoc(doc(db('dave'), 'users/dave'), profile({ admin: true })));
    await assertSucceeds(setDoc(doc(db('dave'), 'users/dave'), profile()));
  });

  test('a user cannot make themselves admin', async () => {
    await assertFails(
      updateDoc(doc(db('bob'), 'users/bob'), { admin: true, updatedAt: serverTimestamp() }),
    );
  });

  test('an admin can still save their profile, and stays admin', async () => {
    await assertSucceeds(
      setDoc(
        doc(db('admin'), 'users/admin'),
        { displayName: 'Admin Ali', role: 'donor', available: false, updatedAt: serverTimestamp() },
        { merge: true },
      ),
    );
    await assertFails(
      updateDoc(doc(db('admin'), 'users/admin'), { admin: false, updatedAt: serverTimestamp() }),
    );
  });
});

describe('admin moderation of requests', () => {
  const move = (uid, data) =>
    updateDoc(doc(db(uid), 'requests/r1'), { ...data, updatedAt: serverTimestamp() });

  test('an admin can verify, flag, unflag and unverify', async () => {
    await assertSucceeds(move('admin', { verified: true }));
    await assertSucceeds(move('admin', { flagged: true }));
    await assertSucceeds(move('admin', { flagged: false, verified: false }));
  });

  test('an admin can mark a request fulfilled or cancelled', async () => {
    await assertSucceeds(move('admin', { status: 'fulfilled' }));
    await seedRequest('r2', 'carol');
    await assertSucceeds(
      updateDoc(doc(db('admin'), 'requests/r2'), { status: 'cancelled', updatedAt: serverTimestamp() }),
    );
  });

  test('an admin cannot reopen, expire early, or edit details', async () => {
    await assertFails(move('admin', { status: 'expired' }));
    await assertFails(move('admin', { units: 5 }));
    await assertFails(move('admin', { bloodGroup: 'A+' }));
    await assertFails(move('admin', { verified: 'yes' }));
    await seedRequest('r3', 'carol', { status: 'fulfilled' });
    await assertFails(
      updateDoc(doc(db('admin'), 'requests/r3'), { status: 'open', updatedAt: serverTimestamp() }),
    );
  });

  test('non-admins cannot verify or flag, even their own request', async () => {
    await assertFails(move('bob', { verified: true }));
    await assertFails(move('carol', { flagged: true }));
  });

  test('after an admin closes it, the owner can free their lock and post again', async () => {
    await assertSucceeds(move('admin', { status: 'fulfilled' }));
    await assertSucceeds(deleteDoc(doc(db('bob'), 'requestLocks/bob')));
  });

  test('the owner can still close a request that an admin verified', async () => {
    await assertSucceeds(move('admin', { verified: true, flagged: false }));
    const fs = db('bob');
    await assertSucceeds(
      writeBatch(fs)
        .update(doc(fs, 'requests/r1'), { status: 'cancelled', updatedAt: serverTimestamp() })
        .delete(doc(fs, 'requestLocks/bob'))
        .commit(),
    );
  });

  test('a new request cannot arrive pre-flagged', async () => {
    await env.clearFirestore();
    await seedUser('bob');
    const fs = db('bob');
    await assertFails(
      writeBatch(fs)
        .set(doc(fs, 'requests/x'), {
          requesterUid: 'bob', bloodGroup: 'O-', units: 1,
          hospitalId: 'h', hospitalName: 'H', urgency: 'normal',
          status: 'open', verified: false, flagged: false,
          expiresAt: hoursFromNow(6),
          geo: { geohash: 'tmzu3b2x5', geopoint: new GeoPoint(33.6, 73.0) },
          createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
        })
        .set(doc(fs, 'requestLocks/bob'), { requestId: 'x', createdAt: serverTimestamp() })
        .commit(),
    );
  });
});

describe('reports', () => {
  const ref = (uid, id = `r1_${uid}`) => doc(db(uid), `reports/${id}`);

  test('a user can report a request once', async () => {
    await assertSucceeds(setDoc(ref('carol'), report()));
    await assertFails(setDoc(ref('carol'), report({ reason: 'other' })));
  });

  test('reports must be honest about who and what', async () => {
    await assertFails(setDoc(ref('carol'), report({ reporterUid: 'bob' })));
    await assertFails(setDoc(ref('carol', 'r1_bob'), report()));
    await assertFails(setDoc(ref('carol', 'r2_carol'), report({ requestId: 'r2' })));
    await assertFails(setDoc(ref('carol'), report({ reason: 'call me 03001234567' })));
    await assertFails(setDoc(ref('carol'), report({ status: 'resolved' })));
    await assertFails(setDoc(ref('carol'), report({ note: 'extra' })));
  });

  test('users without a profile cannot report', async () => {
    await assertFails(setDoc(ref('dave', 'r1_dave'), report({ reporterUid: 'dave' })));
  });

  test('only an admin reads and resolves reports', async () => {
    await assertSucceeds(setDoc(ref('carol'), report()));
    await assertFails(getDoc(ref('carol')));
    await assertFails(getDocs(collection(db('bob'), 'reports')));
    await assertSucceeds(getDocs(collection(db('admin'), 'reports')));
    await assertFails(updateDoc(ref('carol'), { status: 'resolved' }));
    await assertSucceeds(updateDoc(doc(db('admin'), 'reports/r1_carol'), { status: 'resolved' }));
    await assertFails(updateDoc(doc(db('admin'), 'reports/r1_carol'), { reason: 'other' }));
    await assertFails(deleteDoc(doc(db('admin'), 'reports/r1_carol')));
  });
});
