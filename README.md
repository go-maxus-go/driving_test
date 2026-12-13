# Führerschein Klasse B — Driving Theory Trainer

A bilingual (**English / Deutsch**) Flutter trainer for the official German Class B theoretical driving exam (TÜV / DEKRA), featuring all 1,592 questions, targeted drills, official mock exam simulation, and local progress tracking.

## Use the App

- **Web App (Desktop, Android & iOS):** [Open on GitHub Pages](https://go-maxus-go.github.io/driving_test/)
  - *iPhone / iPad tip:* Open in Safari and tap **Share → Add to Home Screen** to install it as a full-screen app.
- **Android App (APK):**
  - [Download Latest APK (`driving-exam.apk`)](https://github.com/go-maxus-go/driving_test/releases/latest/download/driving-exam.apk)
  - [Browse All Releases](https://github.com/go-maxus-go/driving_test/releases)

## Highlights

- **Complete Catalog:** 1,592 bilingual Class B questions (Basic Material + Class B Add-on) with images, road signs, videos, numeric input, and explanations.
- **Smart Practice & Targeted Drills:** Practice unseen questions and mistakes, or drill Most Mistakes, Saved, 5-Point Traps, Video, Image, Sign, and Number Input questions.
- **Official Exam Simulation:** 30 questions, 45-minute countdown, TÜV 2-phase video lock, and official error-point grading (max 10 error points, max one 5-point mistake).
- **Private & Local:** All study progress stays locally on your device — no account or registration required.

## Development

```bash
flutter pub get
flutter test
flutter run -d chrome
```

## Acknowledgements

Special thanks to [yowmamasita/driving-theory](https://github.com/yowmamasita/driving-theory) for scraping and compiling the German driving theory questions dataset.
