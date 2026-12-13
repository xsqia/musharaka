# مشاركة — Musharaka

منصة لمشاركة الموارد والأدوية الفائضة بين أفراد المجتمع والجمعيات الخيرية، مع مسار آمن للأدوية تمر فيه كل الأدوية عبر صيدلية معتمدة تفحصها قبل توزيعها، ومطابقة جغرافية تربط المتبرع بالمحتاج الأقرب إليه.

مشروع ما قبل التخرج — جامعة اليرموك الخاصة.

## الميزات

| الميزة | الوصف |
|---|---|
| الحسابات والأدوار | فرد، صيدلية، جمعية خيرية، مدير. الصيدليات والجمعيات تحتاج توثيق الترخيص من الإدارة. |
| التبرع بالموارد | نشر تبرع (ملابس، أثاث، أجهزة طبية...) مع صورة وموقع، والحجز ثم تأكيد التسليم. التصنيفات الحساسة تمر بمراجعة الإدارة. |
| طلبات المساعدة | طلب مورد ضمن نطاق جغرافي، وعرض التبرعات المطابقة تلقائياً، وإشعار عند توفر تبرع جديد قريب. |
| مسار الأدوية | يسلّم المتبرع الدواء لصيدلية معتمدة، تفحصه وتعتمده (الصلاحية 30 يوماً على الأقل). المحتاج يطلب الدواء مع وصفة، والصيدلية تراجع الطلب وتصرف من المخزون حسب الأقرب انتهاءً (FEFO). |
| الخريطة والمطابقة المكانية | PostGIS للبحث ضمن نصف قطر والترتيب حسب المسافة، وخريطة OpenStreetMap في التطبيق. |
| المحادثات | محادثة مباشرة بين المتبرع والمستفيد تُنشأ تلقائياً عند الحجز. |
| الإشعارات اللحظية | WebSocket (Django Channels) لإشعارات ورسائل فورية. |
| قائمة الرغبات | تنبيه عند توفر مورد أو دواء معيّن قريب من المستخدم. |
| لوحة الإدارة | إحصائيات، توثيق الحسابات، مراجعة التبرعات، إيقاف المستخدمين، وسجل عمليات (Audit log). |

## البنية

```
backend/   Django 5 + DRF + PostGIS + Channels   (REST API + WebSocket)
mobile/    Flutter 3 + Riverpod + go_router      (Android / iOS / Web)
```

**الخادم** — كل تطبيق Django مقسّم إلى طبقات: `models` (البيانات) ← `services` (قواعد العمل والمعاملات) ← `serializers` / `views` (واجهة HTTP رفيعة). قواعد العمل كلها في `services.py` لتكون قابلة للاختبار ومستقلة عن HTTP، والعمليات الحساسة (الحجز، الصرف) تستخدم `select_for_update` داخل معاملة لمنع التعارض.

**التطبيق** — هيكل حسب الميزة (feature-first)، وكل ميزة فيها:
- `data/` نماذج + Repository يتعامل مع الـ API (Dio)
- `application/` حالة Riverpod (`AsyncNotifier`, `FutureProvider.family`, ...)
- `presentation/` الشاشات

إدارة الحالة بـ **Riverpod**: حالة الجلسة في `AuthController`، وطلبات الشبكة عبر Providers تتحدّث تلقائياً، والإشعارات والرسائل تصل من WebSocket وتحدّث الحالة مباشرة. مُعترض Dio يضيف رمز JWT ويجدده تلقائياً عند انتهائه.

## التشغيل

### 1) الخادم

المتطلبات: Python 3.12، PostgreSQL مع إضافة PostGIS (على ويندوز: Stack Builder ← Spatial Extensions ← PostGIS).

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate          # Linux/macOS: source .venv/bin/activate
pip install -r requirements-dev.txt
copy .env.example .env          # ثم عدّل كلمة مرور قاعدة البيانات ومسارات GDAL على ويندوز
```

أنشئ قاعدة البيانات (مرة واحدة):

```sql
CREATE ROLE musharaka LOGIN SUPERUSER PASSWORD '...';
CREATE DATABASE musharaka OWNER musharaka;
```

```bash
python manage.py migrate
python manage.py seed_demo          # تصنيفات + حسابات تجريبية
daphne -b 0.0.0.0 -p 8000 config.asgi:application
```

- توثيق الـ API (Swagger): http://localhost:8000/api/docs/
- لوحة Django: http://localhost:8000/django-admin/
- الحسابات التجريبية: `admin@` و `individual@` و `donor@` و `pharmacy@` و `charity@` على النطاق `musharaka.test`، وكلمة المرور في المتغير `DEMO_PASSWORD` (القيمة الافتراضية في `seed_demo.py`).
- انتهاء صلاحية الأدوية يُعالج دورياً: `python manage.py expire_medications` (يُجدول بـ cron / Task Scheduler).

أو بـ Docker: `docker compose up --build`.

### 2) التطبيق

```bash
cd mobile
flutter pub get
flutter run -d chrome                                   # الويب
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000   # محاكي أندرويد
```

## الاختبارات

```bash
cd backend && pytest          # يتطلب PostgreSQL + PostGIS
cd mobile  && flutter test
```

تشمل اختبارات الخادم: التسجيل والتوثيق والصلاحيات، مسار الأدوية كاملاً (التبرع، الفحص، الطلب، الصرف، منع الصرف الزائد، الصلاحية)، حجز الموارد ومنع الحجز المزدوج، المطابقة الجغرافية، المحادثات، الإشعارات عبر WebSocket، ولوحة الإدارة.

تشمل اختبارات التطبيق: تحليل استجابات الأخطاء، تجديد الرمز تلقائياً، متحكم الجلسة، قواعد التوجيه حسب الدور، النماذج، وواجهة تسجيل الدخول.

GitHub Actions يشغّل الفحص والاختبارات للطرفين مع كل push.

---

## English summary

Musharaka is a community platform for sharing surplus resources and medicines. Medicines always pass through a verified pharmacy that inspects them (minimum 30 days shelf life) and dispenses them first-expiry-first-out against approved requests. Location matching uses PostGIS; real-time notifications and chat use Django Channels.

- **Backend:** Django 5, DRF, simplejwt, PostGIS, Channels — layered as models → services (business rules, transactions) → thin views.
- **Mobile:** Flutter with Riverpod state management, go_router with role-based guards, Dio with automatic JWT refresh, flutter_map (OpenStreetMap).
- **Run:** see the commands above; API docs at `/api/docs/`.
