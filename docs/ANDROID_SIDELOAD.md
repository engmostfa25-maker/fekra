# Installing the dev APK (sideload)

Symptom: "App blocked to protect your device. This app can request access to
sensitive data." followed by "App not installed".

Cause: Google Play Protect blocks sideloaded apps that declare sensitive
permissions (notification listener, usage stats, overlay, etc.) and have no
Play history. It is not a package, signature or ABI problem.

Dev workaround: turn off Play Protect scanning (Play Store > profile > Play
Protect > settings) while installing, then install the APK.
This goes away once the app is distributed through Google Play.

Signing: CI signs with the DEV key at android/ci/fekra-dev.jks. It is public and
for development only. The real key is held by Play App Signing. Rotate before launch.
Package: com.fekra.app.
