# RAG local en R: chat sobre la Copa Mundial 2026

**Mario Abedrop Hemmer** · Herramientas Computacionales

Sistema que responde preguntas sobre el Mundial 2026 usando como fuente datos copiados de fifa.com.
Busca los fragmentos más parecidos a la pregunta y un modelo local responde solo con ellos.
Si no encuentra evidencia, tiene la instrucción de decirlo (no es infalible).

## Archivos

| Archivo | Contenido |
|---|---|
| `app.R` | Dashboard de chat (Shiny) |
| `rag_mundial.Rmd` | Código, preguntas, evaluación y conclusiones |
| `rag_mundial.html` | El documento ya ejecutado (descargar y abrir en el navegador) |
| `corpus.csv` | Fragmentos de información |
| `resultados.csv` | Evaluación de las preguntas |
| `datos/` | Tablas copiadas de FIFA |

## Cómo ejecutarlo

Se necesitan R, RStudio y [Ollama](https://ollama.com).

En la terminal:

```bash
ollama pull embeddinggemma
ollama pull qwen3:1.7b
```

En la consola de R:

```r
install.packages(c("httr2", "shiny", "bslib", "rmarkdown", "knitr"))
```

Con Ollama abierto:

- **Chat:** abrir `app.R` en RStudio y presionar **Run App**.
- **Documento:** abrir `rag_mundial.Rmd` y presionar **Knit**.

Los modelos corren en el procesador (`solo_cpu <- TRUE`). Se puede cambiar a `FALSE` para usar la tarjeta gráfica.

## Alcance y límites

- Los datos son los consultados en fifa.com el 2 y 3 de diciembre de 2026.
- De jugadores solo se incluyen los primeros lugares y algunos destacados.
- El índice de mejor jugador y el porcentaje estimado de atajadas son cálculos propios, no cifras de FIFA.
- El porcentaje estimado supone que el portero jugó todos los partidos de su selección.
- Cada pregunta del chat es independiente.
