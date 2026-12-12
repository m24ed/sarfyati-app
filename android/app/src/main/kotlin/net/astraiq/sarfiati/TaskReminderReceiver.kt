package net.astraiq.sarfiati

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import org.json.JSONObject

object TaskReminders {
    private const val CHANNEL = "personal_tasks"
    private fun prefs(c: Context) = c.getSharedPreferences("task_reminders", Context.MODE_PRIVATE)
    private fun alarm(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    private fun manager(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private fun intent(c: Context, key: String): PendingIntent = PendingIntent.getBroadcast(c, 0,
        Intent(c, TaskReminderReceiver::class.java).setData(Uri.parse("sarfiyat-reminder:" + Uri.encode(key))).putExtra("key", key),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    fun allowed(c: Context): Boolean = (Build.VERSION.SDK_INT < 33 || c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) &&
        (Build.VERSION.SDK_INT < 24 || manager(c).areNotificationsEnabled()) &&
        (Build.VERSION.SDK_INT < 26 || manager(c).getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
    fun owner(c: Context, owner: String) {
        val p = prefs(c)
        if (p.getString("owner", "") != owner) {
            val old = JSONObject(p.getString("tasks", "{}")!!)
            old.keys().forEach { key -> alarm(c).cancel(intent(c,key)); manager(c).cancel(key,1) }
            p.edit().clear().putString("owner",owner).commit()
        }
    }
    fun sync(c: Context, owner: String, tasks: List<Map<String,Any>>) {
        val p = prefs(c)
        if (p.getString("owner", "") != owner) return
        val old = JSONObject(p.getString("tasks", "{}")!!)
        val next = JSONObject()
        tasks.forEach { raw ->
            val key = raw["key"] as String
            val item = JSONObject(raw)
            val prev = old.optJSONObject(key)
            val unchanged = prev?.optLong("at") == item.optLong("at")
            item.put("delivered", unchanged && prev?.optBoolean("delivered") == true)
            next.put(key,item)
        }
        old.keys().forEach { key -> if (!next.has(key)) { alarm(c).cancel(intent(c,key)); manager(c).cancel(key,1) } }
        p.edit().putString("tasks",next.toString()).commit()
        next.keys().forEach { key ->
            val item = next.getJSONObject(key)
            if (!item.optBoolean("delivered") && item.getLong("at") > System.currentTimeMillis()) schedule(c,key,item.getLong("at"))
        }
    }
    private fun schedule(c: Context, key: String, at: Long) {
        if (Build.VERSION.SDK_INT >= 23) alarm(c).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at,intent(c,key))
        else alarm(c).set(AlarmManager.RTC_WAKEUP,at,intent(c,key))
    }
    fun restore(c: Context) {
        val tasks = JSONObject(prefs(c).getString("tasks", "{}")!!)
        tasks.keys().forEach { key -> val item=tasks.getJSONObject(key)
            if (!item.optBoolean("delivered")) schedule(c,key,maxOf(item.getLong("at"),System.currentTimeMillis()+1000))
        }
    }
    fun deliver(c: Context, key: String) {
        val p=prefs(c); val tasks=JSONObject(p.getString("tasks","{}")!!)
        val item=tasks.optJSONObject(key) ?: return
        if (item.optBoolean("delivered") || !key.startsWith(p.getString("owner", "")!! + "/")) return
        if (item.getLong("at") > System.currentTimeMillis()+1000) return
        if (!allowed(c)) return
        if (Build.VERSION.SDK_INT >= 26) manager(c).createNotificationChannel(NotificationChannel(CHANNEL,"تذكيرات المهام",NotificationManager.IMPORTANCE_DEFAULT))
        val launch=PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder=if(Build.VERSION.SDK_INT>=26) Notification.Builder(c,CHANNEL) else Notification.Builder(c)
        manager(c).notify(key,1,builder.setSmallIcon(android.R.drawable.ic_popup_reminder).setContentTitle("تذكير من صرفيات").setContentText(item.getString("title"))
            .setColor(android.graphics.Color.rgb(72,99,239)).setVisibility(Notification.VISIBILITY_PRIVATE).setContentIntent(launch).setAutoCancel(true).build())
        item.put("delivered",true);p.edit().putString("tasks",tasks.toString()).commit()
    }
}

class TaskReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) TaskReminders.restore(context)
        else intent.getStringExtra("key")?.let { TaskReminders.deliver(context,it) }
    }
}
