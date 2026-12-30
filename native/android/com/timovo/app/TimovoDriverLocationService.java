package com.timovo.app;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.provider.Settings;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONObject;

public class TimovoDriverLocationService extends Service implements LocationListener {
    static final String ACTION_STOP = "com.timovo.app.STOP_DRIVER_LOCATION";
    static final String EXTRA_URL = "supabase_url";
    static final String EXTRA_KEY = "supabase_anon_key";
    static final String EXTRA_TOKEN = "supabase_access_token";
    static final String EXTRA_DRIVER = "driver_id";
    static final String EXTRA_EXPIRES = "expires_at";
    private static final String CHANNEL_ID = "timovo_driver_location";
    private static final int NOTIFICATION_ID = 4201;
    private static final long MIN_WRITE_MS = 20000L;
    private static final long MAX_FIX_AGE_MS = 90000L;
    private static final float MAX_ACCURACY_M = 250f;

    private final Handler handler = new Handler(Looper.getMainLooper());
    private final ExecutorService network = Executors.newSingleThreadExecutor();
    private LocationManager locationManager;
    private String supabaseUrl, anonKey, accessToken, driverId;
    private long expiresAtMs, startedAtMs, lastSuccessAtMs, lastWriteAttemptAtMs;
    private boolean stopping;

    private final Runnable watchdog = new Runnable() {
        @Override public void run() {
            if (stopping) return;
            long now = System.currentTimeMillis();
            if (Build.VERSION.SDK_INT >= 33) {
                NotificationManager notificationManager = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
                if (notificationManager == null || !notificationManager.areNotificationsEnabled()) {
                    stopSelf();
                    return;
                }
            }
            if (expiresAtMs <= now + 30000L) {
                updateNotification("Open TIMOVO to refresh your secure session.");
                stopSelf();
                return;
            }
            long lastGood = lastSuccessAtMs > 0 ? lastSuccessAtMs : startedAtMs;
            if (now - lastGood > MAX_FIX_AGE_MS) {
                updateNotification("Location updates paused. Open TIMOVO and check your connection.");
                stopSelf();
                return;
            }
            handler.postDelayed(this, 15000L);
        }
    };

    @Override public void onCreate() {
        super.onCreate();
        createNotificationChannel();
        Notification notification = buildNotification("Sharing your live location securely.");
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION);
        } else {
            startForeground(NOTIFICATION_ID, notification);
        }
        locationManager = (LocationManager) getSystemService(Context.LOCATION_SERVICE);
    }

    @Override public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent != null && ACTION_STOP.equals(intent.getAction())) {
            stopAndClearPresence();
            return START_NOT_STICKY;
        }
        if (intent == null) {
            stopSelf();
            return START_NOT_STICKY;
        }
        supabaseUrl = intent.getStringExtra(EXTRA_URL);
        anonKey = intent.getStringExtra(EXTRA_KEY);
        accessToken = intent.getStringExtra(EXTRA_TOKEN);
        driverId = intent.getStringExtra(EXTRA_DRIVER);
        expiresAtMs = intent.getLongExtra(EXTRA_EXPIRES, 0L) * 1000L;
        if (supabaseUrl == null || anonKey == null || accessToken == null || driverId == null || expiresAtMs <= System.currentTimeMillis()) {
            stopSelf();
            return START_NOT_STICKY;
        }
        startedAtMs = System.currentTimeMillis();
        lastSuccessAtMs = 0L;
        stopping = false;
        startLocationUpdates();
        handler.removeCallbacks(watchdog);
        handler.postDelayed(watchdog, 15000L);
        return START_NOT_STICKY;
    }

    private void startLocationUpdates() {
        try {
            if (locationManager != null) locationManager.removeUpdates(this);
            if (locationManager == null) throw new IllegalStateException("Location service unavailable");
            boolean requested = false;
            if (locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                locationManager.requestLocationUpdates(LocationManager.GPS_PROVIDER, 10000L, 0f, this, Looper.getMainLooper());
                requested = true;
            }
            if (locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                locationManager.requestLocationUpdates(LocationManager.NETWORK_PROVIDER, 15000L, 0f, this, Looper.getMainLooper());
                requested = true;
            }
            if (!requested) {
                updateNotification("Turn on device location to share your position.");
                stopSelf();
            }
        } catch (SecurityException error) {
            updateNotification("Location permission was removed. Open TIMOVO to restore it.");
            stopSelf();
        } catch (Exception error) {
            updateNotification("Could not start location updates. Open TIMOVO to retry.");
            stopSelf();
        }
    }

    @Override public void onLocationChanged(Location location) {
        if (stopping || location == null) return;
        long now = System.currentTimeMillis();
        long age = now - location.getTime();
        if (age < -30000L || age > MAX_FIX_AGE_MS || !location.hasAccuracy() ||
            location.getAccuracy() <= 0f || location.getAccuracy() > MAX_ACCURACY_M ||
            Double.isNaN(location.getLatitude()) || Double.isInfinite(location.getLatitude()) || Double.isNaN(location.getLongitude()) || Double.isInfinite(location.getLongitude()) ||
            Math.abs(location.getLatitude()) > 90d || Math.abs(location.getLongitude()) > 180d) return;
        if (now - lastWriteAttemptAtMs < MIN_WRITE_MS) return;
        lastWriteAttemptAtMs = now;
        final double lat = location.getLatitude();
        final double lon = location.getLongitude();
        final double accuracy = location.getAccuracy();
        final Double heading = location.hasBearing() && location.getBearing() >= 0f ? (double) location.getBearing() : null;
        network.execute(() -> writePresence(lat, lon, accuracy, heading));
    }

    private void writePresence(double lat, double lon, double accuracy, Double heading) {
        HttpURLConnection connection = null;
        try {
            JSONObject body = new JSONObject();
            body.put("driver_id", driverId);
            body.put("latitude", lat);
            body.put("longitude", lon);
            body.put("accuracy_m", Math.round(accuracy));
            if (heading == null) body.put("heading_deg", JSONObject.NULL);
            else body.put("heading_deg", heading);
            URL endpoint = new URL(supabaseUrl + "/rest/v1/driver_presence?on_conflict=driver_id");
            connection = (HttpURLConnection) endpoint.openConnection();
            connection.setRequestMethod("POST");
            connection.setConnectTimeout(10000);
            connection.setReadTimeout(10000);
            connection.setDoOutput(true);
            connection.setRequestProperty("apikey", anonKey);
            connection.setRequestProperty("Authorization", "Bearer " + accessToken);
            connection.setRequestProperty("Content-Type", "application/json");
            connection.setRequestProperty("Prefer", "resolution=merge-duplicates,return=minimal");
            byte[] payload = body.toString().getBytes(StandardCharsets.UTF_8);
            connection.setFixedLengthStreamingMode(payload.length);
            try (OutputStream out = connection.getOutputStream()) { out.write(payload); }
            int status = connection.getResponseCode();
            if (status >= 200 && status < 300) {
                lastSuccessAtMs = System.currentTimeMillis();
                handler.post(() -> updateNotification("Sharing your live location securely."));
            } else if (status == 401 || status == 403) {
                handler.post(() -> {
                    updateNotification("Your TIMOVO session is no longer active. Open the app to sign in.");
                    stopSelf();
                });
            }
        } catch (Exception ignored) {
            // The watchdog stops the service after 90 seconds without a confirmed server write.
        } finally {
            if (connection != null) connection.disconnect();
        }
    }

    private void stopAndClearPresence() {
        if (stopping) return;
        stopping = true;
        handler.removeCallbacks(watchdog);
        network.execute(() -> {
            HttpURLConnection connection = null;
            try {
                if (supabaseUrl != null && accessToken != null && anonKey != null && driverId != null) {
                    URL endpoint = new URL(supabaseUrl + "/rest/v1/driver_presence?driver_id=eq." + driverId);
                    connection = (HttpURLConnection) endpoint.openConnection();
                    connection.setRequestMethod("DELETE");
                    connection.setConnectTimeout(5000);
                    connection.setReadTimeout(5000);
                    connection.setRequestProperty("apikey", anonKey);
                    connection.setRequestProperty("Authorization", "Bearer " + accessToken);
                    connection.setRequestProperty("Prefer", "return=minimal");
                    connection.getResponseCode();
                }
            } catch (Exception ignored) {
                // Dispatch rejects stale presence after 90 seconds; scheduled cleanup removes it later.
            } finally {
                if (connection != null) connection.disconnect();
                handler.post(this::stopSelf);
            }
        });
    }

    private void createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            NotificationChannel channel = new NotificationChannel(CHANNEL_ID, "TIMOVO driver location", NotificationManager.IMPORTANCE_LOW);
            channel.setDescription("Visible notice while TIMOVO shares a driver's live location.");
            NotificationManager manager = getSystemService(NotificationManager.class);
            if (manager != null) manager.createNotificationChannel(channel);
        }
    }

    private Notification buildNotification(String message) {
        Intent launch = getPackageManager().getLaunchIntentForPackage(getPackageName());
        PendingIntent pending = launch == null ? null : PendingIntent.getActivity(this, 0, launch,
            (Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0) | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification.Builder builder = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
            ? new Notification.Builder(this, CHANNEL_ID) : new Notification.Builder(this);
        builder.setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentTitle("TIMOVO driver location")
            .setContentText(message)
            .setOngoing(true)
            .setCategory(Notification.CATEGORY_SERVICE);
        if (pending != null) builder.setContentIntent(pending);
        return builder.build();
    }

    private void updateNotification(String message) {
        NotificationManager manager = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager != null && !stopping) manager.notify(NOTIFICATION_ID, buildNotification(message));
    }

    @Override public void onProviderDisabled(String provider) {
        updateNotification("Device location is disabled. Turn it on to resume sharing.");
    }

    @Override public void onProviderEnabled(String provider) { }

    @Override public void onStatusChanged(String provider, int status, Bundle extras) { }

    @Override public void onDestroy() {
        stopping = true;
        handler.removeCallbacks(watchdog);
        if (locationManager != null) {
            try { locationManager.removeUpdates(this); } catch (SecurityException ignored) { }
        }
        network.shutdownNow();
        super.onDestroy();
    }

    @Override public IBinder onBind(Intent intent) { return null; }
}
