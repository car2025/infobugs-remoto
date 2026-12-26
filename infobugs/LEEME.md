# Infobugs Soporte para Windows

Esta rama (`infobugs`) es RustDesk 1.5.5 con la configuración de Infobugs incorporada dentro del programa.

## Qué se puede editar sin programar

| Archivo | Para qué sirve |
|---|---|
| `infobugs/textos.json` | Los textos que ve el usuario (a la izquierda va la clave original, a la derecha tu texto). |
| `infobugs/config_soporte.json` | Ajustes de la versión **Soporte** (atención puntual, sin instalar, el cliente acepta con un clic). |
| `infobugs/config_contrato.json` | Ajustes de la versión **Contrato** (se instala como servicio; el técnico entra con la contraseña permanente del equipo). |

Para editar: abre el archivo en GitHub, pulsa el lápiz ✏️, cambia el texto y pulsa **Commit changes**.
Al guardar se compila solo. Tarda unos 60 minutos.

## Dónde quedan los instaladores

Pestaña **Releases**, en la publicación **Infobugs para Windows (ultima compilacion)**:
- `Infobugs-Soporte.exe`
- `Infobugs-Contrato.exe`

Para compilar a mano: pestaña **Actions**, luego **Compilar Infobugs para Windows** y **Run workflow**.

## Versión para Linux

La acción **Compilar Infobugs para Linux** genera la versión **Soporte** para equipos de 64 bits:
- `Infobugs-Soporte.deb`: Ubuntu, Debian y Mint. Se instala y aparece en el menú como **Infobugs Soporte**.
- `Infobugs-Soporte.AppImage`: las demás distribuciones. Se abre sin instalar (antes hay que marcarlo como ejecutable).

Usa los mismos `textos.json` y `config_soporte.json`. No instala ningún servicio: el equipo solo recibe ayuda mientras Infobugs está abierto.
La carpeta `infobugs/linux/` tiene el armado del paquete y la prueba automática de conexión.

## Reglas para no romper nada

- Las comillas y las comas de los archivos .json son obligatorias. Si la compilación falla, revisa que no falte ninguna.
- No cambies las claves de la izquierda en `textos.json`. Para buscar otras claves, mira `src/lang/es.rs`.
- Las claves que empiezan con `_` son comentarios.
- No pongas contraseñas en estos archivos, porque el repositorio es público.
- `allow-auto-update` debe quedar en `"N"`. Si no, el programa se reemplazaría por el RustDesk normal.

## Licencia

RustDesk es software libre con licencia AGPL-3.0, y este código modificado se publica bajo la misma licencia.
