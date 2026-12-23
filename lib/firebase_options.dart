import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

/// Config Firebase untuk target web.
/// Android tetap pakai android/app/google-services.json (otomatis).
class DefaultFirebaseOptions {
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBH1q7QHTH-dJArcTTN4drRxyEv2sWr_6w',
    appId: '1:528531076759:web:2cc845ff834c4383819bd2',
    messagingSenderId: '528531076759',
    projectId: 'mocomanga-f6502',
    authDomain: 'mocomanga-f6502.firebaseapp.com',
    storageBucket: 'mocomanga-f6502.firebasestorage.app',
  );
}
