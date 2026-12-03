package com.shcworks.shelfplus.widget

import android.content.Context

class HomeWidgetHostApiImpl(private val context: Context) : HomeWidgetHostApi {
    companion object {
        const val PREFS_NAME = "shelf_plus_home_widget"
        const val KEY_ITEM_ID = "item_id"
        const val KEY_TITLE = "title"
        const val KEY_AUTHOR = "author"
        const val KEY_CHAPTER_TITLE = "chapter_title"
        const val KEY_PROGRESS_RATIO = "progress_ratio"
        const val KEY_REMAINING_SEC = "remaining_sec"
        const val KEY_IS_PLAYING = "is_playing"
        const val KEY_COVER_PATH = "cover_path"
        const val KEY_UPDATED_AT_MS = "updated_at_ms"
    }

    override fun updateWidget(payload: HomeWidgetPayload) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putString(KEY_ITEM_ID, payload.itemId)
            .putString(KEY_TITLE, payload.title)
            .putString(KEY_AUTHOR, payload.author)
            .putString(KEY_CHAPTER_TITLE, payload.chapterTitle)
            .putFloat(KEY_PROGRESS_RATIO, payload.progressRatio.toFloat())
            .putLong(KEY_REMAINING_SEC, payload.remainingSec)
            .putBoolean(KEY_IS_PLAYING, payload.isPlaying)
            .putString(KEY_COVER_PATH, payload.coverPath)
            .putLong(KEY_UPDATED_AT_MS, payload.updatedAtMs)
            .apply()
        ShelfPlayerWidgetProvider.requestUpdate(context)
    }

    override fun clearWidget() {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().clear().apply()
        ShelfPlayerWidgetProvider.requestUpdate(context)
    }
}
