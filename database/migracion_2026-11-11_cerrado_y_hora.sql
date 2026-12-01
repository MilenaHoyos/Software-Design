-- =====================================================================
-- Migración 2026-11-11
--  1) Los casos cerrados por inactividad del cliente quedan "Cerrado"
--     (antes quedaban "Cancelado", que no se entendía).
--  2) Las fechas y horas se guardan hasta los segundos, sin milisegundos
--     (antes: 2026-11-10 10:44:55.183274-05  ->  ahora: 2026-11-10 10:44:55-05).
-- Ejecutar una sola vez en pgAdmin (Query Tool) sobre la base del proyecto.
-- =====================================================================
BEGIN;

-- ---------------------------------------------------------------------
-- 1) "Cancelado" -> "Cerrado"
-- El motivo no se pierde: la auditoría conserva la acción 'cierre_por_inactividad'.
-- ---------------------------------------------------------------------
UPDATE public.tickets_soporte
   SET estado = 'Cerrado'
 WHERE estado = 'Cancelado';

-- Se confirma el cambio antes de tocar las tablas (los triggers de auditoría
-- deben terminar antes de un ALTER TABLE).
COMMIT;
BEGIN;

-- El estado "Cancelado" deja de ser válido para los tickets
ALTER TABLE public.tickets_soporte DROP CONSTRAINT IF EXISTS tickets_soporte_estado_check;
ALTER TABLE public.tickets_soporte
  ADD CONSTRAINT tickets_soporte_estado_check CHECK (estado IN (
    'Pendiente', 'En diagnóstico', 'Resuelto IA', 'Escalamiento pendiente', 'Escalado nivel 2',
    'Pendiente de asignación', 'Agendado', 'En atención', 'Pendiente de confirmación', 'Cerrado'));

-- ---------------------------------------------------------------------
-- 2) Horas sin milisegundos: todas las columnas de fecha/hora del esquema
--    public pasan a precisión 0 (segundos). Los datos que ya existen se
--    redondean al segundo y lo nuevo (now(), triggers, n8n) se guarda igual.
-- ---------------------------------------------------------------------
DO $$
DECLARE c record;
BEGIN
  FOR c IN
    SELECT table_name, column_name, data_type
      FROM information_schema.columns
     WHERE table_schema = 'public'
       AND data_type IN ('timestamp with time zone', 'timestamp without time zone')
       AND COALESCE(datetime_precision, 6) > 0
       AND table_name IN (SELECT table_name FROM information_schema.tables
                           WHERE table_schema = 'public' AND table_type = 'BASE TABLE')
  LOOP
    EXECUTE format('ALTER TABLE public.%I ALTER COLUMN %I TYPE %s(0)',
                   c.table_name, c.column_name,
                   CASE WHEN c.data_type = 'timestamp with time zone' THEN 'timestamptz' ELSE 'timestamp' END);
    RAISE NOTICE 'Columna %.% -> sin milisegundos', c.table_name, c.column_name;
  END LOOP;
END $$;

COMMIT;

-- Verificación (debe devolver 0 filas):
-- SELECT table_name, column_name, datetime_precision FROM information_schema.columns
--  WHERE table_schema = 'public' AND data_type LIKE 'timestamp%' AND datetime_precision > 0;
