// Pruebas de los patrones Singleton, Observer y Factory (DS2 · Corte 3).
// Ejecutar desde la carpeta "pagina":  npm run prueba-patrones
// Solo usa módulos de Node (node:test, vm): no necesita instalar nada.
const test = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');

const PUBLIC = path.join(__dirname, '..', 'public');

// Navegador simulado: localStorage, location y document mínimos
function crearNavegador() {
    const datos = new Map();
    const redirecciones = [];
    const location = { pathname: '/chatVen.html', search: '' };
    Object.defineProperty(location, 'href', {
        get: () => 'http://localhost' + location.pathname,
        set: (url) => redirecciones.push(url),
    });
    const contexto = {
        console: { log() {}, error() {}, warn() {} },
        localStorage: {
            getItem: (k) => (datos.has(k) ? datos.get(k) : null),
            setItem: (k, v) => datos.set(k, String(v)),
            removeItem: (k) => datos.delete(k),
        },
        document: {
            addEventListener() {},
            createElement: () => ({ className: '', id: '', innerHTML: '' }),
        },
        setTimeout, clearInterval, setInterval,
        fetch: async () => ({ json: async () => ({ success: true }) }),
        alert() {},
    };
    contexto.window = contexto;
    contexto.window.location = location;
    vm.createContext(contexto);
    const cargar = (archivo, exportar) => vm.runInContext(
        fs.readFileSync(path.join(PUBLIC, archivo), 'utf8') + `\n;${exportar}`, contexto);
    cargar('app.js', 'globalThis.__Sesion = Sesion; globalThis.__Obs = ObservadoresSesion; globalThis.__cerrarSesion = cerrarSesion;');
    cargar('ChatApp.js', 'globalThis.__Fabrica = FabricaMensajes;');
    return { ctx: contexto, datos, redirecciones };
}

// ---------------- Singleton ----------------
test('Singleton: Sesion es una sola instancia congelada', () => {
    const { ctx } = crearNavegador();
    const S = ctx.__Sesion;
    assert.ok(Object.isFrozen(S), 'la instancia debe estar congelada');
    S.token = () => 'falso';               // intento de reemplazar un método
    S.nuevoMetodo = () => {};               // intento de agregar un método
    assert.notEqual(S.token(), 'falso');
    assert.equal(S.nuevoMetodo, undefined);
    assert.equal(vm.runInContext('Sesion', ctx), S, 'todos usan la misma referencia');
});

test('Singleton: guardar, leer y cerrar sesión', () => {
    const { ctx, datos } = crearNavegador();
    const S = ctx.__Sesion;
    S.guardar('tok-1', { id: 7, nombre: 'Ana', rol: 'cliente' });
    assert.equal(S.token(), 'tok-1');
    assert.equal(S.usuario().nombre, 'Ana');
    datos.set('ticket_id', '31');
    S.cerrar();
    assert.equal(S.token(), null);
    assert.equal(S.usuario(), null);
    assert.equal(datos.has('ticket_id'), false, 'cerrar también borra el ticket activo');
});

test('Singleton: cerrar() funciona aunque se llame suelto (sin this)', () => {
    const { ctx } = crearNavegador();
    const S = ctx.__Sesion;
    S.guardar('tok', { nombre: 'Ana' });
    const cerrarSuelto = S.cerrar;
    assert.doesNotThrow(() => cerrarSuelto());
    assert.equal(S.token(), null);
});

// ---------------- Observer ----------------
test('Observer: varios observadores reciben inicio y cierre de sesión', () => {
    const { ctx } = crearNavegador();
    const S = ctx.__Sesion;
    const recibidos = [];
    S.observar((e) => recibidos.push('A:' + e.tipo));
    S.observar((e) => recibidos.push('B:' + e.tipo));
    S.guardar('tok', { nombre: 'Ana' });
    S.cerrar();
    assert.deepEqual(recibidos, ['A:inicio_sesion', 'B:inicio_sesion', 'A:cierre_sesion', 'B:cierre_sesion']);
});

test('Observer: cancelar la suscripción deja de recibir avisos', () => {
    const { ctx } = crearNavegador();
    const S = ctx.__Sesion;
    let avisos = 0;
    const cancelar = S.observar(() => { avisos += 1; });
    S.guardar('tok', { nombre: 'Ana' });
    cancelar();
    S.cerrar();
    assert.equal(avisos, 1);
});

test('Observer: un observador con error no impide avisar a los demás', () => {
    const { ctx } = crearNavegador();
    const S = ctx.__Sesion;
    let recibio = false;
    S.observar(() => { throw new Error('observador roto'); });
    S.observar(() => { recibio = true; });
    assert.doesNotThrow(() => S.guardar('tok', { nombre: 'Ana' }));
    assert.ok(recibio);
});

test('Observer: la misma función no se suscribe dos veces', () => {
    const { ctx } = crearNavegador();
    const S = ctx.__Sesion;
    let avisos = 0;
    const observador = () => { avisos += 1; };
    S.observar(observador);
    S.observar(observador);
    S.guardar('tok', { nombre: 'Ana' });
    assert.equal(avisos, 1);
});

test('Observer: rechaza observadores que no son funciones', () => {
    const { ctx } = crearNavegador();
    assert.throws(() => ctx.__Sesion.observar('no soy función'), /debe ser una función/);
});

test('Observer real: al cerrar sesión se redirige al login', () => {
    const { ctx, redirecciones } = crearNavegador();
    const S = ctx.__Sesion;
    S.guardar('tok', { nombre: 'Ana' });
    S.cerrar();
    assert.deepEqual(redirecciones, ['loginVentana.html']);
});

test('Observer real: sesión expirada redirige con aviso y una sola vez', () => {
    const { ctx, redirecciones } = crearNavegador();
    const S = ctx.__Sesion;
    S.guardar('tok', { nombre: 'Ana' });
    S.cerrar('expirada');
    S.cerrar('expirada'); // segunda petición fallida al mismo tiempo
    assert.equal(redirecciones.length, 1);
    assert.match(redirecciones[0], /^loginVentana\.html\?expirada=1&volver=/);
});

test('Observer real: el botón Salir avisa al servidor y el observador redirige', async () => {
    const { ctx, redirecciones } = crearNavegador();
    ctx.__Sesion.guardar('tok', { nombre: 'Ana' });
    await ctx.__cerrarSesion();
    assert.equal(ctx.__Sesion.token(), null);
    assert.deepEqual(redirecciones, ['loginVentana.html']);
});

// ---------------- Factory ----------------
test('Factory: crea la burbuja del usuario y escapa HTML', () => {
    const { ctx } = crearNavegador();
    const burbuja = ctx.__Fabrica.crear('usuario', '<script>x</script>');
    assert.equal(burbuja.className, 'message user-message');
    assert.ok(!burbuja.innerHTML.includes('<script>'));
    assert.ok(burbuja.innerHTML.includes('&lt;script&gt;'));
});

test('Factory: crea la burbuja de la IA con su id y formato', () => {
    const { ctx } = crearNavegador();
    const burbuja = ctx.__Fabrica.crear('ia', '**Reinicia** el equipo', 'ai-msg-1');
    assert.equal(burbuja.className, 'message ai-message');
    assert.equal(burbuja.id, 'ai-msg-1');
    assert.ok(burbuja.innerHTML.includes('<strong>Reinicia</strong>'));
    assert.ok(burbuja.innerHTML.includes('IA Soporte:'));
});

test('Factory: crea el indicador de "escribiendo"', () => {
    const { ctx } = crearNavegador();
    const burbuja = ctx.__Fabrica.crear('cargando', '', 'ai-msg-2');
    assert.ok(burbuja.innerHTML.includes('typing-indicator'));
});

test('Factory: rechaza un tipo de mensaje desconocido', () => {
    const { ctx } = crearNavegador();
    assert.throws(() => ctx.__Fabrica.crear('whatsapp', 'hola'), /no soportado/);
});
