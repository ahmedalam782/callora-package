## 3.0.0

* Breaking: `CallRole` and the `role` parameter of `initialize` and
  `forLanguage` are removed. Set your own words with `labelsProvider` and `CallLabels.copyWith(...)`.
* Voice, video and voice-with-video calls (`CallType.audioVideo`), reconnect
  after the network changes, the camera limited to 640x360 at 15 fps.
* Incoming calls ring on Android (full-screen page) and iOS (CallKit and
  PushKit), also with the app closed.
* The package's own words follow the phone's language, or `languageCode`.
* New design: flat light or dark call screens in the app's accent, your user's
  photo, a clear microphone-refused message and a button to open settings.
* Use is limited to the Callora service (see LICENSE).
