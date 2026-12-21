# Inventario

Interfaz de consulta del stock. El Excel de trabajo es `Stock-efe Electroncia.xlsx`, en la misma carpeta que `index.html`.

Ese libro tiene dos hojas:

- `Hoja1`: inventario, con las secciones Reparación, Diseño Gabeteros y Diseño Cajones.
- `efeTEST`: componentes necesarios para armar un equipo.

La opción **Cálculo de fabricación de equipos** usa `efeTEST` y calcula cuántos equipos completos se pueden armar con las cantidades actuales.

En las vistas de stock se puede seleccionar un componente y cambiar su cantidad. El cambio se escribe en la columna Cantidad del Excel.

## Uso en la carpeta compartida

Cada PC puede tener la carpeta de MEGA en una ruta distinta. El HTML no busca por esa ruta: durante la pantalla de carga busca `Stock-efe Electroncia.xlsx` en la misma carpeta.

En Windows, abrí **`Abrir inventario.bat`** o **`Abrir inventario.vbs`**. El inventario se abre en una ventana de Chrome y no queda una ventana negra. El HTML encuentra el Excel solo. Antes del menú pide un nombre y agrega una línea a `registro-ingresos.txt`, con la fecha, la hora y el nombre. Cada ingreso queda en el registro, también si hay varios en el mismo día. Al guardar una cantidad, se actualiza el Excel de esa carpeta. Al cerrar esa ventana de Chrome, el inventario se detiene. **`Cerrar inventario.bat`** también lo detiene.

Si se abre `index.html` directo con doble clic, Chrome no deja leer el Excel de la carpeta. En ese caso el HTML avisa en la pantalla de carga. `xlsx.full.min.js` tiene que estar junto al HTML.
