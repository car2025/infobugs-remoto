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

DISPLAY=:91 dbus-run-session -- $infobugs > "$capturas/cliente.log" 2>&1 &
for _ in $(seq 40); do
  sleep 2
  grep -q '^key_confirmed = true' "$HOME/.config/infobugs/Infobugs.toml" 2>/dev/null && break
done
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
