package py.totymetro.app;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.graphics.Insets;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowInsets;
import android.webkit.WebChromeClient;
import android.webkit.WebView;
import android.widget.LinearLayout;

/** La pantalla de la app: una franja del color del encabezado debajo de la barra de estado y la página abajo. */
public final class Principal extends Activity {
    static volatile boolean visible = false;

    private WebView web;
    private Puente puente;

    @Override
    protected void onCreate(Bundle guardado) {
        super.onCreate(guardado);
        boolean noche = (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        int hdr = getColor(R.color.hdr), fondo = getColor(R.color.fondo);
        getWindow().setStatusBarColor(hdr);
        getWindow().setNavigationBarColor(fondo);

        LinearLayout raiz = new LinearLayout(this);
        raiz.setOrientation(LinearLayout.VERTICAL);
        raiz.setBackgroundColor(fondo);
        View franja = new View(this);
        franja.setBackgroundColor(hdr);
        raiz.addView(franja, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0));

        web = new WebView(this);
        web.setBackgroundColor(fondo);
        Web.preparar(web, this, true);
        web.setWebChromeClient(new WebChromeClient());
        puente = new Puente(this, web, this, null);
        web.addJavascriptInterface(puente, "TotyAndroid");
        raiz.addView(web, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f));

        // Desde Android 15 la app dibuja debajo de las barras del sistema: se corre el contenido para que no quede tapado.
        raiz.setOnApplyWindowInsetsListener((v, ins) -> {
            int arriba, abajo, izq, der;
            if (Build.VERSION.SDK_INT >= 30) {
                Insets b = ins.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
                Insets t = ins.getInsets(WindowInsets.Type.ime());
                arriba = b.top; abajo = Math.max(b.bottom, t.bottom); izq = b.left; der = b.right;
            } else {
                arriba = ins.getSystemWindowInsetTop(); abajo = ins.getSystemWindowInsetBottom();
                izq = ins.getSystemWindowInsetLeft(); der = ins.getSystemWindowInsetRight();
            }
            franja.getLayoutParams().height = arriba;
            franja.requestLayout();
            v.setPadding(izq, 0, der, abajo);
            return ins;
        });
        setContentView(raiz);
        if (Build.VERSION.SDK_INT >= 30 && getWindow().getInsetsController() != null) {
            int claro = android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                    | android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
            getWindow().getInsetsController().setSystemBarsAppearance(
                    noche ? 0 : android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS, claro);
        }

        Avisos.crearCanal(this);
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 1);
        }
        Revision.programar(this, Revision.horas(this));
        web.loadUrl(Web.INICIO);
    }

    /** Android 8 y 9: pide permiso para guardar en la galería la primera vez. */
    static boolean puedeEscribir(Activity a) {
        if (a.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED) return true;
        a.runOnUiThread(() -> a.requestPermissions(new String[]{Manifest.permission.WRITE_EXTERNAL_STORAGE}, 2));
        return false;
    }

    @Override protected void onResume() { super.onResume(); visible = true; web.onResume(); }
    @Override protected void onPause() { visible = false; web.onPause(); super.onPause(); }

    @Override
    protected void onDestroy() {
        visible = false;
        puente.cerrar();
        web.destroy();
        super.onDestroy();
    }

    // Atrás: si hay un cuadro abierto (flyers), lo cierra; si no, sale de la app.
    @Override
    public void onBackPressed() {
        web.evaluateJavascript("(()=>{const d=document.querySelector('dialog[open]');if(d){d.close();return 1}return 0})()", r -> {
            if (!"1".equals(r)) Principal.super.onBackPressed();
        });
    }
}
