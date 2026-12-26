#!/usr/bin/env bash
# Convierte el .deb que genera build.py (con nombres "rustdesk") en el paquete de Infobugs.
# Uso: infobugs/linux/empaquetar.sh rustdesk-1.5.5.deb salida/Infobugs-Soporte.deb
#
# El programa debe llamarse "infobugs" porque el codigo busca sus propios procesos por ese
# nombre (app-name en minusculas), y asi tambien puede convivir con un RustDesk normal.
# A diferencia del paquete original, no instala ningun servicio: el equipo solo recibe ayuda
# mientras el cliente tiene Infobugs abierto.
set -euo pipefail

origen=$(realpath "$1")
destino=$(realpath -m "$2")
aqui=$(cd "$(dirname "$0")" && pwd)
raiz=$(cd "$aqui/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

dpkg-deb -x "$origen" "$tmp/orig"
version=$(dpkg-deb -f "$origen" Version)

p=$tmp/paquete
mkdir -p "$p/DEBIAN" "$p/usr/bin" "$p/usr/share/applications" "$p/usr/share/doc/infobugs"
cp -a "$tmp/orig/usr/share/rustdesk" "$p/usr/share/infobugs"
rm -rf "$p/usr/share/infobugs/files"
mv "$p/usr/share/infobugs/rustdesk" "$p/usr/share/infobugs/infobugs"
ln -s ../share/infobugs/infobugs "$p/usr/bin/infobugs"

cp "$aqui/infobugs.desktop" "$p/usr/share/applications/"
cp "$raiz/LICENCE" "$p/usr/share/doc/infobugs/copyright"
iconos=$p/usr/share/icons/hicolor
for t in 32 64 128; do
  install -Dm644 "$raiz/res/${t}x${t}.png" "$iconos/${t}x${t}/apps/infobugs.png"
done
install -Dm644 "$raiz/res/128x128@2x.png" "$iconos/256x256/apps/infobugs.png"
install -Dm644 "$raiz/res/scalable.svg" "$iconos/scalable/apps/infobugs.svg"

chmod -R u=rwX,go=rX "$p"
tamano=$(du -sk "$p/usr" | cut -f1)
sed -e "s/@VERSION@/$version/" -e "s/@TAMANO@/$tamano/" "$aqui/control" > "$p/DEBIAN/control"
(cd "$p" && find usr -type f -print0 | sort -z | xargs -0 md5sum > DEBIAN/md5sums)

mkdir -p "$(dirname "$destino")"
# xz: los Debian anteriores a 12 no abren paquetes comprimidos con zstd.
dpkg-deb --root-owner-group -Zxz -b "$p" "$destino"
