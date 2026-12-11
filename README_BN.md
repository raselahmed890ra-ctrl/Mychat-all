# Simple Chat — Android starter

এটি Flutter + Firebase ভিত্তিক প্রাথমিক মেসেজিং অ্যাপের সোর্স কোড। এটি এখনো production-ready নয়।

## চালানোর জন্য যা লাগবে
1. কম্পিউটারে Flutter SDK ও Android Studio ইনস্টল করুন।
2. Firebase Console-এ একটি project তৈরি করুন।
3. Firebase Authentication > Sign-in method থেকে Phone চালু করুন।
4. Firestore Database তৈরি করুন।
5. Firebase CLI ও FlutterFire CLI ইনস্টল করে project folder-এ চালান:
   - `flutterfire configure`
6. `lib/main.dart`-এ `Firebase.initializeApp()`-কে generated `firebase_options.dart` দিয়ে কনফিগার করুন:
   - `import 'firebase_options.dart';`
   - `await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);`
7. Firebase Console-এর Firestore Rules-এ `firestore.rules`-এর নিয়মগুলো review করে publish করুন।
8. চালান:
   - `flutter pub get`
   - `flutter run`

## গুরুত্বপূর্ণ সীমাবদ্ধতা
- এই starter-এ phone OTP sign-in, user lookup by exact phone number, chat creation এবং real-time text messaging-এর ভিত্তি আছে।
- চ্যাট লিস্টে অপর ব্যবহারকারীর নাম/ফোন দেখানোর পূর্ণ profile UI, push notifications, block/report, rate limiting, abuse protection, phone-number privacy, pagination এবং end-to-end encryption এখনো যোগ করা হয়নি।
- Firestore security rules production ব্যবহারের আগে Firebase Emulator-এ পরীক্ষা ও কঠোরভাবে review করা জরুরি। Phone-number lookup বর্তমানে signed-in users-দের user documents পড়তে দেয়; privacy-এর জন্য পরবর্তীতে নিরাপদ lookup function ব্যবহার করা উচিত।
- Firebase Phone Auth-এ SMS quota, অঞ্চলভিত্তিক সীমা ও billing/verification requirements থাকতে পারে।
