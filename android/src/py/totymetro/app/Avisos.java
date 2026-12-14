package py.totymetro.app;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;

/** Notificaciones de alerta (tormenta, granizo, viento). */
final class Avisos {
    static final String CANAL = "alertas";

    static void crearCanal(Context c) {
        NotificationChannel ch = new NotificationChannel(CANAL, "Alertas de tormenta y viento", NotificationManager.IMPORTANCE_HIGH);
        ch.setDescription("Avisa si se viene una tormenta fuerte, granizo o viento que puede tirar árboles.");
        c.getSystemService(NotificationManager.class).createNotificationChannel(ch);
    }

    static void mostrar(Context c, String texto) {
        if (texto == null || texto.isEmpty()) return;
        crearCanal(c);
        PendingIntent abrir = PendingIntent.getActivity(c, 0,
                new Intent(c, Principal.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification n = new Notification.Builder(c, CANAL)
                .setSmallIcon(R.drawable.ic_aviso)
                .setColor(0xFF4126B8)
                .setContentTitle("El Totymetro")
                .setContentText(texto)
                .setStyle(new Notification.BigTextStyle().bigText(texto))
                .setContentIntent(abrir)
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_RECOMMENDATION)
                .build();
        try {
            c.getSystemService(NotificationManager.class).notify(1, n);
        } catch (SecurityException e) {
            // La persona no dio permiso para notificaciones.
        }
    }
}
