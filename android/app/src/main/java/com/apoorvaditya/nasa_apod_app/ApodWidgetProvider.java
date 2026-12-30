package com.apoorvaditya.nasa_apod_app;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.widget.RemoteViews;

import java.io.File;

import es.antonborri.home_widget.HomeWidgetProvider;

/** Home screen widget: tonight's picture with its date and title. The app writes the data. */
public class ApodWidgetProvider extends HomeWidgetProvider {
    @Override
    public void onUpdate(Context context, AppWidgetManager manager, int[] ids, SharedPreferences data) {
        String date = data.getString("apod_date", "APOD");
        String title = data.getString("apod_title", "Open the app to load tonight's picture");
        String path = data.getString("apod_image", null);
        Bitmap image = null;
        if (path != null && new File(path).exists()) {
            image = BitmapFactory.decodeFile(path);
        }
        Intent launch = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
        PendingIntent open = launch == null ? null : PendingIntent.getActivity(
                context, 0, launch, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);

        for (int id : ids) {
            RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.apod_widget);
            views.setTextViewText(R.id.widget_date, date);
            views.setTextViewText(R.id.widget_title, title);
            if (image != null) {
                views.setImageViewBitmap(R.id.widget_image, image);
            }
            if (open != null) {
                views.setOnClickPendingIntent(R.id.widget_root, open);
            }
            manager.updateAppWidget(id, views);
        }
    }
}
