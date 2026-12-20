# بلاد السراب

لعبة عالم مفتوح ثلاثية الأبعاد بالعربية، مبنية على **Godot 4.6.3** (محرك GL Compatibility) وتشتغل على أندرويد وويب.

**© جمال أيمن — كل الحقوق محفوظة.**

## التشغيل

- **في المتصفح:** نسخة الويب في مجلد `docs/` (GitHub Pages).
- **على أندرويد:** تُبنى من نفس المشروع (‏APK، معمارية arm64-v8a).

## الملفات

| المسار | المحتوى |
| --- | --- |
| `project.godot` | إعدادات المشروع (الاسم، المشهد الرئيسي، الأوتولود) |
| `scripts/game.gd` | حلقة اللعب والتحكم والكاميرا |
| `scripts/world.gd` | توليد العالم (التضاريس، البلدة، الجبال، الماء، النخيل) |
| `scripts/player.gd` · `humanoid.gd` | الحركة والقتل والتحريك |
| `scripts/horse.gd` | الحصان والركوب |
| `scripts/enemy.gd` | الأعداء والزعيم |
| `scripts/hud.gd` | الواجهة العربية والأزرار |
| `scripts/audio.gd` · `scripts/settings.gd` | الصوت والإعدادات |
| `scripts/net.gd` | طبقة الشبكة (Photon) — غير مفعّلة بعد |
| `assets/kit/` | مجسمات البيئة (CC0) |
| `assets/fonts/` | خط Cairo (SIL OFL) |
| `docs/` | نسخة الويب المبنية |

## البناء

```bash
# استيراد الأصول
godot --headless --path . --import

# نسخة الويب
godot --headless --path . --export-release "Web" build/web/index.html

# نسخة أندرويد
godot --headless --path . --export-release "Android" build/blad.apk
```

مطلوب Godot 4.6.3 وقوالب التصدير الخاصة به.

## الأصول والتراخيص

- مجسمات البيئة: مجموعات مجانية بترخيص CC0 (Kenney).
- الخط: Cairo — SIL Open Font License.
- باقي العمل (العالم، السكربتات، الشخصيات، التوليد الإجرائي): من عمل جمال أيمن.
