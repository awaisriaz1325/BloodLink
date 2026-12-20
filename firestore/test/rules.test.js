// Emulator tests for firestore.rules. Run with `npm test` in firestore/.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
  deleteDoc,
  setLogLevel,
} from 'firebase/firestore';

// Refused writes are expected here; keep the output readable.
setLogLevel('silent');

let env;

const donorProfile = (overrides = {}) => ({
  displayName: 'Ayesha',
  role: 'donor',
  bloodGroup: 'O-',
  available: true,
  lastDonationAt: Timestamp.fromDate(new Date('2026-06-01T00:00:00Z')),
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...overrides,
});

const db = (uid) =>
  uid ? env.authenticatedContext(uid).firestore() : env.unauthenticatedContext().firestore();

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

beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

describe('users/{uid}', () => {
  test('owner can create, read and update their profile', async () => {
    const ref = doc(db('alice'), 'users/alice');
    await assertSucceeds(setDoc(ref, donorProfile()));
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(
      updateDoc(ref, { available: false, updatedAt: serverTimestamp() }),
    );
  });

  test('requester-only profile without blood group is allowed', async () => {
    await assertSucceeds(
      setDoc(
        doc(db('bilal'), 'users/bilal'),
        donorProfile({
          role: 'requester',
          bloodGroup: null,
          available: false,
          lastDonationAt: null,
        }),
      ),
    );
  });

  test('signed-out users and other users cannot read or write', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), 'users/alice'), { displayName: 'Ayesha' }),
    );
    await assertFails(getDoc(doc(db(null), 'users/alice')));
    await assertFails(getDoc(doc(db('mallory'), 'users/alice')));
    await assertFails(setDoc(doc(db('mallory'), 'users/alice'), donorProfile()));
    await assertFails(setDoc(doc(db(null), 'users/alice'), donorProfile()));
  });

  test('nobody can make themselves admin or staff', async () => {
    const ref = doc(db('alice'), 'users/alice');
    await assertFails(setDoc(ref, donorProfile({ role: 'admin' })));
    await assertFails(setDoc(ref, donorProfile({ role: 'staff' })));
    await assertSucceeds(setDoc(ref, donorProfile()));
    await assertFails(
      updateDoc(ref, { role: 'admin', updatedAt: serverTimestamp() }),
    );
  });

  test('unknown fields are refused', async () => {
    await assertFails(
      setDoc(doc(db('alice'), 'users/alice'), donorProfile({ isAdmin: true })),
    );
    await assertFails(
      setDoc(doc(db('alice'), 'users/alice'), donorProfile({ phone: '+923001234567' })),
    );
  });

  test('donors must give a valid blood group', async () => {
    const ref = doc(db('alice'), 'users/alice');
    await assertFails(setDoc(ref, donorProfile({ bloodGroup: null })));
    await assertFails(setDoc(ref, donorProfile({ bloodGroup: 'C+' })));
  });

  test('last donation date cannot be in the future', async () => {
    const future = Timestamp.fromDate(new Date(Date.now() + 7 * 864e5));
    await assertFails(
      setDoc(doc(db('alice'), 'users/alice'), donorProfile({ lastDonationAt: future })),
    );
  });

  test('name must be 2 to 60 characters', async () => {
    const ref = doc(db('alice'), 'users/alice');
    await assertFails(setDoc(ref, donorProfile({ displayName: 'A' })));
    await assertFails(setDoc(ref, donorProfile({ displayName: 'x'.repeat(61) })));
  });

  test('createdAt is set by the server and never changes', async () => {
    const ref = doc(db('alice'), 'users/alice');
    await assertFails(
      setDoc(ref, donorProfile({ createdAt: Timestamp.fromDate(new Date('2020-01-01')) })),
    );
    await assertSucceeds(setDoc(ref, donorProfile()));
    await assertFails(
      updateDoc(ref, {
        createdAt: Timestamp.fromDate(new Date('2020-01-01')),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test("the app's save pattern passes: merge create, then merge update", async () => {
    // Mirrors FirestoreProfileRepository.saveProfile (batch, merge: true,
    // createdAt only on first save).
    const firestore = db('alice');
    const user = doc(firestore, 'users/alice');
    const contact = doc(firestore, 'users/alice/private/contact');
    const { writeBatch } = await import('firebase/firestore');

    const first = writeBatch(firestore);
    first.set(user, donorProfile(), { merge: true });
    first.set(contact, { phone: '+923001234567', email: 'a@b.com' });
    await assertSucceeds(first.commit());

    const { createdAt, ...withoutCreatedAt } = donorProfile({ role: 'both' });
    const second = writeBatch(firestore);
    second.set(user, withoutCreatedAt, { merge: true });
    second.set(contact, { phone: '+923001234567' });
    await assertSucceeds(second.commit());
  });

  test('profiles cannot be deleted from the app yet', async () => {
    const ref = doc(db('alice'), 'users/alice');
    await assertSucceeds(setDoc(ref, donorProfile()));
    await assertFails(deleteDoc(ref));
  });
});

describe('users/{uid}/private/contact', () => {
  const contact = { phone: '+923001234567', email: 'ayesha@example.com' };

  test('owner can write and read their contact details', async () => {
    const ref = doc(db('alice'), 'users/alice/private/contact');
    await assertSucceeds(setDoc(ref, contact));
    await assertSucceeds(getDoc(ref));
  });

  test('no one else can read a phone number', async () => {
    await assertSucceeds(setDoc(doc(db('alice'), 'users/alice/private/contact'), contact));
    await assertFails(getDoc(doc(db('mallory'), 'users/alice/private/contact')));
    await assertFails(getDoc(doc(db(null), 'users/alice/private/contact')));
  });

  test('phone must be a normalised Pakistani mobile number', async () => {
    const ref = doc(db('alice'), 'users/alice/private/contact');
    await assertFails(setDoc(ref, { phone: '03001234567' }));
    await assertFails(setDoc(ref, { phone: '+92300123456' }));
    await assertFails(setDoc(ref, { phone: '+925112345678' }));
    await assertSucceeds(setDoc(ref, { phone: '+923001234567' }));
  });

  test('only the contact document exists under private', async () => {
    await assertFails(
      setDoc(doc(db('alice'), 'users/alice/private/other'), contact),
    );
  });
});

describe('donation counts', () => {
  test('a normal profile save cannot change them', async () => {
    const ref = doc(db('alice'), 'users/alice');
    await assertSucceeds(setDoc(ref, donorProfile()));
    await assertFails(
      updateDoc(ref, { donationCount: 5, updatedAt: serverTimestamp() }),
    );
    await assertFails(
      updateDoc(ref, { criticalCount: 1, updatedAt: serverTimestamp() }),
    );
    await assertSucceeds(
      updateDoc(ref, { available: false, updatedAt: serverTimestamp() }),
    );
  });

  test('a new profile starts at zero', async () => {
    await assertFails(
      setDoc(doc(db('alice'), 'users/alice'), donorProfile({ donationCount: 3 })),
    );
  });
});

describe('everything else', () => {
  test('is denied by default', async () => {
    await assertFails(setDoc(doc(db('alice'), 'donations/d1'), { units: 2 }));
    await assertFails(getDoc(doc(db('alice'), 'donations/d1')));
    await assertFails(setDoc(doc(db('alice'), 'admins/alice'), { ok: true }));
  });
});
