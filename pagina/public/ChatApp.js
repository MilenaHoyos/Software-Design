// ==========================================
// Patrón Factory: fábrica de burbujas del chat
// (analogía de clase: le pides el plato al mesero y la cocina sabe cómo hacerlo)
// Agregar un tipo nuevo (p. ej. "sistema") = una entrada nueva en TIPOS.
// ==========================================
const FabricaMensajes = (() => {
    const CABECERA_IA = `
        <div class="ai-header">
            <span class="ai-icon">✨</span><span>IA Soporte:</span>
        </div>`;

    const TIPOS = {
        usuario: (texto) => ({
            clase: "message user-message",
            html: `<div class="message-bubble"><div class="ai-body"><p>${escapeHtml(texto)}</p></div></div>`,
        }),
        ia: (texto) => ({
            clase: "message ai-message",
            html: `<div class="message-bubble">${CABECERA_IA}<div class="ai-body"><p>${formatearTextoIA(texto)}</p></div></div>`,
        }),
        cargando: () => ({
            clase: "message ai-message",
            html: `<div class="message-bubble">${CABECERA_IA}<div class="ai-body">
                <div class="typing-indicator"><span class="typing-dot"></span><span class="typing-dot"></span><span class="typing-dot"></span></div>
            </div></div>`,
        }),
    };

    return Object.freeze({
        crear(tipo, texto = "", id = null) {
            const plantilla = TIPOS[tipo];
            if (!plantilla) throw new Error(`Tipo de mensaje no soportado: ${tipo}`);
            const { clase, html } = plantilla(texto);
            const div = document.createElement("div");
            div.className = clase;
            if (id) div.id = id;
            div.innerHTML = html;
            return div;
        },
    });
})();

document.addEventListener("DOMContentLoaded", async () => {
    const usuario = requerirSesion();
    if (!usuario) return;
    prepararMenu(usuario);

    const chatInput = document.getElementById("chat-input");
    const sendBtn = document.getElementById("send-btn");
    const chatMessages = document.getElementById("chat-messages");
    const welcomeScreen = document.getElementById("welcome-screen");
    const welcomeTexto = document.getElementById("welcome-texto");
    const escalationFormContainer = document.getElementById("escalation-form-container");
    const humanEscalationForm = document.getElementById("human-escalation-form");
    const btnNuevoChat = document.getElementById("btn-nuevo-chat");

    // Estados en los que el caso ya está con el equipo técnico: el chat sigue abierto
    // en "modo seguimiento" (los mensajes quedan en el caso para el técnico).
    const ESTADOS_CON_TECNICO = ["Escalado nivel 2", "Pendiente de asignación", "Agendado", "En atención", "Pendiente de confirmación"];

    // El ticket llega en la URL (chatVen.html?ticket=12) o queda del último que se abrió.
    // Con ?nuevo=1 (o sin ningún ticket) el caso se crea con el primer mensaje del chat.
    const parametros = new URLSearchParams(window.location.search);
    const chatNuevo = parametros.has("nuevo") || (!parametros.get("ticket") && !leerLocal("ticket_id"));
    let currentTicketId = chatNuevo ? "" : (parametros.get("ticket") || leerLocal("ticket_id"));
    let procesando = false;
    let contadorMensajes = 0;

    if (chatNuevo) {
        welcomeTexto.textContent = "Cuéntame qué le pasa a tu equipo o servicio y te ayudo a solucionarlo.";
        chatInput.focus();
    } else {
        escribirLocal("ticket_id", currentTicketId);
        await cargarTicket();
    }

    // ==========================================
    // Carga inicial del ticket y su historial
    // ==========================================
    async function cargarTicket() {
        const detalle = await llamarApi("portal", { accion: "detalle_ticket", ticket_id: currentTicketId });
        if (!detalle.success) {
            welcomeTexto.textContent = detalle.message || "No se pudo cargar el ticket.";
            bloquearChat("No disponible");
            return;
        }
        const ticket = detalle.data;
        document.getElementById("chat-ticket-prioridad").innerHTML = etiquetaPrioridad(ticket.prioridad);
        actualizarCabecera(ticket.estado, ticket.intentos_ia);

        const historial = ticket.historial || [];
        if (historial.length) {
            mostrarMensajes();
            historial.forEach((h) => (h.emisor === "usuario" ? appendUserMessage(h.mensaje) : appendAiMessage(h.mensaje)));
        } else {
            welcomeTexto.textContent = "Escribe tu consulta o describe el inconveniente para comenzar.";
        }

        if (ESTADOS_FINALES.includes(ticket.estado)) {
            appendAiMessage(`Este caso ya está finalizado (${ticket.estado}). Si tienes un problema nuevo, abre una nueva consulta.`);
            bloquearChat("Conversación finalizada.");
            if (ticket.encuesta_pendiente) mostrarEncuesta();
        } else if (ticket.estado === "Escalamiento pendiente") {
            triggerHumanEscalation();
        } else if (ESTADOS_CON_TECNICO.includes(ticket.estado)) {
            const visita = ticket.fecha_visita ? ` Visita programada: ${formatearFecha(ticket.fecha_visita)}.` : "";
            appendAiMessage(`Tu caso está con el equipo técnico (estado: **${ticket.estado}**).${visita}\nSi quieres agregar información, escríbela aquí y quedará en el caso para el técnico.`);
            modoSeguimiento();
        } else if (!historial.length && ticket.descripcion_problema) {
            // Ticket creado por otro canal (correo): la descripción es el primer mensaje para la IA
            mostrarMensajes();
            appendUserMessage(ticket.descripcion_problema);
            sendRequestToN8n(ticket.descripcion_problema);
        }
    }

    // Primer mensaje de un chat nuevo: crea el caso (flujo 01, canal "chat") y luego lo envía a la IA
    async function crearCasoDesdeChat(texto) {
        procesando = true;
        chatInput.disabled = true;
        sendBtn.disabled = true;
        const cargandoId = appendAiMessage("", true);
        const r = await llamarApi("solicitudes", { canal: "chat", descripcion: texto });
        document.getElementById(cargandoId)?.remove();
        procesando = false;
        chatInput.disabled = false;
        sendBtn.disabled = false;
        if (!r.success || !r.ticket_id) {
            appendAiMessage(r.message || "No se pudo crear tu caso. Intenta de nuevo.");
            chatInput.focus();
            return;
        }
        currentTicketId = String(r.ticket_id);
        escribirLocal("ticket_id", currentTicketId);
        history.replaceState(null, "", `chatVen.html?ticket=${currentTicketId}`);
        document.getElementById("chat-ticket-prioridad").innerHTML = etiquetaPrioridad(r.prioridad);
        actualizarCabecera("Pendiente", 0);
        sendRequestToN8n(texto);
    }

    // Saludos o mensajes muy cortos antes de abrir el caso: se responden aquí mismo,
    // sin crear un ticket vacío (el flujo 01 pide al menos 10 caracteres de descripción).
    function esSaludo(texto) {
        const t = texto.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z\s]/g, "").trim();
        return texto.length < 10 || /^(hola|buen(os|as)? (dias|tardes|noches)|buenas|hey|saludos|que tal|ayuda|necesito ayuda)( \w+)?$/.test(t);
    }

    // ==========================================
    // Envío de mensajes
    // ==========================================
    function handleSendMessage() {
        const text = chatInput.value.trim();
        if (text === "" || procesando) return;
        mostrarMensajes();
        appendUserMessage(text);
        chatInput.value = "";
        if (!currentTicketId) {
            if (esSaludo(text)) {
                appendAiMessage(`¡Hola${usuario.nombre ? ", " + usuario.nombre.split(" ")[0] : ""}! 👋 Cuéntame con un poco de detalle qué problema tienes (qué equipo es y qué está pasando) y lo revisamos juntos.`);
                chatInput.focus();
                return;
            }
            crearCasoDesdeChat(text);
        } else {
            sendRequestToN8n(text);
        }
    }

    sendBtn.addEventListener("click", handleSendMessage);
    chatInput.addEventListener("keypress", (e) => {
        if (e.key === "Enter") handleSendMessage();
    });

    // Flujo 02 de n8n: la IA conversa, detecta si el cliente dice que ya funcionó
    // (cierra el caso) o si no se pudo resolver / pide un técnico (escala).
    // extra = { accion: "reagendar", fecha_inicio } cuando el cliente elige un horario ofrecido
    async function sendRequestToN8n(userMessage, extra = {}) {
        procesando = true;
        chatInput.disabled = true;
        sendBtn.disabled = true;
        const loadingId = appendAiMessage("", true);

        const data = await llamarApi("chat", { ticket_id: currentTicketId, mensaje: userMessage, accion: "mensaje", ...extra });

        document.getElementById(loadingId)?.remove();
        procesando = false;
        chatInput.disabled = false;
        sendBtn.disabled = false;
        const aiText = data.message || "No se recibió respuesta del servidor.";

        if (data.status === "success") {
            actualizarCabecera("En diagnóstico", data.intentos_usados);
            appendAiMessage(aiText);
            chatInput.focus();
        } else if (data.status === "escalar") {
            actualizarCabecera("Escalamiento pendiente");
            appendAiMessage(aiText);
            triggerHumanEscalation();
        } else if (data.status === "closed") {
            if (data.estado) actualizarCabecera(data.estado);
            appendAiMessage(aiText);
            bloquearChat("Conversación finalizada.");
            if (data.encuesta) mostrarEncuesta();
        } else if (data.status === "reagendar") {
            // La IA ofrece horarios libres del técnico: el cliente elige uno
            if (data.estado) actualizarCabecera(data.estado);
            const id = appendAiMessage(aiText);
            mostrarHorarios(id, data.opciones || []);
            modoSeguimiento();
        } else if (data.status === "reagendado" || data.status === "reagendar_error") {
            // la tarjeta de "Visita agendada" mostraría la fecha anterior
            if (data.status === "reagendado") escalationFormContainer.style.display = "none";
            actualizarCabecera(data.estado || "Agendado");
            appendAiMessage(aiText);
            modoSeguimiento();
            chatInput.focus();
        } else if (data.status === "seguimiento" || data.status === "escalated") {
            if (data.estado) actualizarCabecera(data.estado);
            appendAiMessage(aiText);
            modoSeguimiento();
        } else {
            // continue o errores: se muestra el mensaje y se deja escribir
            appendAiMessage(aiText);
            chatInput.focus();
        }
    }

    // ==========================================
    // Escalamiento a soporte humano (flujo 03)
    // ==========================================
    function triggerHumanEscalation() {
        bloquearChat("Completa los datos de la visita para continuar.");
        escalationFormContainer.style.display = "block";
        setTimeout(() => escalationFormContainer.scrollIntoView({ behavior: "smooth" }), 300);
    }

    humanEscalationForm.addEventListener("submit", async (e) => {
        e.preventDefault();
        const boton = document.getElementById("esc-enviar");
        boton.disabled = true;
        boton.textContent = "Ubicando tu zona y buscando técnico...";

        // La zona (cuadrante) la deduce la IA en el flujo 03 a partir de la dirección
        const resultado = await llamarApi("logistica", {
            ticket_id: currentTicketId,
            telefono: document.getElementById("esc-phone").value,
            direccion: document.getElementById("esc-direccion").value,
        });

        if (resultado.success) {
            let titulo = "✅ ¡Datos enviados con éxito!";
            if (resultado.status === "appointment_scheduled") titulo = "✅ ¡Visita agendada!";
            else if (resultado.status === "escalated_level_2") titulo = "✅ ¡Especialista Nivel 2 asignado!";

            escalationFormContainer.innerHTML = `
                <div style="text-align: center; padding: 20px; color: #21633c;">
                    <h3 style="margin-top: 0;">${titulo}</h3>
                    <p style="margin-bottom: 12px;">${escapeHtml(resultado.message)}</p>
                    <a href="misTickets.html" style="color: var(--accent-color);">Ver mis tickets</a>
                </div>`;
            const estado = resultado.estado || (resultado.status === "appointment_scheduled" ? "Agendado" : "Pendiente de asignación");
            actualizarCabecera(estado);
            appendAiMessage(`${resultado.message}\nSi quieres agregar algo para el técnico, puedes seguir escribiendo aquí.`);
            modoSeguimiento();
            return;
        }
        mostrarAviso(document.getElementById("esc-aviso"), resultado.message || "Hubo un error al enviar tus datos. Inténtalo de nuevo.");
        boton.disabled = false;
        boton.textContent = "Enviar a Soporte Humano";
    });

    function mostrarEncuesta() {
        const zona = document.getElementById("encuesta-chat");
        zona.hidden = false;
        pintarEncuesta(zona, currentTicketId, {
            titulo: "¿Cómo te fue con el asistente?",
            alTerminar: (r) => {
                if (r.status === "reopened") {
                    // El cliente dijo que no se resolvió: se reabre y se pide la visita
                    actualizarCabecera("Escalamiento pendiente");
                    triggerHumanEscalation();
                }
            },
        });
        setTimeout(() => zona.scrollIntoView({ behavior: "smooth" }), 300);
    }

    // ==========================================
    // Utilidades de la interfaz
    // ==========================================
    function actualizarCabecera(estado, intentos) {
        document.getElementById("chat-ticket-info").hidden = false;
        document.getElementById("chat-ticket-num").textContent = `#${currentTicketId}`;
        document.getElementById("chat-ticket-estado").innerHTML = etiquetaEstado(estado);
        const intentosEl = document.getElementById("chat-intentos");
        if (intentos !== undefined) intentosEl.textContent = `Soluciones propuestas: ${intentos} de 3`;
        if (!["Pendiente", "En diagnóstico"].includes(estado)) intentosEl.textContent = "";
        btnNuevoChat.hidden = ["Pendiente", "En diagnóstico"].includes(estado);
    }

    function mostrarMensajes() {
        if (welcomeScreen.style.display !== "none") {
            welcomeScreen.style.display = "none";
            chatMessages.style.display = "flex";
        }
    }

    function bloquearChat(texto) {
        chatInput.disabled = true;
        sendBtn.disabled = true;
        chatInput.placeholder = texto;
    }

    function modoSeguimiento() {
        chatInput.disabled = false;
        sendBtn.disabled = false;
        chatInput.placeholder = "Escribe un mensaje para el técnico o pregunta por tu caso...";
    }

    // Las burbujas se piden a la fábrica: aquí solo se dice QUÉ tipo se quiere.
    function appendUserMessage(message) {
        chatMessages.appendChild(FabricaMensajes.crear("usuario", message));
        scrollToBottom();
    }

    function appendAiMessage(text, cargando = false) {
        const messageId = `ai-msg-${Date.now()}-${contadorMensajes++}`;
        chatMessages.appendChild(FabricaMensajes.crear(cargando ? "cargando" : "ia", text, messageId));
        scrollToBottom();
        return messageId;
    }

    // Botones con los horarios libres debajo del mensaje de la IA
    function mostrarHorarios(mensajeId, opciones) {
        if (!opciones.length) return;
        const cuerpo = document.querySelector(`#${mensajeId} .ai-body`);
        const zona = document.createElement("div");
        zona.className = "opciones-horario";
        opciones.forEach((o, i) => {
            const b = document.createElement("button");
            b.type = "button";
            b.className = "opcion-horario";
            b.textContent = `${i + 1}. ${o.etiqueta}`;
            b.addEventListener("click", () => {
                if (procesando) return;
                zona.querySelectorAll("button").forEach((x) => { x.disabled = true; });
                b.classList.add("elegida");
                const texto = `Elijo el ${o.etiqueta}`;
                mostrarMensajes();
                appendUserMessage(texto);
                sendRequestToN8n(texto, { accion: "reagendar", fecha_inicio: o.inicio });
            });
            zona.appendChild(b);
        });
        cuerpo.appendChild(zona);
        scrollToBottom();
    }

    function scrollToBottom() {
        chatMessages.scrollTo({ top: chatMessages.scrollHeight, behavior: "smooth" });
    }
});
