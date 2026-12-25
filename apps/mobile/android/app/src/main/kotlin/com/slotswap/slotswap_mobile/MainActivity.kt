package com.slotswap.slotswap_mobile

import android.content.ComponentName
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "slotswap/festival").setMethodCallHandler { call, result ->
            if (call.method != "setIcon") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                switchLauncher(call.arguments as? String ?: "default")
                result.success(null)
            } catch (error: RuntimeException) {
                result.error("icon", error.message, null)
            }
        }
    }

    private fun switchLauncher(selected: String) {
        val icons = listOf("default", "christmas", "newyear", "sankranti", "eid", "holi", "onam", "diwali")
        require(selected in icons)
        val enabled = PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        val disabled = PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        val flags = PackageManager.DONT_KILL_APP
        // Older launchers must see the new entry before we retire the previous one.
        val changes = icons.sortedBy { it != selected }.mapNotNull { id ->
            val component = ComponentName(this, "$packageName.Festival_$id")
            val current = packageManager.getComponentEnabledSetting(component)
            val active = if (current == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT) {
                id == "default"
            } else current == enabled
            if (active == (id == selected)) null
            else component to if (id == selected) enabled else disabled
        }
        if (changes.isEmpty()) return
        if (Build.VERSION.SDK_INT >= 33) {
            packageManager.setComponentEnabledSettings(changes.map { (component, state) ->
                PackageManager.ComponentEnabledSetting(component, state, flags)
            })
        } else {
            changes.forEach { (component, state) ->
                packageManager.setComponentEnabledSetting(component, state, flags)
            }
        }
    }

    override fun onResume() {
        super.onResume()
        updateRefreshRatePreference()
    }

    @Suppress("DEPRECATION")
    private fun updateRefreshRatePreference() {
        val display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            this.display
        } else {
            windowManager.defaultDisplay
        } ?: return
        val activeMode = display.mode
        val availableRate = display.supportedModes
            .filter {
                it.physicalWidth == activeMode.physicalWidth &&
                    it.physicalHeight == activeMode.physicalHeight
            }
            .maxOfOrNull { it.refreshRate } ?: return
        val powerManager = getSystemService(PowerManager::class.java)

        // Hint to Android without requesting a change in resolution. Flutter
        // schedules frames using the rate that Android actually selects.
        val preferredRate = if (availableRate > 60.5f && !powerManager.isPowerSaveMode) {
            availableRate
        } else {
            0f
        }
        val attributes = window.attributes
        if (attributes.preferredRefreshRate != preferredRate) {
            attributes.preferredRefreshRate = preferredRate
            window.attributes = attributes
        }
    }
}
