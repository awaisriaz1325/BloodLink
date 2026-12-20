// Emulator tests for the Phase 2 rules: requests/{id} and requestLocks/{uid}.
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
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
  setLogLevel,
} from 'firebase/firestore';

// Refused writes are expected here; keep the output readable.
setLogLevel('silent');

let env;

const db = (uid) =>
  uid
    ? env.authenticatedContext(uid).firestore()
    : env.unauthenticatedContext().firestore();

const hoursFromNow = (h) => Timestamp.fromMillis(Date.now() + h * 3600 * 1000);

const newRequest = (uid, overrides = {}) => ({
  requesterUid: uid,
  bloodGroup: 'O-',
  units: 2,
  hospitalId: 'rawalpindi-holy-family-hospital',
  hospitalName: 'Holy Family Hospital',
  urgency: 'critical',
  status: 'open',
  verified: false,
  expiresAt: hoursFromNow(6),
  geo: { geohash: 'tmzu3b2x5', geopoint: new GeoPoint(33.64072, 73.05698) },
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...overrides,
});

// An override of `undefined` removes the field.
const withoutUndefined = (data) =>
  Object.fromEntries(Object.entries(data).filter(([, v]) => v !== undefined));

// Seeds a profile so `uid` counts as having finished setup.
const seedProfile = (uid) =>
  env.withSecurityRulesDisabled((ctx) =>
    setDoc(doc(ctx.firestore(), `users/${uid}`), {
      displayName: uid,
      role: 'both',
      bloodGroup: 'B+',
      available: true,
    }),
  );

// Exactly the app's create(): request plus lock in one batch.
const postRequest = (uid, id = 'r1', overrides = {}) => {
  const firestore = db(uid);
  return writeBatch(firestore)
    .set(doc(firestore, `requests/${id}`), withoutUndefined(newRequest(uid, overrides)))
    .set(doc(firestore, `requestLocks/${uid}`), {
      requestId: id,
      createdAt: serverTimestamp(),
    })
    .commit();
};

// Exactly the app's close(): status change plus lock removal in one batch.
const closeRequest = (uid, id, status) => {
  const firestore = db(uid);
  return writeBatch(firestore)
    .update(doc(firestore, `requests/${id}`), {
      status,
      updatedAt: serverTimestamp(),
    })
    .delete(doc(firestore, `requestLocks/${uid}`))
    .commit();
};

// Seeds an open request whose deadline has already passed.
const seedLapsed = (uid, id) =>
  env.withSecurityRulesDisabled(async (ctx) => {
    const f = ctx.firestore();
    await setDoc(doc(f, `requests/${id}`), {
      ...newRequest(uid, { expiresAt: hoursFromNow(-1) }),
      createdAt: hoursFromNow(-7),
      updatedAt: hoursFromNow(-7),
    });
    await setDoc(doc(f, `requestLocks/${uid}`), {
      requestId: id,
      createdAt: hoursFromNow(-7),
    });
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
  await seedProfile('alice');
  await seedProfile('bob');
});
after(() => env.cleanup());

describe('requests: posting', () => {
  test("the app's batch posts a request and its lock", async () => {
    await assertSucceeds(postRequest('alice'));
    await assertSucceeds(getDoc(doc(db('alice'), 'requestLocks/alice')));
  });

  test('a second open request is refused', async () => {
    await postRequest('alice', 'r1');
    await assertFails(postRequest('alice', 'r2'));
  });

  test('a request without its lock is refused', async () => {
    await assertFails(
      setDoc(doc(db('alice'), 'requests/r1'), newRequest('alice')),
    );
  });

  test('a lock pointing at someone else is refused', async () => {
    await postRequest('bob', 'rb');
    await assertFails(
      setDoc(doc(db('alice'), 'requestLocks/alice'), {
        requestId: 'rb',
        createdAt: serverTimestamp(),
      }),
    );
  });

  test('nobody can post as someone else', async () => {
    const firestore = db('mallory');
    await seedProfile('mallory');
    await assertFails(
      writeBatch(firestore)
        .set(doc(firestore, 'requests/r1'), newRequest('alice'))
        .set(doc(firestore, 'requestLocks/alice'), {
          requestId: 'r1',
          createdAt: serverTimestamp(),
        })
        .commit(),
    );
  });

  test('users without a profile cannot post', async () => {
    await assertFails(postRequest('newbie'));
  });

  for (const [name, overrides] of [
    ['pre-verified', { verified: true }],
    ['not open', { status: 'fulfilled' }],
    ['zero units', { units: 0 }],
    ['eleven units', { units: 11 }],
    ['fractional units', { units: 1.5 }],
    ['unknown blood group', { bloodGroup: 'C+' }],
    ['unknown urgency', { urgency: 'whenever' }],
    ['empty hospital', { hospitalName: '' }],
    ['deadline in the past', { expiresAt: hoursFromNow(-1) }],
    ['deadline over 7 days', { expiresAt: hoursFromNow(24 * 8) }],
    ['a phone number field', { phone: '+923001234567' }],
    ['free-text notes', { notes: 'call me' }],
    ['client-chosen createdAt', { createdAt: hoursFromNow(-1) }],
    ['no hospital location', { geo: undefined }],
    ['location with an extra key', {
      geo: { geohash: 'tmzu3b2x5', geopoint: new GeoPoint(33.6, 73.0), who: 'me' },
    }],
    ['a numeric geohash', { geo: { geohash: 5, geopoint: new GeoPoint(33.6, 73.0) } }],
    ['a 13-character geohash', {
      geo: { geohash: 'tmzu3b2x5abcd', geopoint: new GeoPoint(33.6, 73.0) },
    }],
    ['a text geopoint', { geo: { geohash: 'tmzu3b2x5', geopoint: 'here' } }],
  ]) {
    test(`refuses a request with ${name}`, async () => {
      await assertFails(postRequest('alice', 'r1', overrides));
    });
  }
});

describe('requests: reading', () => {
  test('users with a profile can read the open feed', async () => {
    await postRequest('alice');
    await assertSucceeds(
      getDocs(query(collection(db('bob'), 'requests'), where('status', '==', 'open'))),
    );
    await assertSucceeds(getDoc(doc(db('bob'), 'requests/r1')));
  });

  test('signed-out users and users without a profile cannot read', async () => {
    await postRequest('alice');
    await assertFails(getDoc(doc(db(null), 'requests/r1')));
    await assertFails(getDoc(doc(db('newbie'), 'requests/r1')));
  });

  test("locks are private to their owner", async () => {
    await postRequest('alice');
    await assertFails(getDoc(doc(db('bob'), 'requestLocks/alice')));
  });
});

describe('requests: closing', () => {
  test('the owner can mark fulfilled, then post again', async () => {
    await postRequest('alice', 'r1');
    await assertSucceeds(closeRequest('alice', 'r1', 'fulfilled'));
    await assertSucceeds(postRequest('alice', 'r2'));
  });

  test('the owner can cancel', async () => {
    await postRequest('alice', 'r1');
    await assertSucceeds(closeRequest('alice', 'r1', 'cancelled'));
  });

  test('closing without freeing the lock is refused', async () => {
    await postRequest('alice', 'r1');
    await assertFails(
      updateDoc(doc(db('alice'), 'requests/r1'), {
        status: 'fulfilled',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('freeing the lock while the request is open is refused', async () => {
    await postRequest('alice', 'r1');
    await assertFails(deleteDoc(doc(db('alice'), 'requestLocks/alice')));
  });

  test('others cannot close or edit a request', async () => {
    await postRequest('alice', 'r1');
    await assertFails(closeRequest('bob', 'r1', 'cancelled'));
    await assertFails(
      updateDoc(doc(db('bob'), 'requests/r1'), { verified: true }),
    );
  });

  test('the owner cannot change anything but the status', async () => {
    await postRequest('alice', 'r1');
    const firestore = db('alice');
    await assertFails(
      writeBatch(firestore)
        .update(doc(firestore, 'requests/r1'), {
          status: 'cancelled',
          verified: true,
          updatedAt: serverTimestamp(),
        })
        .delete(doc(firestore, 'requestLocks/alice'))
        .commit(),
    );
  });

  test('the location cannot change when closing', async () => {
    await postRequest('alice', 'r1');
    const firestore = db('alice');
    await assertFails(
      writeBatch(firestore)
        .update(doc(firestore, 'requests/r1'), {
          status: 'cancelled',
          geo: { geohash: 'ttnfv2u', geopoint: new GeoPoint(24.86, 67.0) },
          updatedAt: serverTimestamp(),
        })
        .delete(doc(firestore, 'requestLocks/alice'))
        .commit(),
    );
  });

  test('a closed request cannot be reopened', async () => {
    await postRequest('alice', 'r1');
    await closeRequest('alice', 'r1', 'cancelled');
    await assertFails(
      updateDoc(doc(db('alice'), 'requests/r1'), {
        status: 'open',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('expired is only allowed after the deadline', async () => {
    await postRequest('alice', 'r1');
    await assertFails(closeRequest('alice', 'r1', 'expired'));

    await seedLapsed('bob', 'rb');
    await assertSucceeds(closeRequest('bob', 'rb', 'expired'));
    await assertSucceeds(postRequest('bob', 'rb2'));
  });

  test('requests cannot be deleted', async () => {
    await postRequest('alice', 'r1');
    await assertFails(deleteDoc(doc(db('alice'), 'requests/r1')));
  });

  test('a stale lock whose request is gone can be cleared', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), 'requestLocks/alice'), {
        requestId: 'missing',
        createdAt: hoursFromNow(-1),
      }),
    );
    await assertSucceeds(deleteDoc(doc(db('alice'), 'requestLocks/alice')));
    await assertSucceeds(postRequest('alice', 'r1'));
  });
});
