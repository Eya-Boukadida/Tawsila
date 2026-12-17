/**
 * Reproduit la publication d'un trajet telle que l'app Flutter l'effectue :
 * transaction Firestore = lecture `users/{uid}` + `vehicles/{uid}`,
 * écriture `rides/{id}` + `audit_logs/{auto}`.
 *
 *   npx firebase emulators:exec --only firestore --project demo-tawsila \
 *     "node --test publish_ride.test.js"
 */
const { readFileSync } = require('node:fs');
const path = require('node:path');
const { after, before, beforeEach, describe, it } = require('node:test');
const {
  assertSucceeds,
  assertFails,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  collection,
  runTransaction,
  serverTimestamp,
  setDoc,
  Timestamp,
} = require('firebase/firestore');

let env;

const db = (uid, claims = {}) =>
  env.authenticatedContext(uid, { email: `${uid}@test.tn`, ...claims }).firestore();

const PROFILE = {
  firstName: 'Eya',
  lastName: 'Boukadida',
  governorate: 'tunis',
  city: 'Tunis',
  phone: '+21622123456',
  email: 'eya@test.tn',
};

const ridePayload = (uid) => {
  const dep = new Date(Date.now() + 3 * 24 * 3600 * 1000);
  const now = serverTimestamp();
  return {
    driverId: uid,
    driverName: 'Eya B.',
    fromGov: 'tunis',
    fromCity: 'Tunis',
    toGov: 'sousse',
    toCity: 'Sousse',
    departureAt: Timestamp.fromDate(dep),
    dateKey: '2030-01-01',
    seatsTotal: 3,
    seatsAvailable: 3,
    priceTnd: 20.0,
    meetingPoint: 'Dourt Imetro',
    description: '',
    status: 'open',
    createdAt: now,
    updatedAt: now,
  };
};

// Même séquence que RideRepository.create().
const publishRide = (store, uid, rideId, withVehicle) =>
  runTransaction(store, async (tx) => {
    const userSnap = await tx.get(doc(store, 'users', uid));
    const vehicleSnap = await tx.get(doc(store, 'vehicles', uid));
    const existingSnap = await tx.get(doc(store, 'rides', rideId));
    if (!userSnap.exists() || existingSnap.exists()) throw new Error('guard');
    const v = vehicleSnap.data();
    const payload = ridePayload(uid);
    if (v) {
      payload.vehicleLabel = `${v.make} ${v.model}`.trim();
      payload.vehicleColor = v.color;
    }
    tx.set(doc(store, 'rides', rideId), payload);
    tx.set(doc(collection(store, 'audit_logs')), {
      action: 'ride.create',
      actorId: uid,
      rideId,
      at: serverTimestamp(),
    });
  });

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-tawsila',
    firestore: {
      rules: readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
    },
  });
});

after(async () => env && env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
});

const seed = (uid, { vehicle = false, suspended = false } = {}) =>
  env.withSecurityRulesDisabled(async (ctx) => {
    const a = ctx.firestore();
    await setDoc(doc(a, 'users', uid), PROFILE);
    if (vehicle) {
      await setDoc(doc(a, 'vehicles', uid), {
        driverId: uid,
        make: 'Renault',
        model: 'Clio 4',
        color: 'Blanc',
        year: 2018,
        seats: 4,
        photoData: 'x',
      });
    }
    if (suspended) {
      await setDoc(doc(a, 'user_suspensions', uid), { suspended: true, reason: 'test' });
    }
  });

describe('Publication d’un trajet (bouton « Vérifier et publier »)', () => {
  it('membre actif sans véhicule : autorisé', async () => {
    await seed('driver1');
    await assertSucceeds(publishRide(db('driver1'), 'driver1', 'ride1', false));
  });

  it('membre actif avec véhicule : autorisé', async () => {
    await seed('driver2', { vehicle: true });
    await assertSucceeds(publishRide(db('driver2'), 'driver2', 'ride2', true));
  });

  it('compte suspendu : refusé', async () => {
    await seed('driver3', { suspended: true });
    await assertFails(publishRide(db('driver3'), 'driver3', 'ride3', false));
  });

  it('compte administrateur : refusé', async () => {
    await seed('driver4');
    await assertFails(publishRide(db('driver4', { admin: true }), 'driver4', 'ride4', false));
  });

  it('utilisateur non connecté : refusé', async () => {
    const store = env.unauthenticatedContext().firestore();
    await assertFails(
      runTransaction(store, async (tx) => {
        tx.set(doc(store, 'rides/x'), ridePayload('x'));
      }),
    );
  });
});
