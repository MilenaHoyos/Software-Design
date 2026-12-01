--
-- PostgreSQL database dump
--

\restrict RpQDqtIuQQaO5oaeR9kfZNY0KIWSZ1RvFdjm1syBU9uOlHfUEwmkmUkIxPoH2Rb

-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;


--
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


--
-- Name: auditar_cambio_estado(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.auditar_cambio_estado() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.auditoria_tickets a
                  WHERE a.ticket_id = NEW.id AND a.estado_nuevo IS NOT DISTINCT FROM NEW.estado
                    AND a.creado_en = now()) THEN
    INSERT INTO public.auditoria_tickets (ticket_id, actor, accion, estado_anterior, estado_nuevo, detalle)
    VALUES (NEW.id, 'sistema', 'cambio_estado', OLD.estado, NEW.estado,
            jsonb_build_object('origen', 'cambio sin registro explícito (flujo o edición directa en la base)'));
  END IF;
  RETURN NULL;
END;
$$;


ALTER FUNCTION public.auditar_cambio_estado() OWNER TO postgres;

--
-- Name: fijar_actualizado_en(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.fijar_actualizado_en() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.actualizado_en := now();
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fijar_actualizado_en() OWNER TO postgres;

--
-- Name: fn_auditar_estado_ticket(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.fn_auditar_estado_ticket() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.estado IS DISTINCT FROM OLD.estado THEN
    INSERT INTO public.auditoria_tickets(ticket_id, actor, accion, estado_anterior, estado_nuevo, detalle)
    VALUES (NEW.id, 'postgres-trigger', 'cambio_estado', OLD.estado, NEW.estado,
            jsonb_build_object('canal_origen', NEW.canal_origen));
  END IF;
  NEW.actualizado_en := now();
  RETURN NEW;
END; $$;


ALTER FUNCTION public.fn_auditar_estado_ticket() OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: auditoria_accesos; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.auditoria_accesos (
    id bigint NOT NULL,
    usuario_id bigint,
    correo character varying(254),
    evento character varying(30) NOT NULL,
    ip character varying(64),
    creado_en timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.auditoria_accesos OWNER TO postgres;

--
-- Name: auditoria_accesos_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.auditoria_accesos_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.auditoria_accesos_id_seq OWNER TO postgres;

--
-- Name: auditoria_accesos_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.auditoria_accesos_id_seq OWNED BY public.auditoria_accesos.id;


--
-- Name: auditoria_tickets; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.auditoria_tickets (
    id bigint NOT NULL,
    ticket_id integer,
    actor character varying(150) DEFAULT 'n8n'::character varying NOT NULL,
    accion character varying(100) NOT NULL,
    estado_anterior character varying(30),
    estado_nuevo character varying(30),
    detalle jsonb DEFAULT '{}'::jsonb NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.auditoria_tickets OWNER TO postgres;

--
-- Name: auditoria_tickets_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.auditoria_tickets_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.auditoria_tickets_id_seq OWNER TO postgres;

--
-- Name: auditoria_tickets_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.auditoria_tickets_id_seq OWNED BY public.auditoria_tickets.id;


--
-- Name: ausencias_tecnicos; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.ausencias_tecnicos (
    id bigint NOT NULL,
    tecnico_id bigint NOT NULL,
    desde date NOT NULL,
    hasta date NOT NULL,
    motivo character varying(200) DEFAULT ''::character varying NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ausencias_tecnicos_check CHECK ((hasta >= desde))
);


ALTER TABLE public.ausencias_tecnicos OWNER TO postgres;

--
-- Name: ausencias_tecnicos_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.ausencias_tecnicos_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.ausencias_tecnicos_id_seq OWNER TO postgres;

--
-- Name: ausencias_tecnicos_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.ausencias_tecnicos_id_seq OWNED BY public.ausencias_tecnicos.id;


--
-- Name: base_conocimiento; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.base_conocimiento (
    id bigint NOT NULL,
    titulo character varying(250) NOT NULL,
    categoria character varying(80),
    contenido text NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.base_conocimiento OWNER TO postgres;

--
-- Name: base_conocimiento_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.base_conocimiento_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.base_conocimiento_id_seq OWNER TO postgres;

--
-- Name: base_conocimiento_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.base_conocimiento_id_seq OWNED BY public.base_conocimiento.id;


--
-- Name: citas; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.citas (
    id bigint NOT NULL,
    ticket_id integer NOT NULL,
    tecnico_id bigint NOT NULL,
    fecha_inicio timestamp with time zone NOT NULL,
    duracion_min integer DEFAULT 60 NOT NULL,
    cuadrante character varying(12) NOT NULL,
    estado character varying(20) DEFAULT 'Agendada'::character varying NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    hora_llegada timestamp with time zone,
    hora_salida timestamp with time zone,
    CONSTRAINT citas_cuadrante_check CHECK (((cuadrante)::text = ANY ((ARRAY['Norte'::character varying, 'Sur'::character varying, 'Oriente'::character varying, 'Occidente'::character varying])::text[]))),
    CONSTRAINT citas_duracion_min_check CHECK (((duracion_min >= 15) AND (duracion_min <= 240)))
);


ALTER TABLE public.citas OWNER TO postgres;

--
-- Name: citas_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.citas_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.citas_id_seq OWNER TO postgres;

--
-- Name: citas_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.citas_id_seq OWNED BY public.citas.id;


--
-- Name: encuestas_satisfaccion; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.encuestas_satisfaccion (
    id bigint NOT NULL,
    ticket_id integer NOT NULL,
    usuario_id bigint,
    tipo character varying(10) NOT NULL,
    resuelto boolean NOT NULL,
    calificacion smallint,
    comentario text,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT encuestas_satisfaccion_calificacion_check CHECK (((calificacion >= 1) AND (calificacion <= 5))),
    CONSTRAINT encuestas_satisfaccion_tipo_check CHECK (((tipo)::text = ANY ((ARRAY['ia'::character varying, 'tecnico'::character varying])::text[])))
);


ALTER TABLE public.encuestas_satisfaccion OWNER TO postgres;

--
-- Name: encuestas_satisfaccion_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.encuestas_satisfaccion_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.encuestas_satisfaccion_id_seq OWNER TO postgres;

--
-- Name: encuestas_satisfaccion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.encuestas_satisfaccion_id_seq OWNED BY public.encuestas_satisfaccion.id;


--
-- Name: historial_chat; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.historial_chat (
    id integer NOT NULL,
    ticket_id integer NOT NULL,
    emisor character varying(20) NOT NULL,
    mensaje text NOT NULL,
    intento_actual integer,
    fecha_mensaje timestamp with time zone DEFAULT now(),
    metadata jsonb DEFAULT '{}'::jsonb NOT NULL
);


ALTER TABLE public.historial_chat OWNER TO postgres;

--
-- Name: historial_chat_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.historial_chat_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.historial_chat_id_seq OWNER TO postgres;

--
-- Name: historial_chat_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.historial_chat_id_seq OWNED BY public.historial_chat.id;


--
-- Name: resultados_visita; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.resultados_visita (
    id bigint NOT NULL,
    ticket_id integer NOT NULL,
    cita_id bigint,
    tecnico_id bigint NOT NULL,
    diagnostico text NOT NULL,
    trabajo_realizado text NOT NULL,
    repuestos text,
    resultado character varying(30) NOT NULL,
    observaciones text,
    hora_llegada timestamp with time zone,
    hora_salida timestamp with time zone DEFAULT now() NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT resultados_visita_resultado_check CHECK (((resultado)::text = ANY ((ARRAY['Resuelto'::character varying, 'Requiere nueva visita'::character varying, 'No resuelto'::character varying])::text[])))
);


ALTER TABLE public.resultados_visita OWNER TO postgres;

--
-- Name: resultados_visita_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.resultados_visita_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.resultados_visita_id_seq OWNER TO postgres;

--
-- Name: resultados_visita_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.resultados_visita_id_seq OWNED BY public.resultados_visita.id;


--
-- Name: sesiones_usuario; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.sesiones_usuario (
    id bigint NOT NULL,
    usuario_id bigint NOT NULL,
    token_hash character(64) NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    expira_en timestamp with time zone NOT NULL,
    revocado_en timestamp with time zone
);


ALTER TABLE public.sesiones_usuario OWNER TO postgres;

--
-- Name: sesiones_usuario_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.sesiones_usuario_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.sesiones_usuario_id_seq OWNER TO postgres;

--
-- Name: sesiones_usuario_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.sesiones_usuario_id_seq OWNED BY public.sesiones_usuario.id;


--
-- Name: tecnicos; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.tecnicos (
    id bigint NOT NULL,
    usuario_id bigint,
    nombre character varying(150) NOT NULL,
    correo character varying(254) NOT NULL,
    telefono character varying(30),
    cuadrante character varying(12) NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    hora_inicio smallint DEFAULT 8 NOT NULL,
    hora_fin smallint DEFAULT 17 NOT NULL,
    dias_laborales smallint[] DEFAULT '{1,2,3,4,5,6}'::smallint[] NOT NULL,
    CONSTRAINT tecnicos_cuadrante_check CHECK (((cuadrante)::text = ANY ((ARRAY['Norte'::character varying, 'Sur'::character varying, 'Oriente'::character varying, 'Occidente'::character varying])::text[]))),
    CONSTRAINT tecnicos_horario_check CHECK ((((hora_inicio >= 0) AND (hora_inicio <= 23)) AND ((hora_fin >= 1) AND (hora_fin <= 24)) AND (hora_fin > hora_inicio) AND (dias_laborales <@ '{1,2,3,4,5,6,7}'::smallint[]) AND (cardinality(dias_laborales) > 0)))
);


ALTER TABLE public.tecnicos OWNER TO postgres;

--
-- Name: tecnicos_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.tecnicos_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.tecnicos_id_seq OWNER TO postgres;

--
-- Name: tecnicos_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.tecnicos_id_seq OWNED BY public.tecnicos.id;


--
-- Name: tickets_soporte; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.tickets_soporte (
    id integer NOT NULL,
    nombre_completo character varying(150) NOT NULL,
    identificacion character varying(50) NOT NULL,
    correo character varying(150),
    telefono character varying(30),
    tipo_dispositivo character varying(100),
    descripcion_problema text NOT NULL,
    estado character varying(30) DEFAULT 'Pendiente'::character varying,
    fecha_creacion timestamp with time zone DEFAULT now(),
    direccion text,
    canal_origen character varying(20) DEFAULT 'web'::character varying NOT NULL,
    categoria character varying(30),
    nivel_impacto character varying(10),
    es_dano_fisico boolean,
    intentos_ia smallint DEFAULT 0 NOT NULL,
    tecnico_asignado_id bigint,
    fecha_visita timestamp with time zone,
    fecha_cierre timestamp with time zone,
    url_acta text,
    actualizado_en timestamp with time zone DEFAULT now() NOT NULL,
    usuario_id bigint,
    prioridad character varying(10),
    puntaje_prioridad smallint,
    motivo_prioridad character varying(120),
    fecha_limite_atencion timestamp with time zone,
    sla_notificado boolean DEFAULT false NOT NULL,
    acta_sha256 character(64),
    CONSTRAINT tickets_soporte_prioridad_check CHECK (((prioridad)::text = ANY ((ARRAY['Crítica'::character varying, 'Alta'::character varying, 'Media'::character varying, 'Baja'::character varying])::text[])))
);


ALTER TABLE public.tickets_soporte OWNER TO postgres;

--
-- Name: tickets_soporte_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.tickets_soporte_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.tickets_soporte_id_seq OWNER TO postgres;

--
-- Name: tickets_soporte_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.tickets_soporte_id_seq OWNED BY public.tickets_soporte.id;


--
-- Name: tokens_recuperacion; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.tokens_recuperacion (
    id bigint NOT NULL,
    usuario_id bigint NOT NULL,
    token_hash character(64) NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    expira_en timestamp with time zone NOT NULL,
    usado_en timestamp with time zone
);


ALTER TABLE public.tokens_recuperacion OWNER TO postgres;

--
-- Name: tokens_recuperacion_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.tokens_recuperacion_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.tokens_recuperacion_id_seq OWNER TO postgres;

--
-- Name: tokens_recuperacion_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.tokens_recuperacion_id_seq OWNED BY public.tokens_recuperacion.id;


--
-- Name: usuarios; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.usuarios (
    id bigint NOT NULL,
    nombre_completo character varying(150) NOT NULL,
    correo character varying(254) NOT NULL,
    identificacion character varying(50),
    telefono character varying(30),
    direccion text,
    rol character varying(20) DEFAULT 'cliente'::character varying NOT NULL,
    password_hash text,
    activo boolean DEFAULT true NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    cuadrante character varying(50),
    estado character varying(50) DEFAULT 'disponible'::character varying,
    actualizado_en timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.usuarios OWNER TO postgres;

--
-- Name: usuarios_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.usuarios_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.usuarios_id_seq OWNER TO postgres;

--
-- Name: usuarios_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.usuarios_id_seq OWNED BY public.usuarios.id;


--
-- Name: zonas; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.zonas (
    id integer NOT NULL,
    nombre character varying(12) NOT NULL,
    palabras_clave text DEFAULT ''::text NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.zonas OWNER TO postgres;

--
-- Name: zonas_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.zonas_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.zonas_id_seq OWNER TO postgres;

--
-- Name: zonas_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.zonas_id_seq OWNED BY public.zonas.id;


--
-- Name: auditoria_accesos id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.auditoria_accesos ALTER COLUMN id SET DEFAULT nextval('public.auditoria_accesos_id_seq'::regclass);


--
-- Name: auditoria_tickets id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.auditoria_tickets ALTER COLUMN id SET DEFAULT nextval('public.auditoria_tickets_id_seq'::regclass);


--
-- Name: ausencias_tecnicos id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.ausencias_tecnicos ALTER COLUMN id SET DEFAULT nextval('public.ausencias_tecnicos_id_seq'::regclass);


--
-- Name: base_conocimiento id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.base_conocimiento ALTER COLUMN id SET DEFAULT nextval('public.base_conocimiento_id_seq'::regclass);


--
-- Name: citas id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.citas ALTER COLUMN id SET DEFAULT nextval('public.citas_id_seq'::regclass);


--
-- Name: encuestas_satisfaccion id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.encuestas_satisfaccion ALTER COLUMN id SET DEFAULT nextval('public.encuestas_satisfaccion_id_seq'::regclass);


--
-- Name: historial_chat id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.historial_chat ALTER COLUMN id SET DEFAULT nextval('public.historial_chat_id_seq'::regclass);


--
-- Name: resultados_visita id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.resultados_visita ALTER COLUMN id SET DEFAULT nextval('public.resultados_visita_id_seq'::regclass);


--
-- Name: sesiones_usuario id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.sesiones_usuario ALTER COLUMN id SET DEFAULT nextval('public.sesiones_usuario_id_seq'::regclass);


--
-- Name: tecnicos id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tecnicos ALTER COLUMN id SET DEFAULT nextval('public.tecnicos_id_seq'::regclass);


--
-- Name: tickets_soporte id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tickets_soporte ALTER COLUMN id SET DEFAULT nextval('public.tickets_soporte_id_seq'::regclass);


--
-- Name: tokens_recuperacion id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tokens_recuperacion ALTER COLUMN id SET DEFAULT nextval('public.tokens_recuperacion_id_seq'::regclass);


--
-- Name: usuarios id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.usuarios ALTER COLUMN id SET DEFAULT nextval('public.usuarios_id_seq'::regclass);


--
-- Name: zonas id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.zonas ALTER COLUMN id SET DEFAULT nextval('public.zonas_id_seq'::regclass);


--
-- Data for Name: auditoria_accesos; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.auditoria_accesos (id, usuario_id, correo, evento, ip, creado_en) FROM stdin;
\.


--
-- Data for Name: auditoria_tickets; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.auditoria_tickets (id, ticket_id, actor, accion, estado_anterior, estado_nuevo, detalle, creado_en) FROM stdin;
\.


--
-- Data for Name: ausencias_tecnicos; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.ausencias_tecnicos (id, tecnico_id, desde, hasta, motivo, creado_en) FROM stdin;
\.


--
-- Data for Name: base_conocimiento; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.base_conocimiento (id, titulo, categoria, contenido, activo, creado_en) FROM stdin;
1	El equipo se calienta y se apaga solo	Hardware	1. Usa el equipo sobre una superficie dura y plana, nunca sobre cama o cojines. 2. Revisa que las rejillas de ventilación no estén tapadas. 3. Cierra programas pesados. 4. Si el ventilador hace mucho ruido o el equipo se apaga por calor con frecuencia, requiere limpieza interna por un técnico.	t	2026-10-24 21:24:53.503202-05
2	Un programa no abre o se cierra solo	Software	1. Reinicia el equipo. 2. Ejecuta el programa como administrador (clic derecho > Ejecutar como administrador). 3. Actualiza el programa a la última versión. 4. Si sigue fallando, desinstálalo y vuelve a instalarlo desde el sitio oficial.	t	2026-10-24 21:24:53.503202-05
3	La cámara no funciona en videollamadas	Software	1. Revisa que la cámara no tenga una tapa física o un interruptor apagado. 2. En Configuración > Privacidad > Cámara, permite el acceso a las aplicaciones. 3. Cierra otras aplicaciones que puedan estar usando la cámara. 4. En la aplicación de videollamada, elige la cámara correcta en la configuración.	t	2026-10-24 21:24:53.503202-05
4	No se escucha el sonido	Software	1. Revisa que el volumen no esté en silencio, tanto en Windows como en la aplicación. 2. Haz clic en el icono de sonido y elige el dispositivo de salida correcto (parlantes o audífonos). 3. Desconecta y vuelve a conectar los audífonos. 4. Ejecuta el solucionador de problemas de audio de Windows.	t	2026-10-24 21:24:53.503202-05
5	Atasco de papel en la impresora	Periféricos	1. Apaga la impresora y desconéctala. 2. Abre las tapas indicadas en el manual y retira el papel con cuidado, tirando en la dirección en que avanza. 3. Revisa que no queden pedazos. 4. Usa papel seco y sin arrugas, sin sobrecargar la bandeja. No uses objetos metálicos para retirar el papel.	t	2026-10-24 21:24:53.503202-05
6	El portátil no carga la batería	Hardware	1. Revisa que el cargador sea el original y que el indicador de carga se encienda. 2. Prueba en otra toma eléctrica. 3. Revisa que el conector no esté flojo ni dañado. 4. Apaga el equipo, desconéctalo 1 minuto y vuelve a conectarlo. 5. Si la batería se ve hinchada o el equipo se calienta mucho, desconéctalo y no lo uses: requiere técnico.	t	2026-10-24 21:24:53.503202-05
7	Pantallazo azul (error de Windows)	Software	1. Anota el código que aparece en la pantalla azul (por ejemplo, CRITICAL_PROCESS_DIED). 2. Reinicia y desconecta los dispositivos USB nuevos. 3. Si comenzó tras instalar un programa o controlador, desinstálalo. 4. Ejecuta Windows Update. 5. Si se repite varias veces, el caso requiere revisión técnica; informa el código.	t	2026-10-24 21:24:53.503202-05
8	Internet lento	Red	1. Haz una prueba de velocidad y compárala con el plan contratado. 2. Cierra descargas, actualizaciones o videos en otros dispositivos. 3. Reinicia el router. 4. Si es posible, conecta el equipo por cable para comparar. 5. Si la velocidad sigue baja en todos los equipos, comunícate con tu proveedor de internet.	t	2026-10-24 21:24:53.503202-05
9	El computador no enciende	Hardware	1. Verifica que el cargador o el cable de poder esté bien conectado a la toma y al equipo, y que la toma funcione (prueba con otro aparato). 2. En portátiles, si la batería es removible, retírala, desconecta el cargador, mantén presionado el botón de encendido 30 segundos, vuelve a conectar solo el cargador e intenta encender. 3. Observa si se encienden luces o ventiladores. Si no hay ninguna señal, el caso requiere revisión de un técnico.	t	2026-10-24 21:24:53.503202-05
10	Correo sospechoso o posible estafa (phishing)	Seguridad	No abras archivos adjuntos ni enlaces de correos inesperados. Revisa la dirección real del remitente. Ninguna entidad seria pide contraseñas o códigos por correo. Si ya ingresaste tu clave en un enlace sospechoso, cámbiala de inmediato y activa la verificación en dos pasos.	t	2026-10-24 21:24:53.503202-05
11	El mouse o touchpad no responde	Periféricos	1. Si es inalámbrico, cambia las pilas y vuelve a conectar el receptor USB. 2. Prueba otro puerto USB. 3. En portátiles, revisa la tecla de función que activa o desactiva el touchpad. 4. Reinicia el equipo.	t	2026-10-24 21:24:53.503202-05
12	Windows Update se queda detenido	Software	1. Espera al menos una hora: algunas actualizaciones tardan. 2. Reinicia el equipo y vuelve a buscar actualizaciones. 3. Ejecuta el solucionador de problemas de Windows Update. 4. Verifica que haya espacio libre suficiente en el disco.	t	2026-10-24 21:24:53.503202-05
13	La impresora no imprime	Periféricos	1. Verifica que la impresora esté encendida, con papel y sin luces de error. 2. Revisa que esté conectada (cable USB o la misma red wifi del equipo). 3. En Configuración > Impresoras, elige la impresora correcta como predeterminada. 4. Abre la cola de impresión, cancela los documentos atascados y vuelve a imprimir. 5. Reinicia la impresora y el equipo.	t	2026-10-24 21:24:53.503202-05
14	El wifi se desconecta a cada rato	Red	1. Acércate al router para descartar mala señal. 2. Reinicia el router. 3. En el Administrador de dispositivos, en el adaptador de red inalámbrica, desmarca la opción de apagar el dispositivo para ahorrar energía. 4. Actualiza el controlador del adaptador wifi. 5. Si solo falla un equipo y los demás no, el adaptador puede requerir revisión.	t	2026-10-24 21:24:53.503202-05
15	No hay espacio en el disco	Software	1. Abre Configuración > Sistema > Almacenamiento y usa el Sensor de almacenamiento para borrar archivos temporales. 2. Vacía la papelera de reciclaje. 3. Desinstala programas que no uses. 4. Mueve fotos y videos a un disco externo o a la nube.	t	2026-10-24 21:24:53.503202-05
16	El equipo está muy lento	Software	1. Reinicia el equipo (no solo suspender). 2. Abre el Administrador de tareas (Ctrl + Shift + Esc) y revisa qué programa usa más CPU, memoria o disco; ciérralo si no lo necesitas. 3. Desactiva programas de inicio innecesarios en la pestaña Inicio. 4. Verifica que haya al menos 15% de espacio libre en el disco. 5. Ejecuta Windows Update y un análisis del antivirus.	t	2026-10-24 21:24:53.503202-05
17	Posible virus o ventanas emergentes	Seguridad	1. Desconecta el equipo de internet si notas comportamiento extraño. 2. Ejecuta un análisis completo con el antivirus (Seguridad de Windows > Protección contra virus). 3. Desinstala programas que no reconozcas. 4. Revisa extensiones del navegador y elimina las desconocidas. 5. Cambia tus contraseñas desde otro dispositivo seguro. Si aparecen mensajes pidiendo pago para recuperar archivos, no pagues y solicita un técnico.	t	2026-10-24 21:24:53.503202-05
18	Se derramó líquido sobre el equipo	Hardware	Apaga el equipo de inmediato y desconéctalo de la corriente. Si es portátil y la batería es removible, retírala. Voltea el equipo para que escurra el líquido. No lo enciendas ni uses secador de pelo. Este caso requiere revisión técnica lo antes posible.	t	2026-10-24 21:24:53.503202-05
19	El teclado no funciona o escribe mal	Periféricos	1. Reinicia el equipo. 2. Si es un teclado USB o inalámbrico, cámbialo de puerto o revisa las pilas. 3. Revisa que no esté activado el bloqueo numérico o un idioma de teclado distinto (Windows + Espacio para cambiar). 4. Prueba con el teclado en pantalla para descartar falla del sistema.	t	2026-10-24 21:24:53.503202-05
20	No hay internet por wifi	Red	1. Verifica que el wifi esté activado (icono de red o tecla de modo avión desactivada). 2. Revisa si otros dispositivos tienen internet: si ninguno navega, reinicia el router desconectándolo 30 segundos. 3. En el equipo, olvida la red wifi y vuelve a conectarte escribiendo la clave. 4. Ejecuta el solucionador de problemas de red de Windows.	t	2026-10-24 21:24:53.503202-05
21	Pantalla negra pero el equipo enciende	Hardware	1. Sube el brillo con las teclas de función (Fn + tecla de sol). 2. Presiona Windows + Ctrl + Shift + B para reiniciar el controlador de video. 3. Conecta un monitor externo: si ahí se ve, la falla es de la pantalla. 4. Si nada se ve en ninguna pantalla, se requiere revisión técnica.	t	2026-10-24 21:24:53.503202-05
22	El monitor externo no da imagen	Periféricos	1. Revisa que el monitor esté encendido y que el cable (HDMI, DisplayPort) esté bien conectado en ambos extremos. 2. En el monitor, elige la entrada correcta con el botón Source/Input. 3. En el equipo presiona Windows + P y elige Duplicar o Extender. 4. Prueba con otro cable.	t	2026-10-24 21:24:53.503202-05
23	Olvidé la contraseña de Windows	Cuentas	Si usas una cuenta Microsoft, restablece la contraseña desde account.live.com/password/reset en otro dispositivo y luego inicia sesión con la nueva. Si es una cuenta local, usa las preguntas de seguridad que aparecen después de un intento fallido. Nunca compartas tu contraseña con nadie, tampoco con el soporte.	t	2026-10-24 21:24:53.503202-05
24	Recomendaciones de seguridad eléctrica	Seguridad	Si sientes olor a quemado, ves humo o chispas, o la batería está hinchada: desconecta el equipo de la corriente sin tocar partes calientes, aléjalo de materiales inflamables y no lo vuelvas a encender. Solicita un técnico. No abras el equipo ni intentes reparar la fuente o el cargador.	t	2026-10-24 21:24:53.503202-05
25	El celular no se conecta al computador por USB	Periféricos	1. Usa un cable que transfiera datos (algunos solo cargan). 2. Desbloquea el celular y, en la notificación USB, elige Transferencia de archivos. 3. Prueba otro puerto USB. 4. Reinicia ambos dispositivos.	t	2026-10-24 21:24:53.503202-05
\.


--
-- Data for Name: citas; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.citas (id, ticket_id, tecnico_id, fecha_inicio, duracion_min, cuadrante, estado, creado_en, hora_llegada, hora_salida) FROM stdin;
\.


--
-- Data for Name: encuestas_satisfaccion; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.encuestas_satisfaccion (id, ticket_id, usuario_id, tipo, resuelto, calificacion, comentario, creado_en) FROM stdin;
\.


--
-- Data for Name: historial_chat; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.historial_chat (id, ticket_id, emisor, mensaje, intento_actual, fecha_mensaje, metadata) FROM stdin;
\.


--
-- Data for Name: resultados_visita; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.resultados_visita (id, ticket_id, cita_id, tecnico_id, diagnostico, trabajo_realizado, repuestos, resultado, observaciones, hora_llegada, hora_salida, creado_en) FROM stdin;
\.


--
-- Data for Name: sesiones_usuario; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.sesiones_usuario (id, usuario_id, token_hash, creado_en, expira_en, revocado_en) FROM stdin;
\.


--
-- Data for Name: tecnicos; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.tecnicos (id, usuario_id, nombre, correo, telefono, cuadrante, activo, creado_en, hora_inicio, hora_fin, dias_laborales) FROM stdin;
1	10	Roberto Gómez	roberto.tecnico@empresa.com	3001111111	Norte	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
2	11	Andrea Salazar	andrea.tecnico@empresa.com	3002222222	Sur	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
3	12	Miguel Torres	miguel.tecnico@empresa.com	3003333333	Oriente	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
4	13	Diana Castillo	diana.tecnico@empresa.com	3004444444	Occidente	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
5	14	Jorge Vargas	jorge.tecnico@empresa.com	3005555555	Norte	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
6	15	Laura Mendoza	laura.tecnico@empresa.com	3006666666	Sur	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
7	16	Felipe Rojas	felipe.tecnico@empresa.com	3007777777	Oriente	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
8	17	Camila Rincón	camila.tecnico@empresa.com	3008888888	Occidente	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
9	18	Andrés Ruiz	andres.tecnico@empresa.com	3009999999	Norte	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
10	19	Valentina Castro	valentina.tecnico@empresa.com	3000000000	Sur	t	2026-10-24 17:18:55.679577-05	8	17	{1,2,3,4,5,6}
\.


--
-- Data for Name: tickets_soporte; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.tickets_soporte (id, nombre_completo, identificacion, correo, telefono, tipo_dispositivo, descripcion_problema, estado, fecha_creacion, direccion, canal_origen, categoria, nivel_impacto, es_dano_fisico, intentos_ia, tecnico_asignado_id, fecha_visita, fecha_cierre, url_acta, actualizado_en, usuario_id, prioridad, puntaje_prioridad, motivo_prioridad, fecha_limite_atencion, sla_notificado, acta_sha256) FROM stdin;
\.


--
-- Data for Name: tokens_recuperacion; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.tokens_recuperacion (id, usuario_id, token_hash, creado_en, expira_en, usado_en) FROM stdin;
\.


--
-- Data for Name: usuarios; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.usuarios (id, nombre_completo, correo, identificacion, telefono, direccion, rol, password_hash, activo, creado_en, cuadrante, estado, actualizado_en) FROM stdin;
6	Cliente Demo Uno	cliente1@ejemplo.com	1000000101	3000000101	Bogotá D.C.	cliente	\N	t	2026-10-23 11:53:42.261145-05	\N	disponible	2026-10-24 14:37:52.713067-05
8	Cliente Demo Dos	cliente2@ejemplo.com	1000000102	3000000102	Bogotá D.C.	cliente	$2a$10$VCDc29r.sab/v7YSXukTG.KuWJ0g76hZK.IVqz3NVzxnG7Qv7nDde	t	2026-10-23 12:06:59.24902-05	\N	disponible	2026-10-24 17:08:14.720838-05
10	Roberto Gómez	roberto.tecnico@empresa.com	1000000001	3001111111	\N	tecnico	$2a$10$pDcIdhB7n.W/owvVdOB82eHoHR4OfNNOwBr1YAzYFYk.av.BofBPO	t	2026-10-23 18:14:15.184281-05	Norte	disponible	2026-10-24 14:37:52.713067-05
11	Andrea Salazar	andrea.tecnico@empresa.com	1000000002	3002222222	\N	tecnico	$2a$10$iO.O5hWXqWH3LfmGwQYxQev9FXo584LxZRt3ot1xuh8JAkQyg.01m	t	2026-10-23 18:14:15.184281-05	Norte	disponible	2026-10-24 14:37:52.713067-05
12	Miguel Torres	miguel.tecnico@empresa.com	1000000003	3003333333	\N	tecnico	$2a$10$YXAmx6ZDtUxmxOTbTDAdQuJacS/rbrmomV7HwmpcnHdEVWitz7vH.	t	2026-10-23 18:14:15.184281-05	Sur	ocupado	2026-10-24 14:37:52.713067-05
13	Diana Castillo	diana.tecnico@empresa.com	1000000004	3004444444	\N	tecnico	$2a$10$/Y08TISNYALSS3rO5Pb9MupSKidUY4Ln28NrDmBnb5pf8DmQnxigm	t	2026-10-23 18:14:15.184281-05	Sur	disponible	2026-10-24 14:37:52.713067-05
14	Jorge Vargas	jorge.tecnico@empresa.com	1000000005	3005555555	\N	tecnico	$2a$10$40qcYyIJKEL1B/EXrmjlguj2BRrOai4VP2JrbfVDh0S7i69QlflSu	t	2026-10-23 18:14:15.184281-05	Sur	disponible	2026-10-24 14:37:52.713067-05
15	Laura Mendoza	laura.tecnico@empresa.com	1000000006	3006666666	\N	tecnico	$2a$10$ju8F9WS9f33cJh9yL4Dw6Omi4fXdqvhjHL.vouuVJr5xApIEwXIW.	t	2026-10-23 18:14:15.184281-05	Oriente	disponible	2026-10-24 14:37:52.713067-05
16	Felipe Rojas	felipe.tecnico@empresa.com	1000000007	3007777777	\N	tecnico	$2a$10$Z0HXkya7ga.glo.8oVzkXeAAiNBqhRonuY/vfOVhq7.mnB4t.zsia	t	2026-10-23 18:14:15.184281-05	Oriente	ocupado	2026-10-24 14:37:52.713067-05
17	Camila Rincón	camila.tecnico@empresa.com	1000000008	3008888888	\N	tecnico	$2a$10$TLQ8RIT4jpag66ViI8lszeeo6r8MJf1j3tZgeHO5wIyegPhWwFpCa	t	2026-10-23 18:14:15.184281-05	Occidente	disponible	2026-10-24 14:37:52.713067-05
18	Andrés Ruiz	andres.tecnico@empresa.com	1000000009	3009999999	\N	tecnico	$2a$10$9AfvaKXu5YxUA01Vk9fV4OfshIXM88fjrHhnw9zRecutQnhFkSyUa	t	2026-10-23 18:14:15.184281-05	Occidente	disponible	2026-10-24 14:37:52.713067-05
19	Valentina Castro	valentina.tecnico@empresa.com	1000000010	3000000000	\N	tecnico	$2a$10$sXCAwwdJjcHAdUpHCaJ1t.xCHsHB2kpoY33M408KAryuhP2VetBDO	t	2026-10-23 18:14:15.184281-05	Occidente	ocupado	2026-10-24 14:37:52.713067-05
23	Administrador Soporte	admin@ejemplo.com	1000000100	3000000100	\N	admin	$2a$10$VCDc29r.sab/v7YSXukTG.KuWJ0g76hZK.IVqz3NVzxnG7Qv7nDde	t	2026-10-24 17:24:13.70652-05	\N	disponible	2026-10-24 17:24:13.70652-05
24	Cliente Demo Tres	cliente3@ejemplo.com	1000000103	3000000103	\N	cliente	$2a$10$VCDc29r.sab/v7YSXukTG.KuWJ0g76hZK.IVqz3NVzxnG7Qv7nDde	t	2026-10-24 17:50:33.340967-05	\N	disponible	2026-10-24 17:50:33.340967-05
\.


--
-- Data for Name: zonas; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.zonas (id, nombre, palabras_clave, activo, creado_en) FROM stdin;
1	Norte	norte, suba, usaquen, chapinero, barrios unidos, teusaquillo	t	2026-10-24 21:25:39.546929-05
2	Sur	sur, usme, bosa, ciudad bolivar, tunjuelito, rafael uribe, antonio narino, puente aranda	t	2026-10-24 21:25:39.546929-05
3	Oriente	oriente, san cristobal, candelaria, santa fe, los martires	t	2026-10-24 21:25:39.546929-05
4	Occidente	occidente, engativa, fontibon, kennedy	t	2026-10-24 21:25:39.546929-05
\.


--
-- Name: auditoria_accesos_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.auditoria_accesos_id_seq', 19, true);


--
-- Name: auditoria_tickets_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.auditoria_tickets_id_seq', 48, true);


--
-- Name: ausencias_tecnicos_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.ausencias_tecnicos_id_seq', 1, false);


--
-- Name: base_conocimiento_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.base_conocimiento_id_seq', 25, true);


--
-- Name: citas_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.citas_id_seq', 3, true);


--
-- Name: encuestas_satisfaccion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.encuestas_satisfaccion_id_seq', 2, true);


--
-- Name: historial_chat_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.historial_chat_id_seq', 32, true);


--
-- Name: resultados_visita_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.resultados_visita_id_seq', 2, true);


--
-- Name: sesiones_usuario_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.sesiones_usuario_id_seq', 19, true);


--
-- Name: tecnicos_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.tecnicos_id_seq', 10, true);


--
-- Name: tickets_soporte_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.tickets_soporte_id_seq', 31, true);


--
-- Name: tokens_recuperacion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.tokens_recuperacion_id_seq', 1, true);


--
-- Name: usuarios_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.usuarios_id_seq', 24, true);


--
-- Name: zonas_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.zonas_id_seq', 8, true);


--
-- Name: auditoria_accesos auditoria_accesos_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.auditoria_accesos
    ADD CONSTRAINT auditoria_accesos_pkey PRIMARY KEY (id);


--
-- Name: auditoria_tickets auditoria_tickets_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.auditoria_tickets
    ADD CONSTRAINT auditoria_tickets_pkey PRIMARY KEY (id);


--
-- Name: ausencias_tecnicos ausencias_tecnicos_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.ausencias_tecnicos
    ADD CONSTRAINT ausencias_tecnicos_pkey PRIMARY KEY (id);


--
-- Name: base_conocimiento base_conocimiento_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.base_conocimiento
    ADD CONSTRAINT base_conocimiento_pkey PRIMARY KEY (id);


--
-- Name: citas citas_estado_check; Type: CHECK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE public.citas
    ADD CONSTRAINT citas_estado_check CHECK (((estado)::text = ANY ((ARRAY['Agendada'::character varying, 'Realizada'::character varying, 'Cancelada'::character varying, 'Reprogramada'::character varying, 'Completada'::character varying])::text[]))) NOT VALID;


--
-- Name: citas citas_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.citas
    ADD CONSTRAINT citas_pkey PRIMARY KEY (id);


--
-- Name: citas citas_tecnico_fecha_unica; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.citas
    ADD CONSTRAINT citas_tecnico_fecha_unica UNIQUE (tecnico_id, fecha_inicio);


--
-- Name: encuestas_satisfaccion encuestas_satisfaccion_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.encuestas_satisfaccion
    ADD CONSTRAINT encuestas_satisfaccion_pkey PRIMARY KEY (id);


--
-- Name: historial_chat historial_chat_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.historial_chat
    ADD CONSTRAINT historial_chat_pkey PRIMARY KEY (id);


--
-- Name: resultados_visita resultados_visita_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.resultados_visita
    ADD CONSTRAINT resultados_visita_pkey PRIMARY KEY (id);


--
-- Name: sesiones_usuario sesiones_usuario_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.sesiones_usuario
    ADD CONSTRAINT sesiones_usuario_pkey PRIMARY KEY (id);


--
-- Name: sesiones_usuario sesiones_usuario_token_hash_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.sesiones_usuario
    ADD CONSTRAINT sesiones_usuario_token_hash_key UNIQUE (token_hash);


--
-- Name: tecnicos tecnicos_correo_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tecnicos
    ADD CONSTRAINT tecnicos_correo_key UNIQUE (correo);


--
-- Name: tecnicos tecnicos_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tecnicos
    ADD CONSTRAINT tecnicos_pkey PRIMARY KEY (id);


--
-- Name: tecnicos tecnicos_usuario_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tecnicos
    ADD CONSTRAINT tecnicos_usuario_id_key UNIQUE (usuario_id);


--
-- Name: tickets_soporte tickets_soporte_canal_check; Type: CHECK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE public.tickets_soporte
    ADD CONSTRAINT tickets_soporte_canal_check CHECK (((canal_origen)::text = ANY ((ARRAY['web'::character varying, 'chat'::character varying, 'email'::character varying])::text[]))) NOT VALID;


--
-- Name: tickets_soporte tickets_soporte_estado_check; Type: CHECK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE public.tickets_soporte
    ADD CONSTRAINT tickets_soporte_estado_check CHECK (((estado)::text = ANY ((ARRAY['Pendiente'::character varying, 'En diagnóstico'::character varying, 'Resuelto IA'::character varying, 'Escalamiento pendiente'::character varying, 'Escalado nivel 2'::character varying, 'Pendiente de asignación'::character varying, 'Agendado'::character varying, 'En atención'::character varying, 'Pendiente de confirmación'::character varying, 'Cerrado'::character varying, 'Cancelado'::character varying])::text[]))) NOT VALID;


--
-- Name: tickets_soporte tickets_soporte_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tickets_soporte
    ADD CONSTRAINT tickets_soporte_pkey PRIMARY KEY (id);


--
-- Name: tokens_recuperacion tokens_recuperacion_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tokens_recuperacion
    ADD CONSTRAINT tokens_recuperacion_pkey PRIMARY KEY (id);


--
-- Name: tokens_recuperacion tokens_recuperacion_token_hash_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tokens_recuperacion
    ADD CONSTRAINT tokens_recuperacion_token_hash_key UNIQUE (token_hash);


--
-- Name: usuarios usuarios_correo_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.usuarios
    ADD CONSTRAINT usuarios_correo_key UNIQUE (correo);


--
-- Name: usuarios usuarios_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.usuarios
    ADD CONSTRAINT usuarios_pkey PRIMARY KEY (id);


--
-- Name: usuarios usuarios_rol_check; Type: CHECK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE public.usuarios
    ADD CONSTRAINT usuarios_rol_check CHECK (((rol)::text = ANY ((ARRAY['cliente'::character varying, 'tecnico'::character varying, 'admin'::character varying])::text[]))) NOT VALID;


--
-- Name: zonas zonas_nombre_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.zonas
    ADD CONSTRAINT zonas_nombre_key UNIQUE (nombre);


--
-- Name: zonas zonas_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.zonas
    ADD CONSTRAINT zonas_pkey PRIMARY KEY (id);


--
-- Name: accesos_correo_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX accesos_correo_idx ON public.auditoria_accesos USING btree (lower((correo)::text), creado_en DESC);


--
-- Name: accesos_fecha_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX accesos_fecha_idx ON public.auditoria_accesos USING btree (creado_en DESC);


--
-- Name: auditoria_ticket_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX auditoria_ticket_idx ON public.auditoria_tickets USING btree (ticket_id, creado_en);


--
-- Name: ausencias_tecnico_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX ausencias_tecnico_idx ON public.ausencias_tecnicos USING btree (tecnico_id, desde, hasta);


--
-- Name: base_conocimiento_fts_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX base_conocimiento_fts_idx ON public.base_conocimiento USING gin (to_tsvector('spanish'::regconfig, (((titulo)::text || ' '::text) || contenido)));


--
-- Name: citas_fecha_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX citas_fecha_idx ON public.citas USING btree (fecha_inicio);


--
-- Name: citas_tecnico_fecha_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX citas_tecnico_fecha_idx ON public.citas USING btree (tecnico_id, fecha_inicio) WHERE ((estado)::text = 'Agendada'::text);


--
-- Name: citas_ticket_agendada_uk; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX citas_ticket_agendada_uk ON public.citas USING btree (ticket_id) WHERE ((estado)::text = 'Agendada'::text);


--
-- Name: encuestas_fecha_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX encuestas_fecha_idx ON public.encuestas_satisfaccion USING btree (creado_en);


--
-- Name: encuestas_ticket_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX encuestas_ticket_idx ON public.encuestas_satisfaccion USING btree (ticket_id);


--
-- Name: historial_ticket_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX historial_ticket_idx ON public.historial_chat USING btree (ticket_id, fecha_mensaje);


--
-- Name: idx_citas_fecha_estado; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_citas_fecha_estado ON public.citas USING btree (fecha_inicio, estado);


--
-- Name: idx_historial_ticket_fecha; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_historial_ticket_fecha ON public.historial_chat USING btree (ticket_id, fecha_mensaje);


--
-- Name: idx_tecnicos_cuadrante_activo; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_tecnicos_cuadrante_activo ON public.tecnicos USING btree (cuadrante, activo);


--
-- Name: idx_tickets_estado_fecha; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_tickets_estado_fecha ON public.tickets_soporte USING btree (estado, fecha_creacion DESC);


--
-- Name: resultados_ticket_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX resultados_ticket_idx ON public.resultados_visita USING btree (ticket_id, creado_en DESC);


--
-- Name: sesiones_expira_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX sesiones_expira_idx ON public.sesiones_usuario USING btree (expira_en);


--
-- Name: sesiones_usuario_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX sesiones_usuario_idx ON public.sesiones_usuario USING btree (usuario_id);


--
-- Name: tecnicos_usuario_uk; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX tecnicos_usuario_uk ON public.tecnicos USING btree (usuario_id) WHERE (usuario_id IS NOT NULL);


--
-- Name: tickets_abiertos_sla_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX tickets_abiertos_sla_idx ON public.tickets_soporte USING btree (puntaje_prioridad DESC, fecha_limite_atencion) WHERE ((estado)::text <> ALL ((ARRAY['Cerrado'::character varying, 'Cancelado'::character varying, 'Resuelto IA'::character varying])::text[]));


--
-- Name: tickets_cierre_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX tickets_cierre_idx ON public.tickets_soporte USING btree (fecha_cierre) WHERE (fecha_cierre IS NOT NULL);


--
-- Name: tickets_correo_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX tickets_correo_idx ON public.tickets_soporte USING btree (lower((correo)::text));


--
-- Name: tickets_estado_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX tickets_estado_idx ON public.tickets_soporte USING btree (estado);


--
-- Name: tickets_fecha_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX tickets_fecha_idx ON public.tickets_soporte USING btree (fecha_creacion DESC);


--
-- Name: tickets_tecnico_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX tickets_tecnico_idx ON public.tickets_soporte USING btree (tecnico_asignado_id);


--
-- Name: tickets_usuario_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX tickets_usuario_idx ON public.tickets_soporte USING btree (usuario_id);


--
-- Name: usuarios_correo_lower_uk; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX usuarios_correo_lower_uk ON public.usuarios USING btree (lower((correo)::text));


--
-- Name: tickets_soporte tickets_actualizado_en; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER tickets_actualizado_en BEFORE UPDATE ON public.tickets_soporte FOR EACH ROW EXECUTE FUNCTION public.fijar_actualizado_en();


--
-- Name: tickets_soporte tickets_auditar_estado; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE CONSTRAINT TRIGGER tickets_auditar_estado AFTER UPDATE OF estado ON public.tickets_soporte DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((old.estado)::text IS DISTINCT FROM (new.estado)::text)) EXECUTE FUNCTION public.auditar_cambio_estado();


--
-- Name: tickets_soporte trg_auditar_estado_ticket; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_auditar_estado_ticket BEFORE UPDATE ON public.tickets_soporte FOR EACH ROW EXECUTE FUNCTION public.fn_auditar_estado_ticket();


--
-- Name: auditoria_accesos auditoria_accesos_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.auditoria_accesos
    ADD CONSTRAINT auditoria_accesos_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE SET NULL;


--
-- Name: auditoria_tickets auditoria_tickets_ticket_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.auditoria_tickets
    ADD CONSTRAINT auditoria_tickets_ticket_id_fkey FOREIGN KEY (ticket_id) REFERENCES public.tickets_soporte(id);


--
-- Name: ausencias_tecnicos ausencias_tecnicos_tecnico_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.ausencias_tecnicos
    ADD CONSTRAINT ausencias_tecnicos_tecnico_id_fkey FOREIGN KEY (tecnico_id) REFERENCES public.tecnicos(id) ON DELETE CASCADE;


--
-- Name: citas citas_tecnico_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.citas
    ADD CONSTRAINT citas_tecnico_id_fkey FOREIGN KEY (tecnico_id) REFERENCES public.tecnicos(id);


--
-- Name: citas citas_ticket_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.citas
    ADD CONSTRAINT citas_ticket_id_fkey FOREIGN KEY (ticket_id) REFERENCES public.tickets_soporte(id);


--
-- Name: encuestas_satisfaccion encuestas_satisfaccion_ticket_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.encuestas_satisfaccion
    ADD CONSTRAINT encuestas_satisfaccion_ticket_id_fkey FOREIGN KEY (ticket_id) REFERENCES public.tickets_soporte(id);


--
-- Name: encuestas_satisfaccion encuestas_satisfaccion_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.encuestas_satisfaccion
    ADD CONSTRAINT encuestas_satisfaccion_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id);


--
-- Name: historial_chat fk_ticket_historial; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.historial_chat
    ADD CONSTRAINT fk_ticket_historial FOREIGN KEY (ticket_id) REFERENCES public.tickets_soporte(id) ON DELETE CASCADE;


--
-- Name: tickets_soporte fk_tickets_tecnico; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tickets_soporte
    ADD CONSTRAINT fk_tickets_tecnico FOREIGN KEY (tecnico_asignado_id) REFERENCES public.tecnicos(id) NOT VALID;


--
-- Name: resultados_visita resultados_visita_cita_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.resultados_visita
    ADD CONSTRAINT resultados_visita_cita_id_fkey FOREIGN KEY (cita_id) REFERENCES public.citas(id);


--
-- Name: resultados_visita resultados_visita_tecnico_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.resultados_visita
    ADD CONSTRAINT resultados_visita_tecnico_id_fkey FOREIGN KEY (tecnico_id) REFERENCES public.tecnicos(id);


--
-- Name: resultados_visita resultados_visita_ticket_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.resultados_visita
    ADD CONSTRAINT resultados_visita_ticket_id_fkey FOREIGN KEY (ticket_id) REFERENCES public.tickets_soporte(id);


--
-- Name: sesiones_usuario sesiones_usuario_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.sesiones_usuario
    ADD CONSTRAINT sesiones_usuario_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;


--
-- Name: tecnicos tecnicos_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tecnicos
    ADD CONSTRAINT tecnicos_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id);


--
-- Name: tecnicos tecnicos_zona_fk; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tecnicos
    ADD CONSTRAINT tecnicos_zona_fk FOREIGN KEY (cuadrante) REFERENCES public.zonas(nombre) ON UPDATE CASCADE;


--
-- Name: tickets_soporte tickets_soporte_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tickets_soporte
    ADD CONSTRAINT tickets_soporte_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id);


--
-- Name: tokens_recuperacion tokens_recuperacion_usuario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tokens_recuperacion
    ADD CONSTRAINT tokens_recuperacion_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict RpQDqtIuQQaO5oaeR9kfZNY0KIWSZ1RvFdjm1syBU9uOlHfUEwmkmUkIxPoH2Rb

