-- =====================================================================
-- Datos para las pruebas funcionales (Equipo 9 · TS5C)
--
-- Crea (o REINICIA a su estado inicial) las cuentas y casos de prueba.
-- Se puede ejecutar todas las veces que haga falta: primero borra todo lo
-- de prueba y luego lo vuelve a crear. Ejecútenlo en pgAdmin (Query Tool)
-- el mismo día de cada ventana de prueba, antes de las 6:00 p. m.
--
-- ANTES DE LA PRIMERA VEZ: cambien el buzón de la línea marcada con >>>.
-- Las cuentas de prueba usan direcciones "+etiqueta" de ese buzón
-- (ej. equipo9.pruebas+cliente.a@gmail.com): Gmail las entrega todas en
-- el mismo buzón, así los correos que envía el sistema llegan a un sitio
-- que el equipo puede revisar. Usen un Gmail del equipo distinto al buzón
-- del sistema.
--
-- Contraseña de todas las cuentas de prueba: Prueba2026*
-- Casos precargados: tickets #9001 a #9010.
-- =====================================================================
BEGIN;

CREATE TEMP TABLE cfg ON COMMIT DROP AS
SELECT 'equipo9.pruebas@gmail.com'::text AS buzon,   -- >>> CAMBIAR por el Gmail de pruebas del equipo
       'Prueba2026*'::text AS clave;

CREATE TEMP TABLE cuentas ON COMMIT DROP AS
SELECT v.etiqueta, v.nombre, v.rol, v.identificacion, v.telefono,
       split_part(c.buzon, '@', 1) || '+' || v.etiqueta || '@' || split_part(c.buzon, '@', 2) AS correo
  FROM cfg c, (VALUES
    ('admin',         'PRUEBA Administrador',  'admin',   NULL,         '3000000001'),
    ('tecnico.norte', 'PRUEBA Técnico Norte',  'tecnico', NULL,         '3000000002'),
    ('tecnico.sur',   'PRUEBA Técnico Sur',    'tecnico', NULL,         '3000000003'),
    ('cliente.a',     'PRUEBA Cliente A',      'cliente', '1000000001', '3000000004'),
    ('cliente.b',     'PRUEBA Cliente B',      'cliente', '1000000002', '3000000005'),
    ('bloqueo',       'PRUEBA Cuenta Bloqueo', 'cliente', '1000000003', '3000000006')
  ) AS v(etiqueta, nombre, rol, identificacion, telefono);

-- ---------------------------------------------------------------------
-- 1) Borrar todo lo de prueba (casos precargados y lo que crearon las
--    cuentas de prueba durante la ventana)
-- ---------------------------------------------------------------------
CREATE TEMP TABLE t_borrar ON COMMIT DROP AS
SELECT t.id FROM public.tickets_soporte t
 WHERE t.id BETWEEN 9001 AND 9099
    OR t.usuario_id IN (SELECT u.id FROM public.usuarios u JOIN cuentas c ON lower(u.correo) = lower(c.correo))
    OR lower(t.correo) IN (SELECT lower(correo) FROM cuentas)
    OR t.descripcion_problema ILIKE 'PRUEBA%'
    OR t.usuario_id IN (SELECT id FROM public.usuarios WHERE nombre_completo ILIKE 'PRUEBA%' AND rol = 'cliente');

DELETE FROM public.resultados_visita   WHERE ticket_id IN (SELECT id FROM t_borrar);
DELETE FROM public.citas               WHERE ticket_id IN (SELECT id FROM t_borrar);
DELETE FROM public.encuestas_satisfaccion WHERE ticket_id IN (SELECT id FROM t_borrar);
DELETE FROM public.auditoria_tickets   WHERE ticket_id IN (SELECT id FROM t_borrar);
DELETE FROM public.historial_chat      WHERE ticket_id IN (SELECT id FROM t_borrar);
DELETE FROM public.tickets_soporte     WHERE id IN (SELECT id FROM t_borrar);

-- citas y resultados de los técnicos de prueba en otros casos (por si el admin les asignó uno)
DELETE FROM public.resultados_visita WHERE tecnico_id IN (SELECT te.id FROM public.tecnicos te JOIN cuentas c ON lower(te.correo) = lower(c.correo));
DELETE FROM public.citas             WHERE tecnico_id IN (SELECT te.id FROM public.tecnicos te JOIN cuentas c ON lower(te.correo) = lower(c.correo));
UPDATE public.tickets_soporte SET tecnico_asignado_id = NULL
 WHERE tecnico_asignado_id IN (SELECT te.id FROM public.tecnicos te JOIN cuentas c ON lower(te.correo) = lower(c.correo));
DELETE FROM public.ausencias_tecnicos WHERE tecnico_id IN (SELECT te.id FROM public.tecnicos te JOIN cuentas c ON lower(te.correo) = lower(c.correo));
DELETE FROM public.tecnicos WHERE lower(correo) IN (SELECT lower(correo) FROM cuentas);

-- cuentas de prueba y las que el robot registre con nombre que empiece por "PRUEBA" 
DELETE FROM public.encuestas_satisfaccion WHERE usuario_id IN (SELECT id FROM public.usuarios WHERE lower(correo) IN (SELECT lower(correo) FROM cuentas));
DELETE FROM public.auditoria_accesos WHERE lower(correo) IN (SELECT lower(correo) FROM cuentas)
    OR usuario_id IN (SELECT id FROM public.usuarios WHERE lower(correo) IN (SELECT lower(correo) FROM cuentas));
DELETE FROM public.usuarios WHERE lower(correo) IN (SELECT lower(correo) FROM cuentas)   -- sesiones y tokens se borran en cascada
    OR (nombre_completo ILIKE 'PRUEBA%' AND rol = 'cliente'
        AND NOT EXISTS (SELECT 1 FROM public.tickets_soporte t WHERE t.usuario_id = usuarios.id)
        AND NOT EXISTS (SELECT 1 FROM public.encuestas_satisfaccion e WHERE e.usuario_id = usuarios.id));

-- ---------------------------------------------------------------------
-- 2) Cuentas de prueba (correo verificado: el sistema no pide verificación,
--    sin MFA ni CAPTCHA)
-- ---------------------------------------------------------------------
INSERT INTO public.usuarios (nombre_completo, correo, identificacion, telefono, rol, password_hash, activo)
SELECT c.nombre, lower(c.correo), c.identificacion, c.telefono, c.rol, crypt(f.clave, gen_salt('bf', 10)), true
  FROM cuentas c, cfg f;

-- técnicos de prueba enlazados a su cuenta: lunes a sábado, 8:00 a 17:00
INSERT INTO public.tecnicos (usuario_id, nombre, correo, telefono, cuadrante, activo, hora_inicio, hora_fin, dias_laborales)
SELECT u.id, c.nombre, lower(c.correo), c.telefono,
       CASE c.etiqueta WHEN 'tecnico.norte' THEN 'Norte' ELSE 'Sur' END, true, 8, 17, '{1,2,3,4,5,6}'
  FROM cuentas c JOIN public.usuarios u ON lower(u.correo) = lower(c.correo)
 WHERE c.rol = 'tecnico';

-- ---------------------------------------------------------------------
-- 3) Técnicos y zonas para los escenarios de asignación
--    · Norte: solo el Técnico Norte de prueba y uno AUSENTE (Jorge Vargas)
--    · Sur: solo el Técnico Sur de prueba
--    · Oriente y Occidente: un técnico de la base de ejemplo cada una
--    · Zona "Sumapaz": activa y SIN técnicos
--    Los demás técnicos de ejemplo (@empresa.com) quedan inactivos para que
--    las visitas de Norte y Sur caigan en las cuentas de prueba.
-- ---------------------------------------------------------------------
UPDATE public.tecnicos SET activo = (nombre IN ('Miguel Torres', 'Diana Castillo', 'Jorge Vargas'))
 WHERE correo ILIKE '%@empresa.com';

DELETE FROM public.ausencias_tecnicos
 WHERE tecnico_id = (SELECT id FROM public.tecnicos WHERE nombre = 'Jorge Vargas' LIMIT 1) AND motivo LIKE 'PRUEBA%';
INSERT INTO public.ausencias_tecnicos (tecnico_id, desde, hasta, motivo)
SELECT id, DATE '2026-11-12', DATE '2026-11-30', 'PRUEBA: vacaciones durante las pruebas'
  FROM public.tecnicos WHERE nombre = 'Jorge Vargas' LIMIT 1;

INSERT INTO public.zonas (nombre, palabras_clave, activo)
VALUES ('Sumapaz', 'sumapaz, nazareth, betania, san juan de sumapaz, la union', true)
ON CONFLICT (nombre) DO UPDATE SET activo = true, palabras_clave = EXCLUDED.palabras_clave;

-- ---------------------------------------------------------------------
-- 4) Casos precargados (#9001 a #9010). Fechas relativas a HOY:
--    la visita agendada queda para el próximo día hábil a las 10:00 a. m.
-- ---------------------------------------------------------------------
CREATE TEMP TABLE ref ON COMMIT DROP AS
SELECT (SELECT id FROM public.usuarios WHERE correo = (SELECT lower(correo) FROM cuentas WHERE etiqueta = 'cliente.a')) AS cli_a,
       (SELECT id FROM public.usuarios WHERE correo = (SELECT lower(correo) FROM cuentas WHERE etiqueta = 'cliente.b')) AS cli_b,
       (SELECT id FROM public.tecnicos WHERE correo = (SELECT lower(correo) FROM cuentas WHERE etiqueta = 'tecnico.norte')) AS tec_n,
       (SELECT lower(correo) FROM cuentas WHERE etiqueta = 'cliente.a') AS mail_a,
       (SELECT lower(correo) FROM cuentas WHERE etiqueta = 'cliente.b') AS mail_b,
       -- próximo día hábil (lunes a sábado) a las 10:00 hora Colombia
       ((SELECT d FROM generate_series((now() AT TIME ZONE 'America/Bogota')::date + 1,
                                        (now() AT TIME ZONE 'America/Bogota')::date + 3, interval '1 day') d
          WHERE extract(isodow FROM d) < 7 ORDER BY d LIMIT 1)::date + time '10:00') AT TIME ZONE 'America/Bogota' AS visita,
       now() AS ahora;

INSERT INTO public.tickets_soporte (id, usuario_id, nombre_completo, identificacion, correo, telefono, tipo_dispositivo,
       descripcion_problema, estado, direccion, canal_origen, categoria, nivel_impacto, es_dano_fisico, intentos_ia,
       tecnico_asignado_id, fecha_visita, fecha_cierre, prioridad, puntaje_prioridad, motivo_prioridad,
       fecha_limite_atencion, fecha_creacion)
SELECT v.* FROM ref r, LATERAL (VALUES
  (9001, r.cli_a, 'PRUEBA Cliente A', '1000000001', r.mail_a, '3000000004', 'Portátil',
   'PRUEBA: la pantalla del portátil se ve con rayas de colores desde el logo de inicio', 'Agendado',
   'Calle 127 # 15-20, Usaquén', 'chat', 'Hardware', 'Medio', true, 1,
   r.tec_n, r.visita, NULL::timestamptz, 'Alta', 3, 'Palabra clave: "pantalla rota"', r.ahora + interval '24 hours', r.ahora - interval '2 hours'),
  (9002, r.cli_a, 'PRUEBA Cliente A', '1000000001', r.mail_a, '3000000004', 'Computador de escritorio',
   'PRUEBA: el computador no enciende después de un apagón', 'En atención',
   'Carrera 15 # 93-40, Chicó', 'chat', 'Hardware', 'Medio', true, 1,
   r.tec_n, r.ahora - interval '1 hour', NULL, 'Alta', 3, 'Palabra clave: "no enciende"', r.ahora + interval '20 hours', r.ahora - interval '4 hours'),
  (9003, r.cli_a, 'PRUEBA Cliente A', '1000000001', r.mail_a, '3000000004', 'Impresora',
   'PRUEBA: la impresora no imprime y muestra error de papel', 'Pendiente de confirmación',
   'Calle 140 # 9-30, Cedritos', 'chat', 'Hardware', 'Bajo', true, 2,
   r.tec_n, r.ahora - interval '1 day', NULL, 'Media', 2, 'Palabra clave: "impresora"', r.ahora + interval '24 hours', r.ahora - interval '2 days'),
  (9004, r.cli_b, 'PRUEBA Cliente B', '1000000002', r.mail_b, '3000000005', 'Portátil',
   'PRUEBA: se derramó café sobre el teclado y algunas teclas no funcionan', 'Pendiente de asignación',
   'Calle 26 Sur # 12-10, Restrepo', 'chat', 'Hardware', 'Medio', true, 0,
   NULL, NULL, NULL, 'Alta', 3, 'Palabra clave: "derram"', r.ahora + interval '22 hours', r.ahora - interval '2 hours'),
  (9005, r.cli_b, 'PRUEBA Cliente B', '1000000002', r.mail_b, '3000000005', 'Portátil',
   'PRUEBA: se me cayó el portátil y la pantalla quedó partida', 'Escalamiento pendiente',
   NULL, 'chat', 'Software', NULL, NULL, 1,
   NULL, NULL, NULL, 'Alta', 3, 'Palabra clave: "pantalla partida"', r.ahora + interval '22 hours', r.ahora - interval '1 hour'),
  (9009, r.cli_a, 'PRUEBA Cliente A', '1000000001', r.mail_a, '3000000004', 'Portátil',
   'PRUEBA: se derramó agua sobre el teclado del portátil', 'Escalamiento pendiente',
   NULL, 'chat', 'Software', NULL, NULL, 1,
   NULL, NULL, NULL, 'Alta', 3, 'Palabra clave: "derram"', r.ahora + interval '23 hours', r.ahora - interval '1 hour'),
  (9010, r.cli_b, 'PRUEBA Cliente B', '1000000002', r.mail_b, '3000000005', 'Monitor',
   'PRUEBA: el monitor se cayó del escritorio y tiene un golpe en la esquina', 'Escalamiento pendiente',
   NULL, 'chat', 'Software', NULL, NULL, 1,
   NULL, NULL, NULL, 'Alta', 3, 'Palabra clave: "golpe"', r.ahora + interval '23 hours', r.ahora - interval '1 hour'),
  (9006, r.cli_b, 'PRUEBA Cliente B', '1000000002', r.mail_b, '3000000005', 'Portátil',
   'PRUEBA: el wifi se desconecta cada pocos minutos', 'En diagnóstico',
   NULL, 'chat', 'Software', NULL, NULL, 3,
   NULL, NULL, NULL, 'Media', 2, 'Palabra clave: "wifi"', r.ahora + interval '44 hours', r.ahora - interval '30 minutes'),
  (9007, r.cli_a, 'PRUEBA Cliente A', '1000000001', r.mail_a, '3000000004', 'Portátil',
   'PRUEBA: el portátil está muy lento al iniciar', 'Cerrado',
   'Calle 127 # 15-20, Usaquén', 'chat', 'Hardware', 'Bajo', true, 3,
   r.tec_n, r.ahora - interval '5 days', r.ahora - interval '4 days', 'Media', 2, 'Palabra clave: "lent"', r.ahora - interval '5 days', r.ahora - interval '6 days'),
  (9008, r.cli_b, 'PRUEBA Cliente B', '1000000002', r.mail_b, '3000000005', 'Portátil',
   'PRUEBA: no puedo conectar el portátil a la impresora de la oficina', 'Resuelto IA',
   NULL, 'chat', 'Software', NULL, NULL, 1,
   NULL, NULL, r.ahora - interval '3 days', 'Media', 2, 'Palabra clave: "impresora"', r.ahora - interval '1 day', r.ahora - interval '3 days')
) AS v;

-- citas: #9001 agendada (próximo día hábil 10:00), #9002 en atención (llegada hace 1 h),
--        #9003 y #9007 ya realizadas
INSERT INTO public.citas (ticket_id, tecnico_id, fecha_inicio, duracion_min, cuadrante, estado, hora_llegada, hora_salida)
SELECT x.* FROM ref r, LATERAL (VALUES
  (9001, r.tec_n, r.visita,                       60, 'Norte', 'Agendada',  NULL::timestamptz, NULL::timestamptz),
  (9002, r.tec_n, date_trunc('hour', r.ahora) - interval '1 hour', 60, 'Norte', 'Agendada', r.ahora - interval '50 minutes', NULL),
  (9003, r.tec_n, date_trunc('hour', r.ahora) - interval '1 day',  60, 'Norte', 'Realizada', r.ahora - interval '1 day', r.ahora - interval '23 hours'),
  (9007, r.tec_n, date_trunc('hour', r.ahora) - interval '5 days', 60, 'Norte', 'Realizada', r.ahora - interval '5 days', r.ahora - interval '5 days' + interval '40 minutes')
) AS x;

INSERT INTO public.resultados_visita (ticket_id, cita_id, tecnico_id, diagnostico, trabajo_realizado, repuestos, resultado, observaciones, hora_llegada, hora_salida)
SELECT c.ticket_id, c.id, c.tecnico_id,
       CASE c.ticket_id WHEN 9003 THEN 'Rodillo de alimentación sucio' ELSE 'Disco con sectores dañados' END,
       CASE c.ticket_id WHEN 9003 THEN 'Limpieza del rodillo y prueba de impresión' ELSE 'Cambio de disco a SSD y reinstalación' END,
       CASE c.ticket_id WHEN 9007 THEN 'SSD 480 GB' ELSE NULL END, 'Resuelto', NULL, c.hora_llegada, c.hora_salida
  FROM public.citas c WHERE c.ticket_id IN (9003, 9007);

INSERT INTO public.encuestas_satisfaccion (ticket_id, usuario_id, tipo, resuelto, calificacion, comentario)
SELECT 9007, r.cli_a, 'tecnico', true, 5, 'PRUEBA: excelente atención' FROM ref r
UNION ALL
SELECT 9008, r.cli_b, 'ia', true, 4, NULL FROM ref r;

-- conversación de ejemplo en los casos que se abren desde el chat
INSERT INTO public.historial_chat (ticket_id, emisor, mensaje, intento_actual, metadata)
SELECT v.* FROM (VALUES
  (9006, 'usuario', 'PRUEBA: el wifi se desconecta cada pocos minutos', 0, '{"canal":"web"}'::jsonb),
  (9006, 'IA', '1. Reinicia el router y el portátil. Cuéntame si se solucionó.', 1, '{"propone_solucion":true}'),
  (9006, 'usuario', 'No funcionó', 1, '{"canal":"web"}'),
  (9006, 'IA', '1. Olvida la red y vuelve a conectarte. ¿Funcionó?', 2, '{"propone_solucion":true}'),
  (9006, 'usuario', 'Sigue igual', 2, '{"canal":"web"}'),
  (9006, 'IA', '1. Actualiza el controlador de red desde el Administrador de dispositivos. ¿Funcionó?', 3, '{"propone_solucion":true}'),
  (9005, 'usuario', 'PRUEBA: se me cayó el portátil y la pantalla quedó partida', 0, '{"canal":"web"}'),
  (9005, 'usuario', 'Prefiero que venga un técnico', 1, '{"canal":"web"}'),
  (9005, 'sistema', 'Listo, te pasamos con el equipo técnico. Completa los datos de la visita.', 1, '{}'),
  (9009, 'usuario', 'PRUEBA: se derramó agua sobre el teclado del portátil', 0, '{"canal":"web"}'),
  (9009, 'sistema', 'Listo, te pasamos con el equipo técnico. Completa los datos de la visita.', 1, '{}'),
  (9010, 'usuario', 'PRUEBA: el monitor se cayó del escritorio y tiene un golpe en la esquina', 0, '{"canal":"web"}'),
  (9010, 'sistema', 'Listo, te pasamos con el equipo técnico. Completa los datos de la visita.', 1, '{}'),
  (9001, 'usuario', 'PRUEBA: la pantalla del portátil se ve con rayas de colores desde el logo de inicio', 0, '{"canal":"web"}'),
  (9008, 'usuario', 'PRUEBA: no puedo conectar el portátil a la impresora de la oficina', 0, '{"canal":"web"}'),
  (9008, 'IA', '¡Qué bien! Marqué tu caso como resuelto. Cuéntanos cómo te fue en esta breve encuesta.', 1, '{"cierre":true}')
) AS v(ticket_id, emisor, mensaje, intento_actual, metadata);

INSERT INTO public.auditoria_tickets (ticket_id, actor, accion, estado_nuevo, detalle)
SELECT id, 'sistema', 'ticket_creado', estado, jsonb_build_object('origen', 'datos de prueba') FROM public.tickets_soporte WHERE id BETWEEN 9001 AND 9010;

COMMIT;

-- Verificación: debe mostrar 6 cuentas y 10 casos
SELECT 'cuenta' AS tipo, u.rol AS detalle, u.correo AS dato FROM public.usuarios u WHERE u.nombre_completo LIKE 'PRUEBA%'
UNION ALL
SELECT 'caso #' || id, estado, coalesce(to_char(fecha_visita AT TIME ZONE 'America/Bogota', 'DD/MM/YYYY HH24:MI'), '')
  FROM public.tickets_soporte WHERE id BETWEEN 9001 AND 9010
ORDER BY 1, 2;
