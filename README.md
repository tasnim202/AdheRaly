# AdheRaly

> تطبيق ثنائي اللغة لتذكير الأدوية ومتابعة ضغط الدم، يعمل محلياً ويحافظ على خصوصية المستخدم.  
> A bilingual, privacy-focused medication reminder and blood-pressure tracking app built for offline use.

[العربية](#العربية) · [English](#english)

---

<a id="العربية"></a>

## العربية

### نبذة عن المشروع

**AdheRaly** تطبيق للهواتف يساعد المستخدم على تنظيم علاجاته، متابعة جرعات اليوم، وتسجيل قراءات ضغط الدم من واجهة بسيطة وهادئة. صُمم التطبيق ليعمل في ميزاته الأساسية دون حساب أو خادم، وتبقى بيانات المستخدم داخل مساحة التطبيق الخاصة على الجهاز.

> **تنبيه طبي:** AdheRaly أداة للتذكير والتنظيم فقط. لا يشخّص الأمراض، ولا يختار الأدوية أو الجرعات، ولا يحل محل الطبيب أو الصيدلي.

### معلومات الإصدار

| البند | التفاصيل |
| --- | --- |
| اسم التطبيق | AdheRaly |
| الإصدار الحالي | 0.26.1+41 |
| المنصات | Android وiOS |
| معرّف التطبيق | app.adhera.reminder |
| قاعدة البيانات | SQLite — Schema 9 |
| اللغات | العربية والإنجليزية |
| حالة المشروع | نسخة ما قبل النشر قيد الاختبار النهائي |
| بريد الدعم | adheraly.support@gmail.com |
| سياسة الخصوصية | [عرض السياسة](https://sites.google.com/view/adheraly-privacy-policy) |

بقي المعرّف التقني **app.adhera.reminder** دون تغيير حتى تُنشر الإصدارات القادمة كتحديثات لنفس التطبيق في المتاجر.

### الميزات الرئيسية

#### إدارة العلاجات

- إضافة علاج من كتالوج الأدوية أو إدخال دواء يدوياً ضمن مجموعة «أدوية أخرى».
- البحث أثناء إضافة العلاج بالاسم العلمي أو التجاري.
- اقتراحات تلقائية تعتمد على بداية الاسم أو بداية إحدى كلماته، ولا تعرض التطابقات الموجودة في منتصف الكلمة.
- تحديد تاريخ بداية العلاج ونهايته.
- إضافة وتعديل وحذف ما يصل إلى 12 وقت تذكير يومياً.
- تعديل العلاج أو إنهاؤه أو حذفه مع إعادة جدولة الإشعارات تلقائياً.

#### جرعات اليوم

- عرض أدوية اليوم مباشرة في الشاشة الرئيسية.
- إظهار اسم الدواء، التركيز، الوقت، والحالة دون الحاجة إلى فتح شاشة أخرى.
- حالات واضحة للجرعة: قادمة، مستحقة، مأخوذة، وفائتة.
- فتح تفاصيل الجرعة وتسجيلها كمأخوذة.
- طلب تذكير جديد بعد خمس دقائق، بحد أقصى ثلاث مرات.
- إلغاء التنبيهات المتبقية بعد تسجيل الجرعة.
- احتفالية نجاح قصيرة عند أخذ الدواء، مع احترام إعداد تقليل الحركة.

#### الإشعارات

- إشعارات محلية تعمل دون اتصال بالإنترنت.
- تنبيه أساسي ثم تذكيرات بعد 5 و10 و15 دقيقة.
- نص محايد لا يعرض اسم الدواء أو تركيزه على شاشة القفل.
- إعادة مزامنة الإشعارات عند فتح التطبيق أو تعديل العلاج.
- استعادة تنبيهات Android بعد إعادة تشغيل الهاتف.
- جدولة تراعي حد iOS للإشعارات المعلقة وتعطي الأولوية للمواعيد الأساسية والأقرب.

#### متابعة الالتزام

- عرض التقدم الأسبوعي للجرعات.
- تمييز الأيام المكتملة والجزئية والفائتة.
- عرض الأيام المستقبلية بلون محايد حتى لا تبدو كمكتملة.
- عدم الاعتماد على اللون وحده لتوضيح الحالة.

#### ضغط الدم

- تسجيل أكثر من قراءة ضغط في اليوم.
- حفظ التاريخ والوقت لكل قراءة.
- تعديل القراءات أو حذفها محلياً.
- عرض ملخصات ورسوم يومية وأسبوعية.
- عرض «سجل الضغط» في الواجهة العربية، واستخدام الاختصار **BP** في الواجهة الإنجليزية.

#### الكتالوج الدوائي

- 108 سجلات أدوية راجعها الصيدلي.
- 242 تركيزاً مرتبطاً بالأدوية دون تكرار سجل الدواء.
- 83 صورة عبوة قدمها الصيدلي ومالك المشروع.
- البحث بالاسم العلمي أو التجاري بالعربية والإنجليزية.
- دعم البحث العربي بعد إزالة التشكيل وتوحيد أشكال الألف والياء.
- عدم عرض حقل «الشكل الدوائي» في واجهة تفاصيل الدواء.
- إمكانية إضافة صورة محلية للأدوية التي لا تحتوي على صورة جاهزة.

التركيزات والوصف داخل الكتالوج معلومات تنظيمية فقط، وليست وصفة أو توصية علاجية.

#### سهولة الاستخدام والوصول

- واجهة عربية وإنجليزية مع اتجاه RTL وLTR تلقائياً.
- وضع فاتح، وضع داكن، أو اتباع إعداد الهاتف.
- أربعة أحجام للنص مع دعم حجم الخط في النظام.
- مساحات لمس واضحة وتصميم مناسب للشاشات الضيقة وكبار السن.
- شريط تنقل سفلي متاح داخل مسارات التفاصيل والإضافة والتعديل.
- انتقالات هادئة مع دعم Reduce Motion.
- دلالات نصية ورمزية لقارئ الشاشة، دون الاعتماد على اللون وحده.

### الخصوصية والعمل دون إنترنت

- لا يحتاج التطبيق إلى إنشاء حساب.
- لا توجد إعلانات أو تحليلات استخدام أو مزامنة سحابية في الإصدار الحالي.
- الملف الشخصي والعلاجات وسجل الجرعات وقراءات الضغط والصور محفوظة محلياً.
- لا تُرفع البيانات الصحية أو الصور تلقائياً إلى المطوّر أو أي خادم.
- اختيار صورة الدواء يتم من خلال منتقي الصور الخاص بنظام التشغيل.
- التواصل مع الدعم يفتح تطبيق البريد، ويمكن للمستخدم مراجعة الرسالة قبل إرسالها.
- يمكن حذف بيانات المستخدم من الجهاز مع إبقاء كتالوج الأدوية الأساسي.

سياسة الخصوصية متاحة داخل التطبيق وعلى [صفحة Google Sites العامة](https://sites.google.com/view/adheraly-privacy-policy).

### البنية التقنية

| الطبقة | المسؤولية |
| --- | --- |
| app | إعداد التطبيق، الهوية، المظهر، والتوجيه |
| domain | نماذج المجال وقواعد العلاج والجرعات |
| data | SQLite، المستودعات، الترحيلات، والتخزين المحلي |
| notifications | تخطيط الإشعارات وجدولتها وإلغاؤها |
| presentation | الشاشات، التنقل، ومكونات الواجهة المشتركة |
| l10n | النصوص العربية والإنجليزية |

#### هيكل المشروع

~~~text
lib/
├── app/
├── data/
├── domain/
├── l10n/
├── notifications/
└── presentation/

assets/
├── branding/
├── catalog/
└── database/migrations/

docs/
test/
tool/
~~~

### التقنيات المستخدمة

- Flutter وDart
- SQLite عبر sqflite
- flutter_local_notifications
- flutter_timezone وtimezone
- image_picker
- path_provider
- url_launcher

### المتطلبات

- Flutter 3.38.1 أو أحدث
- Dart 3.6.0 أو أحدث
- Android Studio وAndroid SDK لبناء Android
- macOS وXcode لبناء iOS

### تشغيل المشروع

من داخل مجلد المشروع:

~~~bash
flutter clean
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter run
~~~

قبل إنشاء نسخة للنشر، يجب أن ينتهي **flutter analyze** دون مشاكل وتنجح جميع الاختبارات.

### بناء نسخة Android

يجب استخدام مفتاح الرفع نفسه في جميع التحديثات. لا تضعي ملف **android/key.properties** أو أي ملف **.jks** في GitHub أو داخل ZIP مشترك.

~~~bash
cp android/key.properties.example android/key.properties
flutter build appbundle --release
~~~

ملف Google Play الناتج:

~~~text
build/app/outputs/bundle/release/app-release.aab
~~~

ولإنشاء APK للاختبار المباشر:

~~~bash
flutter build apk --release
~~~

### بناء نسخة iOS

يتطلب البناء جهاز Mac وXcode وحساب Apple Developer وتوقيعاً صحيحاً:

~~~bash
flutter pub get
open ios/Runner.xcworkspace
~~~

بعد اختيار Team الصحيح والتحقق من Bundle Identifier والتوقيع، يمكن إنشاء Archive من Xcode أو تشغيل:

~~~bash
flutter build ipa --release
~~~

### التحقق والاختبار

تشمل الاختبارات الحالية:

- بدء الاستخدام والملف الشخصي المحلي.
- إنشاء العلاجات وتعديلها وحذفها.
- تخطيط الإشعارات وحدود التذكير.
- تسجيل الجرعات والتقدم الأسبوعي.
- قراءات ضغط الدم.
- البحث والاقتراحات التلقائية.
- الترجمة العربية والإنجليزية.
- أحجام الخط والوضع الداكن وتقليل الحركة.
- المكونات المشتركة والتنقل السفلي المستمر.
- سلامة قاعدة البيانات وهوية إصدار المتجر.

قائمة الاختبار اليدوي موجودة في:

~~~text
docs/test-checklist-ar.md
~~~

### الملفات الحساسة

لا يجب رفع أو مشاركة الملفات التالية:

~~~text
android/key.properties
*.jks
*.keystore
~~~

يجب الاحتفاظ بمفتاح الرفع وكلمات مروره في مكان آمن؛ فقدانه قد يمنع نشر تحديثات جديدة للتطبيق.

### سياسة تحديث التوثيق

يُعد هذا الملف جزءاً من الإصدار، وليس ملفاً منفصلاً عن التطوير. عند إجراء أي تغيير يؤثر في الواجهة، السلوك، قاعدة البيانات، الإشعارات، الخصوصية، المتطلبات، خطوات البناء، أو رقم الإصدار، يجب تحديث **README.md** وملفات المتجر المرتبطة قبل تجهيز الحزمة الجديدة.

### الدعم

للدعم أو الاستفسارات المتعلقة بالخصوصية:

**adheraly.support@gmail.com**

---

<a id="english"></a>

## English

### Project Overview

**AdheRaly** is a mobile application that helps users organize treatments, review today's doses, and record blood-pressure readings through a calm and accessible interface. Its core features work without an account or developer-operated server, and user data remains in the app's private storage on the device.

> **Medical disclaimer:** AdheRaly is a reminder and organization tool only. It does not diagnose conditions, choose medicines or doses, or replace a doctor or pharmacist.

### Release Information

| Item | Details |
| --- | --- |
| Application name | AdheRaly |
| Current version | 0.26.1+41 |
| Platforms | Android and iOS |
| Application identifier | app.adhera.reminder |
| Database | SQLite — Schema 9 |
| Languages | Arabic and English |
| Project status | Pre-release build under final testing |
| Support email | adheraly.support@gmail.com |
| Privacy policy | [View policy](https://sites.google.com/view/adheraly-privacy-policy) |

The technical identifier **app.adhera.reminder** remains unchanged so future releases can be delivered as updates to the same store application.

### Core Features

#### Treatment Management

- Add a treatment from the medication catalog or enter one manually under “Other Medications.”
- Search while adding a treatment by scientific or trade name.
- Receive autocomplete suggestions ranked by the beginning of a name or word, without unrelated mid-word matches.
- Set treatment start and end dates.
- Add, edit, or remove up to 12 daily reminder times.
- Edit, finish, or delete a treatment with automatic notification rescheduling.

#### Today's Doses

- View today's medicines directly on the home screen.
- See the medicine name, strength, time, and status without opening another page.
- Use clear upcoming, due, taken, and missed states.
- Open dose details and record a dose as taken.
- Request another reminder after five minutes, up to three times.
- Cancel remaining notifications after the dose is recorded.
- Show a brief success celebration after a taken dose, with reduced-motion support.

#### Notifications

- Scheduled local notifications that work without an internet connection.
- One primary alert followed by reminders after 5, 10, and 15 minutes.
- Neutral notification text that does not reveal medicine names or strengths on the lock screen.
- Automatic notification refresh on app launch and treatment changes.
- Android reminder restoration after a device restart.
- iOS-aware scheduling that prioritizes primary and near-term alerts within the pending-notification limit.

#### Adherence Tracking

- Weekly dose-progress overview.
- Complete, partial, and missed-day states.
- Neutral styling for future days so they are not presented as completed.
- Text and icon indicators in addition to color.

#### Blood Pressure

- Record multiple readings per day.
- Store a date and time for each reading.
- Edit or delete readings locally.
- Review daily and weekly summaries and charts.
- Use **BP** in English bottom navigation and «سجل الضغط» in Arabic.

#### Medication Catalog

- 108 pharmacist-reviewed medication records.
- 242 linked strengths without duplicated medicine records.
- 83 package images supplied by the pharmacist and project owner.
- Scientific and trade-name search in Arabic and English.
- Arabic search normalization for diacritics and common letter variants.
- No dosage-form field in the medicine-details interface.
- Optional local images for medicines without a built-in image.

Catalog descriptions and strengths are organizational information only; they are not prescriptions or treatment recommendations.

#### Accessibility and Experience

- Arabic and English with automatic RTL and LTR direction.
- Light, dark, or system theme.
- Four in-app text-size options with system text-scaling support.
- Comfortable touch targets and layouts designed for narrow screens and older users.
- Persistent bottom navigation across details, add, and edit flows.
- Calm transitions with Reduce Motion support.
- Screen-reader labels and state indicators that do not rely on color alone.

### Privacy and Offline Operation

- No account is required.
- The current release contains no advertising, usage analytics, or cloud synchronization.
- The local profile, treatments, dose history, blood-pressure readings, and images remain on the device.
- Health information and images are not automatically uploaded to the developer or a server.
- Medicine-image selection uses the operating system's image picker.
- Contacting support opens the user's email application, where the message can be reviewed before sending.
- User data can be deleted locally while preserving the built-in medication catalog.

The privacy policy is available inside the app and on the public [Google Sites page](https://sites.google.com/view/adheraly-privacy-policy).

### Technical Architecture

| Layer | Responsibility |
| --- | --- |
| app | Application setup, identity, themes, and routing |
| domain | Domain models and treatment or dose rules |
| data | SQLite, repositories, migrations, and local storage |
| notifications | Notification planning, scheduling, and cancellation |
| presentation | Screens, navigation, and shared UI components |
| l10n | Arabic and English application strings |

#### Project Structure

~~~text
lib/
├── app/
├── data/
├── domain/
├── l10n/
├── notifications/
└── presentation/

assets/
├── branding/
├── catalog/
└── database/migrations/

docs/
test/
tool/
~~~

### Technology Stack

- Flutter and Dart
- SQLite through sqflite
- flutter_local_notifications
- flutter_timezone and timezone
- image_picker
- path_provider
- url_launcher

### Requirements

- Flutter 3.38.1 or later
- Dart 3.6.0 or later
- Android Studio and Android SDK for Android builds
- macOS and Xcode for iOS builds

### Run the Project

From the project directory:

~~~bash
flutter clean
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter run
~~~

Before creating a store build, **flutter analyze** should finish without issues and all tests should pass.

### Android Release Build

Use the same upload key for every update. Never commit **android/key.properties** or any **.jks** file to GitHub or include it in a shared archive.

~~~bash
cp android/key.properties.example android/key.properties
flutter build appbundle --release
~~~

The Google Play bundle is generated at:

~~~text
build/app/outputs/bundle/release/app-release.aab
~~~

For a directly installable test APK:

~~~bash
flutter build apk --release
~~~

### iOS Release Build

An iOS release requires macOS, Xcode, an Apple Developer account, and valid signing:

~~~bash
flutter pub get
open ios/Runner.xcworkspace
~~~

After selecting the correct Team and confirming the bundle identifier and signing settings, create an Archive in Xcode or run:

~~~bash
flutter build ipa --release
~~~

### Verification and Testing

Current coverage includes:

- Onboarding and the local profile.
- Treatment creation, editing, and deletion.
- Notification planning and reminder limits.
- Dose recording and weekly adherence.
- Blood-pressure records.
- Search and autocomplete behavior.
- Arabic and English localization.
- Text sizing, dark mode, and reduced-motion behavior.
- Shared components and persistent bottom navigation.
- Database integrity and release identity.

The manual test checklist is available at:

~~~text
docs/test-checklist-ar.md
~~~

### Sensitive Files

Never upload or share:

~~~text
android/key.properties
*.jks
*.keystore
~~~

Keep the upload key and its passwords in a secure location. Losing the key may prevent future application updates.

### Documentation Maintenance Policy

This README is part of the release, not separate from development. Any change affecting the interface, behavior, database, notifications, privacy practices, requirements, build instructions, or version number must update **README.md** and the related store documentation before a new archive is prepared.

### Support

For support or privacy questions:

**adheraly.support@gmail.com**
