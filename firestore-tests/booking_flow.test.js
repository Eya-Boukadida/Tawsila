/**
 * Parcours réservation de bout en bout avec les mêmes écritures que l'app :
 *   1. le passager demande une place et génère son code privé ;
 *   2. le conducteur accepte (place décrémentée + session) ;
 *   3. le conducteur tente un mauvais code (refusé) ;
 *   4. le conducteur confirme avec le vrai code.
 *
 *   FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 \
 *     node --test --test-concurrency=1 booking_flow.test.js
 */
const { readFileSync } = require('node:fs');
const path = require('node:path');
const { after, before, beforeEach, describe, it } = require('node:test');
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  collection,
  doc,
  getDoc,
  runTransaction,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
} = require('firebase/firestore');

let env;

const FUTURE = Timestamp.fromDate(new Date(Date.now() + 2 * 24 * 3600 * 1000));
const CODE = 'ABC234';
const BOOKING_ID = 'ride1_alice';

const db = (uid) =>
  env.authenticatedContext(uid, { email: `${uid}@test.tn` }).firestore();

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
  await env.withSecurityRulesDisabled(async (ctx) => {
    const a = ctx.firestore();
    await setDoc(doc(a, 'users/alice'), {
      firstName: 'Alice',
      lastName: 'Ben Ali',
      governorate: 'tunis',
      city: 'Tunis',
      phone: '+21622123456',
      email: 'alice@test.tn',
    });
    await setDoc(doc(a, 'users/driver'), {
      firstName: 'Karim',
      lastName: 'Trabelsi',
      governorate: 'tunis',
      city: 'Tunis',
      phone: '+21655111222',
      email: 'driver@test.tn',
    });
    await setDoc(doc(a, 'rides/ride1'), {
      driverId: 'driver',
      driverName: 'Karim T.',
      fromGov: 'tunis',
      fromCity: 'Tunis',
      toGov: 'sousse',
      toCity: 'Sousse',
      departureAt: FUTURE,
      dateKey: '2030-01-01',
      seatsTotal: 2,
      seatsAvailable: 2,
      priceTnd: 15.0,
      meetingPoint: 'Bab Bhar',
      description: '',
      status: 'open',
    });
  });
});

const requestBooking = () => {
  const store = db('alice');
  return runTransaction(store, async (tx) => {
    const rideRef = doc(store, 'rides/ride1');
    const bookingRef = doc(store, `bookings/${BOOKING_ID}`);
    const rideSnap = await tx.get(rideRef);
    const ride = rideSnap.data();
    const now = serverTimestamp();
    tx.set(bookingRef, {
      rideId: 'ride1',
      passengerId: 'alice',
      driverId: ride.driverId,
      passengerName: 'Alice B.',
      driverName: ride.driverName,
      status: 'pending',
      seats: 1,
      fromGov: ride.fromGov,
      fromCity: ride.fromCity,
      toGov: ride.toGov,
      toCity: ride.toCity,
      departureAt: ride.departureAt,
      priceTnd: ride.priceTnd,
      meetingPoint: ride.meetingPoint,
      departureStatus: 'none',
      codeExpiresAt: null,
      departureConfirmedAt: null,
      cancelledBy: null,
      cancelReason: null,
      createdAt: now,
      updatedAt: now,
    });
    tx.set(doc(store, `bookings/${BOOKING_ID}/private/passenger_contact`), {
      name: 'Alice Ben Ali',
      phone: '+21622123456',
      passengerId: 'alice',
      driverId: 'driver',
    });
    tx.set(doc(store, `bookings/${BOOKING_ID}/private/departure`), {
      code: CODE,
      expiresAt: FUTURE,
      passengerId: 'alice',
    });
    tx.set(doc(collection(store, 'audit_logs')), {
      action: 'booking.request',
      actorId: 'alice',
      bookingId: BOOKING_ID,
      at: now,
    });
  });
};

const acceptBooking = () => {
  const store = db('driver');
  return runTransaction(store, async (tx) => {
    const bookingRef = doc(store, `bookings/${BOOKING_ID}`);
    const rideRef = doc(store, 'rides/ride1');
    const bookingSnap = await tx.get(bookingRef);
    const rideSnap = await tx.get(rideRef);
    const booking = bookingSnap.data();
    const ride = rideSnap.data();
    const now = serverTimestamp();
    tx.update(rideRef, {
      seatsAvailable: ride.seatsAvailable - 1,
      status: ride.seatsAvailable - 1 <= 0 ? 'full' : 'open',
      updatedAt: now,
    });
    tx.update(bookingRef, {
      status: 'accepted',
      departureStatus: 'active',
      codeExpiresAt: FUTURE,
      acceptedAt: now,
      updatedAt: now,
    });
    tx.set(doc(store, `trip_sessions/${BOOKING_ID}`), {
      bookingId: BOOKING_ID,
      rideId: 'ride1',
      driverId: 'driver',
      passengerId: 'alice',
      expiresAt: FUTURE,
      attempts: 0,
      maxAttempts: 5,
      status: 'active',
      usedAt: null,
      createdAt: now,
      updatedAt: now,
    });
    tx.set(doc(store, `bookings/${BOOKING_ID}/private/driver_contact`), {
      name: 'Karim Trabelsi',
      phone: '+21655111222',
      driverId: 'driver',
      passengerId: 'alice',
    });
    tx.set(doc(collection(store, 'audit_logs')), {
      action: 'booking.accept',
      actorId: 'driver',
      bookingId: BOOKING_ID,
      rideId: booking.rideId,
      at: now,
    });
  });
};

const confirmBooking = (code) => {
  const store = db('driver');
  return runTransaction(store, async (tx) => {
    const now = serverTimestamp();
    tx.update(doc(store, `trip_sessions/${BOOKING_ID}`), {
      status: 'used',
      usedAt: now,
      attempts: 1,
      updatedAt: now,
    });
    tx.update(doc(store, `bookings/${BOOKING_ID}`), {
      departureStatus: 'confirmed',
      departureCode: code,
      departureConfirmedAt: now,
      updatedAt: now,
    });
  });
};

describe('Parcours réservation + code de départ (bout en bout)', () => {
  it('demande passager → acceptation → code exigé → départ confirmé', async () => {
    await assertSucceeds(requestBooking());
    await assertSucceeds(acceptBooking());

    const booking = await getDoc(doc(db('driver'), `bookings/${BOOKING_ID}`));
    if (booking.data().status !== 'accepted') {
      throw new Error('la réservation aurait dû être acceptée');
    }

    await assertFails(confirmBooking('ZZZ999'));
    const stillActive = await getDoc(doc(db('driver'), `bookings/${BOOKING_ID}`));
    if (stillActive.data().departureStatus !== 'active') {
      throw new Error('un mauvais code ne doit pas confirmer le départ');
    }

    await assertSucceeds(confirmBooking(CODE));
    const confirmed = await getDoc(doc(db('driver'), `bookings/${BOOKING_ID}`));
    if (confirmed.data().departureStatus !== 'confirmed') {
      throw new Error('le départ aurait dû être confirmé');
    }
  });

  it('modification d’annonce : le trajet et la réservation restent cohérents', async () => {
    await assertSucceeds(requestBooking());
    await assertSucceeds(acceptBooking());

    const store = db('driver');
    await assertSucceeds(runTransaction(store, async (tx) => {
      const now = serverTimestamp();
      tx.update(doc(store, 'rides/ride1'), {
        priceTnd: 20.0, meetingPoint: 'Bab Saadoun', updatedAt: now,
      });
      tx.update(doc(store, `bookings/${BOOKING_ID}`), {
        priceTnd: 20.0, meetingPoint: 'Bab Saadoun', updatedAt: now,
      });
    }));

    // Le prix de la réservation ne peut pas être changé seul.
    await assertFails(updateDoc(doc(store, `bookings/${BOOKING_ID}`), { priceTnd: 5.0 }));
    await assertFails(updateDoc(doc(store, `bookings/${BOOKING_ID}`), { meetingPoint: 'Ailleurs' }));
  });
});
