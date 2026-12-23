package com.shcworks.shelfplus.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.KeyEvent
import android.widget.RemoteViews
import com.ryanheise.audioservice.MediaButtonReceiver
import com.shcworks.shelfplus.MainActivity
import com.shcworks.shelfplus.R

class ShelfPlayerWidgetProvider : AppWidgetProvider() {
    companion object {
        fun requestUpdate(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, ShelfPlayerWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) return
            val intent = Intent(context, ShelfPlayerWidgetProvider::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            context.sendBroadcast(intent)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (widgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, widgetId)
        }
    }

    private fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        val prefs = context.getSharedPreferences(
            HomeWidgetHostApiImpl.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        val itemId = prefs.getString(HomeWidgetHostApiImpl.KEY_ITEM_ID, null)
        val title = prefs.getString(HomeWidgetHostApiImpl.KEY_TITLE, null)
        val author = prefs.getString(HomeWidgetHostApiImpl.KEY_AUTHOR, null)
        val chapterTitle = prefs.getString(HomeWidgetHostApiImpl.KEY_CHAPTER_TITLE, null)
        val progressRatio = prefs.getFloat(HomeWidgetHostApiImpl.KEY_PROGRESS_RATIO, 0f)
        val remainingSec = prefs.getLong(HomeWidgetHostApiImpl.KEY_REMAINING_SEC, 0L)
        val isPlaying = prefs.getBoolean(HomeWidgetHostApiImpl.KEY_IS_PLAYING, false)

        val views = RemoteViews(context.packageName, R.layout.shelf_player_widget)
        if (itemId.isNullOrEmpty()) {
            views.setTextViewText(R.id.widget_title, "Shelf Plus")
            views.setTextViewText(R.id.widget_subtitle, "Tap to open library")
            views.setTextViewText(R.id.widget_remaining, "")
            views.setProgressBar(R.id.widget_progress, 1000, 0, false)
            views.setImageViewResource(R.id.widget_play_pause, R.drawable.ic_widget_play)
        } else {
            views.setTextViewText(R.id.widget_title, title ?: "Shelf Plus")
            val subtitle = when {
                !chapterTitle.isNullOrEmpty() -> chapterTitle
                !author.isNullOrEmpty() -> author
                else -> ""
            }
            views.setTextViewText(R.id.widget_subtitle, subtitle)
            views.setTextViewText(R.id.widget_remaining, formatRemaining(remainingSec))
            val progressInt = (progressRatio.coerceIn(0f, 1f) * 1000f).toInt()
            views.setProgressBar(R.id.widget_progress, 1000, progressInt, false)
            views.setImageViewResource(
                R.id.widget_play_pause,
                if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
            )
        }

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val launchPending = PendingIntent.getActivity(
            context,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.widget_root, launchPending)

        views.setOnClickPendingIntent(
            R.id.widget_rewind,
            buildMediaButtonPendingIntent(context, 1, KeyEvent.KEYCODE_MEDIA_REWIND),
        )
        views.setOnClickPendingIntent(
            R.id.widget_play_pause,
            buildMediaButtonPendingIntent(context, 2, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE),
        )
        views.setOnClickPendingIntent(
            R.id.widget_forward,
            buildMediaButtonPendingIntent(context, 3, KeyEvent.KEYCODE_MEDIA_FAST_FORWARD),
        )

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    private fun buildMediaButtonPendingIntent(
        context: Context,
        requestCode: Int,
        keyCode: Int,
    ): PendingIntent {
        val intent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
            component = ComponentName(context, MediaButtonReceiver::class.java)
            putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun formatRemaining(remainingSec: Long): String {
        if (remainingSec <= 0L) return ""
        if (remainingSec < 60L) return "<1m left"
        val totalMin = remainingSec / 60L
        val hours = totalMin / 60L
        val mins = totalMin % 60L
        return if (hours > 0L) "${hours}h ${mins}m left" else "${mins}m left"
    }
}
