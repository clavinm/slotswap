package com.slotswap.slotswap_mobile

import android.app.Activity
import android.content.Intent
import android.os.Bundle

// Disabling an alias while its activity is on screen can dismiss that activity
// even with DONT_KILL_APP. Only this short-lived entry point uses the alias.
class LauncherActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startActivity(Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            // Android also checks the task's base intent when disabling a
            // component. Give Flutter its own task rooted at MainActivity.
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        })
        finish()
    }
}
