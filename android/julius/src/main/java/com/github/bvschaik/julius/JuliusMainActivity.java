package com.github.bvschaik.julius;

import android.content.Intent;
import android.content.res.Configuration;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.RoundedCorner;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.widget.RelativeLayout;

import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;

import org.libsdl.app.SDLActivity;

public class JuliusMainActivity extends SDLActivity {
    private static final int GET_FOLDER_RESULT = 500;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        ScreenOrientationPolicy.apply(this);
        preventDisplayCutoutOverlap();
        if (mLayout != null && mSurface != null) {
            mLayout.setBackgroundColor(Color.BLACK);
            ViewCompat.setOnApplyWindowInsetsListener(mLayout, (view, insets) -> {
                applySafeInsets(insets);
                return insets;
            });
            ViewCompat.requestApplyInsets(mLayout);
        }
    }

    @Override
    public void setOrientationBis(int width, int height, boolean resizable, String hint) {
        ScreenOrientationPolicy.apply(this);
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        preventDisplayCutoutOverlap();
        if (mLayout != null) {
            ViewCompat.requestApplyInsets(mLayout);
        }
    }

    private void applySafeInsets(WindowInsetsCompat insets) {
        Insets cutoutInsets = insets.getInsets(WindowInsetsCompat.Type.displayCutout());
        int left = cutoutInsets.left;
        int top = cutoutInsets.top;
        int right = cutoutInsets.right;
        int bottom = cutoutInsets.bottom;

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            WindowInsets platformInsets = insets.toWindowInsets();
            if (platformInsets != null) {
                int topLeft = getCornerRadius(platformInsets, RoundedCorner.POSITION_TOP_LEFT);
                int topRight = getCornerRadius(platformInsets, RoundedCorner.POSITION_TOP_RIGHT);
                int bottomLeft = getCornerRadius(platformInsets, RoundedCorner.POSITION_BOTTOM_LEFT);
                int bottomRight = getCornerRadius(platformInsets, RoundedCorner.POSITION_BOTTOM_RIGHT);

                if (getResources().getConfiguration().orientation == Configuration.ORIENTATION_LANDSCAPE) {
                    left = Math.max(left, Math.max(topLeft, bottomLeft));
                    right = Math.max(right, Math.max(topRight, bottomRight));
                } else {
                    top = Math.max(top, Math.max(topLeft, topRight));
                    bottom = Math.max(bottom, Math.max(bottomLeft, bottomRight));
                }
            }
        }

        RelativeLayout.LayoutParams params = new RelativeLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT);
        params.setMargins(left, top, right, bottom);
        mSurface.setLayoutParams(params);
    }

    private static int getCornerRadius(WindowInsets insets, int position) {
        RoundedCorner corner = insets.getRoundedCorner(position);
        return corner == null ? 0 : corner.getRadius();
    }

    private void preventDisplayCutoutOverlap() {
        Window window = getWindow();
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            WindowManager.LayoutParams attributes = window.getAttributes();
            attributes.layoutInDisplayCutoutMode =
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM
                            ? WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                            : WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_NEVER;
            window.setAttributes(attributes);
        }
    }

    @Override
    public void onStop() {
        super.onStop();
        FileManager.clearCache();
    }

    @Override
    protected String[] getLibraries() {
        return new String[]{
                "SDL2",
                "SDL2_mixer",
                "julius"
        };
    }

    @SuppressWarnings("unused")
    public void showDirectorySelection(boolean again) {
        startActivityForResult(DirectorySelectionActivity.newIntent(this, again), GET_FOLDER_RESULT);
    }

    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode == GET_FOLDER_RESULT) {
            if (resultCode == RESULT_OK && data != null && data.getData() != null) {
                FileManager.setBaseUri(data.getData());
            } else {
                FileManager.setBaseUri(Uri.EMPTY);
            }
            gotDirectory();
        } else {
            super.onActivityResult(requestCode, resultCode, data);
        }
    }

    public float getScreenDensity() {
        return getResources().getDisplayMetrics().density;
    }

    private native void gotDirectory();
}
