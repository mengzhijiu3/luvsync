package com.luvsync.luvsync

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.os.Build
import android.util.Base64
import android.view.View
import android.widget.RemoteViews

class LuvSyncWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateAllWidgets(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        fun updateAllWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val prefs = context.getSharedPreferences("luvsync_widget", Context.MODE_PRIVATE)
            val note = prefs.getString("note", "打开 LuvSync 传一张纸条或照片给 Ta 吧 💌") ?: ""
            val sender = prefs.getString("senderName", "LuvSync") ?: "LuvSync"
            val photoBase64 = prefs.getString("photoBase64", "") ?: ""
            val lovePoints = prefs.getInt("lovePoints", 50)
            val petName = prefs.getString("petName", "糯米团") ?: "糯米团"

            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val launchIntent = Intent(context, MainActivity::class.java)
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                pendingFlags
            )

            for (widgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.luvsync_widget)
                views.setTextViewText(R.id.widget_sender, "💓 $sender")
                views.setTextViewText(R.id.widget_love, "🐱 $petName · $lovePoints")
                views.setTextViewText(R.id.widget_note, note)
                views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

                if (photoBase64.isNotEmpty()) {
                    try {
                        val bytes = Base64.decode(photoBase64, Base64.DEFAULT)
                        val bmp = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                        if (bmp != null) {
                            views.setImageViewBitmap(R.id.widget_photo, bmp)
                            views.setViewVisibility(R.id.widget_photo, View.VISIBLE)
                        } else {
                            views.setViewVisibility(R.id.widget_photo, View.GONE)
                        }
                    } catch (_: Exception) {
                        views.setViewVisibility(R.id.widget_photo, View.GONE)
                    }
                } else {
                    views.setViewVisibility(R.id.widget_photo, View.GONE)
                }

                appWidgetManager.updateAppWidget(widgetId, views)
            }
        }
    }
}
