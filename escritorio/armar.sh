#!/bin/zsh
# Arma El Totymetro para Windows (64 bits) y deja dist/ElTotymetro-windows.zip para compartir.
# Necesita Node y npm. Uso: zsh escritorio/armar.sh
#   zsh escritorio/armar.sh --probar   -> abre la app acá mismo (en la Mac) para probarla
set -euo pipefail
cd "$(dirname "$0")"

# La página y los datos son los mismos que usa la app de Mac.
mkdir -p web
cp ../index.html ../data.json web/
# Ícono: el mismo de la app de Mac (lo genera mac/icono.swift).
if [[ ! -f icono.png ]]; then
  swift ../mac/icono.swift build-icono.iconset >/dev/null
  cp build-icono.iconset/icon_256x256.png icono.png
  rm -rf build-icono.iconset
fi

[[ -d node_modules ]] || npm install --no-audit --no-fund

if [[ "${1:-}" == "--probar" ]]; then
  npx electron .
  exit 0
fi

rm -rf build
npx @electron/packager . "El Totymetro" --platform=win32 --arch=x64 --out=build --overwrite --asar \
  --app-copyright="Datos: Open-Meteo (CC BY 4.0), NOAA, aviationweather.gov, DMH Paraguay" \
  --win32metadata.CompanyName="El Totymetro" --win32metadata.FileDescription="El Totymetro" \
  --win32metadata.ProductName="El Totymetro" \
  --ignore='^/build' --ignore='^/armar\.sh$' --ignore='\.iconset'

mkdir -p ../dist
rm -f ../dist/ElTotymetro-windows.zip
(cd build && mv "El Totymetro-win32-x64" "El Totymetro" && zip -q -r -X ../../dist/ElTotymetro-windows.zip "El Totymetro")
echo "Zip listo: $(cd ../dist && pwd)/ElTotymetro-windows.zip"
