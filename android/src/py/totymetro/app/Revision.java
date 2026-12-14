package py.totymetro.app;

import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.webkit.WebView;

/**
 * Revisión en segundo plano: cada 1, 3 o 6 horas (lo que se eligió en la app) abre la página sin mostrarla,
 * consulta los datos en vivo y, si hay algo fuerte, manda la notificación. Android puede demorarla un poco
 * si el celular está ahorrando batería.
 */
public final class Revision extends JobService {
    private static final int ID = 1;
    private final Handler h = new Handler(Looper.getMainLooper());
    private WebView web;
    private Puente puente;
    private JobParameters actual;

    static int horas(Context c) {
        int x = c.getSharedPreferences("toty", MODE_PRIVATE).getInt("cada", 3);
        return x == 1 || x == 6 ? x : 3;
    }

    static void programar(Context c, int horas) {
        if (horas != 1 && horas != 6) horas = 3;
        c.getSharedPreferences("toty", MODE_PRIVATE).edit().putInt("cada", horas).apply();
        JobScheduler js = c.getSystemService(JobScheduler.class);
        JobInfo previo = js.getPendingJob(ID);
        long cada = horas * 3_600_000L;
        if (previo != null && previo.getIntervalMillis() == cada) return;
        js.schedule(new JobInfo.Builder(ID, new ComponentName(c, Revision.class))
                .setPeriodic(cada, 15 * 60_000L)
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPersisted(true)
                .build());
    }

    @Override
    public boolean onStartJob(JobParameters p) {
        // Con la app abierta, la página ya revisa sola.
        if (Principal.visible) return false;
        actual = p;
        web = new WebView(this);
        Web.preparar(web, this, false);
        puente = new Puente(this, web, null, this::terminar);
        web.addJavascriptInterface(puente, "TotyAndroid");
        web.loadUrl(Web.INICIO + "?fondo=1");
        h.postDelayed(this::terminar, 150_000); // como mucho dos minutos y medio
        return true;
    }

    private void terminar() {
        if (actual == null) return;
        JobParameters p = actual;
        actual = null;
        limpiar();
        jobFinished(p, false);
    }

    private void limpiar() {
        h.removeCallbacksAndMessages(null);
        if (puente != null) puente.cerrar();
        if (web != null) { web.destroy(); web = null; }
    }

    @Override
    public boolean onStopJob(JobParameters p) {
        actual = null;
        limpiar();
        return true;
    }
}
