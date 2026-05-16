# Diagramas

Las fuentes editables están en formato draw.io (`.drawio`). Los PNG
exportados se ubican aquí mismo y se referencian desde los documentos
markdown.

| Archivo | Descripción |
|---|---|
| `topologia-red.drawio` / `.png` | Tres zonas (Host-Only, NAT, ITACNET) con flujos |
| `arquitectura-docker.drawio` / `.png` | Contenedores, volúmenes y red interna |
| `flujo-backup.drawio` / `.png` | Pipeline pg_dump → tar.gz → rotación |

## Cómo generar / actualizar

1. Abrir https://app.diagrams.net/ o draw.io desktop.
2. File → Open → seleccionar el `.drawio`.
3. Editar.
4. File → Save (sobre el mismo `.drawio`).
5. File → Export as → PNG → "Selection: Diagram" → resolución 2x → guardar
   junto al `.drawio` con el mismo nombre.

## Plantilla rápida (mientras se diseñan los `.drawio` finales)

Topología ASCII en `docs/red.md` ya cumple como diagrama provisional para
revisión interna; el `.png` definitivo se requiere para la entrega final.
