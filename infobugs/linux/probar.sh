#!/usr/bin/env bash
# Prueba de punta a punta en un equipo de GitHub: abre Infobugs, verifica que se registre en el
# servidor y que un RustDesk normal (el del tecnico) pueda entrar cuando se pulsa "Permitir".
# Uso: probar.sh <comando de Infobugs> <carpeta de capturas>
set -uo pipefail
infobugs=$1
capturas=$(realpath -m "$2")
mkdir -p "$capturas"
servidor=$(python3 -c 'import json;print(json.load(open("infobugs/config_soporte.json"))["override-settings"]["custom-rendezvous-server"])')
clave=$(python3 -c 'import json;print(json.load(open("infobugs/config_soporte.json"))["override-settings"]["key"])')

pantalla() { DISPLAY=$1 import -window root "$capturas/$2.png"; }
falla() { echo "::error::$1"; pantalla :91 falla-cliente; pantalla :92 falla-tecnico; cat "$capturas"/*.log | tail -80; exit 1; }

Xvfb :91 -screen 0 1280x800x24 & Xvfb :92 -screen 0 1280x800x24 &
sleep 2
DISPLAY=:91 openbox & DISPLAY=:92 openbox &
DISPLAY=:91 xsetroot -solid '#336699'

# El programa no pide permiso hasta que haya una sesion de escritorio iniciada, y los equipos de
# GitHub no tienen una: se abre una sesion real de logind para este usuario.
sudo systemd-run --quiet --unit=sesion-prueba -p PAMName=login -p User="$(id -un)" \
  -E XDG_SESSION_TYPE=x11 -E XDG_SESSION_CLASS=user -E XDG_SEAT=seat0 -E XDG_VTNR=1 sleep infinity
sleep 2
loginctl list-sessions

DISPLAY=:91 dbus-run-session -- $infobugs > "$capturas/cliente.log" 2>&1 &
for _ in $(seq 40); do
  sleep 2
  grep -q '^key_confirmed = true' "$HOME/.config/infobugs/Infobugs.toml" 2>/dev/null && break
done
sleep 8
pantalla :91 1-inicio
grep -q '^key_confirmed = true' "$HOME/.config/infobugs/Infobugs.toml" || falla "Infobugs no se registro en el servidor"
echo "Registrado en el servidor de Infobugs"
id=$(DISPLAY=:91 $infobugs --get-id 2>/dev/null | grep -E '^[0-9]+$' | tail -1)
[ -n "$id" ] || falla "Infobugs no entrego un ID"

mkdir -p "$HOME/.config/rustdesk"
cat > "$HOME/.config/rustdesk/RustDesk2.toml" <<T
[options]
custom-rendezvous-server = '$servidor'
relay-server = '$servidor'
key = '$clave'
T
DISPLAY=:92 dbus-run-session -- rustdesk --connect "$id" > "$capturas/tecnico.log" 2>&1 &
ventana=
for _ in $(seq 30); do
  sleep 2
  pgrep -f 'infobugs --cm' > /dev/null && { ventana=si; break; }
done
sleep 6
pantalla :91 2-solicitud
pantalla :92 2-tecnico
[ -n "$ventana" ] || falla "No aparecio la solicitud de conexion"
echo "Aparecio la solicitud de conexion"

# Busca el boton "Permitir" leyendo la captura y lo pulsa.
convert "$capturas/2-solicitud.png" -resize 300% /tmp/ocr.png
boton=$(tesseract /tmp/ocr.png - --psm 11 tsv 2>/dev/null |
  awk -F'\t' '$12 ~ /^Permitir/ {print int(($7+$9/2)/3), int(($8+$10/2)/3); exit}')
[ -n "$boton" ] || falla "No se encontro el boton Permitir"
DISPLAY=:91 xdotool mousemove $boton sleep 0.5 click 1
sleep 12
DISPLAY=:91 xdotool mousemove 5 5
pantalla :91 3-conectado
pantalla :92 3-tecnico

# El fondo del cliente es azul: si el tecnico lo ve, la imagen llega.
azul=$(convert "$capturas/3-tecnico.png" -crop 60x60+150+600 -resize 1x1! -format '%[fx:int(255*b)]' info:)
[ "$azul" -gt 100 ] || falla "El tecnico no ve la pantalla del cliente (azul=$azul)"
echo "El tecnico ve la pantalla del cliente"

for x in 300 340 380 420; do DISPLAY=:92 xdotool mousemove $x 500; sleep 0.5; done
sleep 1
raton=$(DISPLAY=:91 xdotool getmouselocation)
echo "Raton del cliente: $raton"
[[ "$raton" == "x:5 y:5 "* ]] && falla "El tecnico no pudo mover el raton del cliente"
echo "El tecnico controla el raton del cliente. Prueba completa."
