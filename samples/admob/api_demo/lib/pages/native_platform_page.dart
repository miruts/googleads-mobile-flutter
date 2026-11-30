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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Backwards-compatible demonstration of custom platform XML/XIB `factoryId` NativeAd.
class NativePlatformPage extends StatefulWidget {
  const NativePlatformPage({super.key});

  @override
  State<NativePlatformPage> createState() => _NativePlatformPageState();
}

class _NativePlatformPageState extends State<NativePlatformPage> {
  NativeAd? _nativeAd;
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nativeAd = NativeAd(
      adUnitId: AdUnitId.testNative.resolve(),
      factoryId: 'adFactoryExample',
      request: const AdRequest(),
      listener: NativeAdListener(
        onAdLoaded: (_) => setState(() => _loaded = true),
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          unawaited(ad.dispose());
          setState(() => _error = error.toAdException().remediationHint);
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    unawaited(_nativeAd?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Native Platform Factory')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _loaded && _nativeAd != null
            ? SizedBox(height: 320, child: AdWidget(ad: _nativeAd!))
            : Center(child: Text(_error ?? 'Loading native platform ad...')),
      ),
    );
  }
}
