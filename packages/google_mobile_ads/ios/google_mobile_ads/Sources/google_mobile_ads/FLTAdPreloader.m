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

#import "FLTAdPreloader.h"
#import <GoogleMobileAds/GoogleMobileAds_Beta.h>
#import "FLTAdInstanceManager_Internal.h"
#import "FLTAdUtil.h"
#import "FLTAd_Internal.h"

static NSDictionary *serializeConfig(GADPreloadConfigurationV2 *config) {
  if (!config) {
    return nil;
  }
  return @{
    @"adUnitId" : config.adUnitID != nil ? config.adUnitID : @"",
    @"bufferSize" : @(config.bufferSize)
  };
}

static id FLTPreloaderInstanceForClassName(NSString *className) {
  if ([className isEqualToString:@"InterstitialAd"]) {
    return [GADInterstitialAdPreloader sharedInstance];
  } else if ([className isEqualToString:@"RewardedAd"]) {
    return [GADRewardedAdPreloader sharedInstance];
  } else if ([className isEqualToString:@"RewardedInterstitialAd"]) {
    Class cls = NSClassFromString(@"GADRewardedInterstitialAdPreloader");
    if (cls && [cls respondsToSelector:@selector(sharedInstance)]) {
      return [cls performSelector:@selector(sharedInstance)];
    }
    return nil;
  } else if ([className isEqualToString:@"AppOpenAd"]) {
    return [GADAppOpenAdPreloader sharedInstance];
  }
  return nil;
}

@interface FLTAdPreloader () <GADPreloadDelegate>
@end

@implementation FLTAdPreloader {
  FlutterMethodChannel *_channel;
  FLTAdInstanceManager *_manager;
  NSMutableDictionary<NSString *, NSString *> *_preloadIdToClassName;
}

- (instancetype)initWithChannel:(FlutterMethodChannel *)channel
                        manager:(FLTAdInstanceManager *)manager {
  self = [super init];
  if (self) {
    _channel = channel;
    _manager = manager;
    _preloadIdToClassName = [NSMutableDictionary dictionary];
  }
  return self;
}

- (void)handleMethodCall:(FlutterMethodCall *)call result:(FlutterResult)result {
  if ([call.method isEqualToString:@"MobileAds#startPreloading"]) {
    NSString *preloadId = call.arguments[@"preloadId"];
    NSString *adUnitId = call.arguments[@"adUnitId"];
    NSNumber *bufferSize = call.arguments[@"bufferSize"];
    NSString *className = call.arguments[@"className"];
    FLTAdRequest *request = call.arguments[@"request"];

    if (!className || className == (id)[NSNull null]) {
      result([FlutterError errorWithCode:@"PreloadError"
                                 message:@"Missing className argument."
                                 details:nil]);
      return;
    }

    GADRequest *gadRequest = [FLTAdUtil isNotNull:request]
                                 ? [request asGADRequest:adUnitId]
                                 : [GADRequest request];
    id allocatedConfig = [GADPreloadConfigurationV2 alloc];
    GADPreloadConfigurationV2 *config;

    if ([allocatedConfig respondsToSelector:@selector(initWithAdUnitID:request:)]) {
      config = [allocatedConfig initWithAdUnitID:adUnitId request:gadRequest];
    } else if ([allocatedConfig respondsToSelector:@selector(initWithAdUnitID:)]) {
      config = [allocatedConfig initWithAdUnitID:adUnitId];
      if ([config respondsToSelector:@selector(setRequest:)]) {
        [config setValue:gadRequest forKey:@"request"];
      } else if ([config respondsToSelector:@selector(setAdRequest:)]) {
        [config setValue:gadRequest forKey:@"adRequest"];
      } else {
        @try {
          [config setValue:gadRequest forKey:@"request"];
        } @catch (NSException *exception) {
          // Ignore
        }
      }
    } else {
      config = [allocatedConfig init];
      if ([config respondsToSelector:@selector(setAdUnitID:)]) {
        [config performSelector:@selector(setAdUnitID:) withObject:adUnitId];
      } else {
        [config setValue:adUnitId forKey:@"adUnitID"];
      }
      if ([config respondsToSelector:@selector(setRequest:)]) {
        [config setValue:gadRequest forKey:@"request"];
      } else if ([config respondsToSelector:@selector(setAdRequest:)]) {
        [config setValue:gadRequest forKey:@"adRequest"];
      } else {
        @try {
          [config setValue:gadRequest forKey:@"request"];
        } @catch (NSException *exception) {
          // Ignore
        }
      }
    }

    if (bufferSize && bufferSize != (id)[NSNull null]) {
      if ([config respondsToSelector:@selector(setBufferSize:)]) {
        [config setValue:bufferSize forKey:@"bufferSize"];
      }
    }

    id preloader = FLTPreloaderInstanceForClassName(className);
    if (!preloader) {
      result([FlutterError
          errorWithCode:@"PreloadError"
                message:[NSString stringWithFormat:@"Unsupported className: %@",
                                                   className]
                details:nil]);
      return;
    }
    if (preloadId) {
      _preloadIdToClassName[preloadId] = className;
    }
    [preloader preloadForPreloadID:preloadId
                     configuration:config
                          delegate:self];
    result(nil);
  } else if ([call.method isEqualToString:@"MobileAds#destroyPreloader"]) {
    NSString *preloadId = call.arguments[@"preloadId"];
    NSString *className = call.arguments[@"className"];

    if (!className || className == (id)[NSNull null]) {
      result([FlutterError errorWithCode:@"PreloadError"
                                 message:@"Missing className argument."
                                 details:nil]);
      return;
    }

    id preloader = FLTPreloaderInstanceForClassName(className);
    if (!preloader) {
      result([FlutterError
          errorWithCode:@"PreloadError"
                message:[NSString stringWithFormat:@"Unsupported className: %@",
                                                   className]
                details:nil]);
      return;
    }
    [preloader stopPreloadingAndRemoveAdsForPreloadID:preloadId];
    if (preloadId) {
      [_preloadIdToClassName removeObjectForKey:preloadId];
    }
    result(nil);
  } else if ([call.method isEqualToString:@"MobileAds#destroyAllPreloaders"]) {
    NSString *className = call.arguments[@"className"];

    if (!className || className == (id)[NSNull null]) {
      result([FlutterError errorWithCode:@"PreloadError"
                                 message:@"Missing className argument."
                                 details:nil]);
      return;
    }

    id preloader = FLTPreloaderInstanceForClassName(className);
    if (!preloader) {
      result([FlutterError
          errorWithCode:@"PreloadError"
                message:[NSString stringWithFormat:@"Unsupported className: %@",
                                                   className]
                details:nil]);
      return;
    }
    [preloader stopPreloadingAndRemoveAllAds];
    NSArray<NSString *> *keysToRemove =
        [_preloadIdToClassName allKeysForObject:className];
    [_preloadIdToClassName removeObjectsForKeys:keysToRemove];
    result(nil);
  } else if ([call.method isEqualToString:@"MobileAds#isPreloadedAdAvailable"]) {
    NSString *preloadId = call.arguments[@"preloadId"];
    NSString *className = call.arguments[@"className"];

    if (!className || className == (id)[NSNull null]) {
      result([FlutterError errorWithCode:@"PreloadError"
                                 message:@"Missing className argument."
                                 details:nil]);
      return;
    }

    id preloader = FLTPreloaderInstanceForClassName(className);
    if (!preloader) {
      result([FlutterError
          errorWithCode:@"PreloadError"
                message:[NSString stringWithFormat:@"Unsupported className: %@",
                                                   className]
                details:nil]);
      return;
    }
    BOOL available = [preloader isAdAvailableWithPreloadID:preloadId];
    result(@(available));
  } else if ([call.method isEqualToString:@"MobileAds#getNumAdsAvailable"]) {
    NSString *preloadId = call.arguments[@"preloadId"];
    NSString *className = call.arguments[@"className"];

    if (!className || className == (id)[NSNull null] || !preloadId ||
        preloadId == (id)[NSNull null]) {
      result([FlutterError errorWithCode:@"PreloadError"
                                 message:@"Missing required argument."
                                 details:nil]);
      return;
    }

    id preloader = FLTPreloaderInstanceForClassName(className);
    if (!preloader) {
      result([FlutterError
          errorWithCode:@"PreloadError"
                message:[NSString stringWithFormat:@"Unsupported className: %@",
                                                   className]
                details:nil]);
      return;
    }
    NSInteger count = [preloader numberOfAdsAvailableWithPreloadID:preloadId];
    result(@(count));
  } else if ([call.method isEqualToString:@"MobileAds#peekAdResponseInfo"]) {
    NSString *preloadId = call.arguments[@"preloadId"];
    NSString *className = call.arguments[@"className"];

    if (!className || className == (id)[NSNull null] || !preloadId ||
        preloadId == (id)[NSNull null]) {
      result([FlutterError errorWithCode:@"PreloadError"
                                 message:@"Missing required argument."
                                 details:nil]);
      return;
    }

    id preloader = FLTPreloaderInstanceForClassName(className);
    if (!preloader) {
      result([FlutterError
          errorWithCode:@"PreloadError"
                message:[NSString stringWithFormat:@"Unsupported className: %@",
                                                   className]
                details:nil]);
      return;
    }
    GADResponseInfo *info = nil;
    if ([preloader respondsToSelector:@selector(responseInfoWithPreloadID:)]) {
      info = [preloader performSelector:@selector(responseInfoWithPreloadID:)
                             withObject:preloadId];
    }
    result(info ? [[FLTGADResponseInfo alloc] initWithResponseInfo:info] : nil);
  } else if ([call.method isEqualToString:@"MobileAds#getPreloadConfiguration"]) {
    NSString *preloadId = call.arguments[@"preloadId"];
    NSString *className = call.arguments[@"className"];

    if (!className || className == (id)[NSNull null] || !preloadId ||
        preloadId == (id)[NSNull null]) {
      result([FlutterError errorWithCode:@"PreloadError"
                                 message:@"Missing required argument."
                                 details:nil]);
      return;
    }

    id preloader = FLTPreloaderInstanceForClassName(className);
    if (!preloader) {
      result([FlutterError
          errorWithCode:@"PreloadError"
                message:[NSString stringWithFormat:@"Unsupported className: %@",
                                                   className]
                details:nil]);
      return;
    }
    GADPreloadConfigurationV2 *config =
        [preloader configurationWithPreloadID:preloadId];
    result(serializeConfig(config));
  } else if ([call.method isEqualToString:@"MobileAds#getPreloadConfigurations"]) {
    NSString *className = call.arguments[@"className"];

    if (!className || className == (id)[NSNull null]) {
      result([FlutterError errorWithCode:@"PreloadError"
                                 message:@"Missing required argument."
                                 details:nil]);
      return;
    }

    id preloader = FLTPreloaderInstanceForClassName(className);
    if (!preloader) {
      result([FlutterError
          errorWithCode:@"PreloadError"
                message:[NSString stringWithFormat:@"Unsupported className: %@",
                                                   className]
                details:nil]);
      return;
    }
    NSDictionary<NSString *, GADPreloadConfigurationV2 *> *configs =
        [preloader configurations];
    NSMutableDictionary *response = [NSMutableDictionary dictionary];
    if (configs) {
      for (NSString *key in configs) {
        response[key] = serializeConfig(configs[key]);
      }
    }
    result(response);
  } else if ([call.method isEqualToString:@"MobileAds#pollAd"]) {
    NSString *preloadId = call.arguments[@"preloadId"];
    NSString *className = call.arguments[@"className"];
    NSNumber *adId = call.arguments[@"adId"];

    if (!preloadId || !className || !adId || adId == (id)[NSNull null]) {
      result([FlutterError errorWithCode:@"PreloadError"
                                 message:@"Missing arguments."
                                 details:nil]);
      return;
    }

    FLTAdRequest *request = [[FLTAdRequest alloc] init];
    id<FLTAd> adWrapper = nil;
    NSString *adUnitId = nil;
    GADResponseInfo *adResponseInfo = nil;
    FLTRewardItem *rewardItem = nil;

    if ([className isEqualToString:@"InterstitialAd"]) {
      GADInterstitialAd *ad =
          [[GADInterstitialAdPreloader sharedInstance] adWithPreloadID:preloadId];
      if (ad) {
        adUnitId = ad.adUnitID ?: @"";
        adResponseInfo = ad.responseInfo;
        FLTInterstitialAd *wrapper =
            [[FLTInterstitialAd alloc] initWithAdUnitId:adUnitId
                                                request:request
                                                   adId:adId];
        [_manager storeAd:wrapper];
        [wrapper onAdLoaded:ad];
        adWrapper = wrapper;
      }
    } else if ([className isEqualToString:@"RewardedAd"]) {
      GADRewardedAd *ad =
          [[GADRewardedAdPreloader sharedInstance] adWithPreloadID:preloadId];
      if (ad) {
        adUnitId = ad.adUnitID ?: @"";
        adResponseInfo = ad.responseInfo;
        if (ad.adReward) {
          rewardItem = [[FLTRewardItem alloc] initWithAmount:ad.adReward.amount
                                                        type:ad.adReward.type];
        }
        FLTRewardedAd *wrapper =
            [[FLTRewardedAd alloc] initWithAdUnitId:adUnitId
                                            request:request
                                               adId:adId];
        [_manager storeAd:wrapper];
        [wrapper onAdLoaded:ad];
        adWrapper = wrapper;
      }
    } else if ([className isEqualToString:@"RewardedInterstitialAd"]) {
      id preloader = FLTPreloaderInstanceForClassName(className);
      GADRewardedInterstitialAd *ad =
          [preloader respondsToSelector:@selector(adWithPreloadID:)]
              ? [preloader performSelector:@selector(adWithPreloadID:)
                                withObject:preloadId]
              : nil;
      if (ad) {
        adUnitId = ad.adUnitID ?: @"";
        adResponseInfo = ad.responseInfo;
        if (ad.adReward) {
          rewardItem = [[FLTRewardItem alloc] initWithAmount:ad.adReward.amount
                                                        type:ad.adReward.type];
        }
        FLTRewardedInterstitialAd *wrapper =
            [[FLTRewardedInterstitialAd alloc] initWithAdUnitId:adUnitId
                                                        request:request
                                                           adId:adId];
        [_manager storeAd:wrapper];
        [wrapper onAdLoaded:ad];
        adWrapper = wrapper;
      }
    } else if ([className isEqualToString:@"AppOpenAd"]) {
      GADAppOpenAd *ad =
          [[GADAppOpenAdPreloader sharedInstance] adWithPreloadID:preloadId];
      if (ad) {
        adUnitId = ad.adUnitID ?: @"";
        adResponseInfo = ad.responseInfo;
        FLTAppOpenAd *wrapper =
            [[FLTAppOpenAd alloc] initWithAdUnitId:adUnitId
                                           request:request
                                              adId:adId];
        [_manager storeAd:wrapper];
        [wrapper onAdLoaded:ad];
        adWrapper = wrapper;
      }
    }

    NSMutableDictionary *response = nil;
    if (adWrapper) {
      response = [@{
        @"adUnitId" : adUnitId,
        @"responseInfo" : adResponseInfo
            ? [[FLTGADResponseInfo alloc] initWithResponseInfo:adResponseInfo]
            : [NSNull null]
      } mutableCopy];
      if (rewardItem) {
        response[@"rewardItem"] = rewardItem;
      }
    }
    result(response);
  } else {
    result(FlutterMethodNotImplemented);
  }
}

- (NSDictionary *)preloadArgumentsForPreloadId:(NSString *)preloadId
                                     eventName:(NSString *)eventName
                                         extra:(NSDictionary *)extra {
  NSMutableDictionary *args = [@{
    @"preloadId" : preloadId ?: @"",
    @"eventName" : eventName,
  } mutableCopy];
  NSString *className = _preloadIdToClassName[preloadId];
  if (className) {
    args[@"className"] = className;
  }
  if (extra) {
    [args addEntriesFromDictionary:extra];
  }
  return args;
}

- (void)preloader:(id)preloader didPreloadAd:(id)ad {
  NSString *preloadId = nil;
  if ([preloader respondsToSelector:@selector(preloadID)]) {
    preloadId = [preloader performSelector:@selector(preloadID)];
  } else if ([preloader respondsToSelector:@selector(preloadId)]) {
    preloadId = [preloader performSelector:@selector(preloadId)];
  }
  if (!preloadId) {
    return;
  }

  GADResponseInfo *adResponseInfo = nil;
  if ([ad respondsToSelector:@selector(responseInfo)]) {
    adResponseInfo = [ad performSelector:@selector(responseInfo)];
  }

  FLTGADResponseInfo *responseInfo =
      [[FLTGADResponseInfo alloc] initWithResponseInfo:adResponseInfo];
  [_channel invokeMethod:@"onPreloadEvent"
               arguments:[self preloadArgumentsForPreloadId:preloadId
                                                  eventName:@"onAdPreloaded"
                                                      extra:@{
                                                        @"responseInfo" :
                                                            responseInfo
                                                      }]];
}

- (void)preloader:(id)preloader didFailToPreloadAdWithError:(NSError *)error {
  NSString *preloadId = nil;
  if ([preloader respondsToSelector:@selector(preloadID)]) {
    preloadId = [preloader performSelector:@selector(preloadID)];
  } else if ([preloader respondsToSelector:@selector(preloadId)]) {
    preloadId = [preloader performSelector:@selector(preloadId)];
  }
  if (!preloadId) {
    return;
  }

  FLTLoadAdError *loadAdError = [[FLTLoadAdError alloc] initWithError:error];
  [_channel invokeMethod:@"onPreloadEvent"
               arguments:[self preloadArgumentsForPreloadId:preloadId
                                                  eventName:@"onAdFailedToPreload"
                                                      extra:@{
                                                        @"error" : loadAdError
                                                      }]];
}

- (void)preloaderDidExhaustPreloadedAds:(id)preloader {
  NSString *preloadId = nil;
  if ([preloader respondsToSelector:@selector(preloadID)]) {
    preloadId = [preloader performSelector:@selector(preloadID)];
  } else if ([preloader respondsToSelector:@selector(preloadId)]) {
    preloadId = [preloader performSelector:@selector(preloadId)];
  }
  if (!preloadId) {
    return;
  }

  [_channel invokeMethod:@"onPreloadEvent"
               arguments:[self preloadArgumentsForPreloadId:preloadId
                                                  eventName:@"onAdsExhausted"
                                                      extra:nil]];
}

- (void)adAvailableForPreloadID:(NSString *)preloadID
                   responseInfo:(GADResponseInfo *)responseInfo {
  FLTGADResponseInfo *fltResponseInfo =
      [[FLTGADResponseInfo alloc] initWithResponseInfo:responseInfo];
  [_channel invokeMethod:@"onPreloadEvent"
               arguments:[self preloadArgumentsForPreloadId:preloadID
                                                  eventName:@"onAdPreloaded"
                                                      extra:@{
                                                        @"responseInfo" :
                                                            fltResponseInfo
                                                      }]];
}

- (void)failedToPreloadForPreloadID:(NSString *)preloadID
                              error:(NSError *)error {
  FLTLoadAdError *loadAdError = [[FLTLoadAdError alloc] initWithError:error];
  [_channel invokeMethod:@"onPreloadEvent"
               arguments:[self preloadArgumentsForPreloadId:preloadID
                                                  eventName:@"onAdFailedToPreload"
                                                      extra:@{
                                                        @"error" : loadAdError
                                                      }]];
}

- (void)adFailedToPreloadForPreloadID:(NSString *)preloadID
                                error:(NSError *)error {
  [self failedToPreloadForPreloadID:preloadID error:error];
}

- (void)adsExhaustedForPreloadID:(NSString *)preloadID {
  [_channel invokeMethod:@"onPreloadEvent"
               arguments:[self preloadArgumentsForPreloadId:preloadID
                                                  eventName:@"onAdsExhausted"
                                                      extra:nil]];
}

- (void)preloaderDidExhaustAdsForPreloadID:(NSString *)preloadID {
  [self adsExhaustedForPreloadID:preloadID];
}

@end
