package com.github.bvschaik.julius;

import android.app.Activity;
import android.content.pm.ActivityInfo;

final class ScreenOrientationPolicy {
    private static final int TABLET_MIN_SMALLEST_WIDTH_DP = 600;

    private ScreenOrientationPolicy() {
    }

    static void apply(Activity activity) {
        boolean isTablet = activity.getResources().getConfiguration().smallestScreenWidthDp >= TABLET_MIN_SMALLEST_WIDTH_DP;
        int orientation = isTablet ? ActivityInfo.SCREEN_ORIENTATION_FULL_USER : ActivityInfo.SCREEN_ORIENTATION_USER_LANDSCAPE;
        activity.setRequestedOrientation(orientation);
    }
}
