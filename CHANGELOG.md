# Changelog

## [2.5.0](https://github.com/johnbmangold/shelf_plus/compare/v2.4.1...v2.5.0) (2027-01-01)


### Features

* add expandable formatted book descriptions with localization support ([174068a](https://github.com/johnbmangold/shelf_plus/commit/174068a1a9e65c70c5e4dc825d78ae090b65aafb))
* add home catalog group drill-down screen and navigation route ([58f78e4](https://github.com/johnbmangold/shelf_plus/commit/58f78e44c37008f7fd7d40c9e42d2dfed3aa2f9f))

## [2.4.1](https://github.com/johnbmangold/shelf_plus/compare/v2.4.0...v2.4.1) (2026-12-23)


### Bug Fixes

* improve safe area and bottom padding handling across screens and navigation ([27cd3ea](https://github.com/johnbmangold/shelf_plus/commit/27cd3ea04decb126908f5f496dd4b4e02947d551))

## [2.4.0](https://github.com/johnbmangold/shelf_plus/compare/v2.3.0...v2.4.0) (2026-12-23)


### Features

* enable edge-to-edge display support on Android and Flutter ([b33b496](https://github.com/johnbmangold/shelf_plus/commit/b33b496c2ee7161e988abd479efa19571e9e4095))

## [2.3.0](https://github.com/johnbmangold/shelf_plus/compare/v2.2.0...v2.3.0) (2026-12-23)


### Features

* add download status banner to book details and improve download error handling ([3d7248a](https://github.com/johnbmangold/shelf_plus/commit/3d7248a2a716e04ed997e6b782dbd0de9eb8c855))
* support parsing series names and sequences from seriesName metadata ([7004f03](https://github.com/johnbmangold/shelf_plus/commit/7004f032027bed15143b3d73c1674bf8961b7672))


### Bug Fixes

* audio file download, segment scheduling, and log redacting improvements ([d9ed999](https://github.com/johnbmangold/shelf_plus/commit/d9ed999675c95f8057db6e3e2ff6addf47c01965))
* cast and carplay connection stability and lifecycle management ([84487bc](https://github.com/johnbmangold/shelf_plus/commit/84487bc1faa0e92506d5b02ccc7f39d42769d0f5))
* improve widgets, audio handling, and database cleanup across platforms ([6892e61](https://github.com/johnbmangold/shelf_plus/commit/6892e6141b65b028d86cb29a94278335a3935113))

## [2.2.0](https://github.com/johnbmangold/shelf_plus/compare/v2.1.0...v2.2.0) (2026-12-16)


### Features

* add support for recent media browsing and auto-sync in media catalog ([997f00e](https://github.com/johnbmangold/shelf_plus/commit/997f00e6c7620ba97a6d81fcfee9ed6eba263ee4))


### Bug Fixes

* improve offline syncing and preserve playback state during broadcast ([2fd155d](https://github.com/johnbmangold/shelf_plus/commit/2fd155d07c279533fe6aeb4e98a8833e8c39a1f9))

## [2.1.0](https://github.com/johnbmangold/shelf_plus/compare/v2.0.0...v2.1.0) (2026-12-06)


### Features

* add adaptive tablet, foldable, and desktop layouts ([c6e2c23](https://github.com/johnbmangold/shelf_plus/commit/c6e2c2378e996523c697e56b3497d93f90b4b017))
* add audio DSP engine and Pigeon bridge for iOS ([e69b510](https://github.com/johnbmangold/shelf_plus/commit/e69b51093ee4eab2f3ccbaba150de87d4a05a2a2))


### Bug Fixes

* improve iOS audio DSP engine robustness and multi-channel silence detection ([5b174c5](https://github.com/johnbmangold/shelf_plus/commit/5b174c50d30273e452c07000cf9dd4d0526379bc))

## [2.0.0](https://github.com/johnbmangold/shelf_plus/compare/v1.3.0...v2.0.0) (2026-12-06)


### Features

* add ebook reader feature with epub parsing and download support ([fb79f65](https://github.com/johnbmangold/shelf_plus/commit/fb79f65dfc9099f9444abc0f634892eb69010866))
* add OIDC auth, listening queues, playlists, stats dashboard, and library write actions ([20b5841](https://github.com/johnbmangold/shelf_plus/commit/20b5841be2f963701cebb52c9b158e2b5e094615))
* add OIDC platform cancellation handling, book grouping UI improvements, and comprehensive unit tests ([9a77bab](https://github.com/johnbmangold/shelf_plus/commit/9a77bab12da43226fba1f993f5b3d69bcd77e270))
* add support for podcast playback, navigation, and detail views ([2edc493](https://github.com/johnbmangold/shelf_plus/commit/2edc4936d708dc05d46ea33c6306531aba9b5d5c))
* bump database schema to v7 and add podcast, ebook, and local import tables ([6e412fd](https://github.com/johnbmangold/shelf_plus/commit/6e412fdf1059f09ac7b5d9f02c2de623b5e79668))
* implement standalone local media playback mode and folder scanning ([a6eaba8](https://github.com/johnbmangold/shelf_plus/commit/a6eaba8a7f7d9be440220f2411f360f6447c3e47))


### Bug Fixes

* support logout when active server is null and add tests for id3 parsing and podcast downloads ([720a52f](https://github.com/johnbmangold/shelf_plus/commit/720a52fff636c55d9c6dbe70958dd1d2d8cc7e58))


### Miscellaneous Chores

* release 2.0.0 ([41d1bd9](https://github.com/johnbmangold/shelf_plus/commit/41d1bd96a2faf36ee0b468e058893cd6ccd7226a))

## [1.3.0](https://github.com/johnbmangold/shelf_plus/compare/v1.2.0...v1.3.0) (2026-12-05)


### Features

* add Android notification support and audio playback state handling ([ba06dbb](https://github.com/johnbmangold/shelf_plus/commit/ba06dbbf4f5c8be075ba64df85687aaab7305bec))
* add server connection status controller and status bar UI ([9ced6fa](https://github.com/johnbmangold/shelf_plus/commit/9ced6fa325b610dce0530762e6635d385371a892))
* add support for multi-server authentication and account management ([f134126](https://github.com/johnbmangold/shelf_plus/commit/f13412676c27669d443c840dae4f8010e363bc3d))
* enhance database pruning, cascading server deletion, and bookmark sync preservation ([a86af95](https://github.com/johnbmangold/shelf_plus/commit/a86af95b98a8a88cccec33d420469f65773691c7))
* persist theme mode preference and add chapter/bookmark playback support ([86f4b4b](https://github.com/johnbmangold/shelf_plus/commit/86f4b4bc7b6815b57b33e810f20f1a56979aa26f))


### Bug Fixes

* improve audio ducking, timeline mapping, background progress persistence, and URL resolution ([0f14586](https://github.com/johnbmangold/shelf_plus/commit/0f14586fb15aa70bb6bc62c40ca52bf3af838f06))
* improve casting, media proxy, and CarPlay integration support ([16937ca](https://github.com/johnbmangold/shelf_plus/commit/16937ca4375d433c0d5205197933f1e7559c6d39))

## [1.2.0](https://github.com/johnbmangold/shelf_plus/compare/v1.1.0...v1.2.0) (2026-12-03)


### Features

* add Android Auto support and media browse catalog integration ([3b5b30e](https://github.com/johnbmangold/shelf_plus/commit/3b5b30e3e682809c5fac8d3b21fbdae18e044ad3))
* add Apple CarPlay and Siri AppIntents integration ([24c7beb](https://github.com/johnbmangold/shelf_plus/commit/24c7beb7f2c53d20827338e1da9c00d0bed76c10))
* add Google Cast and AirPlay casting support ([702e5d0](https://github.com/johnbmangold/shelf_plus/commit/702e5d06e85600c6a190164b8768b6d17a8ae72b))
* add home screen player widget support using Pigeon ([f91ade2](https://github.com/johnbmangold/shelf_plus/commit/f91ade2c9937ffab078f035bf6d17459df079437))

## [1.1.0](https://github.com/johnbmangold/shelf_plus/compare/v1.0.0...v1.1.0) (2026-12-02)


### Features

* add authentication, network client, database, and diagnostics features ([2812adb](https://github.com/johnbmangold/shelf_plus/commit/2812adb482e76f2f0ac899ec3f2b74eb33c132fd))
* add background download transport, cache storage service, and playback settings preferences ([19c5a50](https://github.com/johnbmangold/shelf_plus/commit/19c5a509bcb44aee4fe37e27b9e65db6e763390b))
* add custom splash screens and launch images for Android and iOS ([5aaaa44](https://github.com/johnbmangold/shelf_plus/commit/5aaaa4402d2ce225e4793d2ffec0768270d2f76c))
* add GitHub Actions workflow for Android internal deployment to Google Play ([94b6dcc](https://github.com/johnbmangold/shelf_plus/commit/94b6dcc3224a5001bc18dc1b25141d39b3dcd6a4))
* add internationalization support with translations for multiple languages ([7d7072b](https://github.com/johnbmangold/shelf_plus/commit/7d7072b41a247c0e762b80d9ab328b3ff97c85ad))
* add library repositories, database tables, and real-time socket synchronization ([c2ea679](https://github.com/johnbmangold/shelf_plus/commit/c2ea679a70b4493999e6d8284b4ccf265037a6f3))
* add offline download management and sync capabilities ([83b8a27](https://github.com/johnbmangold/shelf_plus/commit/83b8a27feedd0b44cac1c35d1ff3f0662f0e9a18))
* add offline sync conflict flow and local playback session support ([7ac7b8c](https://github.com/johnbmangold/shelf_plus/commit/7ac7b8c0085452afae47ec8d8cc124f64f18df91))
* add release-please workflow and configuration ([6700e5d](https://github.com/johnbmangold/shelf_plus/commit/6700e5d861ff08ef71d6f6e25f358142cac508fd))
* add store asset feature graphic ([95dbcc2](https://github.com/johnbmangold/shelf_plus/commit/95dbcc2675fe21ac0eae3a899f2f08866d5de1e6))
* configure release signing and add custom app icons for Android and iOS ([703f6bc](https://github.com/johnbmangold/shelf_plus/commit/703f6bc19db8f8f073027fe53bb954a6d576e65e))
* implement audio player feature with background playback and controls ([fe2b738](https://github.com/johnbmangold/shelf_plus/commit/fe2b73859b26f10c4a9141b10aeb8498b9326692))
* initial project structure and baseline flutter application implementation ([4270882](https://github.com/johnbmangold/shelf_plus/commit/4270882bd4394c4102b6a98b3a5674c025810159))


### Bug Fixes

* handle disposal in offline sync controller and add vscode launch config and async test helpers ([c7c69f7](https://github.com/johnbmangold/shelf_plus/commit/c7c69f74ed5265ea8c708669c22b58f9bff610f3))
