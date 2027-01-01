# Turing Path

## Android debug releases

Every new public GitHub release containing a debug APK must increase the semantic **minor** version by one and reset the patch to zero. Check the published releases first, including prereleases. For example, after 1.0.0-beta.2 publish 1.1.0-debug, then 1.2.0-debug. Local test builds do not consume a minor version.

- Use the same version in the GitHub release title, tag, APK filename and Android versionName. Increment Android versionCode separately so existing installs can update.
- For the public debug channel, use the Turing Path Playtest package and its existing test signing key. Keep the key and its password out of Git, logs and release assets.
- Verify the APK signature, manifest and upgrade from the preceding Playtest release. Include licenses and SHA-256 checksums, then verify the public download.
