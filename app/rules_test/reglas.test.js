// Pruebas de firestore.rules contra el emulador.
// Ejecutar desde app/: firebase emulators:exec --only firestore "npm test --prefix rules_test"
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  arrayRemove, arrayUnion, collection, deleteDoc, doc, getDoc, getDocs, query, setDoc, updateDoc, where, writeBatch,
} from 'firebase/firestore';

let env;
const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

const campo = (creadoPor) => ({
  nombre: 'El Saler', club: 'Parador', provincia: 'Valencia', numHoyos: 18, creadoPor,
  hoyos: Array.from({ length: 18 }, (_, i) => ({ n: i + 1, par: 4, si: i + 1 })),
  barras: [{ id: 'amarillas', nombre: 'Amarillas', color: 0, crCab: 72.1, slopeCab: 130, metros: [] }],
});
const torneo = (org, extra = {}) => ({
  nombre: 'Liga amigos', fecha: '2026-12-20', organizador: org, campoId: 'c1', campo: campo(org),
  codigo: 'ABC234', estado: 'abierto', modalidad: 'stableford_neto', porcentajeHandicap: 95, miembros: [org], ...extra,
});
const jugador = (nombre = 'Ana') => ({ nombre, handicapIndex: 18.4, barraId: 'amarillas', categoria: 'cab', handicapJuego: 19, golpes: [] });

/** Siembra datos saltándose las reglas. */
async function sembrar(f) {
  await env.withSecurityRulesDisabled(async (ctx) => f(ctx.firestore()));
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-flog',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(async () => env?.cleanup());
beforeEach(async () => env.clearFirestore());

describe('sin sesión', () => {
  test('no se lee nada', async () => {
    await assertFails(getDoc(doc(db(null), 'campos/c1')));
    await assertFails(getDoc(doc(db(null), 'usuarios/ana')));
  });
});

describe('usuarios', () => {
  const perfil = { nombre: 'Ana', nombreBusqueda: 'ana', club: 'X', handicap: 18.4, buscable: true };
  test('cada uno escribe solo su perfil', async () => {
    await assertSucceeds(setDoc(doc(db('ana'), 'usuarios/ana'), perfil));
    await assertFails(setDoc(doc(db('bea'), 'usuarios/ana'), perfil));
    await assertSucceeds(getDoc(doc(db('bea'), 'usuarios/ana')));
  });
});

describe('amistades', () => {
  test('crear solicitud con id ordenado', async () => {
    const a = { miembros: ['ana', 'bea'], solicitante: 'ana', estado: 'pendiente' };
    await assertSucceeds(setDoc(doc(db('ana'), 'amistades/ana_bea'), a));
    await assertFails(setDoc(doc(db('ana'), 'amistades/bea_ana'), { ...a, miembros: ['bea', 'ana'] }));
    await assertFails(setDoc(doc(db('carla'), 'amistades/ana_carla'), { ...a, miembros: ['ana', 'carla'] }), 'suplanta a ana');
    await assertFails(setDoc(doc(db('ana'), 'amistades/ana_bea'), { ...a, estado: 'aceptada' }));
  });

  test('solo el destinatario acepta', async () => {
    await sembrar((f) => setDoc(doc(f, 'amistades/ana_bea'), { miembros: ['ana', 'bea'], solicitante: 'ana', estado: 'pendiente' }));
    await assertFails(updateDoc(doc(db('ana'), 'amistades/ana_bea'), { estado: 'aceptada' }));
    await assertFails(updateDoc(doc(db('carla'), 'amistades/ana_bea'), { estado: 'aceptada' }));
    await assertSucceeds(updateDoc(doc(db('bea'), 'amistades/ana_bea'), { estado: 'aceptada' }));
  });

  test('solo los miembros la leen y listan', async () => {
    await sembrar((f) => setDoc(doc(f, 'amistades/ana_bea'), { miembros: ['ana', 'bea'], solicitante: 'ana', estado: 'aceptada' }));
    await assertSucceeds(getDocs(query(collection(db('bea'), 'amistades'), where('miembros', 'array-contains', 'bea'))));
    await assertFails(getDoc(doc(db('carla'), 'amistades/ana_bea')));
    await assertFails(getDocs(collection(db('carla'), 'amistades')));
  });
});

describe('campos', () => {
  test('cualquiera crea; solo el creador edita', async () => {
    await assertSucceeds(setDoc(doc(db('ana'), 'campos/c1'), campo('ana')));
    await assertFails(setDoc(doc(db('bea'), 'campos/c2'), campo('ana')), 'creadoPor ajeno');
    await assertFails(setDoc(doc(db('bea'), 'campos/c1'), campo('bea')));
    await assertSucceeds(setDoc(doc(db('ana'), 'campos/c1'), { ...campo('ana'), nombre: 'El Saler (Parador)' }));
    await assertFails(setDoc(doc(db('ana'), 'campos/c3'), { ...campo('ana'), numHoyos: 12 }));
  });
});

describe('torneos propios', () => {
  async function crearTorneo(f, org = 'ana') {
    const b = writeBatch(f);
    b.set(doc(f, 'torneos_propios/t1'), torneo(org));
    b.set(doc(f, 'codigos/ABC234'), { torneoId: 't1' });
    b.set(doc(f, 'torneos_propios/t1/jugadores/' + org), jugador());
    return b.commit();
  }

  test('el organizador crea torneo, código y su tarjeta en un lote', async () => {
    await assertSucceeds(crearTorneo(db('ana')));
  });

  test('no se crea un código para un torneo ajeno ni se reutiliza', async () => {
    await crearTorneo(db('ana'));
    await assertFails(setDoc(doc(db('bea'), 'codigos/ZZZ234'), { torneoId: 't1' }));
    await assertFails(setDoc(doc(db('ana'), 'codigos/ABC234'), { torneoId: 't1' }), 'ya existe');
  });

  test('códigos: se leen por código, no se listan', async () => {
    await crearTorneo(db('ana'));
    await assertSucceeds(getDoc(doc(db('bea'), 'codigos/ABC234')));
    await assertFails(getDocs(collection(db('bea'), 'codigos')));
  });

  test('unirse con el código y apuntar la propia tarjeta', async () => {
    await crearTorneo(db('ana'));
    const f = db('bea');
    await assertSucceeds(getDoc(doc(f, 'torneos_propios/t1')));
    const b = writeBatch(f);
    b.update(doc(f, 'torneos_propios/t1'), { miembros: arrayUnion('bea') });
    b.set(doc(f, 'torneos_propios/t1/jugadores/bea'), jugador('Bea'));
    await assertSucceeds(b.commit());
    await assertSucceeds(updateDoc(doc(f, 'torneos_propios/t1/jugadores/bea'), { golpes: [5, 4, null] }));
    await assertSucceeds(getDocs(query(collection(f, 'torneos_propios'), where('miembros', 'array-contains', 'bea'))));
  });

  test('nadie apunta la tarjeta de otro (salvo el organizador)', async () => {
    await crearTorneo(db('ana'));
    await sembrar(async (f) => {
      await updateDoc(doc(f, 'torneos_propios/t1'), { miembros: ['ana', 'bea', 'carla'] });
      await setDoc(doc(f, 'torneos_propios/t1/jugadores/bea'), jugador('Bea'));
    });
    await assertFails(updateDoc(doc(db('carla'), 'torneos_propios/t1/jugadores/bea'), { golpes: [1] }));
    await assertSucceeds(updateDoc(doc(db('ana'), 'torneos_propios/t1/jugadores/bea'), { golpes: [6] }));
  });

  test('nadie mete ni saca a otro de miembros', async () => {
    await crearTorneo(db('ana'));
    await assertFails(updateDoc(doc(db('bea'), 'torneos_propios/t1'), { miembros: arrayUnion('bea', 'carla') }));
    await assertFails(updateDoc(doc(db('bea'), 'torneos_propios/t1'), { miembros: arrayRemove('ana') }));
    await assertFails(updateDoc(doc(db('bea'), 'torneos_propios/t1'), { estado: 'cerrado' }));
    await assertFails(setDoc(doc(db('bea'), 'torneos_propios/t1/jugadores/bea'), jugador('Bea')), 'sin estar en miembros');
  });

  test('solo se listan los torneos propios', async () => {
    await crearTorneo(db('ana'));
    await assertFails(getDocs(collection(db('bea'), 'torneos_propios')));
  });

  test('torneo cerrado: nadie apunta ni se une', async () => {
    await crearTorneo(db('ana'));
    await assertSucceeds(updateDoc(doc(db('ana'), 'torneos_propios/t1'), { estado: 'cerrado' }));
    await assertFails(updateDoc(doc(db('ana'), 'torneos_propios/t1/jugadores/ana'), { golpes: [3] }));
    await assertFails(updateDoc(doc(db('bea'), 'torneos_propios/t1'), { miembros: arrayUnion('bea') }));
  });

  test('el organizador no cambia el código; los demás no editan el torneo', async () => {
    await crearTorneo(db('ana'));
    await assertFails(updateDoc(doc(db('ana'), 'torneos_propios/t1'), { codigo: 'XXX234' }));
    await assertFails(updateDoc(doc(db('bea'), 'torneos_propios/t1'), { nombre: 'Mío' }));
  });

  test('abandonar y eliminar', async () => {
    await crearTorneo(db('ana'));
    await sembrar(async (f) => {
      await updateDoc(doc(f, 'torneos_propios/t1'), { miembros: ['ana', 'bea'] });
      await setDoc(doc(f, 'torneos_propios/t1/jugadores/bea'), jugador('Bea'));
    });
    const fb = db('bea');
    const b = writeBatch(fb);
    b.delete(doc(fb, 'torneos_propios/t1/jugadores/bea'));
    b.update(doc(fb, 'torneos_propios/t1'), { miembros: arrayRemove('bea') });
    await assertSucceeds(b.commit());

    await assertFails(deleteDoc(doc(db('bea'), 'torneos_propios/t1')));
    const fa = db('ana');
    const e = writeBatch(fa);
    e.delete(doc(fa, 'torneos_propios/t1/jugadores/ana'));
    e.delete(doc(fa, 'codigos/ABC234'));
    e.delete(doc(fa, 'torneos_propios/t1'));
    await assertSucceeds(e.commit());
  });
});

describe('invitaciones', () => {
  const inv = (de, para) => ({ torneoId: 't1', nombreTorneo: 'Liga', fecha: '2026-12-20', de, deNombre: de, para, estado: 'pendiente' });

  beforeEach(async () => {
    await sembrar(async (f) => {
      await setDoc(doc(f, 'torneos_propios/t1'), torneo('ana'));
      await setDoc(doc(f, 'amistades/ana_bea'), { miembros: ['ana', 'bea'], solicitante: 'ana', estado: 'aceptada' });
      await setDoc(doc(f, 'amistades/ana_carla'), { miembros: ['ana', 'carla'], solicitante: 'ana', estado: 'pendiente' });
    });
  });

  test('solo a amigos aceptados y desde un torneo en el que estás', async () => {
    await assertSucceeds(setDoc(doc(db('ana'), 'invitaciones/t1_bea'), inv('ana', 'bea')));
    await assertFails(setDoc(doc(db('ana'), 'invitaciones/t1_carla'), inv('ana', 'carla')), 'amistad pendiente');
    await assertFails(setDoc(doc(db('bea'), 'invitaciones/t1_ana'), inv('bea', 'ana')), 'bea no está en el torneo');
    await assertFails(setDoc(doc(db('ana'), 'invitaciones/otro'), inv('ana', 'bea')), 'id incorrecto');
  });

  test('el destinatario la lee y responde', async () => {
    await sembrar((f) => setDoc(doc(f, 'invitaciones/t1_bea'), inv('ana', 'bea')));
    await assertSucceeds(
      getDocs(query(collection(db('bea'), 'invitaciones'), where('para', '==', 'bea'), where('estado', '==', 'pendiente'))),
    );
    await assertFails(getDoc(doc(db('carla'), 'invitaciones/t1_bea')));
    await assertFails(updateDoc(doc(db('bea'), 'invitaciones/t1_bea'), { para: 'carla' }));
    await assertSucceeds(updateDoc(doc(db('bea'), 'invitaciones/t1_bea'), { estado: 'aceptada' }));
  });
});
