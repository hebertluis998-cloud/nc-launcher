set -e
flutter create --org gg.novacapital --platforms android --project-name nova_capital_launcher build_app
cp pubspec.yaml build_app/pubspec.yaml
cp lib/main.dart build_app/lib/main.dart
MANIFEST=build_app/android/app/src/main/AndroidManifest.xml
sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$MANIFEST"
sed -i 's#android:label="nova_capital_launcher"#android:label="Nova Capital"#' "$MANIFEST"
cd build_app
flutter pub get
flutter build apk --release
