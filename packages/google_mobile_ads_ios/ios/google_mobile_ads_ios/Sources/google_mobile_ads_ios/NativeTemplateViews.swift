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

import GoogleMobileAds
import UIKit

/// Visual tokens matching Android `NativeStyleTokens` 1:1 across all 6 templates.
struct NativeStyleTokens {
  let backgroundColor: UIColor
  let borderColor: UIColor
  let borderWidth: CGFloat
  let cornerRadius: CGFloat
  let padding: CGFloat
  let headlineColor: UIColor
  let headlineFontSize: CGFloat
  let bodyColor: UIColor
  let bodyFontSize: CGFloat
  let secondaryColor: UIColor
  let secondaryFontSize: CGFloat
  let ctaBackgroundColor: UIColor
  let ctaTextColor: UIColor
  let ctaFontSize: CGFloat
  let ctaCornerRadius: CGFloat
  let badgeBackgroundColor: UIColor
  let badgeTextColor: UIColor

  static func color(argb: Any?, fallback: UIColor) -> UIColor {
    guard let num = argb as? NSNumber else { return fallback }
    let value = num.uint32Value
    let a = CGFloat((value >> 24) & 0xFF) / 255.0
    let r = CGFloat((value >> 16) & 0xFF) / 255.0
    let g = CGFloat((value >> 8) & 0xFF) / 255.0
    let b = CGFloat(value & 0xFF) / 255.0
    return UIColor(red: r, green: g, blue: b, alpha: a)
  }

  static func fromMap(_ map: [String: Any?]?) -> NativeStyleTokens {
    let dark = (map?["isDarkMode"] as? Bool) == true
    func cgFloat(_ key: String, _ fallback: CGFloat) -> CGFloat {
      CGFloat((map?[key] as? NSNumber)?.doubleValue ?? Double(fallback))
    }

    return NativeStyleTokens(
      backgroundColor: color(
        argb: map?["backgroundColorArgb"] ?? nil,
        fallback: dark ? UIColor(red: 0.12, green: 0.12, blue: 0.14, alpha: 1) : .white
      ),
      borderColor: color(
        argb: map?["borderColorArgb"] ?? nil,
        fallback: dark ? UIColor(white: 0.25, alpha: 1) : UIColor(white: 0.88, alpha: 1)
      ),
      borderWidth: cgFloat("borderWidth", 1),
      cornerRadius: cgFloat("cornerRadius", 12),
      padding: cgFloat("padding", 12),
      headlineColor: color(
        argb: map?["headlineColorArgb"] ?? nil,
        fallback: dark ? .white : .label
      ),
      headlineFontSize: cgFloat("headlineFontSize", 16),
      bodyColor: color(
        argb: map?["bodyColorArgb"] ?? nil,
        fallback: dark ? UIColor(white: 0.78, alpha: 1) : .secondaryLabel
      ),
      bodyFontSize: cgFloat("bodyFontSize", 13),
      secondaryColor: color(
        argb: map?["secondaryColorArgb"] ?? nil,
        fallback: dark ? UIColor(white: 0.62, alpha: 1) : .tertiaryLabel
      ),
      secondaryFontSize: cgFloat("secondaryFontSize", 12),
      ctaBackgroundColor: color(
        argb: map?["ctaBackgroundColorArgb"] ?? nil,
        fallback: UIColor(red: 0.10, green: 0.45, blue: 0.91, alpha: 1)
      ),
      ctaTextColor: color(argb: map?["ctaTextColorArgb"] ?? nil, fallback: .white),
      ctaFontSize: cgFloat("ctaFontSize", 14),
      ctaCornerRadius: cgFloat("ctaCornerRadius", 20),
      badgeBackgroundColor: color(
        argb: map?["badgeBackgroundColorArgb"] ?? nil,
        fallback: dark
          ? UIColor(red: 0.18, green: 0.29, blue: 0.21, alpha: 1)
          : UIColor(red: 0.90, green: 0.96, blue: 0.92, alpha: 1)
      ),
      badgeTextColor: color(
        argb: map?["badgeTextColorArgb"] ?? nil,
        fallback: dark
          ? UIColor(red: 0.51, green: 0.79, blue: 0.58, alpha: 1)
          : UIColor(red: 0.07, green: 0.45, blue: 0.20, alpha: 1)
      )
    )
  }
}

/// Programmatic AutoLayout `NativeAdView` builder implementing all 6
/// cross-platform templates with zero `.xib` dependencies and exact
/// `systemLayoutSizeFitting` intrinsic height reporting.
enum NativeTemplateViewFactory {

  static func create(
    nativeAd: NativeAd,
    template: WireNativeTemplate,
    styleMap: [String: Any?]?
  ) -> NativeAdView {
    let style = NativeStyleTokens.fromMap(styleMap)
    let adView = NativeAdView()
    adView.translatesAutoresizingMaskIntoConstraints = false
    adView.backgroundColor = style.backgroundColor
    adView.layer.cornerRadius = style.cornerRadius
    adView.layer.borderWidth = style.borderWidth
    adView.layer.borderColor = style.borderColor.cgColor
    adView.clipsToBounds = true

    let badgeLabel = UILabel()
    badgeLabel.text = " Ad "
    badgeLabel.font = .boldSystemFont(ofSize: 10)
    badgeLabel.textColor = style.badgeTextColor
    badgeLabel.backgroundColor = style.badgeBackgroundColor
    badgeLabel.layer.cornerRadius = 4
    badgeLabel.clipsToBounds = true
    badgeLabel.setContentHuggingPriority(.required, for: .horizontal)

    let iconView = UIImageView()
    iconView.contentMode = .scaleAspectFill
    iconView.clipsToBounds = true
    iconView.layer.cornerRadius = 6
    iconView.image = nativeAd.icon?.image
    iconView.isHidden = nativeAd.icon?.image == nil

    let headlineLabel = UILabel()
    headlineLabel.text = nativeAd.headline
    headlineLabel.font = .boldSystemFont(ofSize: style.headlineFontSize)
    headlineLabel.textColor = style.headlineColor
    headlineLabel.numberOfLines = 2

    let secondaryText = nativeAd.advertiser ?? nativeAd.store ?? ""
    let secondaryLabel = UILabel()
    secondaryLabel.text = secondaryText
    secondaryLabel.font = .systemFont(ofSize: style.secondaryFontSize)
    secondaryLabel.textColor = style.secondaryColor
    secondaryLabel.numberOfLines = 1
    secondaryLabel.isHidden = secondaryText.isEmpty

    let bodyLabel = UILabel()
    bodyLabel.text = nativeAd.body
    bodyLabel.font = .systemFont(ofSize: style.bodyFontSize)
    bodyLabel.textColor = style.bodyColor
    bodyLabel.numberOfLines = template == .compactRow ? 2 : 3
    bodyLabel.isHidden = (nativeAd.body ?? "").isEmpty

    let ctaButton = UIButton(type: .system)
    ctaButton.setTitle(nativeAd.callToAction, for: .normal)
    ctaButton.setTitleColor(style.ctaTextColor, for: .normal)
    ctaButton.titleLabel?.font = .boldSystemFont(ofSize: style.ctaFontSize)
    ctaButton.backgroundColor = style.ctaBackgroundColor
    ctaButton.layer.cornerRadius = style.ctaCornerRadius
    ctaButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)
    ctaButton.isUserInteractionEnabled = false
    ctaButton.isHidden = (nativeAd.callToAction ?? "").isEmpty

    var mediaView: MediaView?

    func makeHeaderStack(iconSize: CGFloat) -> UIStackView {
      if !iconView.isHidden {
        NSLayoutConstraint.activate([
          iconView.widthAnchor.constraint(equalToConstant: iconSize),
          iconView.heightAnchor.constraint(equalToConstant: iconSize),
        ])
      }
      let metaRow = UIStackView(arrangedSubviews: [badgeLabel, secondaryLabel])
      metaRow.axis = .horizontal
      metaRow.spacing = 6
      metaRow.alignment = .center

      let textStack = UIStackView(arrangedSubviews: [metaRow, headlineLabel])
      textStack.axis = .vertical
      textStack.spacing = 2

      let header = UIStackView(arrangedSubviews: [iconView, textStack])
      header.axis = .horizontal
      header.spacing = 10
      header.alignment = .center
      return header
    }

    let rootStack = UIStackView()
    rootStack.translatesAutoresizingMaskIntoConstraints = false
    rootStack.axis = .vertical
    rootStack.spacing = 8

    switch template {
    case .bannerStrip:
      let row = UIStackView(arrangedSubviews: [makeHeaderStack(iconSize: 40), ctaButton])
      row.axis = .horizontal
      row.spacing = 8
      row.alignment = .center
      ctaButton.setContentHuggingPriority(.required, for: .horizontal)
      rootStack.addArrangedSubview(row)

    case .compactRow:
      let left = UIStackView(arrangedSubviews: [makeHeaderStack(iconSize: 44), bodyLabel])
      left.axis = .vertical
      left.spacing = 4
      let row = UIStackView(arrangedSubviews: [left, ctaButton])
      row.axis = .horizontal
      row.spacing = 10
      row.alignment = .center
      ctaButton.setContentHuggingPriority(.required, for: .horizontal)
      rootStack.addArrangedSubview(row)

    case .horizontalSplit:
      let mv = MediaView()
      mv.translatesAutoresizingMaskIntoConstraints = false
      NSLayoutConstraint.activate([
        mv.widthAnchor.constraint(equalToConstant: 120),
        mv.heightAnchor.constraint(equalToConstant: 104),
      ])
      mediaView = mv

      let right = UIStackView(arrangedSubviews: [makeHeaderStack(iconSize: 28), bodyLabel, ctaButton])
      right.axis = .vertical
      right.spacing = 6
      let split = UIStackView(arrangedSubviews: [mv, right])
      split.axis = .horizontal
      split.spacing = 12
      split.alignment = .center
      rootStack.addArrangedSubview(split)

    case .cardMediaTop:
      let mv = MediaView()
      mv.translatesAutoresizingMaskIntoConstraints = false
      mv.heightAnchor.constraint(equalToConstant: 170).isActive = true
      mediaView = mv
      rootStack.addArrangedSubview(mv)
      rootStack.addArrangedSubview(makeHeaderStack(iconSize: 40))
      rootStack.addArrangedSubview(bodyLabel)
      rootStack.addArrangedSubview(ctaButton)

    case .cardMediaBottom:
      let mv = MediaView()
      mv.translatesAutoresizingMaskIntoConstraints = false
      mv.heightAnchor.constraint(equalToConstant: 170).isActive = true
      mediaView = mv
      rootStack.addArrangedSubview(makeHeaderStack(iconSize: 40))
      rootStack.addArrangedSubview(bodyLabel)
      rootStack.addArrangedSubview(mv)
      rootStack.addArrangedSubview(ctaButton)

    case .videoSpotlight:
      let mv = MediaView()
      mv.translatesAutoresizingMaskIntoConstraints = false
      mv.heightAnchor.constraint(equalToConstant: 200).isActive = true
      mediaView = mv
      let footer = UIStackView(arrangedSubviews: [makeHeaderStack(iconSize: 42), ctaButton])
      footer.axis = .horizontal
      footer.spacing = 10
      footer.alignment = .center
      ctaButton.setContentHuggingPriority(.required, for: .horizontal)
      rootStack.addArrangedSubview(mv)
      rootStack.addArrangedSubview(footer)
      rootStack.addArrangedSubview(bodyLabel)
    }

    adView.addSubview(rootStack)
    NSLayoutConstraint.activate([
      rootStack.topAnchor.constraint(equalTo: adView.topAnchor, constant: style.padding),
      rootStack.leadingAnchor.constraint(equalTo: adView.leadingAnchor, constant: style.padding),
      rootStack.trailingAnchor.constraint(equalTo: adView.trailingAnchor, constant: -style.padding),
      rootStack.bottomAnchor.constraint(equalTo: adView.bottomAnchor, constant: -style.padding),
    ])

    adView.headlineView = headlineLabel
    adView.bodyView = bodyLabel
    adView.callToActionView = ctaButton
    adView.iconView = iconView
    if nativeAd.advertiser != nil {
      adView.advertiserView = secondaryLabel
    } else if nativeAd.store != nil {
      adView.storeView = secondaryLabel
    }
    if let mv = mediaView {
      adView.mediaView = mv
      mv.mediaContent = nativeAd.mediaContent
    }
    adView.nativeAd = nativeAd
    return adView
  }

  /// Measures exact AutoLayout intrinsic height for a given logical Flutter width.
  static func measureIntrinsicHeight(view: UIView, width: Double) -> Double? {
    guard width > 0 else { return nil }
    let target = CGSize(width: width, height: UIView.layoutFittingCompressedSize.height)
    let size = view.systemLayoutSizeFitting(
      target,
      withHorizontalFittingPriority: .required,
      verticalFittingPriority: .fittingSizeLevel
    )
    return size.height > 0 ? Double(size.height) : nil
  }
}
