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
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "neuroscript/device")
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
                val caps = network.getNetworkCapabilities(network.activeNetwork)
                val wifi = caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
                result.success(mapOf(
                    // Downloads work on any internet connection: Wi-Fi or mobile data.
                    "online" to (caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true),
                    "wifi" to (wifi && !network.isActiveNetworkMetered),
                    "free" to filesDir.usableSpace,
                    // A phone sold as 4 GB reports about 3.6-3.9 GB total. Gate on
                    // free memory, which the model actually needs (~0.9 GB).
                    "memory" to (memory.totalMem >= 3_400_000_000L && !memory.lowMemory &&
                        memory.availMem >= 900_000_000L && android.os.Process.is64Bit()),
                    "battery" to (battery.isCharging ||
                        battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) >= 20),
                    "cool" to (Build.VERSION.SDK_INT < 29 ||
                        power.currentThermalStatus < PowerManager.THERMAL_STATUS_MODERATE)
                ))
            }
    }
}
