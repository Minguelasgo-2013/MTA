MIGUELASGO THIEF AUTO - versión preparada para GitHub Pages

QUÉ HACE
- Conserva el proyecto Godot original.
- Cambia el renderizador Forward+ por GL Compatibility, necesario para exportar a Web en Godot 4.
- Incluye un preset de exportación Web.
- Incluye una GitHub Action que descarga Godot 4.7.2 y sus plantillas, exporta el juego y lo publica en GitHub Pages.

CÓMO PUBLICARLO
1. Crea un repositorio nuevo en GitHub (por ejemplo: miguelasgo-thief-auto).
2. Sube TODO el contenido de esta carpeta a la raíz del repositorio. Deben quedar project.godot y main.tscn directamente en la raíz.
3. En GitHub, abre Settings > Pages.
4. En Build and deployment > Source, selecciona "GitHub Actions".
5. Abre la pestaña Actions y espera a que termine "Exportar y publicar MIGUELASGO THIEF AUTO".
6. Cuando aparezca en verde, abre Settings > Pages: GitHub mostrará la URL pública del juego.

Si la acción falla, abre Actions, entra en la ejecución roja y comparte el registro del paso que falló para corregirlo.

CONTROLES DEL JUEGO
WASD mover, SHIFT correr, ESPACIO saltar, ratón cámara.
Clic izq disparar, clic der apuntar, 1 puños, 2 pistola.
F subir/bajar del coche, H claxon, R radio.
En coche: W/S acelerar-frenar, A/D girar, ESPACIO freno de mano.

NOTA
La exportación depende de que GitHub Actions pueda descargar Godot y de que GitHub Pages esté habilitado en el repositorio. Este paquete está preparado, pero no se ha podido ejecutar aquí el exportador de Godot para verificar la compilación final.
