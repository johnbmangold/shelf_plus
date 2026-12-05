# Privacy Policy for Shelf Plus

**Effective Date:** December 4, 2026  
**Last Updated:** December 4, 2026  
**App:** Shelf Plus  
**Developer:** SHC Works  
**Contact:** alchronos@proton.me

## Overview

Shelf Plus is an independent, third-party audiobook client for self-hosted [Audiobookshelf](https://www.audiobookshelf.org/) servers. Your privacy is fundamental to how the app is built: **SHC Works does not collect, store, sell, or share any personal data, usage analytics, crash telemetry, or advertising identifiers.**

## Information Stored Locally on Your Device

To provide audiobook streaming, offline playback, and progress syncing, Shelf Plus stores the following data **locally on your device only**:

- **Server Connection Details:** Your Audiobookshelf server URL, authentication tokens/credentials, and any optional custom HTTP headers (such as Cloudflare Access or reverse-proxy headers) are stored using your operating system's encrypted secure storage (Android Keystore / iOS Keychain).
- **Library Cache & Listening Data:** Cached library metadata, cover artwork, listening progress, bookmarks, playback history, offline sync queue, downloaded audiobook files, and app preferences are stored locally in the app's private storage.
- **Diagnostic Logs:** Shelf Plus keeps optional, local diagnostic logs to help troubleshoot connection or playback issues. Sensitive credentials and authentication headers are redacted. Logs never leave your device unless you explicitly choose to export or share them using your device's system share sheet.

## Network Communication & Your Self-Hosted Server

- **Your Audiobookshelf Server:** Shelf Plus connects directly to the Audiobookshelf server URL that you configure in order to authenticate, browse your library, stream or download audiobooks, and sync listening progress and bookmarks. That server is operated by you or your server administrator—not by SHC Works—and any data processed by that server is governed by its operator's policies.
- **Google Cast & Android Auto:** If you choose to cast audio to a local Cast device or use Android Auto, playback metadata and audio streams are handled locally through the platform's media/Cast frameworks.
- **Fonts:** Shelf Plus uses `google_fonts`, which may request font files over HTTPS from Google Fonts servers if they are not already cached on your device. No personal information or listening data is sent by Shelf Plus in these requests.

## Device Permissions & Sensors

Shelf Plus uses only the device permissions and sensors needed for core audiobook playback:

- **Network Access & Connectivity Status:** Used to connect to your Audiobookshelf server, stream/download audiobooks, respect Wi-Fi-only download settings, and sync offline progress when you reconnect.
- **Background Media Playback & Wake Lock:** Used to keep audiobooks playing smoothly while the screen is off or the app is in the background.
- **Motion Sensor (Accelerometer):** Used locally on-device solely for the optional "shake to extend" sleep timer feature. Sensor readings are never recorded, stored, or transmitted.

## Third-Party Services, Analytics, and Advertising

Shelf Plus contains:

- **No advertisements**
- **No third-party analytics SDKs**
- **No crash reporting or telemetry SDKs**
- **No user tracking or cross-app identifiers**

## Data Retention & Deletion

Because SHC Works does not collect or host any of your data, you have full control over it at all times:

- **On Your Device:** You can remove locally stored credentials, downloads, cached metadata, and logs at any time by signing out, clearing downloads/cache within the app, or uninstalling Shelf Plus.
- **On Your Server:** Any account data, listening progress, or bookmarks stored on your Audiobookshelf server are managed directly through your server.

## Children's Privacy

Shelf Plus does not knowingly collect any personal information from anyone, including children under the age of 13 (or the applicable minimum age in your jurisdiction).

## Changes to This Policy

If this Privacy Policy is updated, the revised version will be posted in this repository with an updated "Last Updated" date.

## Contact Us

If you have any questions about this Privacy Policy or Shelf Plus, please contact:

- **Developer:** SHC Works
- **Email:** alchronos@proton.me
- **Repository:** https://github.com/johnbmangold/shelf_plus
