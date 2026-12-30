package com.timovo.app;

import android.Manifest;
import android.content.Intent;
import android.os.Build;
import java.net.URI;
import com.getcapacitor.PermissionState;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import com.getcapacitor.annotation.Permission;
import com.getcapacitor.annotation.PermissionCallback;

@CapacitorPlugin(
    name = "TimovoDriverLocation",
    permissions = {
        @Permission(alias = "location", strings = { Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION }),
        @Permission(alias = "notifications", strings = { Manifest.permission.POST_NOTIFICATIONS })
    }
)
public class TimovoDriverLocationPlugin extends Plugin {
    @PluginMethod
    public void start(PluginCall call) {
        if (getPermissionState("location") != PermissionState.GRANTED) {
            requestPermissionForAlias("location", call, "locationPermissionResult");
            return;
        }
        if (Build.VERSION.SDK_INT >= 33 && getPermissionState("notifications") != PermissionState.GRANTED) {
            requestPermissionForAlias("notifications", call, "notificationPermissionResult");
            return;
        }
        startService(call);
    }

    @PermissionCallback
    private void notificationPermissionResult(PluginCall call) {
        if (Build.VERSION.SDK_INT >= 33 && getPermissionState("notifications") != PermissionState.GRANTED) {
            call.reject("TIMOVO needs notification permission to show when background location sharing is active.");
            return;
        }
        startService(call);
    }

    @PermissionCallback
    private void locationPermissionResult(PluginCall call) {
        if (getPermissionState("location") != PermissionState.GRANTED) {
            call.reject("TIMOVO needs location permission to share driver location.");
            return;
        }
        if (Build.VERSION.SDK_INT >= 33 && getPermissionState("notifications") != PermissionState.GRANTED) {
            requestPermissionForAlias("notifications", call, "notificationPermissionResult");
            return;
        }
        startService(call);
    }

    private void startService(PluginCall call) {
        String url = call.getString("supabaseUrl");
        if (url == null) url = "";
        String key = call.getString("anonKey");
        if (key == null) key = "";
        String token = call.getString("accessToken");
        if (token == null) token = "";
        String driverId = call.getString("driverId");
        if (driverId == null) driverId = "";
        Long expiresAt = call.getLong("expiresAt");
        boolean trustedSupabaseEndpoint = false;
        try {
            URI endpoint = new URI(url);
            trustedSupabaseEndpoint =
                "https".equalsIgnoreCase(endpoint.getScheme()) &&
                "xgtqeoeuxlvqwyqyolki.supabase.co".equalsIgnoreCase(endpoint.getHost()) &&
                endpoint.getPort() == -1 &&
                endpoint.getUserInfo() == null &&
                (endpoint.getPath() == null || endpoint.getPath().isEmpty()) &&
                endpoint.getQuery() == null &&
                endpoint.getFragment() == null;
        } catch (Exception ignored) {
            // Malformed or untrusted endpoints must never receive a session token.
        }
        if (!trustedSupabaseEndpoint || key.isEmpty() || token.isEmpty() || driverId.isEmpty()) {
            call.reject("A valid authenticated TIMOVO session is required.");
            return;
        }
        if (expiresAt == null || expiresAt <= System.currentTimeMillis() / 1000L) {
            call.reject("Your secure session has expired. Reopen TIMOVO and sign in again.");
            return;
        }
        Intent intent = new Intent(getContext(), TimovoDriverLocationService.class);
        intent.putExtra(TimovoDriverLocationService.EXTRA_URL, url);
        intent.putExtra(TimovoDriverLocationService.EXTRA_KEY, key);
        intent.putExtra(TimovoDriverLocationService.EXTRA_TOKEN, token);
        intent.putExtra(TimovoDriverLocationService.EXTRA_DRIVER, driverId);
        intent.putExtra(TimovoDriverLocationService.EXTRA_EXPIRES, expiresAt);
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) getContext().startForegroundService(intent);
            else getContext().startService(intent);
            call.resolve();
        } catch (Exception error) {
            call.reject("Android could not start secure background location sharing.", error);
        }
    }

    @PluginMethod
    public void stop(PluginCall call) {
        getContext().stopService(new Intent(getContext(), TimovoDriverLocationService.class));
        call.resolve();
    }
}
