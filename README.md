# Inventario

Interfaz de consulta del stock. Lee y guarda sobre el archivo Excel `inventario.xlsx`.

El libro tiene dos hojas:

- `Hoja1`: inventario, con las secciones Reparación, Diseño Gabeteros y Diseño Cajones.
- `efeTEST`: componentes necesarios para armar un equipo.

La opción **Cálculo de fabricación de equipos** usa `efeTEST` y calcula cuántos equipos completos se pueden armar con las cantidades actuales.

En las vistas de stock se puede seleccionar un componente y cambiar su cantidad. El cambio se escribe en la columna Cantidad del Excel.

## Uso

Si abrís `index.html` directamente en el navegador, usá **Abrir Excel** y elegí `inventario.xlsx`. En Chrome o Edge, al guardar, la app escribe el mismo archivo.

Si la página se sirve desde una carpeta o un servidor, carga `inventario.xlsx` sola. Cuando el archivo no se abrió desde el disco, al guardar se descarga el Excel actualizado: reemplazá el archivo para conservar el cambio.

`xlsx.full.min.js` tiene que estar en la misma carpeta que `index.html`.
