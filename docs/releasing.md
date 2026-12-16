# Releasing

Both release workflows are started by hand under **Actions**. Each one builds the app, signs it with the Developer ID certificate, has Apple notarize the disk image, and signs the update for Sparkle.

| Channel | Version | Appcast | Who gets it |
| --- | --- | --- | --- |
| Beta | `X.Y.Z-beta.N` | `appcast-beta.xml` on the `beta-channel` pre-release | People who installed a beta |
| Stable | `X.Y.Z` | `appcast.xml` on the latest release | Everyone else |

`BETA_VERSION` is the version betas count toward. `N` is the commit count, which is also the build number. A stable release is always a promoted beta, rebuilt from the beta's tag.

## Make a release

1. Run **Release (Beta)** on `main`. It publishes `vX.Y.Z-beta.N` as a pre-release and adds it to the beta appcast. Try that build.
2. Run **Release** with the beta's tag, the stable version, and the next beta version. It publishes `vX.Y.Z` with `appcast.xml` and writes the next version to `BETA_VERSION` on `main`.

With **draft** on, **Release** creates a draft and still bumps `BETA_VERSION`. **Republish Beta Appcast** puts a beta back into the beta appcast. Never delete the `beta-channel` release.

Updates download from GitHub releases, so the repository has to be public.

## Secrets

| Secret | Value |
| --- | --- |
| `DEVELOPER_ID_APPLICATION_CERTIFICATE` | Developer ID Application certificate and key, `.p12` in Base64 |
| `DEVELOPER_ID_APPLICATION_PASSWORD` | Password of that `.p12` |
| `KEYCHAIN_PASSWORD` | Any password, for the runner's temporary keychain |
| `APPLE_ID` | Apple ID that notarizes |
| `APPLE_APP_SPECIFIC_PASSWORD` | App-specific password of that Apple ID |
| `APPLE_TEAM_ID` | Team ID |
| `SPARKLE_PRIVATE_KEY` | Update key from `swift Scripts/generate-sparkle-key.swift` |
| `GH_RELEASE_PAT` | Optional. A token that can push to `main` if `main` is protected |

Make the update key once and keep a copy somewhere safe. Released apps accept only updates signed with it; if it is lost, they can never update again.

## Build locally

```sh
Scripts/release.sh --version 0.1.0-beta.1    # dist/Faro.app and dist/Faro-0.1.0-beta.1.dmg
```

Without `--identity`, `--feed-url` and `--public-key`, the build is signed for this Mac and does not update itself.
