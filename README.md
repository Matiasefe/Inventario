# Inventario

Interfaz de consulta del stock. Lee y guarda sobre el Excel que se abre desde la página. El archivo no está en este repositorio: usá el que descargaste del Google Sheet.

Ese libro tiene dos hojas:

- `Hoja1`: inventario, con las secciones Reparación, Diseño Gabeteros y Diseño Cajones.
- `efeTEST`: componentes necesarios para armar un equipo.

La opción **Cálculo de fabricación de equipos** usa `efeTEST` y calcula cuántos equipos completos se pueden armar con las cantidades actuales.

En las vistas de stock se puede seleccionar un componente y cambiar su cantidad. El cambio se escribe en la columna Cantidad del Excel.

## Uso

Abrí `index.html` en el navegador, tocá **Abrir Excel** y elegí el archivo descargado. En Chrome o Edge, al guardar, la app escribe el mismo archivo. `xlsx.full.min.js` tiene que estar en la misma carpeta que `index.html`.
