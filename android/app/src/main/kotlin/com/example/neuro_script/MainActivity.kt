package com.example.neuro_script

import android.app.ActivityManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "neuroscript/device")
            .setMethodCallHandler { call, result ->
                if (call.method != "capacity") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val memory = ActivityManager.MemoryInfo()
                getSystemService(ActivityManager::class.java).getMemoryInfo(memory)
                val battery = getSystemService(BatteryManager::class.java)
                val power = getSystemService(PowerManager::class.java)
                val network = getSystemService(ConnectivityManager::class.java)
                val wifi = network.getNetworkCapabilities(network.activeNetwork)
                    ?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
                result.success(mapOf(
                    "wifi" to (wifi && !network.isActiveNetworkMetered),
                    "free" to filesDir.usableSpace,
                    "memory" to (memory.totalMem >= 4_000_000_000L && !memory.lowMemory &&
                        memory.availMem >= 1_100_000_000L && android.os.Process.is64Bit()),
                    "battery" to (battery.isCharging ||
                        battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) >= 20),
                    "cool" to (Build.VERSION.SDK_INT < 29 ||
                        power.currentThermalStatus < PowerManager.THERMAL_STATUS_MODERATE)
                ))
            }
    }
}
