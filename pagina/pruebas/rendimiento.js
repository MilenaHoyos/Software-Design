// Prueba de rendimiento (RNF-10): mide los tiempos de respuesta de la plataforma.
// Uso: con server.js y n8n encendidos, en la carpeta "pagina":  npm run prueba-rendimiento
//
// Variables opcionales:
//   URL_BASE=http://localhost:3000   dirección de la página
//   PETICIONES=100                   peticiones por prueba
//   CONCURRENCIA=10                  peticiones al mismo tiempo (usuarios simultáneos)
//
// Cada prueba reporta promedio, p50, p95 y máximo en milisegundos, y si cumple el objetivo.
// Usa pocas peticiones a /api para no chocar con el límite por IP de server.js (600 cada 15 min).

const URL_BASE = (process.env.URL_BASE || 'http://localhost:3000').replace(/\/$/, '');
const PETICIONES = Number(process.env.PETICIONES || 100);
const CONCURRENCIA = Number(process.env.CONCURRENCIA || 10);

const PRUEBAS = [
    {
        nombre: 'Página estática (login)',
        objetivo_p95_ms: 300,
        hacer: () => fetch(`${URL_BASE}/loginVentana.html`),
    },
    {
        nombre: 'Estado del sistema (/api/estado → n8n)',
        objetivo_p95_ms: 1000,
        hacer: () => fetch(`${URL_BASE}/api/estado`),
    },
    {
        // Recorre página → n8n → PostgreSQL (valida la sesión y responde). Sin token, n8n responde
        // "sesión no válida", que es justo el camino completo que se quiere medir.
        nombre: 'API completa (página → n8n → PostgreSQL)',
        objetivo_p95_ms: 2000,
        hacer: () => fetch(`${URL_BASE}/api/portal`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ accion: 'me', session_token: 'prueba-rendimiento' }),
        }),
    },
];

function percentil(ordenados, p) {
    if (!ordenados.length) return 0;
    const i = Math.min(ordenados.length - 1, Math.ceil((p / 100) * ordenados.length) - 1);
    return ordenados[Math.max(0, i)];
}

async function correr(prueba) {
    const tiempos = [];
    let errores = 0, limitadas = 0, siguiente = 0;
    const inicioTotal = performance.now();

    async function trabajador() {
        while (siguiente < PETICIONES) {
            siguiente++;
            const inicio = performance.now();
            try {
                const r = await prueba.hacer();
                await r.arrayBuffer();
                if (r.status === 429) limitadas++;
                else if (r.status >= 500) errores++;
                else tiempos.push(performance.now() - inicio);
            } catch {
                errores++;
            }
        }
    }
    await Promise.all(Array.from({ length: CONCURRENCIA }, trabajador));

    const segundos = (performance.now() - inicioTotal) / 1000;
    const ordenados = [...tiempos].sort((a, b) => a - b);
    const promedio = ordenados.reduce((s, t) => s + t, 0) / (ordenados.length || 1);
    const p95 = percentil(ordenados, 95);
    return {
        prueba: prueba.nombre,
        ok: ordenados.length,
        errores,
        limitadas,
        'promedio ms': Math.round(promedio),
        'p50 ms': Math.round(percentil(ordenados, 50)),
        'p95 ms': Math.round(p95),
        'máx ms': Math.round(ordenados[ordenados.length - 1] || 0),
        'peticiones/s': Number((ordenados.length / segundos).toFixed(1)),
        objetivo: `p95 ≤ ${prueba.objetivo_p95_ms} ms`,
        cumple: ordenados.length > 0 && errores === 0 && p95 <= prueba.objetivo_p95_ms ? 'sí' : 'no',
    };
}

(async () => {
    console.log(`Prueba de rendimiento · ${URL_BASE} · ${PETICIONES} peticiones por prueba · ${CONCURRENCIA} simultáneas\n`);
    try {
        await fetch(`${URL_BASE}/loginVentana.html`);
    } catch {
        console.error(`No se pudo conectar con ${URL_BASE}. Enciende la página con "npm start" y vuelve a intentar.`);
        process.exit(1);
    }
    const resultados = [];
    for (const prueba of PRUEBAS) resultados.push(await correr(prueba));
    console.table(resultados);
    if (resultados.some((r) => r.limitadas > 0)) {
        console.log('Algunas peticiones fueron frenadas por el límite por IP (429): espera 15 minutos o baja PETICIONES.');
    }
    const todas = resultados.every((r) => r.cumple === 'sí');
    console.log(todas ? 'Resultado: todas las pruebas cumplen el objetivo.' : 'Resultado: revisa las pruebas marcadas con "no".');
    process.exit(todas ? 0 : 2);
})();
