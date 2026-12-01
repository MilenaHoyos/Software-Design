# Plataforma de Soporte Técnico

Proyecto académico en grupo para la materia **Diseño de Software**. Es una plataforma web para gestionar solicitudes de soporte técnico: los clientes reportan fallas, un asistente con IA intenta diagnosticar el problema y, si no se resuelve, el caso se escala a un técnico con agenda y seguimiento.

## Funcionalidades

- **Portal de clientes:** registro, inicio de sesión, recuperación de contraseña y consulta de "Mis tickets".
- **Recepción de solicitudes:** formulario de reporte de fallas por tipo de dispositivo.
- **Chat de diagnóstico con IA:** guía al cliente con pasos de solución antes de escalar el caso.
- **Escalamiento y agenda:** asignación de técnicos por zona y horario, y programación de visitas.
- **Operación técnica:** ventana para técnicos con sus casos y registro del resultado de la visita.
- **Actas en PDF:** generación del acta de cada visita.
- **Base de conocimiento:** soluciones frecuentes por categoría.
- **Indicadores y trazabilidad:** tablero con métricas y auditoría de cada ticket.

## Tecnologías

| Capa | Herramientas |
|---|---|
| Página web | HTML, CSS, JavaScript |
| Servidor | Node.js, Express, Helmet, PDFKit |
| Automatización | n8n (7 flujos) |
| Base de datos | PostgreSQL |

## Estructura

```
database/   Respaldo de la base de datos PostgreSQL (con datos de prueba)
n8n/        Flujos de n8n exportados en JSON
pagina/     Servidor Node.js y la página web (carpeta public/)
```

### Flujos de n8n

| Archivo | Función |
|---|---|
| `01_recepcion_solicitudes.json` | Recibe y registra las solicitudes |
| `02_chat_diagnostico_ia.json` | Chat de diagnóstico con IA |
| `03_escalamiento_agenda.json` | Escala casos y agenda visitas |
| `04_portal_cuentas_cliente.json` | Registro, inicio de sesión y recuperación de cuenta |
| `05_tareas_programadas.json` | Tareas automáticas periódicas |
| `06_operacion_tecnica.json` | Gestión de casos por parte de los técnicos |
| `07_gestion_indicadores.json` | Indicadores y administración de técnicos |

## Cómo ejecutarlo

1. Restaurar la base de datos en PostgreSQL:
   ```bash
   psql -U postgres -d soporte_tecnico -f database/soporte_tecnico.sql
   ```
2. Importar los flujos de la carpeta `n8n/` en n8n y configurar la conexión a PostgreSQL.
3. Iniciar la página:
   ```bash
   cd pagina
   npm install
   npm start
   ```

La base de datos incluye solo datos de prueba (técnicos, zonas y base de conocimiento). Los usuarios de demostración usan la contraseña `Demo1234*`.
