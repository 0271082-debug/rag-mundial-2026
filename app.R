# Dashboard de chat sobre el Mundial 2026 (RAG local en R)
# Mario Abedrop Hemmer - Herramientas Computacionales
#
# INSTRUCCIONES
# 1. Abrir Ollama y tener los modelos: embeddinggemma y qwen3:1.7b
# 2. Una sola vez: install.packages(c("shiny", "bslib", "httr2"))
# 3. Abrir este archivo en RStudio y presionar "Run App".
# corpus.csv lo genera rag_mundial.Rmd y debe estar en la misma carpeta.

library(shiny)
library(bslib)

# ---- Conexión (igual que en rag_mundial.Rmd) ----
base <- "http://127.0.0.1:11434"
modelo_chat <- "qwen3:1.7b"
modelo_embedding <- "embeddinggemma"
solo_cpu <- TRUE
opciones <- if (solo_cpu) list(num_gpu = 0) else list()

ollama <- function(ruta, datos = NULL) {
  req <- httr2::request(paste0(base, ruta))
  req <- httr2::req_timeout(req, 600)
  if (!is.null(datos)) req <- httr2::req_body_json(req, datos)
  httr2::resp_body_json(httr2::req_perform(req), simplifyVector = TRUE)
}

embeddings <- function(textos) {
  datos <- list(model = modelo_embedding, input = as.list(textos))
  if (solo_cpu) datos$options <- opciones
  as.matrix(ollama("/api/embed", datos)$embeddings)
}

# ---- Corpus e índice ----
corpus <- read.csv("corpus.csv", fileEncoding = "UTF-8")
stopifnot(nrow(corpus) > 0, !anyDuplicated(corpus$id))
message("Preparando el índice de ", nrow(corpus), " fragmentos...")
indice <- embeddings(corpus$texto)

recuperar <- function(pregunta, k = 3L) {
  consulta <- as.numeric(embeddings(pregunta)[1, ])
  similitud <- drop(indice %*% consulta) /
    (sqrt(rowSums(indice^2)) * sqrt(sum(consulta^2)))
  filas <- head(order(similitud, decreasing = TRUE), k)
  resultado <- corpus[filas, , drop = FALSE]
  resultado$similitud <- similitud[filas]
  resultado
}

# ---- Reglas del modelo ----
frase_sin_evidencia <- "No hay evidencia suficiente en los fragmentos."
reglas <- c(
  "Usa solo los fragmentos.",
  "Cita los IDs entre corchetes.",
  "Termina siempre la respuesta con el ID del fragmento usado, por ejemplo: [RNK-GOLES].",
  "No inventes cifras ni uses conocimiento propio.",
  paste("Si falta evidencia, responde:", frase_sin_evidencia))

responder <- function(pregunta, fragmentos) {
  pasajes <- sprintf("[%s] %s\n%s", fragmentos$id, fragmentos$fuente, fragmentos$texto)
  respuesta <- ollama("/api/chat", list(
    model = modelo_chat, stream = FALSE, think = FALSE,
    options = c(list(temperature = 0, seed = 1), opciones),
    messages = list(
      list(role = "system", content = paste(reglas, collapse = " ")),
      list(role = "user", content = paste("Fragmentos", paste(pasajes, collapse = "\n\n"),
                                          "Pregunta", pregunta, sep = "\n")))))
  texto <- trimws(respuesta$message$content)
  if (grepl("No hay evidencia suficiente", texto, fixed = TRUE)) texto <- frase_sin_evidencia
  texto
}

# ---- Interfaz ----
ejemplos <- c(
  "¿Quién fue el máximo goleador del Mundial 2026?",
  "¿Qué portero hizo más atajadas en el Mundial 2026?",
  "¿Quién fue el mejor jugador según el índice estadístico de goles, asistencias, xG y participaciones?",
  "¿Qué jugador de posición defensa ejerció más presiones defensivas?",
  "¿Qué jugador hizo más remates de cabeza?",
  "¿Qué jugador recibió más faltas?",
  "¿Cuál fue el resultado de la final del Mundial 2026?",
  "¿Quién fue el mejor portero según el porcentaje estimado de atajadas?",
  "¿Por qué los conejos hablan?")

ui <- page_sidebar(
  title = "Chat del Mundial 2026 | Mario Abedrop Hemmer",
  theme = bs_theme(version = 5, primary = "#1f4e80"),
  sidebar = sidebar(
    width = 330,
    strong("Preguntas de ejemplo"),
    lapply(seq_along(ejemplos), function(i) {
      actionButton(paste0("ej", i), ejemplos[i], class = "btn-outline-primary btn-sm text-start")
    })),
  layout_columns(
    fill = FALSE,
    value_box("Selecciones", "48", theme = "primary"),
    value_box("Fragmentos de información", nrow(corpus), theme = "primary"),
    value_box("Fuente", "fifa.com", theme = "primary")),
  layout_columns(
    col_widths = c(7, 5),
    card(
      card_header("Chat"),
      card_body(uiOutput("historial"), min_height = "300px"),
      card_footer(
        textInput("pregunta", NULL, placeholder = "Escribe tu pregunta sobre el Mundial...", width = "100%"),
        actionButton("enviar", "Enviar", class = "btn-primary"),
        actionButton("limpiar", "Borrar chat", class = "btn-link"))),
    card(
      card_header("Fragmentos consultados en la última pregunta"),
      card_body(uiOutput("fuentes")))),
  # Enviar con la tecla Enter
  tags$script(HTML("document.addEventListener('keydown', function(e) {
    if (e.key === 'Enter' && e.target.id === 'pregunta') {
      Shiny.setInputValue('pregunta', e.target.value);
      document.getElementById('enviar').click();
    }
  });")))

server <- function(input, output, session) {
  mensajes <- reactiveVal(list())
  consultados <- reactiveVal(NULL)

  contestar <- function(p) {
    p <- trimws(p)
    if (!nzchar(p)) return(invisible())
    resultado <- tryCatch(
      withProgress(message = "Buscando en los datos de FIFA...", {
        f <- recuperar(p)
        list(f = f, r = responder(p, f))
      }),
      error = function(e) list(f = NULL, r = "No pude conectar con Ollama. Revisa que esté abierto."))
    mensajes(c(mensajes(), list(list(p = p, r = resultado$r))))
    consultados(resultado$f)
    updateTextInput(session, "pregunta", value = "")
  }

  observeEvent(input$enviar, contestar(input$pregunta))
  lapply(seq_along(ejemplos), function(i) {
    observeEvent(input[[paste0("ej", i)]], contestar(ejemplos[i]))
  })
  observeEvent(input$limpiar, {
    mensajes(list())
    consultados(NULL)
  })

  output$historial <- renderUI({
    if (!length(mensajes())) {
      return(p(class = "text-muted", "Haz una pregunta. Si no está en los datos, te lo diré."))
    }
    # Lo más reciente aparece arriba
    lapply(rev(mensajes()), function(m) {
      div(class = "mb-3",
          div(class = "d-flex justify-content-end",
              div(class = "bg-primary text-white rounded-3 p-2 mb-1", m$p)),
          div(class = "bg-light border rounded-3 p-2", style = "white-space: pre-wrap;", m$r))
    })
  })

  output$fuentes <- renderUI({
    f <- consultados()
    if (is.null(f)) return(p(class = "text-muted", "Aquí verás de dónde salió la respuesta."))
    lapply(seq_len(nrow(f)), function(i) {
      div(class = "mb-3",
          strong(f$id[i]), span(class = "text-muted", sprintf(" similitud %.3f", f$similitud[i])),
          div(f$texto[i]),
          div(class = "small text-muted text-break", f$fuente[i]))
    })
  })
}

shinyApp(ui, server)
