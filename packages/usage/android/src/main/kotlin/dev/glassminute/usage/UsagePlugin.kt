package dev.glassminute.usage

import android.app.AppOpsManager
import android.app.usage.UsageEvents.Event
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

// Registered on both the UI and WorkManager engines.
class UsagePlugin : FlutterPlugin {
    private val packages = mutableMapOf<String,String>()
    private fun icon(context: Context, name: String): ByteArray? = runCatching {
        val drawable = context.packageManager.getApplicationIcon(packages[name] ?: name)
        val bitmap = android.graphics.Bitmap.createBitmap(48,48,android.graphics.Bitmap.Config.ARGB_8888)
        drawable.setBounds(0,0,48,48)
        drawable.draw(android.graphics.Canvas(bitmap))
        val bytes = java.io.ByteArrayOutputStream()
        bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG,100,bytes)
        bytes.toByteArray()
    }.getOrNull()
    private lateinit var channel: MethodChannel
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        val messenger = binding.binaryMessenger
        channel = MethodChannel(messenger, "drift/usage", io.flutter.plugin.common.StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue())
        channel.setMethodCallHandler { call, result ->
            val allowed = context.getSystemService(AppOpsManager::class.java).checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,context.applicationInfo.uid,context.packageName
            ) == AppOpsManager.MODE_ALLOWED
            when {
                call.method == "icon" -> result.success(icon(context,call.arguments as String))
                call.method == "settings" -> {
                    context.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(null)
                }
                call.method == "allowed" -> result.success(allowed)
                !allowed -> result.error("permission","Enable Usage Access for Driftboard",null)
                call.method == "read" -> result.success(read(context,(call.arguments as Number).toLong()))
                else -> result.notImplemented()
            }
        }
    }
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    private fun read(context: Context, since: Long): List<List<Any>> {
        val now = System.currentTimeMillis()
        val manager = context.getSystemService(UsageStatsManager::class.java)
        if (!context.getSystemService(android.os.UserManager::class.java).isUserUnlocked) {
            error("Unlock the device before syncing")
        }
        val rows = mutableListOf<List<Any>>()
        val labels = mutableMapOf<String,String>()
        val pm = context.packageManager
        var active: String? = null
        var start = since
        var interactive = true
        fun close(end: Long) {
            active?.let { pkg ->
                if (end > start) {
                    val label = labels.getOrPut(pkg) {
                        runCatching { pm.getApplicationLabel(pm.getApplicationInfo(pkg,0)).toString() }.getOrDefault(pkg)
                    }
                    packages[label] = pkg
                    rows.add(listOf(label,start,end))
                }
            }
            active = null
        }
        val event = Event()
        // Avoid a single month-sized result. Preserve foreground state across
        // adjacent queries, including sessions that cross midnight.
        var from = since - 86400000L
        while (from < now) {
            val until = minOf(now, from + 86400000L)
            val events = manager.queryEvents(from, until)
            from = until
            if (events == null) {
                if (until == now) error("Android usage history unavailable")
                continue
            }
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                when (event.eventType) {
                    Event.ACTIVITY_RESUMED -> {
                        close(event.timeStamp)
                        val pkg = event.packageName
                        if (interactive && pkg != null && pkg !in ignored) {
                            active = pkg
                            start = maxOf(since,event.timeStamp)
                        }
                    }
                    Event.ACTIVITY_PAUSED ->
                        if (active == event.packageName) close(event.timeStamp)
                    Event.SCREEN_NON_INTERACTIVE, Event.KEYGUARD_SHOWN, Event.DEVICE_SHUTDOWN -> {
                        close(event.timeStamp)
                        interactive = false
                    }
                    Event.KEYGUARD_HIDDEN, Event.DEVICE_STARTUP, Event.SCREEN_INTERACTIVE -> interactive = true
                }
            }
        }
        close(now)
        return rows
    }
    private val ignored = setOf("android","com.android.systemui","com.android.launcher3",
        "com.google.android.apps.nexuslauncher","com.android.permissioncontroller",
        "com.google.android.permissioncontroller","com.android.inputmethod.latin",
        "com.google.android.inputmethod.latin")
}
