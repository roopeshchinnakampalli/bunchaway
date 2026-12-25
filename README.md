# Bunchaway

An iPhone and Android app that helps a group of friends plan a trip: invite everyone, agree on dates and a place, and split the costs. Bunchaway keeps track of who owes what. It never moves money.

## What's here

- `supabase/migrations`: the database, including the rules on who can see and change what
- `supabase/tests`: checks for those rules
- `ios`: the iPhone app (SwiftUI, iOS 26 and later)
- `android`: the Android app (Kotlin and Jetpack Compose, Android 9 and later)

Every push builds and tests both apps on GitHub, and takes a picture of each screen with a made-up trip. The newest pictures are on the `iphone-screens` and `android-screens` branches.

## Build the iPhone app

You need Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
cd ios
cp Bunchaway/Config/Secrets.example.xcconfig Bunchaway/Config/Secrets.xcconfig   # then fill it in
xcodegen
open Bunchaway.xcodeproj
```

Run `xcodegen` again whenever files are added or removed.

## Build the Android app

```sh
cd android
cp local.properties.example local.properties   # then fill it in
./gradlew installDebug
```

## Set up sign-in

In Supabase, under Authentication, then Sign In / Providers:

- **Apple** (iPhone): switch it on and add `com.roopesh.bunchaway` as a client ID.
- **Google** (Android): switch it on and add the web client ID that is also in `local.properties`. Google needs an Android client too, for `com.roopesh.bunchaway` and each signing certificate.
- **Anonymous sign-ins**: only while testing with the debug apps' test button. Switch it off before launch.

## Try the screens without a server

Debug builds can show a made-up trip. On iPhone, add `-demo -screen dates` to the scheme's launch arguments. On Android, run `adb shell am start -n com.roopesh.bunchaway/.MainActivity --es demo dates`.

## Test the database rules

You need Postgres 16 or later running locally. Pass your `psql` connection options:

```sh
supabase/tests/run_local.sh -h localhost -U postgres
```

This drops and recreates a local database called `bunchaway_test`. It never touches the live project.

## Secrets

This repository is public. Keys, signing files and passwords stay out of it.
