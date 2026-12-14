#!/bin/zsh
# Arma El Totymetro para Android (APK firmado) sin Gradle, con las herramientas del Android SDK.
# Uso: zsh android/armar.sh            → ../dist/ElTotymetro-android.apk
# Necesita: Java 17 o más nuevo y el Android SDK con "platforms;android-35" y "build-tools;35.0.0".
set -e
cd "$(dirname "$0")"

VERSION=1.3
CODIGO=4
SDK=${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}
BT=$SDK/build-tools/35.0.0
JAR=$SDK/platforms/android-35/android.jar
[[ -d /opt/homebrew/opt/openjdk@21 ]] && export JAVA_HOME=/opt/homebrew/opt/openjdk@21 && export PATH=$JAVA_HOME/bin:$PATH
[[ -f $JAR && -x $BT/aapt2 ]] || { echo "Falta el Android SDK (platforms;android-35 y build-tools;35.0.0) en $SDK"; exit 1; }

# Firma: la misma clave para siempre, si no Android no deja actualizar encima de la versión anterior.
# Guardala con copia de seguridad (no va a GitHub).
if [[ ! -f firma/totymetro.jks ]]; then
  mkdir -p firma && chmod 700 firma
  openssl rand -base64 32 | tr -d '\n' > firma/clave.txt && chmod 600 firma/clave.txt
  keytool -genkeypair -keystore firma/totymetro.jks -alias totymetro -keyalg RSA -keysize 4096 -validity 10000 \
    -dname "CN=El Totymetro, C=PY" -storepass:file firma/clave.txt -keypass:file firma/clave.txt
  echo "Clave de firma nueva en android/firma/ (hacele copia de seguridad)."
fi

rm -rf build && mkdir -p build/gen build/clases build/dex build/assets/web
cp ../index.html ../data.json build/assets/web/

"$BT/aapt2" compile --dir res -o build/res.zip
"$BT/aapt2" link -I "$JAR" --manifest AndroidManifest.xml -A build/assets \
  --min-sdk-version 26 --target-sdk-version 35 --version-code $CODIGO --version-name $VERSION \
  --java build/gen -o build/base.apk build/res.zip

javac -nowarn --release 11 -encoding UTF-8 -classpath "$JAR" -d build/clases \
  $(find src build/gen -name '*.java')
"$BT/d8" --release --min-api 26 --lib "$JAR" --output build/dex $(find build/clases -name '*.class')

cp build/base.apk build/sin-firmar.apk
(cd build/dex && zip -q ../sin-firmar.apk classes.dex)
"$BT/zipalign" -f -p 4 build/sin-firmar.apk build/alineado.apk
mkdir -p ../dist
"$BT/apksigner" sign --ks firma/totymetro.jks --ks-key-alias totymetro --ks-pass file:firma/clave.txt \
  --out ../dist/ElTotymetro-android.apk build/alineado.apk
"$BT/apksigner" verify ../dist/ElTotymetro-android.apk
echo "APK listo: $(cd ../dist && pwd)/ElTotymetro-android.apk"
