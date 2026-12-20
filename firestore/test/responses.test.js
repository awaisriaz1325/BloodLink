// Emulator tests for Phase 4: requests/{rid}/responses/{donorUid}, the
// self-shared contacts under it, and the donation counter on users/{uid}.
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
  doc,
  getDoc,
  getDocs,
  increment,
  serverTimestamp,
  setDoc,
  setLogLevel,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

// Refused writes are expected here; keep the output readable.
setLogLevel('silent');

let env;

const DONOR_PHONE = '+923001234567';
const REQ_PHONE = '+923331112222';
const hoursFromNow = (h) => Timestamp.fromMillis(Date.now() + h * 3600 * 1000);
const daysAgo = (d) => Timestamp.fromMillis(Date.now() - d * 24 * 3600 * 1000);

const db = (uid) =>
  uid
    ? env.authenticatedContext(uid).firestore()
    : env.unauthenticatedContext().firestore();

const seed = (fn) => env.withSecurityRulesDisabled((ctx) => fn(ctx.firestore()));

const profile = (overrides = {}) => ({
  displayName: 'Sara Khan',
  role: 'donor',
  bloodGroup: 'O-',
  available: true,
  lastDonationAt: null,
  createdAt: daysAgo(100),
  updatedAt: daysAgo(100),
  ...overrides,
});

const request = (overrides = {}) => ({
  requesterUid: 'req',
  bloodGroup: 'A+',
  units: 2,
  hospitalId: 'islamabad-pims',
  hospitalName: 'PIMS',
  urgency: 'critical',
  status: 'open',
  verified: false,
  expiresAt: hoursFromNow(6),
  geo: { geohash: 'tmzu3b2x5', geopoint: new GeoPoint(33.70227, 73.05253) },
  createdAt: daysAgo(0),
  updatedAt: daysAgo(0),
  ...overrides,
});

const RESPONSE = 'requests/r1/responses/don';
const contactPath = (uid) => `${RESPONSE}/contacts/${uid}`;

// Exactly the app's offer(): response plus the donor's own card.
const offer = (uid = 'don', overrides = {}, card = {}) => {
  const f = db(uid);
  return writeBatch(f)
    .set(doc(f, `requests/r1/responses/${uid}`), {
      donorUid: uid,
      donorName: 'Sara',
      bloodGroup: 'O-',
      offerBand: 'from5to10',
      status: 'offered',
      liveBand: null,
      etaMinutes: null,
      cancelledBy: null,
      counted: false,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      ...overrides,
    })
    .set(doc(f, `requests/r1/responses/${uid}/contacts/${uid}`), {
      name: 'Sara',
      phone: DONOR_PHONE,
      ...card,
    })
    .commit();
};

// Exactly the app's confirm(): status plus the requester's own card.
const confirm = (uid = 'req', phone = REQ_PHONE) => {
  const f = db(uid);
  return writeBatch(f)
    .update(doc(f, RESPONSE), { status: 'confirmed', updatedAt: serverTimestamp() })
    .set(doc(f, `${RESPONSE}/contacts/${uid}`), { name: 'Ali', phone })
    .commit();
};

const move = (uid, fields) =>
  updateDoc(doc(db(uid), RESPONSE), { ...fields, updatedAt: serverTimestamp() });

// Exactly the app's countDonation().
const count = (uid = 'don', { donations = 1, critical = 1, rid = 'r1' } = {}) => {
  const f = db(uid);
  return writeBatch(f)
    .update(doc(f, RESPONSE), { counted: true, updatedAt: serverTimestamp() })
    .update(doc(f, `users/${uid}`), {
      donationCount: increment(donations),
      criticalCount: increment(critical),
      lastDonationAt: serverTimestamp(),
      lastCountedRequestId: rid,
      updatedAt: serverTimestamp(),
    })
    .commit();
};

const toDonated = async () => {
  await offer();
  await confirm();
  await move('don', { status: 'en_route' });
  await move('don', { status: 'arrived' });
  await move('req', { status: 'donated' });
};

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
  await seed(async (f) => {
    await setDoc(doc(f, 'users/don'), profile());
    await setDoc(doc(f, 'users/don/private/contact'), { phone: DONOR_PHONE });
    await setDoc(doc(f, 'users/req'), profile({ displayName: 'Ali Raza', role: 'requester', bloodGroup: null }));
    await setDoc(doc(f, 'users/req/private/contact'), { phone: REQ_PHONE });
    await setDoc(doc(f, 'users/eve'), profile({ displayName: 'Eve' }));
    await setDoc(doc(f, 'users/eve/private/contact'), { phone: '+923009999999' });
    await setDoc(doc(f, 'requests/r1'), request());
  });
});
after(() => env.cleanup());

describe('offering', () => {
  test("the app's offer batch passes", async () => {
    await assertSucceeds(offer());
    await assertSucceeds(getDoc(doc(db('don'), RESPONSE)));
  });

  test('not on your own request', async () => {
    await seed((f) => setDoc(doc(f, 'requests/r1'), request({ requesterUid: 'don' })));
    await assertFails(offer());
  });

  test('not on a closed or lapsed request', async () => {
    await seed((f) => setDoc(doc(f, 'requests/r1'), request({ status: 'fulfilled' })));
    await assertFails(offer());
    await seed((f) => setDoc(doc(f, 'requests/r1'), request({ expiresAt: hoursFromNow(-1) })));
    await assertFails(offer());
  });

  test('not while unavailable or within 84 days of a donation', async () => {
    await seed((f) => setDoc(doc(f, 'users/don'), profile({ available: false })));
    await assertFails(offer());
    await seed((f) => setDoc(doc(f, 'users/don'), profile({ lastDonationAt: daysAgo(30) })));
    await assertFails(offer());
    await seed((f) => setDoc(doc(f, 'users/don'), profile({ lastDonationAt: daysAgo(90) })));
    await assertSucceeds(offer());
  });

  test('not as a requester-only user', async () => {
    await seed((f) => setDoc(doc(f, 'users/don'), profile({ role: 'requester' })));
    await assertFails(offer());
  });

  test('the blood group must be yours and compatible', async () => {
    await assertFails(offer('don', { bloodGroup: 'A+' })); // not the profile's
    await seed(async (f) => {
      await setDoc(doc(f, 'users/don'), profile({ bloodGroup: 'AB+' }));
      await setDoc(doc(f, 'requests/r1'), request({ bloodGroup: 'O+' }));
    });
    await assertFails(offer('don', { bloodGroup: 'AB+' })); // AB+ can't give to O+
  });

  test('the contact must come with it, and be your real number', async () => {
    const f = db('don');
    await assertFails(
      setDoc(doc(f, RESPONSE), {
        donorUid: 'don', donorName: 'Sara', bloodGroup: 'O-', offerBand: 'from5to10',
        status: 'offered', liveBand: null, etaMinutes: null, cancelledBy: null,
        counted: false, createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(offer('don', {}, { phone: '+923000000000' }));
  });

  test('no extra fields, no head start', async () => {
    await assertFails(offer('don', { status: 'confirmed' }));
    await assertFails(offer('don', { counted: true }));
    await assertFails(offer('don', { lat: 33.6 }));
    await assertFails(offer('don', { offerBand: 'next door' }));
  });

  test('someone else cannot offer in your name', async () => {
    const f = db('eve');
    await assertFails(
      writeBatch(f)
        .set(doc(f, RESPONSE), {
          donorUid: 'don', donorName: 'Sara', bloodGroup: 'O-', offerBand: 'from5to10',
          status: 'offered', liveBand: null, etaMinutes: null, cancelledBy: null,
          counted: false, createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
        })
        .commit(),
    );
  });
});

describe('who can read', () => {
  test('the requester lists offers; others cannot', async () => {
    await offer();
    await assertSucceeds(getDocs(collection(db('req'), 'requests/r1/responses')));
    await assertFails(getDocs(collection(db('eve'), 'requests/r1/responses')));
    await assertFails(getDoc(doc(db('eve'), RESPONSE)));
  });

  test('numbers stay hidden until the requester confirms', async () => {
    await offer();
    await assertFails(getDoc(doc(db('req'), contactPath('don'))));
    await assertFails(getDoc(doc(db('don'), contactPath('don'))));
  });

  test('after confirm both see both; a third person sees neither', async () => {
    await offer();
    await assertSucceeds(confirm());
    for (const reader of ['don', 'req']) {
      for (const owner of ['don', 'req']) {
        await assertSucceeds(getDoc(doc(db(reader), contactPath(owner))));
      }
    }
    await assertFails(getDoc(doc(db('eve'), contactPath('don'))));
    await assertFails(getDoc(doc(db('eve'), contactPath('req'))));
  });

  test('a cancel hides the numbers again', async () => {
    await offer();
    await confirm();
    await assertSucceeds(move('don', { status: 'cancelled', cancelledBy: 'donor' }));
    await assertFails(getDoc(doc(db('req'), contactPath('don'))));
    await assertFails(getDoc(doc(db('don'), contactPath('req'))));
  });

  test('the requester must share their real number to confirm', async () => {
    await offer();
    await assertFails(confirm('req', '+923000000000'));
  });

  test('contacts cannot be edited later', async () => {
    await offer();
    await confirm();
    await assertFails(
      setDoc(doc(db('req'), contactPath('req')), { name: 'Ali', phone: '+923000000000' }),
    );
  });
});

describe('who moves what', () => {
  test('only the requester confirms', async () => {
    await offer();
    await assertFails(confirm('don', DONOR_PHONE));
    await assertFails(confirm('eve', '+923009999999'));
  });

  test('only the requester declines, and a decline is final', async () => {
    await offer();
    await assertFails(move('don', { status: 'declined' }));
    await assertSucceeds(move('req', { status: 'declined' }));
    await assertFails(move('don', { status: 'offered' }));
    await assertFails(move('req', { status: 'confirmed' }));
  });

  test('only the donor travels, and only after confirmation', async () => {
    await offer();
    await assertFails(move('don', { status: 'en_route' }));
    await confirm();
    await assertFails(move('req', { status: 'en_route' }));
    await assertSucceeds(move('don', { status: 'en_route' }));
    await assertFails(move('req', { status: 'arrived' }));
    await assertSucceeds(move('don', { status: 'arrived' }));
  });

  test('en-route updates carry only a band and an ETA', async () => {
    await offer();
    await confirm();
    await move('don', { status: 'en_route' });
    await assertSucceeds(move('don', { liveBand: 'from2to5', etaMinutes: 8 }));
    await assertFails(move('don', { liveBand: 'from2to5', etaMinutes: 8, bloodGroup: 'A+' }));
    await assertFails(move('don', { liveBand: 'nearby', etaMinutes: 8 }));
    await assertFails(move('don', { liveBand: 'under2', etaMinutes: 601 }));
    await assertFails(move('don', { liveBand: 'under2', etaMinutes: 3, lat: 33.6 }));
    await assertFails(move('req', { liveBand: 'under2', etaMinutes: 3 }));
  });

  test('identity fields never change', async () => {
    await offer();
    await confirm();
    await assertFails(move('don', { status: 'en_route', donorName: 'Someone' }));
    await assertFails(move('don', { status: 'en_route', offerBand: 'under2' }));
  });

  test('only the requester marks donated', async () => {
    await offer();
    await confirm();
    await move('don', { status: 'arrived' });
    await assertFails(move('don', { status: 'donated' }));
    await assertSucceeds(move('req', { status: 'donated' }));
  });

  test('either side cancels, naming itself', async () => {
    await offer();
    await assertFails(move('don', { status: 'cancelled', cancelledBy: 'requester' }));
    await assertSucceeds(move('don', { status: 'cancelled', cancelledBy: 'donor' }));

    await seed((f) => setDoc(doc(f, 'requests/r1/responses/eve'), {
      donorUid: 'eve', donorName: 'Eve', bloodGroup: 'O-', offerBand: 'under2',
      status: 'confirmed', liveBand: null, etaMinutes: null, cancelledBy: null,
      counted: false, createdAt: daysAgo(0), updatedAt: daysAgo(0),
    }));
    const eveResponse = doc(db('req'), 'requests/r1/responses/eve');
    await assertSucceeds(
      updateDoc(eveResponse, { status: 'cancelled', cancelledBy: 'requester', updatedAt: serverTimestamp() }),
    );
  });

  test('a third person can do nothing', async () => {
    await offer();
    await assertFails(move('eve', { status: 'cancelled', cancelledBy: 'donor' }));
    await assertFails(move('eve', { status: 'confirmed' }));
  });
});

describe('counting a donation', () => {
  test("the app's count batch works once", async () => {
    await toDonated();
    await assertSucceeds(count());
    const user = (await getDoc(doc(db('don'), 'users/don'))).data();
    if (user.donationCount !== 1 || user.criticalCount !== 1) {
      throw new Error(`unexpected counts ${JSON.stringify(user)}`);
    }
    await assertFails(count());
  });

  test('not before the requester confirms the donation', async () => {
    await offer();
    await confirm();
    await move('don', { status: 'arrived' });
    await assertFails(count());
  });

  test('exactly +1, and critical only for critical requests', async () => {
    await toDonated();
    await assertFails(count('don', { donations: 2 }));
    await assertFails(count('don', { critical: 0 })); // r1 is critical
  });

  test('a non-critical request adds no critical count', async () => {
    await seed((f) => setDoc(doc(f, 'requests/r1'), request({ urgency: 'high' })));
    await toDonated();
    await assertFails(count('don', { critical: 1 }));
    await assertSucceeds(count('don', { critical: 0 }));
  });

  test('must point at the counted request', async () => {
    await toDonated();
    await assertFails(count('don', { rid: 'other' }));
  });

  test('an already-counted donation cannot be counted again alone', async () => {
    await toDonated();
    await count();
    await seed(async (f) => {
      await setDoc(doc(f, 'requests/r2'), request());
      await setDoc(doc(f, 'requests/r2/responses/don'), {
        donorUid: 'don', donorName: 'Sara', bloodGroup: 'O-', offerBand: 'under2',
        status: 'donated', liveBand: null, etaMinutes: null, cancelledBy: null,
        counted: true, createdAt: daysAgo(0), updatedAt: daysAgo(0),
      });
    });
    await assertFails(
      updateDoc(doc(db('don'), 'users/don'), {
        donationCount: increment(1),
        criticalCount: increment(1),
        lastDonationAt: serverTimestamp(),
        lastCountedRequestId: 'r2',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('the requester cannot count for the donor', async () => {
    await toDonated();
    await assertFails(count('req'));
  });
});
