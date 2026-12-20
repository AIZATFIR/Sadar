package com.aizatfir.sadar

import android.app.*
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.*
import android.provider.Settings
import android.view.*
import android.widget.*
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.abs
import kotlin.math.max

class FloatingSadarService : Service() {
    companion object {
        private const val PREFS = "sadar_floating"
        private const val SNAPSHOT_KEY = "snapshot"
        private const val COMPACT_KEY = "compact"
        private var active: FloatingSadarService? = null
        fun isVisible() = active?.root != null
        fun updateSnapshot(value: JSONObject) {
            active?.let {
                it.snapshot = value
                it.persistSnapshot()
                it.updateForegroundNotification()
            }
        }
        fun updateExternalTimer(isActive: Boolean, value: JSONObject) {
            val service = active ?: return
            val sessionId = value.optString("sessionId")
            val existing = service.externalTimer
            if (!isActive && existing?.optString("sessionId") != sessionId) return
            service.externalTimer = if (isActive) value else null
            service.renderContent()
            service.updateForegroundNotification()
        }
    }
    private lateinit var wm: WindowManager
    private var root: LinearLayout? = null
    private var content: LinearLayout? = null
    private var params: WindowManager.LayoutParams? = null
    private var compact = false
    private var snapshot = JSONObject()
    private var lastPersistedSnapshot: String? = null
    private var externalTimer: JSONObject? = null
    private var notificationText: Triple<String, String, String>? = null
    private val handler = Handler(Looper.getMainLooper())
    private val ink = Color.rgb(46, 43, 38)
    private val paper = Color.rgb(245, 240, 229)
    private val ticker = object : Runnable {
        override fun run() {
            renderContent()
            handler.postDelayed(this, 1000)
        }
    }
    override fun onBind(intent: Intent?) = null
    override fun onCreate() {
        super.onCreate()
        active = this
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
    }
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == "stop") {
            clearSavedPanel()
            stopSelf()
            return START_NOT_STICKY
        }
        if (!Settings.canDrawOverlays(this)) { stopSelf(); return START_NOT_STICKY }
        val suppliedSnapshot = intent?.getStringExtra("snapshot")
        snapshot = try {
            JSONObject(suppliedSnapshot ?: getSavedSnapshot())
        } catch (_: Exception) {
            JSONObject()
        }
        lastPersistedSnapshot = snapshot.toString()
        if (suppliedSnapshot != null) persistSnapshot()
        compact = getSharedPreferences(PREFS, MODE_PRIVATE).getBoolean(COMPACT_KEY, false)
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        val channel = "sadar_floating"
        if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(
            NotificationChannel(channel, "Panel Sadar", NotificationManager.IMPORTANCE_LOW))
        val launch = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val stop = PendingIntent.getService(this, 1, Intent(this, FloatingSadarService::class.java).setAction("stop"), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val notification = buildNotification(channel, launch, stop)
        if (Build.VERSION.SDK_INT >= 34) startForeground(4601, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        else startForeground(4601, notification)
        if (root == null) {
            params = WindowManager.LayoutParams(dp(300), WindowManager.LayoutParams.WRAP_CONTENT,
                if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT).apply {
                gravity = Gravity.TOP or Gravity.START; x = dp(12); y = dp(48)
            }
            rebuild()
            handler.post(ticker)
        } else renderContent()
        return START_STICKY
    }
    private fun updateForegroundNotification() {
        if (root == null) return
        if (notificationText == notificationContent()) return
        val launch = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val stop = PendingIntent.getService(this, 1, Intent(this, FloatingSadarService::class.java).setAction("stop"), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val value = buildNotification("sadar_floating", launch, stop)
        getSystemService(NOTIFICATION_SERVICE).let { service ->
            (service as NotificationManager).notify(4601, value)
        }
    }
    private fun notificationContent(): Triple<String, String, String> {
        val title = externalTimer?.optString("title")?.takeIf { it.isNotBlank() }
            ?: snapshot.optString("title").ifBlank { "Panel Sadar aktif" }
        val next = snapshot.optString("next")
        val external = externalTimer
        val active = external?.optBoolean("active") ?: snapshot.optBoolean("timerActive")
        val paused = external?.optBoolean("paused") ?: snapshot.optBoolean("paused")
        val now = System.currentTimeMillis()
        val remainingSeconds = when {
            external != null && paused -> external.optInt("remainingSeconds")
            external != null -> max(0L, (external.optLong("sentAtMs") + external.optInt("remainingSeconds") * 1000L - now) / 1000).toInt()
            paused -> snapshot.optInt("remainingSeconds")
            else -> max(0L, (snapshot.optLong("deadlineMs") - now) / 1000).toInt()
        }
        val minutesLeft = (remainingSeconds + 59) / 60
        val category = snapshot.optString("category")
            .takeIf { it.isNotBlank() && (external == null || title == snapshot.optString("title")) }
        val categoryPrefix = category?.let { "$it · " }.orEmpty()
        val status = when {
            paused -> "${categoryPrefix}Dijeda · $minutesLeft menit tersisa"
            active -> "${categoryPrefix}Sisa $minutesLeft menit"
            remainingSeconds > 0 -> "${categoryPrefix}Sisa blok $minutesLeft menit"
            category != null -> category
            else -> "Kegiatan saat ini"
        }
        val text = listOfNotNull(
            status,
            next.takeIf { it.isNotBlank() }?.let { "Berikutnya · $it" },
        ).joinToString(" · ")
        val note = snapshot.optString("note").trim()
            .takeIf { external == null || title == snapshot.optString("title") }
            .orEmpty()
        return Triple(title, text, note)
    }
    private fun buildNotification(channel: String, launch: PendingIntent, stop: PendingIntent): Notification {
        val (title, text, note) = notificationContent()
        notificationText = Triple(title, text, note)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channel) else Notification.Builder(this)
        val expanded = if (note.isBlank()) text else "$text\n\nCatatan\n$note"
        return builder.setSmallIcon(android.R.drawable.ic_menu_recent_history)
            .setContentTitle(title).setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(expanded))
            .setContentIntent(launch).setOngoing(true)
            .addAction(Notification.Action.Builder(null, "Tutup panel", stop).build()).build()
    }
    private fun persistSnapshot() {
        val saved = JSONObject(snapshot.toString())
        if (!saved.optBoolean("paused")) saved.remove("remainingSeconds")
        val encoded = saved.toString()
        if (encoded == lastPersistedSnapshot) return
        lastPersistedSnapshot = encoded
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .putString(SNAPSHOT_KEY, encoded)
            .apply()
    }
    private fun getSavedSnapshot() = getSharedPreferences(PREFS, MODE_PRIVATE)
        .getString(SNAPSHOT_KEY, "{}") ?: "{}"
    private fun saveCompactState() {
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .putBoolean(COMPACT_KEY, compact)
            .apply()
    }
    private fun clearSavedPanel() {
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .remove(SNAPSHOT_KEY)
            .putBoolean(COMPACT_KEY, false)
            .apply()
    }
    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()
    private fun label(value: String, size: Float = 16f) = TextView(this).apply {
        text = value; textSize = size; setTextColor(ink)
        setPadding(dp(12), dp(5), dp(12), dp(5))
    }
    private fun button(title: String, action: () -> Unit) = TextView(this).apply {
        text = title; textSize = 18f; setTextColor(ink); gravity = Gravity.CENTER
        minWidth = dp(48); minimumHeight = dp(48); contentDescription = title
        setOnClickListener { action() }
    }
    private fun rebuild() {
        root?.let { wm.removeView(it) }
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply { setColor(paper); cornerRadius = dp(if (compact) 24 else 16).toFloat() }
            elevation = dp(5).toFloat()
        }
        root = box
        if (compact) {
            val icon = button("◉") {
                compact = false
                saveCompactState()
                rebuild()
            }.apply { contentDescription = "Buka panel Sadar" }
            drag(icon)
            box.addView(icon)
        } else {
            val bar = LinearLayout(this).apply { gravity = Gravity.CENTER_VERTICAL }
            val title = label("Sadar", 18f).apply { typeface = Typeface.DEFAULT_BOLD; minimumHeight = dp(48) }
            drag(title)
            bar.addView(title, LinearLayout.LayoutParams(0, dp(48), 1f))
            bar.addView(button("−") {
                compact = true
                saveCompactState()
                rebuild()
            }.apply { contentDescription = "Ciutkan panel" })
            bar.addView(button("↗") {
                startActivity(Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP))
            }.apply { contentDescription = "Buka Sadar" })
            bar.addView(button("×") {
                clearSavedPanel()
                stopSelf()
            }.apply { contentDescription = "Tutup panel Sadar" })
            box.addView(bar)
            content = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(0, 0, 0, dp(12)) }
            box.addView(ScrollView(this).apply { addView(content) }, LinearLayout.LayoutParams(-1, dp(270)))
        }
        params!!.width = dp(if (compact) 48 else 300).coerceAtMost(resources.displayMetrics.widthPixels)
        params!!.height = if (compact) dp(48) else WindowManager.LayoutParams.WRAP_CONTENT
        clampPosition()
        try { wm.addView(box, params) } catch (_: SecurityException) { stopSelf() }
        renderContent()
    }
    private fun renderContent() {
        if (compact || root == null) return
        val list = content ?: return
        list.removeAllViews()
        val now = System.currentTimeMillis()
        val day = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(now))
        val minute = SimpleDateFormat("H", Locale.US).format(Date(now)).toInt() * 60 + SimpleDateFormat("m", Locale.US).format(Date(now)).toInt()
        val sameDay = day == snapshot.optString("day")
        val activities = snapshot.optJSONArray("activities")
        var current: JSONObject? = null
        var next: JSONObject? = null
        if (sameDay && activities != null) for (i in 0 until activities.length()) {
            val row = activities.getJSONObject(i)
            if (row.optInt("start") <= minute && row.optInt("end") > minute && current == null) current = row
            if (row.optInt("start") > minute && next == null) next = row
        }
        val allTasks = snapshot.optJSONArray("allTasks")
        var currentTask: JSONObject? = null
        if (sameDay && current != null && allTasks != null) {
            for (i in 0 until allTasks.length()) {
                val task = allTasks.getJSONObject(i)
                if (belongsToActivity(task, current!!) &&
                    !task.isNull("start") && !task.isNull("end") &&
                    task.optInt("start") <= minute && task.optInt("end") > minute) {
                    currentTask = task
                    break
                }
            }
        }
        var nextTaskInCurrent: JSONObject? = null
        var nextTaskInCurrentStart = Int.MAX_VALUE
        if (sameDay && current != null && allTasks != null) {
            for (i in 0 until allTasks.length()) {
                val task = allTasks.getJSONObject(i)
                val taskStart = task.optInt("start", Int.MAX_VALUE)
                if (belongsToActivity(task, current!!) &&
                    !task.isNull("start") && !task.isNull("end") &&
                    taskStart > minute && taskStart < nextTaskInCurrentStart) {
                    nextTaskInCurrent = task
                    nextTaskInCurrentStart = taskStart
                }
            }
        }
        var nextTask: JSONObject? = null
        var nextTaskStart = Int.MAX_VALUE
        if (sameDay && next != null && allTasks != null) {
            for (i in 0 until allTasks.length()) {
                val task = allTasks.getJSONObject(i)
                val taskStart = task.optInt("start", Int.MAX_VALUE)
                if (belongsToActivity(task, next!!) &&
                    !task.isNull("start") && !task.isNull("end") &&
                    taskStart >= minute && taskStart < nextTaskStart) {
                    nextTask = task
                    nextTaskStart = taskStart
                }
            }
        }
        val external = externalTimer
        val timerActive = external?.optBoolean("active") ?: snapshot.optBoolean("timerActive")
        val paused = external?.optBoolean("paused") ?: snapshot.optBoolean("paused")
        val title = if (external != null) external.optString("title")
            else if (timerActive) snapshot.optString("title") else currentTask?.optString("title") ?: current?.optString("title") ?: ""
        val displayedTask = currentTask?.takeIf { it.optString("title") == title }
        if (title.isNotBlank()) {
            val seconds = when {
                external != null && paused -> external.optInt("remainingSeconds")
                external != null -> max(0L, (external.optLong("sentAtMs") + external.optInt("remainingSeconds") * 1000L - now) / 1000).toInt()
                timerActive && paused -> snapshot.optInt("remainingSeconds")
                timerActive -> max(0L, (snapshot.optLong("deadlineMs") - now) / 1000).toInt()
                else -> max(0, ((currentTask?.optInt("end") ?: current!!.optInt("end")) - minute) * 60 - SimpleDateFormat("s", Locale.US).format(Date(now)).toInt())
            }
            list.addView(label(if (paused) "Dijeda" else if (timerActive && seconds <= 0) "Sesi selesai" else "Sekarang", 13f))
            list.addView(label(title, 23f).apply { typeface = Typeface.DEFAULT_BOLD })
            list.addView(label("%02d:%02d".format(seconds / 60, seconds % 60), 32f))
            if (currentTask != null) {
                current?.optString("title")?.takeIf { it.isNotBlank() }?.let {
                    list.addView(label(it, 15f))
                }
                currentTask?.optString("category")?.takeIf { it.isNotBlank() }?.let {
                    list.addView(label(it, 13f))
                }
            }
            external?.optString("place")?.takeIf { it.isNotBlank() }?.let {
                list.addView(label(it, 16f))
            }
        }
        val nextActivity = if (nextTaskInCurrent != null) current else next
        nextActivity?.let {
            val nextMinute = nextTaskInCurrent?.optInt("start")
                ?: nextTask?.optInt("start") ?: it.optInt("start")
            val nextTime = "%02d:%02d".format(Locale.US, nextMinute / 60, nextMinute % 60)
            val nextTitle = nextTaskInCurrent?.optString("title")
                ?: nextTask?.optString("title") ?: it.optString("title")
            list.addView(label("Berikutnya · $nextTime · $nextTitle"))
        }
        if (sameDay) {
            var shownTasks = 0
            if (allTasks != null) for (i in 0 until allTasks.length()) {
                val task = allTasks.getJSONObject(i)
                if (!sameTask(task, displayedTask) &&
                    !sameTask(task, nextTaskInCurrent) &&
                    (task.isNull("activityId") && task.optString("activitySyncId").isBlank() ||
                        (current != null && belongsToActivity(task, current!!))) &&
                    shownTasks < 5) {
                    val row = LinearLayout(this).apply { gravity = Gravity.CENTER_VERTICAL }
                    val color = task.optInt("colorValue")
                    if (color != 0) {
                        row.addView(View(this).apply {
                            background = GradientDrawable().apply {
                                shape = GradientDrawable.OVAL
                                setColor(color)
                            }
                        }, LinearLayout.LayoutParams(dp(8), dp(8)).apply { marginEnd = dp(8) })
                    }
                    val category = task.optString("category")
                    val title = task.optString("title")
                    val start = task.optInt("start", -1)
                    val time = if (start >= 0) "%02d:%02d · ".format(Locale.US, start / 60, start % 60) else ""
                    val details = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
                    details.addView(label("$time${if (category.isBlank()) title else "$category · $title"}", 15f))
                    task.optString("note").takeIf { it.isNotBlank() }?.let {
                        details.addView(label(it, 13f))
                    }
                    val steps = task.optJSONArray("steps")
                    if (steps != null && steps.length() > 0) {
                        details.addView(label((0 until minOf(2, steps.length())).joinToString(" · ") { steps.optString(it) }, 13f))
                    }
                    row.addView(details, LinearLayout.LayoutParams(0, -2, 1f))
                    list.addView(row)
                    shownTasks++
                }
            }
            val habits = snapshot.optJSONArray("habits")
            if (habits != null && habits.length() > 0) {
                list.addView(label("Belum dicatat hari ini", 13f))
                for (i in 0 until habits.length()) list.addView(label(habits.getString(i)))
            }
            val note = listOf(displayedTask?.optString("note") ?: "", current?.optString("note") ?: "", snapshot.optString("reflectionNote")).filter { it.isNotBlank() }.joinToString("\n")
            if (note.isNotBlank()) list.addView(label(note))
        }
        if (list.childCount == 0) list.addView(label("Belum ada kegiatan.", 20f))
        list.measure(View.MeasureSpec.makeMeasureSpec(params!!.width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        val scroll = list.parent as? ScrollView
        val height = list.measuredHeight.coerceAtMost(dp(270))
        if (scroll != null && scroll.layoutParams.height != height) {
            scroll.layoutParams = scroll.layoutParams.apply { this.height = height }
        }
    }
    private fun belongsToActivity(task: JSONObject, activity: JSONObject): Boolean {
        if (!task.isNull("activityId") && !activity.isNull("id") &&
            task.optLong("activityId", Long.MIN_VALUE) == activity.optLong("id", Long.MAX_VALUE)) return true
        val taskSyncId = task.optString("activitySyncId")
        return taskSyncId.isNotBlank() && taskSyncId == activity.optString("syncId")
    }
    private fun sameTask(a: JSONObject?, b: JSONObject?): Boolean =
        a != null && b != null && a.optString("id").isNotBlank() &&
            a.optString("id") == b.optString("id")
    private fun clampPosition() {
        val p = params ?: return
        p.x = p.x.coerceIn(0, max(0, resources.displayMetrics.widthPixels - p.width))
        p.y = p.y.coerceIn(0, max(0, resources.displayMetrics.heightPixels - dp(if (compact) 48 else 318)))
    }
    private fun drag(view: View) {
        var downX = 0f; var downY = 0f; var initialX = 0; var initialY = 0; var moved = false
        view.setOnTouchListener { v, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> { downX = e.rawX; downY = e.rawY; initialX = params!!.x; initialY = params!!.y; moved = false; true }
                MotionEvent.ACTION_MOVE -> {
                    if (abs(e.rawX - downX) > dp(4) || abs(e.rawY - downY) > dp(4)) moved = true
                    params!!.x = initialX + (e.rawX - downX).toInt(); params!!.y = initialY + (e.rawY - downY).toInt()
                    clampPosition(); root?.let { wm.updateViewLayout(it, params) }; true
                }
                MotionEvent.ACTION_UP -> { if (!moved) v.performClick(); true }
                else -> false
            }
        }
    }
    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        root?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        root = null
        active = null
        super.onDestroy()
    }
}
