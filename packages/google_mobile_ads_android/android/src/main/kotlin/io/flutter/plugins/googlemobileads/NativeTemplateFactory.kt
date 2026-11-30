// Copyright 2026 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
// https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

package io.flutter.plugins.googlemobileads

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import com.google.android.libraries.ads.mobile.sdk.nativead.MediaView
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAd
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAdView
import kotlin.math.roundToInt

/** Parsed visual style tokens shared across all 6 native templates. */
internal data class NativeStyleTokens(
  val backgroundColor: Int,
  val borderColor: Int,
  val borderWidthDp: Float,
  val cornerRadiusDp: Float,
  val paddingDp: Float,
  val headlineColor: Int,
  val headlineFontSizeSp: Float,
  val bodyColor: Int,
  val bodyFontSizeSp: Float,
  val secondaryColor: Int,
  val secondaryFontSizeSp: Float,
  val ctaBackgroundColor: Int,
  val ctaTextColor: Int,
  val ctaFontSizeSp: Float,
  val ctaCornerRadiusDp: Float,
  val badgeBackgroundColor: Int,
  val badgeTextColor: Int,
) {
  companion object {
    fun fromMap(map: Map<String, Any?>?): NativeStyleTokens {
      val dark = map?.get("isDarkMode") == true
      fun colorOr(key: String, defaultColor: Int): Int =
        (map?.get(key) as? Number)?.toInt() ?: defaultColor
      fun floatOr(key: String, defaultVal: Float): Float =
        (map?.get(key) as? Number)?.toFloat() ?: defaultVal

      return NativeStyleTokens(
        backgroundColor = colorOr(
          "backgroundColorArgb",
          if (dark) Color.parseColor("#1E1F24") else Color.WHITE,
        ),
        borderColor = colorOr(
          "borderColorArgb",
          if (dark) Color.parseColor("#353842") else Color.parseColor("#E0E3EB"),
        ),
        borderWidthDp = floatOr("borderWidth", 1f),
        cornerRadiusDp = floatOr("cornerRadius", 12f),
        paddingDp = floatOr("padding", 12f),
        headlineColor = colorOr(
          "headlineColorArgb",
          if (dark) Color.parseColor("#F5F6FA") else Color.parseColor("#1A1C1E"),
        ),
        headlineFontSizeSp = floatOr("headlineFontSize", 16f),
        bodyColor = colorOr(
          "bodyColorArgb",
          if (dark) Color.parseColor("#C4C7D0") else Color.parseColor("#44474E"),
        ),
        bodyFontSizeSp = floatOr("bodyFontSize", 13f),
        secondaryColor = colorOr(
          "secondaryColorArgb",
          if (dark) Color.parseColor("#9DA3B0") else Color.parseColor("#5F6368"),
        ),
        secondaryFontSizeSp = floatOr("secondaryFontSize", 12f),
        ctaBackgroundColor = colorOr("ctaBackgroundColorArgb", Color.parseColor("#1A73E8")),
        ctaTextColor = colorOr("ctaTextColorArgb", Color.WHITE),
        ctaFontSizeSp = floatOr("ctaFontSize", 14f),
        ctaCornerRadiusDp = floatOr("ctaCornerRadius", 20f),
        badgeBackgroundColor = colorOr(
          "badgeBackgroundColorArgb",
          if (dark) Color.parseColor("#2E4A36") else Color.parseColor("#E6F4EA"),
        ),
        badgeTextColor = colorOr(
          "badgeTextColorArgb",
          if (dark) Color.parseColor("#81C995") else Color.parseColor("#137333"),
        ),
      )
    }
  }
}

/**
 * Programmatic, OMID-compliant Decagon [NativeAdView] builder implementing all
 * 6 cross-platform layouts with full cornerRadius, dark/light styling, and
 * `View.measure` intrinsic height reporting.
 */
internal object NativeTemplateFactory {

  fun create(
    context: Context,
    nativeAd: NativeAd,
    template: WireNativeTemplate,
    styleMap: Map<String, Any?>?,
  ): NativeAdView {
    val style = NativeStyleTokens.fromMap(styleMap)
    val density = context.resources.displayMetrics.density
    fun dp(value: Float): Int = (value * density).roundToInt()

    val adView = NativeAdView(context).apply {
      layoutParams = ViewGroup.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT,
        ViewGroup.LayoutParams.WRAP_CONTENT,
      )
      background = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        setColor(style.backgroundColor)
        cornerRadius = style.cornerRadiusDp * density
        if (style.borderWidthDp > 0f) {
          setStroke(dp(style.borderWidthDp), style.borderColor)
        }
      }
      clipToOutline = true
    }

    val paddingPx = dp(style.paddingDp)
    val root = LinearLayout(context).apply {
      orientation = LinearLayout.VERTICAL
      setPadding(paddingPx, paddingPx, paddingPx, paddingPx)
      layoutParams = ViewGroup.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT,
        ViewGroup.LayoutParams.WRAP_CONTENT,
      )
    }

    val badgeView = TextView(context).apply {
      text = "Ad"
      setTextColor(style.badgeTextColor)
      setTextSize(TypedValue.COMPLEX_UNIT_SP, 10f)
      setTypeface(null, Typeface.BOLD)
      setPadding(dp(5f), dp(1f), dp(5f), dp(1f))
      background = GradientDrawable().apply {
        setColor(style.badgeBackgroundColor)
        cornerRadius = dp(4f).toFloat()
      }
    }

    val iconView = ImageView(context).apply {
      scaleType = ImageView.ScaleType.CENTER_CROP
      val iconDrawable = nativeAd.icon?.drawable
      if (iconDrawable != null) {
        setImageDrawable(iconDrawable)
      } else {
        visibility = View.GONE
      }
    }

    val headlineView = TextView(context).apply {
      text = nativeAd.headline.orEmpty()
      setTextColor(style.headlineColor)
      setTextSize(TypedValue.COMPLEX_UNIT_SP, style.headlineFontSizeSp)
      setTypeface(null, Typeface.BOLD)
      maxLines = 2
      ellipsize = TextUtils.TruncateAt.END
    }

    val secondaryText = nativeAd.advertiser?.takeIf { it.isNotBlank() }
      ?: nativeAd.store?.takeIf { it.isNotBlank() }
      ?: ""
    val secondaryView = TextView(context).apply {
      text = secondaryText
      setTextColor(style.secondaryColor)
      setTextSize(TypedValue.COMPLEX_UNIT_SP, style.secondaryFontSizeSp)
      maxLines = 1
      ellipsize = TextUtils.TruncateAt.END
      if (secondaryText.isEmpty()) visibility = View.GONE
    }

    val bodyView = TextView(context).apply {
      text = nativeAd.body.orEmpty()
      setTextColor(style.bodyColor)
      setTextSize(TypedValue.COMPLEX_UNIT_SP, style.bodyFontSizeSp)
      maxLines = if (template == WireNativeTemplate.COMPACT_ROW) 2 else 3
      ellipsize = TextUtils.TruncateAt.END
      if (nativeAd.body.isNullOrBlank()) visibility = View.GONE
    }

    val ctaView = Button(context).apply {
      text = nativeAd.callToAction.orEmpty()
      isAllCaps = false
      setTextColor(style.ctaTextColor)
      setTextSize(TypedValue.COMPLEX_UNIT_SP, style.ctaFontSizeSp)
      setTypeface(null, Typeface.BOLD)
      minHeight = dp(38f)
      minimumHeight = dp(38f)
      setPadding(dp(14f), dp(6f), dp(14f), dp(6f))
      background = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        setColor(style.ctaBackgroundColor)
        cornerRadius = style.ctaCornerRadiusDp * density
      }
      if (nativeAd.callToAction.isNullOrBlank()) visibility = View.GONE
    }

    var mediaView: MediaView? = null

    fun createMediaView(heightDp: Float): MediaView = MediaView(context).apply {
      layoutParams = LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT,
        dp(heightDp),
      ).apply {
        topMargin = dp(6f)
        bottomMargin = dp(6f)
      }
    }

    fun buildHeaderRow(iconSizeDp: Float): LinearLayout {
      val header = LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
      }
      iconView.layoutParams = LinearLayout.LayoutParams(dp(iconSizeDp), dp(iconSizeDp)).apply {
        marginEnd = dp(10f)
      }
      header.addView(iconView)

      val titleCol = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
      }
      val badgeRow = LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
      }
      badgeRow.addView(badgeView)
      if (secondaryView.visibility == View.VISIBLE) {
        secondaryView.layoutParams = LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.WRAP_CONTENT,
          ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { marginStart = dp(6f) }
        badgeRow.addView(secondaryView)
      }
      titleCol.addView(badgeRow)
      titleCol.addView(headlineView)
      header.addView(titleCol)
      return header
    }

    when (template) {
      WireNativeTemplate.BANNER_STRIP -> {
        val row = LinearLayout(context).apply {
          orientation = LinearLayout.HORIZONTAL
          gravity = Gravity.CENTER_VERTICAL
        }
        val header = buildHeaderRow(40f).apply {
          layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        row.addView(header)
        ctaView.layoutParams = LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.WRAP_CONTENT,
          ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { marginStart = dp(8f) }
        row.addView(ctaView)
        root.addView(row)
      }

      WireNativeTemplate.COMPACT_ROW -> {
        val row = LinearLayout(context).apply {
          orientation = LinearLayout.HORIZONTAL
          gravity = Gravity.CENTER_VERTICAL
        }
        val textCol = LinearLayout(context).apply {
          orientation = LinearLayout.VERTICAL
          layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        textCol.addView(buildHeaderRow(44f))
        if (bodyView.visibility == View.VISIBLE) {
          bodyView.layoutParams = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
          ).apply { topMargin = dp(4f) }
          textCol.addView(bodyView)
        }
        row.addView(textCol)
        ctaView.layoutParams = LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.WRAP_CONTENT,
          ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { marginStart = dp(10f) }
        row.addView(ctaView)
        root.addView(row)
      }

      WireNativeTemplate.HORIZONTAL_SPLIT -> {
        val split = LinearLayout(context).apply {
          orientation = LinearLayout.HORIZONTAL
          gravity = Gravity.CENTER_VERTICAL
        }
        mediaView = MediaView(context).apply {
          layoutParams = LinearLayout.LayoutParams(dp(120f), dp(104f)).apply {
            marginEnd = dp(12f)
          }
        }
        split.addView(mediaView)
        val rightCol = LinearLayout(context).apply {
          orientation = LinearLayout.VERTICAL
          layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        rightCol.addView(buildHeaderRow(28f))
        if (bodyView.visibility == View.VISIBLE) {
          bodyView.layoutParams = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
          ).apply { topMargin = dp(4f) }
          rightCol.addView(bodyView)
        }
        ctaView.layoutParams = LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.MATCH_PARENT,
          ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dp(8f) }
        rightCol.addView(ctaView)
        split.addView(rightCol)
        root.addView(split)
      }

      WireNativeTemplate.CARD_MEDIA_TOP -> {
        mediaView = createMediaView(170f)
        root.addView(mediaView)
        root.addView(buildHeaderRow(40f))
        if (bodyView.visibility == View.VISIBLE) {
          bodyView.layoutParams = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
          ).apply { topMargin = dp(6f) }
          root.addView(bodyView)
        }
        ctaView.layoutParams = LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.MATCH_PARENT,
          ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dp(10f) }
        root.addView(ctaView)
      }

      WireNativeTemplate.CARD_MEDIA_BOTTOM -> {
        root.addView(buildHeaderRow(40f))
        if (bodyView.visibility == View.VISIBLE) {
          bodyView.layoutParams = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
          ).apply { topMargin = dp(6f) }
          root.addView(bodyView)
        }
        mediaView = createMediaView(170f)
        root.addView(mediaView)
        ctaView.layoutParams = LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.MATCH_PARENT,
          ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dp(6f) }
        root.addView(ctaView)
      }

      WireNativeTemplate.VIDEO_SPOTLIGHT -> {
        mediaView = createMediaView(200f)
        root.addView(mediaView)
        val footer = LinearLayout(context).apply {
          orientation = LinearLayout.HORIZONTAL
          gravity = Gravity.CENTER_VERTICAL
          layoutParams = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
          ).apply { topMargin = dp(8f) }
        }
        val header = buildHeaderRow(42f).apply {
          layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        footer.addView(header)
        ctaView.layoutParams = LinearLayout.LayoutParams(
          ViewGroup.LayoutParams.WRAP_CONTENT,
          ViewGroup.LayoutParams.WRAP_CONTENT,
        ).apply { marginStart = dp(10f) }
        footer.addView(ctaView)
        root.addView(footer)
        if (bodyView.visibility == View.VISIBLE) {
          bodyView.layoutParams = LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
          ).apply { topMargin = dp(6f) }
          root.addView(bodyView)
        }
      }
    }

    adView.addView(root)
    adView.headlineView = headlineView
    adView.callToActionView = ctaView
    adView.iconView = iconView
    if (bodyView.visibility == View.VISIBLE) {
      adView.bodyView = bodyView
    }
    if (nativeAd.advertiser != null && nativeAd.advertiser!!.isNotBlank()) {
      adView.advertiserView = secondaryView
    } else if (nativeAd.store != null && nativeAd.store!!.isNotBlank()) {
      adView.storeView = secondaryView
    }
    adView.registerNativeAd(nativeAd, mediaView)
    return adView
  }

  /**
   * Measures true layout height in logical dp for the given Flutter logical width.
   */
  fun measureIntrinsicHeightDp(view: View, logicalWidthDp: Double): Double? {
    if (logicalWidthDp <= 0.0) return null
    val density = view.resources.displayMetrics.density
    if (density <= 0f) return null
    val widthPx = (logicalWidthDp * density).roundToInt()
    val widthSpec = View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY)
    val heightSpec = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
    view.measure(widthSpec, heightSpec)
    val measuredPx = view.measuredHeight
    if (measuredPx <= 0) return null
    return measuredPx / density.toDouble()
  }
}
