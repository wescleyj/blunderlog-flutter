package io.github.wescleyj.blunderlog

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

/**
 * O rei na tela inicial. Não calcula nada: o app manda a linha do tempo pronta e o widget mostra
 * o trecho atual e marca um despertador comum (sem acordar o celular) para o próximo.
 */
class KingWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = draw(context)

    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, options: Bundle,
    ) = draw(context)

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == TICK) draw(context) else super.onReceive(context, intent)
    }

    override fun onDisabled(context: Context) {
        alarms(context).cancel(tick(context))
    }

    companion object {
        const val TICK = "io.github.wescleyj.blunderlog.REI"
        const val OPEN = "io.github.wescleyj.blunderlog.TREINAR"
        private const val STORE = "rei"

        fun ids(context: Context): IntArray = AppWidgetManager.getInstance(context)
            .getAppWidgetIds(ComponentName(context, KingWidget::class.java))

        fun save(context: Context, timeline: String) {
            context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
                .edit().putString("linha", timeline).apply()
            draw(context)
        }

        private fun draw(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = ids(context)
            if (ids.isEmpty()) return
            val now = System.currentTimeMillis()
            val stored = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
                .getString("linha", null)
            var current: JSONObject? = null
            var next = 0L
            // Um valor ruim salvo não pode derrubar o widget a cada atualização.
            runCatching {
                val timeline = JSONArray(stored ?: "[]")
                for (i in 0 until timeline.length()) {
                    val entry = timeline.getJSONObject(i)
                    val from = entry.getLong("from")
                    if (from <= now) current = entry else { next = from; break }
                }
            }
            for (id in ids) {
                val width = manager.getAppWidgetOptions(id)
                    .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
                manager.updateAppWidget(id, views(context, current, width in 1 until 220, now))
            }
            if (next > 0) {
                // Sem permissão de alarme exato: a troca pode atrasar alguns minutos.
                alarms(context).setWindow(AlarmManager.RTC, next, 10 * 60_000L, tick(context))
            }
        }

        private fun views(context: Context, state: JSONObject?, small: Boolean, now: Long): RemoteViews {
            val views = RemoteViews(
                context.packageName,
                if (small) R.layout.king_small else R.layout.king_wide,
            )
            val mood = state?.optString("mood").orEmpty()
            val art = when (mood) {
                "radiant" -> R.drawable.king_radiant
                "content" -> R.drawable.king_content
                "impatient" -> R.drawable.king_impatient
                "annoyed" -> R.drawable.king_annoyed
                "furious" -> R.drawable.king_furious
                "fallen" -> R.drawable.king_fallen
                else -> R.drawable.king_waiting
            }
            views.setImageViewResource(R.id.king, art)
            // A roupa é uma camada por cima, na mesma pose do rei.
            val angle = when (mood) {
                "impatient" -> 9
                "annoyed" -> 15
                "furious" -> 22
                "fallen" -> 48
                else -> 0
            }
            val outfit = state?.optString("outfit").orEmpty()
            val hat = if (outfit.isEmpty()) 0 else context.resources.getIdentifier(
                "hat_${outfit}_$angle", "drawable", context.packageName,
            )
            views.setImageViewResource(R.id.hat, hat)
            val surprise = state?.optString("surprise").orEmpty()
            views.setImageViewResource(
                R.id.egg,
                if (surprise.isEmpty()) 0 else context.resources.getIdentifier(
                    "egg_$surprise", "drawable", context.packageName,
                ),
            )
            // Os textos vêm prontos do app, no idioma escolhido lá; os daqui só valem sem eles.
            val title = state?.optString("title")?.ifEmpty { null }
                ?: context.getString(R.string.king_fallback)
            views.setContentDescription(R.id.king, title)
            val streak = state?.optInt("streak") ?: 0
            val done = state?.optInt("done") ?: 0
            val goal = (state?.optInt("goal") ?: 0).coerceAtLeast(1)
            // Três traços como fração da meta; com alguma revisão, pelo menos um.
            val filled = if (done <= 0) 0 else (done * 3 / goal).coerceIn(1, 3)
            if (small) {
                views.setTextViewText(
                    R.id.title, state?.optString("smallTitle")?.ifEmpty { null } ?: "$streak",
                )
                views.setTextViewText(
                    R.id.subtitle,
                    state?.optString("smallSubtitle")?.ifEmpty { null } ?: "$done/$goal",
                )
            } else {
                views.setTextViewText(R.id.title, title)
                views.setTextViewText(R.id.subtitle, state?.optString("subtitle")?.ifEmpty { null } ?: "$done/$goal")
                val question = state?.optString("question").orEmpty()
                views.setTextViewText(R.id.question, question)
                views.setViewVisibility(
                    R.id.question, if (question.isEmpty()) View.GONE else View.VISIBLE,
                )
                val deadline = state?.optLong("deadline") ?: 0L
                views.setViewVisibility(R.id.countdown, if (deadline > now) View.VISIBLE else View.GONE)
                views.setViewVisibility(R.id.bars, if (deadline > now) View.GONE else View.VISIBLE)
                if (deadline > now) {
                    val base = SystemClock.elapsedRealtime() + (deadline - now)
                    views.setChronometer(R.id.countdown, base, null, true)
                    views.setChronometerCountDown(R.id.countdown, true)
                }
                listOf(R.id.bar1, R.id.bar2, R.id.bar3).forEachIndexed { i, bar ->
                    views.setInt(
                        bar, "setBackgroundResource",
                        if (i < filled) R.drawable.king_bar_on else R.drawable.king_bar_off,
                    )
                }
            }
            val open = Intent(context, MainActivity::class.java)
                .setAction(OPEN)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            views.setOnClickPendingIntent(
                R.id.root,
                PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE),
            )
            return views
        }

        private fun alarms(context: Context) =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        private fun tick(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context, 0, Intent(context, KingWidget::class.java).setAction(TICK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
