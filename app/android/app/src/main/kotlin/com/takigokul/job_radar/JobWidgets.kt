package com.takigokul.job_radar

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.widget.RemoteViews
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

private const val INK = 0xFFF4F5F8.toInt()
private const val DIM = 0xFF979DAD.toInt()
private const val TRACK = 0xFF272B35.toInt()
private const val ACCENT = 0xFFB4BEFF.toInt()
private const val MINT = 0xFF8FE3B5.toInt()
private const val AMBER = 0xFFFFC56E.toInt()

/** Home screen widgets. The app saves the numbers (lib/home_widgets.dart); these only draw them. */
abstract class JobWidget : AppWidgetProvider() {
    abstract fun views(c: Context, d: JSONObject, w: Float, h: Float): RemoteViews

    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) = ids.forEach { draw(c, m, it) }

    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, o: Bundle?) = draw(c, m, id)

    private fun draw(c: Context, m: AppWidgetManager, id: Int) {
        val o = m.getAppWidgetOptions(id)
        val w = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 300
        val h = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: 140
        // The layouts have 12dp of padding.
        m.updateAppWidget(id, views(c, saved(c), (w - 24f).coerceIn(80f, 700f), (h - 24f).coerceIn(40f, 500f)))
    }

    private fun saved(c: Context): JSONObject {
        val saved = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.jr.widgets", null)
        return try { JSONObject(saved ?: "{}") } catch (_: Exception) { JSONObject() }
    }

    /** Android 15 and later show this, with your own numbers, where widgets are picked. */
    fun preview(c: Context) {
        if (Build.VERSION.SDK_INT < 35) return
        AppWidgetManager.getInstance(c).setWidgetPreview(ComponentName(c, javaClass), AppWidgetProviderInfo.WIDGET_CATEGORY_HOME_SCREEN, views(c, saved(c), 306f, 126f))
    }

    /** Fills one image, and opens [open] in the app when it is tapped. */
    protected fun RemoteViews.show(c: Context, view: Int, b: Bitmap, says: String, open: String) {
        setImageViewBitmap(view, b)
        setContentDescription(view, says)
        val i = Intent(c, MainActivity::class.java).setAction("job_radar.open.$open").putExtra("open", open).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        setOnClickPendingIntent(view, PendingIntent.getActivity(c, 0, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
    }

    companion object {
        val all = mapOf("jobs" to JobsWidget::class.java, "heat" to HeatWidget::class.java)

        fun redraw(c: Context) = all.values.forEach { k ->
            val ids = AppWidgetManager.getInstance(c).getAppWidgetIds(ComponentName(c, k))
            if (ids.isNotEmpty()) c.sendBroadcast(Intent(c, k).setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE).putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids))
        }
    }
}

/** Four counts: in a row, or two by two when the widget is tall. */
class JobsWidget : JobWidget() {
    override fun views(c: Context, d: JSONObject, w: Float, h: Float): RemoteViews {
        val grid = w / h < 1.9f
        val rw = if (grid) w / 2 else w / 4
        val rh = if (grid) h / 2 else h
        val fresh = d.optInt("new"); val total = d.optInt("total"); val kochi = d.optInt("kochi"); val mnc = d.optInt("mnc")
        return RemoteViews(c.packageName, if (grid) R.layout.widget_grid else R.layout.widget_row).apply {
            show(c, R.id.fresh, ring(c, rw, rh, fresh, total, "New", ACCENT), "$fresh new jobs in 3 days", "new")
            show(c, R.id.total, ring(c, rw, rh, total, d.optInt("all"), "Total", INK), "$total open jobs", "jobs")
            show(c, R.id.kochi, ring(c, rw, rh, kochi, total, "Kochi", MINT), "$kochi open jobs in Kochi", "kochi")
            show(c, R.id.mnc, ring(c, rw, rh, mnc, total, "MNC", AMBER), "$mnc open jobs at big companies", "mnc")
        }
    }
}

class HeatWidget : JobWidget() {
    override fun views(c: Context, d: JSONObject, w: Float, h: Float) = RemoteViews(c.packageName, R.layout.widget_heat).apply {
        val days = d.optJSONObject("days") ?: JSONObject()
        val goal = d.optInt("goal", 5).coerceAtLeast(1)
        val key = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        val now = Calendar.getInstance()
        val row = (now.get(Calendar.DAY_OF_WEEK) + 5) % 7 // Monday is 0
        fun on(back: Int) = days.optInt(key.format((now.clone() as Calendar).apply { add(Calendar.DATE, -back) }.time))
        val week = (0..row).sumOf { on(it) }
        // The rings take the last quarter; see widget_heat.xml.
        show(c, R.id.heat, heat(c, w * .74f - 10, h, row, goal, ::on), "Applications by day", "me")
        show(c, R.id.left, ring(c, w * .26f, h / 2, week, goal * 7, "This week", ACCENT), "$week applications this week", "applied")
        show(c, R.id.right, ring(c, w * .26f, h / 2, on(0), goal, "Today", MINT, "This week"), "${on(0)} of $goal applications today", "applied")
    }
}

private fun canvas(c: Context, w: Float, h: Float, draw: Canvas.() -> Unit): Bitmap {
    val k = c.resources.displayMetrics.density
    val b = Bitmap.createBitmap((w * k).toInt().coerceAtLeast(1), (h * k).toInt().coerceAtLeast(1), Bitmap.Config.ARGB_8888)
    Canvas(b).apply { scale(k, k); draw() }
    return b
}

private fun text(c: Context, size: Float, color: Int, weight: Int, align: Paint.Align = Paint.Align.CENTER) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
    typeface = try { Typeface.createFromAsset(c.assets, "flutter_assets/assets/fonts/SchibstedGrotesk.ttf") } catch (_: Exception) { Typeface.DEFAULT_BOLD }
    fontVariationSettings = "'wght' $weight"
    textSize = size
    this.color = color
    textAlign = align
}

/** A count inside a progress circle, with its label below. */
private fun ring(c: Context, w: Float, h: Float, n: Int, of: Int, label: String, color: Int, longest: String = label) = canvas(c, w, h) {
    val small = (h * .15f).coerceIn(10f, 14f)
    val name = text(c, small, DIM, 500)
    // Every label in a widget gets the size that fits the longest one.
    while (name.measureText(longest) > w - 2 && name.textSize > 7) name.textSize -= .5f
    val size = minOf(w - 6, h - small - 14).coerceAtMost(130f)
    val line = (size * .085f).coerceIn(3.5f, 9f)
    val top = (h - size - small - 6) / 2
    val cy = top + size / 2
    val box = RectF(w / 2 - size / 2 + line / 2, top + line / 2, w / 2 + size / 2 - line / 2, top + size - line / 2)
    val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = line; strokeCap = Paint.Cap.ROUND; this.color = TRACK }
    drawOval(box, p)
    val part = if (of <= 0) 0f else (n.toFloat() / of).coerceIn(0f, 1f)
    if (part > 0) drawArc(box, -90f, (360 * part).coerceAtLeast(4f), false, p.apply { this.color = color })
    val count = text(c, size * .36f, INK, 700)
    while (count.measureText("$n") > size - line * 2 - 6 && count.textSize > 7) count.textSize -= .5f
    drawText("$n", w / 2, cy - (count.ascent() + count.descent()) / 2, count)
    drawText(label, w / 2, top + size + 6 + small * .75f, name)
}

/** Applications by day: a column per week, Monday on top, today outlined. */
private fun heat(c: Context, w: Float, h: Float, row: Int, goal: Int, on: (Int) -> Int) = canvas(c, w, h) {
    val gap = 3f; val head = 16f
    // At least ten weeks, even in a small widget.
    val cell = minOf((h - head + gap) / 7 - gap, (w + gap) / 10 - gap).coerceIn(4f, 18f)
    val weeks = ((w + gap) / (cell + gap)).toInt().coerceIn(1, 53)
    val left = w - weeks * (cell + gap) + gap // today stays at the right edge
    val top = head + (h - head - 7 * (cell + gap) + gap) / 2
    val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    val name = text(c, 10.5f, DIM, 500, Paint.Align.LEFT)
    var free = 0f
    for (x in 0 until weeks) {
        val px = left + x * (cell + gap)
        val monday = Calendar.getInstance().apply { add(Calendar.DATE, -((weeks - 1 - x) * 7 + row)) }
        if (monday.get(Calendar.DAY_OF_MONTH) <= 7 && px >= free) {
            val m = SimpleDateFormat("MMM", Locale.US).format(monday.time)
            if (px + name.measureText(m) <= w) {
                drawText(m, px, top - 5, name)
                free = px + name.measureText(m) + 6
            }
        }
        for (y in 0..6) {
            val back = (weeks - 1 - x) * 7 + row - y
            if (back < 0) break
            val n = on(back)
            // The same steps as the app's own heat map.
            val level = if (n == 0) 0f else if (n >= goal) 1f else floatArrayOf(.3f, .52f, .76f)[(n * 3 / goal).coerceIn(0, 2)]
            fill.style = Paint.Style.FILL
            fill.color = mix(0xFF1E2129.toInt(), ACCENT, level)
            val r = RectF(px, top + y * (cell + gap), px + cell, top + y * (cell + gap) + cell)
            drawRoundRect(r, 3.5f, 3.5f, fill)
            if (back == 0) {
                r.inset(.7f, .7f)
                drawRoundRect(r, 3f, 3f, fill.apply { style = Paint.Style.STROKE; strokeWidth = 1.4f; color = INK })
            }
        }
    }
}

private fun mix(a: Int, b: Int, t: Float): Int {
    fun ch(s: Int) = ((a shr s and 255) + ((b shr s and 255) - (a shr s and 255)) * t).toInt() shl s
    return (255 shl 24) or ch(16) or ch(8) or ch(0)
}
