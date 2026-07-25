package com.example.callrem

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class OverlayManager(private val context: Context) {
    private var windowManager: WindowManager? = null
    private var overlayView: View? = null

    fun checkPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(context)
        } else {
            true
        }
    }

    fun requestPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(context)) {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:${context.packageName}")
            )
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
        }
    }

    fun showOverlay(
        title: String,
        description: String,
        categoryName: String,
        onAction: (String) -> Unit
    ): Boolean {
        if (!checkPermission()) {
            return false
        }

        if (overlayView != null) {
            hideOverlay()
        }

        try {
            windowManager = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager

            val windowParams = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                } else {
                    @Suppress("DEPRECATION")
                    WindowManager.LayoutParams.TYPE_PHONE
                },
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                        WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                        WindowManager.LayoutParams.FLAG_FULLSCREEN,
                PixelFormat.TRANSLUCENT
            )

            windowParams.gravity = Gravity.CENTER

            // Build UI Layout Programmatically
            val rootLayout = LinearLayout(context).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
                setPadding(48, 96, 48, 64)

                background = GradientDrawable().apply {
                    setColor(Color.parseColor("#FA0A0A12"))
                    cornerRadius = 0f
                }
            }

            // Category Subtitle Header
            val categoryView = TextView(context).apply {
                text = "INCOMING REMINDER • ${categoryName.uppercase()}"
                setTextColor(Color.parseColor("#7A7A90"))
                textSize = 13f
                letterSpacing = 0.15f
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
            }
            rootLayout.addView(categoryView)

            // Spacing
            val spacer1 = View(context)
            rootLayout.addView(spacer1, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                72
            ))

            // Avatar Symbol View
            val avatarView = TextView(context).apply {
                text = "🔔"
                textSize = 44f
                gravity = Gravity.CENTER
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(Color.parseColor("#7C4DFF"))
                }
            }
            rootLayout.addView(avatarView, LinearLayout.LayoutParams(160, 160).apply {
                gravity = Gravity.CENTER
            })

            // Spacing
            val spacer2 = View(context)
            rootLayout.addView(spacer2, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                64
            ))

            // Caller Name / Reminder Title
            val titleView = TextView(context).apply {
                text = title
                setTextColor(Color.WHITE)
                textSize = 32f
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                setPadding(24, 0, 24, 0)
            }
            rootLayout.addView(titleView)

            // Description Subtitle
            if (description.isNotEmpty()) {
                val descView = TextView(context).apply {
                    text = description
                    setTextColor(Color.parseColor("#7A7A90"))
                    textSize = 16f
                    gravity = Gravity.CENTER
                    setPadding(24, 16, 24, 0)
                }
                rootLayout.addView(descView)
            }

            // Spacer pushing buttons to bottom
            val flexSpacer = View(context)
            rootLayout.addView(flexSpacer, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            ))

            // Action Buttons Row (Decline, Snooze, Answer)
            val buttonsRow = LinearLayout(context).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
            }

            // Decline Button (Red)
            val declineBtn = createActionButton("Decline", "#FF5252") {
                hideOverlay()
                onAction("decline")
            }

            // Snooze Button (Grey)
            val snoozeBtn = createActionButton("Snooze", "#7A7A90") {
                hideOverlay()
                onAction("snooze")
            }

            // Answer Button (Green)
            val answerBtn = createActionButton("Answer", "#69F0AE") {
                hideOverlay()
                onAction("answer")
            }

            buttonsRow.addView(declineBtn)
            buttonsRow.addView(snoozeBtn)
            buttonsRow.addView(answerBtn)

            rootLayout.addView(buttonsRow, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ))

            overlayView = rootLayout
            windowManager?.addView(rootLayout, windowParams)
            return true
        } catch (e: Exception) {
            e.printStackTrace()
            return false
        }
    }

    fun hideOverlay() {
        try {
            if (overlayView != null && windowManager != null) {
                windowManager?.removeView(overlayView)
                overlayView = null
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun createActionButton(label: String, colorHex: String, onClick: () -> Unit): LinearLayout {
        val container = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                0,
                LinearLayout.LayoutParams.WRAP_CONTENT,
                1f
            )
        }

        val btn = Button(context).apply {
            text = when (label) {
                "Decline" -> "✕"
                "Snooze" -> "💤"
                else -> "📞"
            }
            textSize = 22f
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor(colorHex))
            }
            setOnClickListener { onClick() }
        }

        val txt = TextView(context).apply {
            text = label
            setTextColor(Color.WHITE)
            textSize = 13f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, 12, 0, 0)
        }

        container.addView(btn, LinearLayout.LayoutParams(140, 140).apply {
            gravity = Gravity.CENTER
        })
        container.addView(txt)
        return container
    }
}
