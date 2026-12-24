# ملاحظات الإصدار والتوقيع — بلاد السراب

ملف مرجعي لأي حد بيبني أو بينشر اللعبة. اكتب هنا أي حاجة عن الـAPK واللينك، مش عن الكود.

## اللينك الثابت

`https://github.com/gamal215/blad-alsirab/releases/latest/download/blad.apk`

- بيوصّل لآخر إصدار منشور، **بشرط إن اسم الملف في الـrelease يفضل `blad.apk` بالظبط**. لو الاسم اتغير (مثلًا `blad-0.6.5.apk`) اللينك هيرجع 404.
- الوركفلو `.github/workflows/build-apk.yml` بيستخدم `files: build/blad.apk` — متغيّرهوش، وأي تعديل على الوركفلو لازم يسيب الاسم زي ما هو.
- ده اللي بوّظ اللينك قبل كده: الإصدارات `apk-2` لحد `apk-11` كان اسمها متغيّر (`blad-0.6.2.apk` / `blad-0.6.3.apk` / `blad-0.6.4.apk`)، والاسم الثابت `blad.apk` ابتدى من `apk-12`.
- آخر تحقق: ٢٤ ديسمبر ٢٠٢٦، ١٢:١٩م — 302 → `releases/download/apk-14/blad.apk`، الحجم 28,276,166 بايت، SHA-256 `993a3b709350f917dd219e216a0629db859670ba32254cc09a379dedcb03f076`.

## التوقيع — أهم حاجة في الملف ده

- **مفتاح واحد للمشروع**، بصمة SHA-256 للشهادة:
  `2d965e0cb1cd7dab92915c6a93847cce1eddc0ab84515888a6763bafe72444f3`
  (‏`CN=Gamal Ayman, O=Mirage Lands, L=Giza, C=EG`)
  مصدره `secrets.BLAD_KEYSTORE_B64` + `secrets.BLAD_KEYSTORE_PASS`، والوركفلو بيفكّه لـ`release.jks` كل run.
- كل بناء من `apk-6` (كوميت `ef72e2a`) لحد `apk-14` موقّع بالمفتاح ده — اتفحص فعلًا: 6، 7، 9، 11، 12، 13، 14.
- **قبل `apk-6`** الوركفلو كان بيعمل مفتاح جديد كل run (`keytool -genkeypair` جوّه الخطوة)، فمفيش نسخة قديمة كانت بتتحدّث فوق التانية، وكل نسخة من `apk-2` لـ`apk-5` طلعت بمفتاح مختلف.
- نسختا `0.6.0` و`0.6.1` في `docs/apk/` موقّعتين بمفتاح **Android Debug** (`CN=Android Debug`، بصمة `531da6a720e20e78affdd2311d4034f91c1be3c88b4f5c36b017ebfd15c043a2`) — أي تليفون لسه عليه واحدة منهم لازم يمسحها مرة واحدة قبل تثبيت أي نسخة من الـrelease.
- **لو المفتاح اتغير تاني، أي نسخة متثبتة عند أي حد لازم تتمسح الأول.** مفيش سبب لتغييره: خليه ثابت.

### إزاي تتأكد من مفتاح أي ملف

```bash
# لو build-tools موجودة
apksigner verify --print-certs blad.apk

# من غير build-tools (v1 JAR signature):
unzip -o -j blad.apk META-INF/BLAD.RSA -d /tmp/c && keytool -printcert -file /tmp/c/BLAD.RSA
```

## الإصدار الحالي (٢٤ ديسمبر ٢٠٢٦)

| الحاجة | القيمة |
| --- | --- |
| versionName | 0.6.4 |
| versionCode | 23 (الوركفلو بيحسبه `9 + github.run_number`) |
| الحجم | 28,276,166 بايت (~27 ميجا) |
| minSdk / targetSdk | 24 / 36 |
| المعمارية | arm64-v8a بس |
| التوقيع | v2 + v3، شهادة `2d965e…` |
| الأصول | مفيش testOnly، `extractNativeLibs=true`، صلاحية الإنترنت بس |

تليفون جمال (Realme C33) بيشغّل arm64-v8a: نسخة 0.6.1 اللي كانت arm64 بس فتحت عنده فعلًا.

## فحص سريع قبل أي نشر

```bash
unzip -t blad.apk                          # سلامة الأرشيف
aapt2 dump badging blad.apk | head -1      # package / versionCode / versionName
aapt2 dump badging blad.apk | grep sdkVersion   # minSdk / targetSdk
apksigner verify --print-certs blad.apk    # التوقيع + البصمة
unzip -l blad.apk | grep '^.*lib/'         # المعماريات
```

## اختبار تشغيل حقيقي قبل النشر

مش كفاية إن الـAPK يتوقّع صح — لازم الكود يشتغل. أسرع طريقة من غير تليفون:

1. نزّل Godot 4.6.3 linux من `godotengine/godot` releases.
2. `godot --headless --path . --import`
3. ضيف autoload مؤقت `Probe="*res://probe.gd"` في `project.godot`، والـprobe ينادي `main.start_game(false)` بعد ٤ ثواني، ويطبع `state` و`player.global_position` كل ٥ ثواني، ويقيس مسافة المشي، وينادي `try_jump()` و`try_attack()`، وبعدين `get_tree().quit()`.
4. شغّل: `godot --headless --path . --quit-after 100000000` لمدة ~٤٠ ثانية.
5. المطلوب في اللوج: `menu → intro → play`، المشي بمسافة أكبر من صفر، صفر `SCRIPT ERROR`. بعدين اشيل `probe.gd` و`Probe=` من `project.godot`.
6. ملاحظة: الحركة بتتقرا من `hud.move_vec` (سطر `player.move_input = hud.move_vec` في `game.gd`)، فلو الـprobe كتب في `player.move_input` مباشرة الحركة هتفضل صفر — اكتب في `hud.move_vec`.

الـprobe اللي استخدمته في فحص ٢٤ ديسمبر طلّع: مشي 22.2 متر في 4 ثواني، نطة `vy=8.8`، هجوم تمام، صفر أخطاء، ٤٠ فريم/ثانية هيدلس.
