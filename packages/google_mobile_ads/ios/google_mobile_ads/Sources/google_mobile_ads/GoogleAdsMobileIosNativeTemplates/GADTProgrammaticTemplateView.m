// Copyright 2026 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

#import "GADTProgrammaticTemplateView.h"

static UILabel *GADTCreateLabel(UIFont *font, UIColor *color, NSInteger lines) {
  UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
  label.translatesAutoresizingMaskIntoConstraints = NO;
  label.font = font;
  label.textColor = color;
  label.numberOfLines = lines;
  return label;
}

static UILabel *GADTCreateAdBadge(void) {
  UILabel *badge = GADTCreateLabel(
      [UIFont boldSystemFontOfSize:10.0],
      [UIColor colorWithRed:0.23 green:0.40 blue:0.16 alpha:1.0], 1);
  badge.text = @"Ad";
  badge.textAlignment = NSTextAlignmentCenter;
  [NSLayoutConstraint activateConstraints:@[
    [badge.widthAnchor constraintEqualToConstant:24.0],
    [badge.heightAnchor constraintEqualToConstant:18.0],
  ]];
  return badge;
}

static UIImageView *GADTCreateIconView(CGFloat size) {
  UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectZero];
  icon.translatesAutoresizingMaskIntoConstraints = NO;
  icon.contentMode = UIViewContentModeScaleAspectFill;
  icon.clipsToBounds = YES;
  [NSLayoutConstraint activateConstraints:@[
    [icon.widthAnchor constraintEqualToConstant:size],
    [icon.heightAnchor constraintEqualToConstant:size],
  ]];
  return icon;
}

static UIButton *GADTCreateCtaButton(CGFloat height) {
  UIButton *cta = [UIButton buttonWithType:UIButtonTypeSystem];
  cta.translatesAutoresizingMaskIntoConstraints = NO;
  cta.backgroundColor = [GADTTemplateView colorFromHexString:@"#4285F4"];
  [cta setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
  cta.titleLabel.font = [UIFont boldSystemFontOfSize:14.0];
  cta.contentEdgeInsets = UIEdgeInsetsMake(0, 12, 0, 12);
  cta.userInteractionEnabled = NO;
  [cta.heightAnchor constraintEqualToConstant:height].active = YES;
  return cta;
}

static GADMediaView *GADTCreateMediaView(void) {
  GADMediaView *media = [[GADMediaView alloc] initWithFrame:CGRectZero];
  media.translatesAutoresizingMaskIntoConstraints = NO;
  media.contentMode = UIViewContentModeScaleAspectFill;
  media.clipsToBounds = YES;
  return media;
}

static UIStackView *GADTCreateMetaRow(UILabel *badge, UILabel *stars,
                                      UILabel *advertiser, UILabel *store) {
  UIStackView *row = [[UIStackView alloc]
      initWithArrangedSubviews:@[ badge, stars, advertiser, store ]];
  row.translatesAutoresizingMaskIntoConstraints = NO;
  row.axis = UILayoutConstraintAxisHorizontal;
  row.alignment = UIStackViewAlignmentCenter;
  row.spacing = 6.0;
  return row;
}

static void GADTAttachCommonAssets(GADTTemplateView *view, UILabel *headline,
                                   UILabel *body, UILabel *advertiser,
                                   UILabel *store, UILabel *stars,
                                   UIImageView *icon, UIButton *cta,
                                   GADMediaView *media, UILabel *badge) {
  view.headlineView = headline;
  view.bodyView = body;
  view.advertiserView = advertiser;
  view.storeView = store;
  view.starRatingView = stars;
  view.iconView = icon;
  view.callToActionView = cta;
  view.mediaView = media;
  view.adBadge = badge;
}

#pragma mark - GADTCompactRowTemplateView

@implementation GADTCompactRowTemplateView

- (instancetype)initWithFrame:(CGRect)frame {
  if (self = [super initProgrammaticWithFrame:frame]) {
    self.backgroundColor = UIColor.whiteColor;
    UIImageView *icon = GADTCreateIconView(48.0);
    UILabel *headline = GADTCreateLabel([UIFont boldSystemFontOfSize:15.0],
                                        UIColor.labelColor, 1);
    UILabel *badge = GADTCreateAdBadge();
    UILabel *stars = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                     UIColor.secondaryLabelColor, 1);
    UILabel *advertiser = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                          UIColor.secondaryLabelColor, 1);
    UILabel *store = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                     UIColor.secondaryLabelColor, 1);
    store.hidden = YES;
    UIButton *cta = GADTCreateCtaButton(36.0);
    [cta setContentHuggingPriority:UILayoutPriorityRequired
                           forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *metaRow = GADTCreateMetaRow(badge, stars, advertiser, store);
    UIStackView *textStack =
        [[UIStackView alloc] initWithArrangedSubviews:@[ headline, metaRow ]];
    textStack.translatesAutoresizingMaskIntoConstraints = NO;
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 4.0;

    UIStackView *root = [[UIStackView alloc]
        initWithArrangedSubviews:@[ icon, textStack, cta ]];
    root.translatesAutoresizingMaskIntoConstraints = NO;
    root.axis = UILayoutConstraintAxisHorizontal;
    root.alignment = UIStackViewAlignmentCenter;
    root.spacing = 12.0;

    [self addSubview:root];
    [NSLayoutConstraint activateConstraints:@[
      [root.topAnchor constraintEqualToAnchor:self.topAnchor constant:12.0],
      [root.bottomAnchor constraintEqualToAnchor:self.bottomAnchor
                                        constant:-12.0],
      [root.leadingAnchor constraintEqualToAnchor:self.leadingAnchor
                                         constant:12.0],
      [root.trailingAnchor constraintEqualToAnchor:self.trailingAnchor
                                          constant:-12.0],
    ]];

    GADTAttachCommonAssets(self, headline, nil, advertiser, store, stars, icon,
                           cta, nil, badge);
    [self applyStyles];
    [self styleAdBadge];
  }
  return self;
}

- (NSString *)getTemplateTypeName {
  return @"compact_row_template";
}

@end

#pragma mark - GADTCardMediaTopTemplateView

@implementation GADTCardMediaTopTemplateView

- (instancetype)initWithFrame:(CGRect)frame {
  if (self = [super initProgrammaticWithFrame:frame]) {
    self.backgroundColor = UIColor.whiteColor;
    GADMediaView *media = GADTCreateMediaView();
    [media.heightAnchor constraintEqualToConstant:180.0].active = YES;

    UIImageView *icon = GADTCreateIconView(44.0);
    UILabel *headline = GADTCreateLabel([UIFont boldSystemFontOfSize:16.0],
                                        UIColor.labelColor, 1);
    UILabel *badge = GADTCreateAdBadge();
    UILabel *stars = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                     UIColor.secondaryLabelColor, 1);
    UILabel *advertiser = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                          UIColor.secondaryLabelColor, 1);
    UILabel *store = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                     UIColor.secondaryLabelColor, 1);
    store.hidden = YES;
    UILabel *body = GADTCreateLabel([UIFont systemFontOfSize:13.0],
                                    UIColor.secondaryLabelColor, 2);
    UIButton *cta = GADTCreateCtaButton(44.0);

    UIStackView *metaRow = GADTCreateMetaRow(badge, stars, advertiser, store);
    UIStackView *titleStack =
        [[UIStackView alloc] initWithArrangedSubviews:@[ headline, metaRow ]];
    titleStack.axis = UILayoutConstraintAxisVertical;
    titleStack.spacing = 4.0;

    UIStackView *headerRow =
        [[UIStackView alloc] initWithArrangedSubviews:@[ icon, titleStack ]];
    headerRow.axis = UILayoutConstraintAxisHorizontal;
    headerRow.alignment = UIStackViewAlignmentCenter;
    headerRow.spacing = 10.0;

    UIStackView *root = [[UIStackView alloc]
        initWithArrangedSubviews:@[ media, headerRow, body, cta ]];
    root.translatesAutoresizingMaskIntoConstraints = NO;
    root.axis = UILayoutConstraintAxisVertical;
    root.spacing = 10.0;

    [self addSubview:root];
    [NSLayoutConstraint activateConstraints:@[
      [root.topAnchor constraintEqualToAnchor:self.topAnchor constant:12.0],
      [root.bottomAnchor constraintEqualToAnchor:self.bottomAnchor
                                        constant:-12.0],
      [root.leadingAnchor constraintEqualToAnchor:self.leadingAnchor
                                         constant:12.0],
      [root.trailingAnchor constraintEqualToAnchor:self.trailingAnchor
                                          constant:-12.0],
    ]];

    GADTAttachCommonAssets(self, headline, body, advertiser, store, stars, icon,
                           cta, media, badge);
    [self applyStyles];
    [self styleAdBadge];
  }
  return self;
}

- (NSString *)getTemplateTypeName {
  return @"card_media_top_template";
}

@end

#pragma mark - GADTCardMediaBottomTemplateView

@implementation GADTCardMediaBottomTemplateView

- (instancetype)initWithFrame:(CGRect)frame {
  if (self = [super initProgrammaticWithFrame:frame]) {
    self.backgroundColor = UIColor.whiteColor;
    UIImageView *icon = GADTCreateIconView(40.0);
    UILabel *headline = GADTCreateLabel([UIFont boldSystemFontOfSize:16.0],
                                        UIColor.labelColor, 1);
    UILabel *badge = GADTCreateAdBadge();
    UILabel *stars = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                     UIColor.secondaryLabelColor, 1);
    UILabel *advertiser = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                          UIColor.secondaryLabelColor, 1);
    UILabel *store = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                     UIColor.secondaryLabelColor, 1);
    store.hidden = YES;
    UILabel *body = GADTCreateLabel([UIFont systemFontOfSize:13.0],
                                    UIColor.secondaryLabelColor, 2);
    GADMediaView *media = GADTCreateMediaView();
    [media.heightAnchor constraintEqualToConstant:170.0].active = YES;
    UIButton *cta = GADTCreateCtaButton(44.0);

    UIStackView *metaRow = GADTCreateMetaRow(badge, stars, advertiser, store);
    UIStackView *titleStack =
        [[UIStackView alloc] initWithArrangedSubviews:@[ headline, metaRow ]];
    titleStack.axis = UILayoutConstraintAxisVertical;
    titleStack.spacing = 4.0;

    UIStackView *headerRow =
        [[UIStackView alloc] initWithArrangedSubviews:@[ icon, titleStack ]];
    headerRow.axis = UILayoutConstraintAxisHorizontal;
    headerRow.alignment = UIStackViewAlignmentCenter;
    headerRow.spacing = 10.0;

    UIStackView *root = [[UIStackView alloc]
        initWithArrangedSubviews:@[ headerRow, body, media, cta ]];
    root.translatesAutoresizingMaskIntoConstraints = NO;
    root.axis = UILayoutConstraintAxisVertical;
    root.spacing = 10.0;

    [self addSubview:root];
    [NSLayoutConstraint activateConstraints:@[
      [root.topAnchor constraintEqualToAnchor:self.topAnchor constant:12.0],
      [root.bottomAnchor constraintEqualToAnchor:self.bottomAnchor
                                        constant:-12.0],
      [root.leadingAnchor constraintEqualToAnchor:self.leadingAnchor
                                         constant:12.0],
      [root.trailingAnchor constraintEqualToAnchor:self.trailingAnchor
                                          constant:-12.0],
    ]];

    GADTAttachCommonAssets(self, headline, body, advertiser, store, stars, icon,
                           cta, media, badge);
    [self applyStyles];
    [self styleAdBadge];
  }
  return self;
}

- (NSString *)getTemplateTypeName {
  return @"card_media_bottom_template";
}

@end

#pragma mark - GADTHorizontalSplitTemplateView

@implementation GADTHorizontalSplitTemplateView

- (instancetype)initWithFrame:(CGRect)frame {
  if (self = [super initProgrammaticWithFrame:frame]) {
    self.backgroundColor = UIColor.whiteColor;
    GADMediaView *media = GADTCreateMediaView();
    [NSLayoutConstraint activateConstraints:@[
      [media.widthAnchor constraintEqualToConstant:136.0],
      [media.heightAnchor constraintEqualToConstant:120.0],
    ]];

    UIImageView *icon = GADTCreateIconView(20.0);
    UILabel *badge = GADTCreateAdBadge();
    UILabel *stars = GADTCreateLabel([UIFont systemFontOfSize:11.0],
                                     UIColor.secondaryLabelColor, 1);
    UILabel *advertiser = GADTCreateLabel([UIFont systemFontOfSize:11.0],
                                          UIColor.secondaryLabelColor, 1);
    UILabel *store = GADTCreateLabel([UIFont systemFontOfSize:11.0],
                                     UIColor.secondaryLabelColor, 1);
    store.hidden = YES;
    UILabel *headline = GADTCreateLabel([UIFont boldSystemFontOfSize:15.0],
                                        UIColor.labelColor, 1);
    UILabel *body = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                    UIColor.secondaryLabelColor, 2);
    UIButton *cta = GADTCreateCtaButton(34.0);

    UIStackView *metaRow = [[UIStackView alloc]
        initWithArrangedSubviews:@[ icon, badge, stars, advertiser, store ]];
    metaRow.axis = UILayoutConstraintAxisHorizontal;
    metaRow.alignment = UIStackViewAlignmentCenter;
    metaRow.spacing = 6.0;

    UIStackView *rightStack = [[UIStackView alloc]
        initWithArrangedSubviews:@[ metaRow, headline, body, cta ]];
    rightStack.axis = UILayoutConstraintAxisVertical;
    rightStack.spacing = 6.0;

    UIStackView *root =
        [[UIStackView alloc] initWithArrangedSubviews:@[ media, rightStack ]];
    root.translatesAutoresizingMaskIntoConstraints = NO;
    root.axis = UILayoutConstraintAxisHorizontal;
    root.alignment = UIStackViewAlignmentCenter;
    root.spacing = 12.0;

    [self addSubview:root];
    [NSLayoutConstraint activateConstraints:@[
      [root.topAnchor constraintEqualToAnchor:self.topAnchor constant:12.0],
      [root.bottomAnchor constraintEqualToAnchor:self.bottomAnchor
                                        constant:-12.0],
      [root.leadingAnchor constraintEqualToAnchor:self.leadingAnchor
                                         constant:12.0],
      [root.trailingAnchor constraintEqualToAnchor:self.trailingAnchor
                                          constant:-12.0],
    ]];

    GADTAttachCommonAssets(self, headline, body, advertiser, store, stars, icon,
                           cta, media, badge);
    [self applyStyles];
    [self styleAdBadge];
  }
  return self;
}

- (NSString *)getTemplateTypeName {
  return @"horizontal_split_template";
}

@end

#pragma mark - GADTVideoSpotlightTemplateView

@implementation GADTVideoSpotlightTemplateView

- (instancetype)initWithFrame:(CGRect)frame {
  if (self = [super initProgrammaticWithFrame:frame]) {
    self.backgroundColor = UIColor.whiteColor;
    GADMediaView *media = GADTCreateMediaView();
    [media.heightAnchor constraintEqualToConstant:220.0].active = YES;

    UIImageView *icon = GADTCreateIconView(40.0);
    UILabel *headline = GADTCreateLabel([UIFont boldSystemFontOfSize:15.0],
                                        UIColor.labelColor, 1);
    UILabel *badge = GADTCreateAdBadge();
    UILabel *stars = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                     UIColor.secondaryLabelColor, 1);
    UILabel *advertiser = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                          UIColor.secondaryLabelColor, 1);
    UILabel *store = GADTCreateLabel([UIFont systemFontOfSize:12.0],
                                     UIColor.secondaryLabelColor, 1);
    store.hidden = YES;
    UIButton *cta = GADTCreateCtaButton(38.0);
    [cta setContentHuggingPriority:UILayoutPriorityRequired
                           forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *metaRow = GADTCreateMetaRow(badge, stars, advertiser, store);
    UIStackView *titleStack =
        [[UIStackView alloc] initWithArrangedSubviews:@[ headline, metaRow ]];
    titleStack.axis = UILayoutConstraintAxisVertical;
    titleStack.spacing = 4.0;

    UIStackView *footerRow = [[UIStackView alloc]
        initWithArrangedSubviews:@[ icon, titleStack, cta ]];
    footerRow.axis = UILayoutConstraintAxisHorizontal;
    footerRow.alignment = UIStackViewAlignmentCenter;
    footerRow.spacing = 10.0;

    UIStackView *root =
        [[UIStackView alloc] initWithArrangedSubviews:@[ media, footerRow ]];
    root.translatesAutoresizingMaskIntoConstraints = NO;
    root.axis = UILayoutConstraintAxisVertical;
    root.spacing = 12.0;

    [self addSubview:root];
    [NSLayoutConstraint activateConstraints:@[
      [root.topAnchor constraintEqualToAnchor:self.topAnchor constant:12.0],
      [root.bottomAnchor constraintEqualToAnchor:self.bottomAnchor
                                        constant:-12.0],
      [root.leadingAnchor constraintEqualToAnchor:self.leadingAnchor
                                         constant:12.0],
      [root.trailingAnchor constraintEqualToAnchor:self.trailingAnchor
                                          constant:-12.0],
    ]];

    GADTAttachCommonAssets(self, headline, nil, advertiser, store, stars, icon,
                           cta, media, badge);
    [self applyStyles];
    [self styleAdBadge];
  }
  return self;
}

- (NSString *)getTemplateTypeName {
  return @"video_spotlight_template";
}

@end

#pragma mark - GADTBannerStripTemplateView

@implementation GADTBannerStripTemplateView

- (instancetype)initWithFrame:(CGRect)frame {
  if (self = [super initProgrammaticWithFrame:frame]) {
    self.backgroundColor = UIColor.whiteColor;
    UIImageView *icon = GADTCreateIconView(36.0);
    UILabel *badge = GADTCreateAdBadge();
    UILabel *headline = GADTCreateLabel([UIFont boldSystemFontOfSize:14.0],
                                        UIColor.labelColor, 1);
    UILabel *advertiser = GADTCreateLabel([UIFont systemFontOfSize:11.0],
                                          UIColor.secondaryLabelColor, 1);
    UILabel *store = GADTCreateLabel([UIFont systemFontOfSize:11.0],
                                     UIColor.secondaryLabelColor, 1);
    store.hidden = YES;
    UIButton *cta = GADTCreateCtaButton(32.0);
    cta.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
    [cta setContentHuggingPriority:UILayoutPriorityRequired
                           forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *topRow =
        [[UIStackView alloc] initWithArrangedSubviews:@[ badge, headline ]];
    topRow.axis = UILayoutConstraintAxisHorizontal;
    topRow.alignment = UIStackViewAlignmentCenter;
    topRow.spacing = 6.0;

    UIStackView *bottomRow =
        [[UIStackView alloc] initWithArrangedSubviews:@[ advertiser, store ]];
    bottomRow.axis = UILayoutConstraintAxisHorizontal;

    UIStackView *textStack =
        [[UIStackView alloc] initWithArrangedSubviews:@[ topRow, bottomRow ]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 2.0;

    UIStackView *root = [[UIStackView alloc]
        initWithArrangedSubviews:@[ icon, textStack, cta ]];
    root.translatesAutoresizingMaskIntoConstraints = NO;
    root.axis = UILayoutConstraintAxisHorizontal;
    root.alignment = UIStackViewAlignmentCenter;
    root.spacing = 8.0;

    [self addSubview:root];
    [NSLayoutConstraint activateConstraints:@[
      [root.topAnchor constraintEqualToAnchor:self.topAnchor constant:8.0],
      [root.bottomAnchor constraintEqualToAnchor:self.bottomAnchor
                                        constant:-8.0],
      [root.leadingAnchor constraintEqualToAnchor:self.leadingAnchor
                                         constant:8.0],
      [root.trailingAnchor constraintEqualToAnchor:self.trailingAnchor
                                          constant:-8.0],
    ]];

    GADTAttachCommonAssets(self, headline, nil, advertiser, store, nil, icon,
                           cta, nil, badge);
    [self applyStyles];
    [self styleAdBadge];
  }
  return self;
}

- (NSString *)getTemplateTypeName {
  return @"banner_strip_template";
}

@end
