# تجهيز توقيع إصدار AdheRaly على Android

المشروع لا يستخدم مفتاح Debug في إصدار Release. عند غياب إعدادات مفتاح النشر، يتوقف البناء برسالة واضحة لحماية أول نسخة تُرفع إلى Google Play.

## 1. إنشاء مفتاح الرفع مرة واحدة

نفّذي على جهاز Mac:

```bash
keytool -genkeypair -v \
  -keystore "$HOME/upload-keystore.jks" \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias upload
```

احتفظي بالملف وكلمات السر في مكان آمن مع نسخة احتياطية. لا ترسليها في محادثة ولا تضيفيها إلى GitHub.

## 2. إنشاء ملف الإعداد المحلي

من جذر المشروع:

```bash
cp android/key.properties.example android/key.properties
```

افتحي `android/key.properties` وعدّلي القيم، مثلاً:

```properties
storePassword=كلمة_سر_المخزن
keyPassword=كلمة_سر_المفتاح
keyAlias=upload
storeFile=/Users/YOUR_USERNAME/upload-keystore.jks
```

ملف `key.properties` وملفات المفاتيح مستثناة من Git تلقائياً.

## 3. بناء ملف Google Play

```bash
flutter clean
flutter pub get
flutter analyze
flutter test
flutter build appbundle --release
```

الملف الناتج يكون عادةً:

```text
build/app/outputs/bundle/release/app-release.aab
```

المعرّف النهائي للتطبيق على Android وiPhone هو `app.adhera.reminder`، واسم العرض هو `AdheRaly`.
