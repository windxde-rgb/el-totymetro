package py.totymetro.app;

import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import java.io.InputStream;
import java.util.Collections;

/** Arma el WebView: sirve la página desde los assets de la app y abre los enlaces externos en el navegador. */
final class Web {
    // Dominio reservado por Android para servir archivos propios de la app como si fueran https.
    static final String HOST = "appassets.androidplatform.net";
    static final String INICIO = "https://" + HOST + "/index.html";

    static void preparar(WebView w, Context ctx, boolean abrirEnlaces) {
        WebSettings s = w.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        s.setMediaPlaybackRequiresUserGesture(true);
        s.setSupportMultipleWindows(false);
        w.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                Uri u = r.getUrl();
                if (!HOST.equals(u.getHost())) return null;
                String ruta = u.getPath() == null || u.getPath().equals("/") ? "/index.html" : u.getPath();
                if (ruta.contains("..")) return vacio(404);
                String tipo = ruta.endsWith(".html") ? "text/html" : ruta.endsWith(".json") ? "application/json"
                        : ruta.endsWith(".png") ? "image/png" : "application/octet-stream";
                try {
                    InputStream in = ctx.getAssets().open("web" + ruta);
                    WebResourceResponse resp = new WebResourceResponse(tipo, "utf-8", in);
                    resp.setResponseHeaders(Collections.singletonMap("Cache-Control", "no-store"));
                    return resp;
                } catch (Exception e) {
                    return vacio(404);
                }
            }

            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                Uri u = r.getUrl();
                if (HOST.equals(u.getHost())) return false;
                String esquema = u.getScheme();
                if (abrirEnlaces && ("http".equals(esquema) || "https".equals(esquema))) {
                    try {
                        ctx.startActivity(new Intent(Intent.ACTION_VIEW, u).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                    } catch (Exception e) { /* sin navegador */ }
                }
                return true;
            }
        });
    }

    private static WebResourceResponse vacio(int codigo) {
        WebResourceResponse r = new WebResourceResponse("text/plain", "utf-8", new java.io.ByteArrayInputStream(new byte[0]));
        r.setStatusCodeAndReasonPhrase(codigo, "no encontrado");
        return r;
    }
}
