"""Compila un snapshot del pronóstico de Open-Meteo para ciudades de Paraguay.

Uso:  python3 -I compilar_datos.py  -> escribe data.json al lado de este archivo.
Fuente: https://open-meteo.com (gratis, sin clave). Modelos: best_match + ECMWF, GFS, ICON.
"""
import json
import os
import urllib.parse
import urllib.request
from datetime import datetime

CIUDADES = [
    ("Asunción", -25.28, -57.63), ("Luque", -25.27, -57.49), ("San Lorenzo", -25.34, -57.51),
    ("Villa Hayes", -25.10, -57.53), ("Concepción", -23.41, -57.43), ("San Pedro", -24.09, -57.08),
    ("Caacupé", -25.39, -57.14), ("Paraguarí", -25.62, -57.15), ("Villarrica", -25.75, -56.43),
    ("Coronel Oviedo", -25.45, -56.44), ("Caazapá", -26.20, -56.37), ("Encarnación", -27.33, -55.87),
    ("Ciudad del Este", -25.51, -54.61), ("San Juan Bautista", -26.67, -57.15), ("Pilar", -26.86, -58.30),
    ("Pedro Juan Caballero", -22.55, -55.73), ("Salto del Guairá", -24.06, -54.31),
    ("Filadelfia", -22.35, -60.03), ("Mariscal Estigarribia", -22.03, -60.61), ("Fuerte Olimpo", -21.04, -57.87),
]

PRINCIPAL = ("temperature_2m,precipitation_probability,precipitation,weather_code,cape,lifted_index,"
             "convective_inhibition,wind_gusts_10m,freezing_level_height,wind_speed_850hPa,"
             "wind_direction_850hPa,wind_speed_500hPa,wind_direction_500hPa,"
             "wind_speed_10m,wind_direction_10m,wind_speed_700hPa,relative_humidity_700hPa")
MODELOS = "ecmwf_ifs025,gfs_seamless,icon_seamless"
# Más opiniones para ver si los pronósticos coinciden (lluvia y ráfagas).
EXTRA = "ukmo_global_deterministic_10km,meteofrance_arpege_world,gem_global,cma_grapes_global,jma_gsm,ecmwf_aifs025_single"
# Ensemble: 51 versiones del europeo y 31 del estadounidense, para la chance de ráfagas fuertes.
ENSEMBLE = "ecmwf_ifs025,gfs025"
METAR = "https://aviationweather.gov/api/data/metar?bbox=-29,-64,-18,-52&format=json"
UA = {"User-Agent": "ElTotymetro/1.0 (app personal de clima)"}
COMPARA = "precipitation,cape,wind_gusts_10m"
HORAS = 48


def pedir(params, host="api.open-meteo.com", ruta="/v1/forecast"):
    url = f"https://{host}{ruta}?" + urllib.parse.urlencode(params)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=90) as r:
        out = json.load(r)
    return out if isinstance(out, list) else [out]


def resumen_ensemble(he, tiempos):
    """Por hora: cuántas versiones del ensemble dan ráfagas de 60, 80 y 100 km/h o más (0 a 1)."""
    miembros = [v for k, v in he.items() if k.startswith("wind_gusts_10m")]
    pos = {t: i for i, t in enumerate(he["time"])}
    out = {"ens_p60": [], "ens_p80": [], "ens_p100": [], "ens_n": []}
    for t in tiempos:
        i = pos.get(t)
        vals = [m[i] for m in miembros if i is not None and m[i] is not None]
        n = len(vals)
        out["ens_n"].append(n)
        for u in (60, 80, 100):
            out[f"ens_p{u}"].append(round(sum(x >= u for x in vals) / n, 3) if n else None)
    return out


def aeropuertos():
    """Últimas mediciones METAR de aeropuertos de Paraguay y alrededores."""
    try:
        with urllib.request.urlopen(urllib.request.Request(METAR, headers=UA), timeout=60) as r:
            lista = json.load(r)
    except Exception as e:  # sin aeropuertos, el resto de los datos sigue sirviendo
        print("METAR no disponible:", e)
        return []
    campos = ("icaoId", "name", "lat", "lon", "obsTime", "wdir", "wspd", "wgst", "wxString", "rawOb")
    return [{k: m.get(k) for k in campos} for m in lista if isinstance(m, dict)]


def main():
    lats = ",".join(str(c[1]) for c in CIUDADES)
    lons = ",".join(str(c[2]) for c in CIUDADES)
    base = {"latitude": lats, "longitude": lons, "timezone": "America/Asuncion", "forecast_hours": HORAS}
    a = pedir({**base, "hourly": PRINCIPAL})
    b = pedir({**base, "hourly": COMPARA, "models": MODELOS + "," + EXTRA})
    e = pedir({**base, "hourly": "wind_gusts_10m", "models": ENSEMBLE}, "ensemble-api.open-meteo.com", "/v1/ensemble")
    # Lluvia de las últimas 24 h: con la tierra empapada los árboles caen con menos viento.
    c = pedir({"latitude": lats, "longitude": lons, "timezone": "America/Asuncion",
               "hourly": "precipitation", "past_hours": 24, "forecast_hours": 1})
    ciudades = []
    for (nombre, lat, lon), pa, pb, pc, pe in zip(CIUDADES, a, b, c, e):
        h = pa["hourly"]
        h.update({k: v for k, v in pb["hourly"].items() if k != "time"})
        h.update(resumen_ensemble(pe["hourly"], h["time"]))
        lluvia24 = round(sum(x or 0 for x in pc["hourly"]["precipitation"][:-1]), 1)
        ciudades.append({"nombre": nombre, "lat": lat, "lon": lon, "lluvia24": lluvia24, "hourly": h})
    data = {"generado": datetime.now().strftime("%Y-%m-%dT%H:%M"), "fuente": "Open-Meteo", "ciudades": ciudades,
            "metar": aeropuertos()}
    destino = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data.json")
    with open(destino, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print(destino, os.path.getsize(destino), "bytes,", len(ciudades), "ciudades")


if __name__ == "__main__":
    main()
