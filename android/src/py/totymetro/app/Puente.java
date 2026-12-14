package py.totymetro.app;

import android.app.Activity;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.os.Handler;
import android.os.Looper;
import android.provider.MediaStore;
import android.util.Base64;
import android.webkit.JavascriptInterface;
import android.webkit.WebView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Habla el mismo "puente" que las apps de Mac y Windows: la página manda mensajes con type
 * fetch, notify, badge, save, cada y listo, y recibe las respuestas en window.__totyResp(id, ok, texto).
 */
final class Puente {
    static final String UA = "ElTotymetro/1.0 (app personal de clima)";
    // Solo estas fuentes gratuitas y públicas: pronósticos y ensemble de Open-Meteo, satélite y rayos de la NOAA,
    // partes de aeropuertos (aviationweather.gov) y avisos de la DMH.
    static final Set<String> PERMITIDOS = new HashSet<>(Arrays.asList(
            "api.open-meteo.com", "ensemble-api.open-meteo.com", "cdn.star.nesdis.noaa.gov",
            "aviationweather.gov", "www.meteorologia.gov.py"));
    private static final ExecutorService RED = Executors.newFixedThreadPool(6);

    private final Context ctx;
    private final WebView web;
    private final Activity actividad; // null cuando revisa en segundo plano
    private final Runnable alTerminar; // solo en segundo plano
    private final Handler principal = new Handler(Looper.getMainLooper());

    Puente(Context ctx, WebView web, Activity actividad, Runnable alTerminar) {
        this.ctx = ctx.getApplicationContext();
        this.web = web;
        this.actividad = actividad;
        this.alTerminar = alTerminar;
    }

    @JavascriptInterface
    public void post(String json) {
        try {
            JSONObject d = new JSONObject(json);
            switch (d.optString("type")) {
                case "fetch": traer(d.optInt("id"), d.optString("url"), "base64".equals(d.optString("as"))); break;
                case "notify": Avisos.mostrar(ctx, recortar(d.optString("body"), 300)); break;
                case "save": guardar(d.optInt("id"), d.optJSONArray("files")); break;
                case "cada": Revision.programar(ctx, d.optInt("h", 3)); break;
                case "listo": if (alTerminar != null) principal.post(alTerminar); break;
                default: break; // "badge": Android no tiene globo en el ícono sin notificación
            }
        } catch (Exception e) {
            // Mensaje mal formado: se ignora, igual que en Mac y Windows.
        }
    }

    private static String recortar(String s, int n) { return s.length() > n ? s.substring(0, n) : s; }

    private void traer(int id, String direccion, boolean base64) {
        RED.execute(() -> {
            HttpURLConnection c = null;
            try {
                URL url = new URL(direccion);
                if (!"https".equals(url.getProtocol()) || !PERMITIDOS.contains(url.getHost())) return;
                c = (HttpURLConnection) url.openConnection();
                c.setConnectTimeout(20000);
                c.setReadTimeout(40000);
                c.setRequestProperty("User-Agent", UA);
                int codigo = c.getResponseCode();
                if (codigo != 200) { responder(id, false, "HTTP " + codigo); return; }
                byte[] datos = leer(c.getInputStream(), 25_000_000);
                responder(id, true, base64 ? Base64.encodeToString(datos, Base64.NO_WRAP) : new String(datos, StandardCharsets.UTF_8));
            } catch (Exception e) {
                responder(id, false, e.getClass().getSimpleName().contains("Timeout") ? "tiempo agotado" : "sin conexión");
            } finally {
                if (c != null) c.disconnect();
            }
        });
    }

    private static byte[] leer(InputStream in, int max) throws Exception {
        try (InputStream i = in) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] b = new byte[16384];
            int n;
            while ((n = i.read(b)) > 0) {
                out.write(b, 0, n);
                if (out.size() > max) throw new Exception("demasiado grande");
            }
            return out.toByteArray();
        }
    }

    /** Flyers en PNG: van a la galería (Imágenes › El Totymetro) y se abre el menú para compartirlos. */
    private void guardar(int id, JSONArray lista) {
        if (actividad == null || lista == null) return;
        RED.execute(() -> {
            ArrayList<Uri> guardados = new ArrayList<>();
            try {
                if (Build.VERSION.SDK_INT < 29 && !Principal.puedeEscribir(actividad)) {
                    responder(id, false, "falta el permiso para guardar en la galería; dalo y probá de nuevo");
                    return;
                }
                ContentResolver cr = ctx.getContentResolver();
                for (int k = 0; k < Math.min(8, lista.length()); k++) {
                    JSONObject f = lista.getJSONObject(k);
                    String nombre = f.optString("name").replaceAll("[^A-Za-z0-9_-]", "");
                    if (nombre.length() > 80) nombre = nombre.substring(0, 80);
                    byte[] datos = Base64.decode(f.optString("b64"), Base64.DEFAULT);
                    if (nombre.isEmpty() || datos.length > 15_000_000 || datos.length < 8
                            || datos[0] != (byte) 0x89 || datos[1] != 'P' || datos[2] != 'N' || datos[3] != 'G') continue;
                    Uri uri;
                    if (Build.VERSION.SDK_INT >= 29) {
                        ContentValues v = new ContentValues();
                        v.put(MediaStore.Images.Media.DISPLAY_NAME, nombre + ".png");
                        v.put(MediaStore.Images.Media.MIME_TYPE, "image/png");
                        v.put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/El Totymetro");
                        uri = cr.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, v);
                        if (uri == null) continue;
                        try (OutputStream o = cr.openOutputStream(uri)) { o.write(datos); }
                    } else {
                        Bitmap bmp = BitmapFactory.decodeByteArray(datos, 0, datos.length);
                        if (bmp == null) continue;
                        String s = MediaStore.Images.Media.insertImage(cr, bmp, nombre, "El Totymetro");
                        if (s == null) continue;
                        uri = Uri.parse(s);
                    }
                    guardados.add(uri);
                }
                if (guardados.isEmpty()) { responder(id, false, "no se guardó nada"); return; }
                responder(id, true, "galeria");
                principal.post(() -> compartir(guardados));
            } catch (Exception e) {
                responder(id, false, "no se pudo guardar");
            }
        });
    }

    private void compartir(ArrayList<Uri> uris) {
        Intent i;
        if (uris.size() == 1) {
            i = new Intent(Intent.ACTION_SEND).putExtra(Intent.EXTRA_STREAM, uris.get(0));
        } else {
            i = new Intent(Intent.ACTION_SEND_MULTIPLE).putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris);
        }
        i.setType("image/png").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        try { actividad.startActivity(Intent.createChooser(i, "Compartir flyers")); } catch (Exception e) { /* sin apps para compartir */ }
    }

    /** Después de esto no se le habla más al WebView (ya se destruyó). */
    void cerrar() { cerrado = true; }
    private volatile boolean cerrado = false;

    private void responder(int id, boolean ok, String texto) {
        String js = "window.__totyResp(" + id + "," + ok + "," + JSONObject.quote(texto) + ")";
        principal.post(() -> { if (!cerrado) web.evaluateJavascript(js, null); });
    }
}
