package net.astraiq.sarfiati

import android.Manifest
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger,"sarfiyat/task_reminders").setMethodCallHandler { call,result ->
            try {
                when(call.method) {
                    "permission" -> {
                        if(Build.VERSION.SDK_INT>=33 && !TaskReminders.allowed(this)) {
                            if(permissionResult!=null) result.success(false)
                            else { permissionResult=result; requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS),8041) }
                        } else result.success(TaskReminders.allowed(this))
                    }
                    "owner" -> { TaskReminders.owner(this,call.arguments as String);result.success(null) }
                    "sync" -> {
                        val args=call.arguments as Map<*,*>
                        @Suppress("UNCHECKED_CAST")
                        TaskReminders.sync(this,args["owner"] as String,args["tasks"] as List<Map<String,Any>>)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch(e: Exception) { result.error("reminder_error","تعذر ضبط التذكير",null) }
        }
    }
    override fun onRequestPermissionsResult(requestCode:Int,permissions:Array<out String>,grantResults:IntArray) {
        super.onRequestPermissionsResult(requestCode,permissions,grantResults)
        if(requestCode==8041) { permissionResult?.success(TaskReminders.allowed(this));permissionResult=null }
    }
}
