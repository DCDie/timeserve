package com.example.e_stand_assistant

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class QuickAddWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { widgetId ->
            updateWidget(context, appWidgetManager, widgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(
            context,
            appWidgetManager,
            appWidgetId,
            newOptions,
        )
        updateWidget(context, appWidgetManager, appWidgetId)
    }

    private fun updateWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        widgetId: Int,
    ) {
        val options = appWidgetManager.getAppWidgetOptions(widgetId)
        val minWidth = options.getInt(
            AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,
            0,
        )

        val layoutId = when {
            minWidth in 1..130 -> R.layout.quick_add_widget_small
            minWidth >= 260 -> R.layout.quick_add_widget_large
            else -> R.layout.quick_add_widget
        }

        val views = RemoteViews(context.packageName, layoutId)

        if (layoutId == R.layout.quick_add_widget_large) {
            views.setOnClickPendingIntent(
                R.id.quick_add_widget_btn_house,
                launchIntent(context, "quick_add"),
            )
            views.setOnClickPendingIntent(
                R.id.quick_add_widget_btn_territory,
                launchIntent(context, "quick_add_territory"),
            )
            views.setOnClickPendingIntent(
                R.id.quick_add_widget_btn_hours,
                launchIntent(context, "quick_add_hours"),
            )
            views.setOnClickPendingIntent(
                R.id.quick_add_widget_btn_visit,
                launchIntent(context, "quick_add_visit"),
            )
        } else {
            views.setOnClickPendingIntent(
                R.id.quick_add_widget_root,
                launchIntent(context, "quick_add"),
            )
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }

    private fun launchIntent(context: Context, host: String) =
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("homewidget://$host"),
        )
}
