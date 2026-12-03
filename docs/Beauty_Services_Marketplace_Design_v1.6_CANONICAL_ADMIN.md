# Beauty Services Marketplace — Product & System Design Specification

**النسخة:** 1.6 — Supabase-First / Retention & Growth Operations Extension  
**تاريخ الإصدار:** 19 نوفمبر 2026  
**مراجعة اتساق التنفيذ:** 20 نوفمبر 2026. تسلسل التأسيس والاعتمادات في §§18–20.  
**Errata v1.6.1 (20 نوفمبر 2026):** مواءمة تنفيذية مع PRD v1.4.1 — §42، والمراجع التفصيلية في `docs/architecture/`.  
**الحالة:** Implementation Design Draft — Supabase كـBackend كامل في V1 **معتمد من المالك**؛ يحتاج DDL/PoC/RLS tests ومراجعة قانونية/تجارية قبل Production  
**المنصة:** Flutter Android واحد بأربع فئات؛ لا Marketplace أو بروفايلات Web عامة. Operations Admin واجهة داخلية منفصلة؛ iOS/Web منتج مؤجل؛ Beauty Shop مرحلة لاحقة مستقلة خارج V1.  
**اسم المنتج:** اسم عمل مؤقت؛ لم يتم اعتماد اسم تجاري بعد.
**PRD المطابق:** `Beauty_Marketplace_PRD_v1.4_IMPLEMENTATION_READY.md`، وفيه **الـEnums المرجعية الوحيدة ومصفوفة FR→AT الوحيدة في §18**.
**مرجع التحديث:** دراسة الجدوى المصرية 17 نوفمبر 2026 — Conditional Go؛ التقديرات والاشتراكات غير معتمدة كحقائق أو تسعير نهائي.

> **قاعدة المرجعية:** الأقسام الموسومة **[معتمد]** تنقل قرارات صاحب المشروع عبر جلسات التصميم؛ الأقسام الموسومة **[مقترح]** تمثل تفصيلًا تصميميًا يحتاج الموافقة مع اعتماد هذه الوثيقة أو يمكن تركه لفريق التنفيذ ضمن القيود المحددة. **تعديل v1.2:** تثبيت إطلاق Android موحّد يحتوي Booking + Collaborations + الفئات الأربع معًا؛ مراحل التطوير الداخلية ليست مراحل إطلاق. إصلاحات تصميمية لموارد الحجز والبيانات والثقة وروابط Android. ما زالت الوثيقة تنتظر اعتماد النسخة المكتوبة؛ لا يوجد نظام بيع منتجات في MVP.
>
> **سجل التغييرات v1.1 (موروث):** حساب `Professional/Model`؛ Casting متعدد الموديلز؛ Open to Collaborate؛ عروض واتفاقات مستقلة؛ صلاحيات وتوثيق تدريجي بصور حية؛ تنسيق مواعيد وموارد؛ مقابل TFP/مدفوع مع متابعة دفع خارجية؛ حقوق استخدام محتوى تفصيلية؛ تسليم خارجي موثق؛ مراجعات تعاون متبادلة؛ تحديث البيانات والـAPI واختبارات القبول وحدود نطاق الإصدار.

> **سجل التغييرات v1.2:** لا إطلاق عام بدون حسابات `Client`, `MAKEUP_ARTIST`, `BEAUTY_CENTER`, `MODEL` وPortfolio لكل فئة مهنية ومساري Service Bookings وProfessional Collaborations. Android فقط؛ ليس مطلوبًا موقع ويب أو Firebase Backend. أضيفت شروط الواجهة/الحسابات/الموارد/التزامن/المراجعات والإبلاغ والتوثيق ومسارات الاختبار؛ بعض مسائل السلامة لم تُعتمد تشغيليًا بعد ولا يجوز تجاهلها.
>
> **سجل التغييرات v1.3 (تاريخي):** تثبيت التموضع Business OS + Portfolio→Booking + Collaboration؛ دعم مصدر الحجز والعمولات القابلة للاعتراض والاشتراكات والامتيازات والترويج الاختياري؛ توضيح اختبار سوق مصري وتركيز اكتساب القاهرة الكبرى؛ بوابات PDPL/البيومتري والسن التجاري 18–20 والاقتراح القانوني 21+ **غير المعتمد**؛ متطلبات خفض تكلفة OTP/الفيديو وPlay Billing والضرائب؛ معايير Beta/Runway مؤشرة كفرضيات فقط. تصميم V1 بأدواره الأربعة لم يُقلَّص.


> **سجل التغييرات v1.4:** Supabase بالكامل للإصدار الأول؛ إصلاح BookingOrigin/AgreementStatus/Resource Capacity/Composite Scheduling؛ توحيد AT؛ تأجيل Feature-flagged Billing & Commission؛ التحقق القابل للتبديل قانونيًا؛ Admin منفصل وثقة البراند وسلامة الحجز المنزلي.
>
> **تحذير مرجعي:** هذه مسودة تصميم بعد تغيير نطاق الإطلاق. علامات [معتمد] في الفقرات القديمة تؤكد *قرارًا وظيفيًا سابقًا* ولا تعني أن الوثيقة كاملة معتمدة أو أن الجدوى التقنية قد أُثبتت.

---

## 1. الملخص التنفيذي

منصة **Beauty Services Marketplace** هي تطبيق واحد لخدمات التجميل والتعاونات المهنية، يخدم مسار **Client** لاكتشاف خدمات التجميل وحجزها، ومسار **Professional** الذي يضم **Makeup Artist** أو **Beauty Center** لإدارة البراند والخدمات والحجوزات، و**Model** لإنشاء ملف موديل ومشاركة فرص التعاون. الـModel نوع حساب مهني مستقل، وليست خدمة تجميل قابلة للحجز ضمن Marketplace العميلات. لا يشاهد الـBusiness في مساحة الإدارة بيانات المنافسين؛ يظهر له برانده وفروعه فقط. لكل براند بروفايل عام داخل التطبيق، واسم مستخدم ورابط مشاركة يفتح البروفايل عبر Android App Links عند تثبيت التطبيق؛ لا توجد صفحة ويب للمستخدم في الإصدار الأول.

المنتج **Marketplace للخدمات والحجوزات وليس E-commerce**. وتُضاف إليه وحدة **Beauty Collaborations** مهنية منفصلة للـCasting و`Open to Collaborate`؛ الحسابات المهنية فقط ترى ملفات الموديلز في هذه الوحدة، ولا تشاهدها العميلة عند بحث خدمات التجميل. الاستكشاف متاح دون تسجيل، والحجز يتطلب حساب Client. يمكن للعميلة التواصل مع البراند عبر WhatsApp لطرح الأسئلة، ولكن مسار الحجز داخل المنصة؛ ويسمح لمالك البراند بإضافة حجوزات خارجية من WhatsApp أو الهاتف لنفس التقويم. جميع الحجوزات تستهلك الطاقة الاستيعابية نفسها.

النسخة الأولى تدعم فروعًا متعددة للـBeauty Center، مع كتالوج خدمات مركزي وقيم مخصصة لكل فرع (السعر، المدة، الإتاحة، السعة)، جدول أسبوعي واستثناءات، خدمات داخل الفرع أو في موقع العميلة مع مناطق تغطية ورسوم انتقال، حجز فوري أو بموافقة، عربون اختياري بتحويل يدوي وتأكيد صاحب صلاحية، وسياسات إلغاء/إعادة جدولة للبراند. التقييمات موثّقة بحجوزات **داخل المنصة ومكتملة فعلًا** فقط. معرض البراند موحّد ويعرض صورًا في P0 وفيديوهات قصيرة عند تفعيل P1، مع فلترة حسب الخدمة والفرع وربط العمل بخدمة قابلة للحجز.

### 1.1 هدف المنتج
- تمكين البراندات والموديلز من التعاون في تصوير الـTutorials والـTest Sessions وبناء Portfolio جديد مع اتفاق واضح ومخاطر أقل لعدم الحضور، من غير تحويل التطبيق إلى نظام Casting/HR ضخم.
- توفير واجهة واحدة سهلة للعميلة للعثور على خدمات التجميل ومقارنتها وحجزها.
- توفير «واجهة براند + تقويم وإدارة يومية» للمحترفات والمراكز دون بناء نظام تشغيل شركات معقد.
- السماح للبراند بالتسويق لنفسه من خلال رابط بروفايل، والاستفادة في الوقت نفسه من اكتشاف المستخدمين في الـMarketplace.
- جعل الحجوزات الداخلية والخارجية تعمل على تقويم موحّد، مع عدم فتح باب تقييمات وهمية.
- تحقيق قيمة يومية مستقلة للبراند عبر **Manual Bookings/Calendar/CRM** قبل نجاح السوق، وتحوّل أعمال Portfolio المناسبة إلى خدمات قابلة للحجز مباشرة، مع فصل واضح بين مصدر الإيراد ومصدر الزيارة.

### 1.2 أهداف النجاح الأولية [مقترح]
مقاييس شهرية: براندات نشطة لديها خدمة منشورة، العملاء الذين شاهدوا بروفايلًا، معدل التحويل من مشاهدة خدمة إلى طلب حجز، الحجوزات المؤكدة والمكتملة، نسبة عدم الحضور والإلغاء، نسبة النزاعات على العربون، عدد أخطاء ازدواج الحجز (المستهدف صفر)، وقت نشر براند صالح، ونسبة الحجوزات من مصادر Marketplace / رابط براند / خارجي. **مقاييس Collaborations المقترحة:** عدد موديلز نشطات، عدد فرص Casting وطلبات Open to Collaborate، نسبة الطلبات المتحولة إلى اتفاقات مؤكدة، اكتمال السيشن والتسليم، حالات التعارض، شكاوى الإلغاء/عدم الحضور، ومعدل إتمام التوثيق الحي عند الحاجة؛ مع مراقبة الانسحاب من خطوات التسجيل.

### 1.3 غير الأهداف للإصدار الأول [معتمد]
بيع المنتجات، Shopping Cart، الشحن والمخزون، Social Reels Feed مستقل، Chat داخلي، تكامل WhatsApp آلي، دفع إلكتروني مفعّل، صفحات ويب كاملة للبراندات، تطبيق White Label لكل براند، إدارة الرواتب والموارد البشرية، ومحرك حجوزات فردي لكل موظفة مع إدارة وردياتها. وفي Collaborations تحديدًا: لا Chat داخلي، ولا إيداع/ضمان دفع (Escrow)، ولا رفع ملفات التسليم الأصلية الكبيرة، ولا مطابقة ذكية متقدمة، ولا تحقق حكومي إلزامي من هوية الموديل.

---

## 2. سجل قرارات المنتج والتصميم — مرجعية PRD v1.4

| المجال | القرار التشغيلي الموحَّد | الحالة |
|---|---|---|
| النطاق | تطبيق Android واحد: Client + Makeup Artist + Beauty Center + Model، Service Booking + Collaborations كاملة | معتمد |
| الخادم | **Supabase-only V1**: PostgreSQL + Auth + Storage + Edge Functions + SQL RPC + Queues/Cron + Realtime اختياري | **معتمد 18-11-2026** |
| التوسع لاحقًا | واجهات Domain Commands/DTOs وإشعارات مستقرة؛ نقل جزء منها إلى FastAPI/NestJS ممكن مستقبلًا وليس ضمن V1 | قرار هندسي |
| سوق الإطلاق | مصر؛ اكتساب مبدئي مستهدف في القاهرة الكبرى | مصر معتمدة، مناطق التسويق قابلة للتعديل |
| هوية المستخدم | Supabase Auth Phone OTP + Profile ومقدرات Role/Brand membership تخزن في DB وليس `user_metadata` | ملزم |
| Brand وCenter | فرع أو أكثر؛ `resources` مصدر حقيقة السعة؛ مدير مفوّض بالصلاحيات | معتمد |
| booking composite | `booking_items` + `booking_item_allocations` + start/end + SEQUENTIAL/PARALLEL | ملزم |
| source | `booking_origin` = Discovery/Share/Manual/Unknown؛ Returning وصف علاقة منفصل؛ Channel اليدوي مستقل | ملزم |
| Pending bookings | `REQUESTED` بلا Hold افتراضيًا؛ التأكيد ذري لأول جهة تحقق كل الشروط | قرار تصميم Pilot |
| الموديلز | Model Directory لا يظهر Client/Guest؛ فقط Brand Trust فعال | ملزم |
| Casting | أول Casting لبراند جديد/عالي المخاطر يراجع بشريًا قبل الظهور | ملزم للسلامة |
| التعاون | Session واحدة و1..N Agreements، حقوق ومدفوعات وتسليمات وحالات مستقلة لكل موديل | معتمد |
| الأهلية | 18+ نية التسجيل؛ أهلية عقود 18–20 أو 21+ معلقة على استشارة وقرار المالك | Gate قانونية |
| التحقق | Liveness/Face Match في المسار الأساسي عند أول Confirm، Verification Adapter لبديل معتمد قانونيًا | مشروط بمزود معتمد |
| المال | لا تحصيل خدمة/TFP داخل التطبيق؛ P0 Entitlements، وP1 فوترة رقمية وعمولات وترويج خلف Flags | فرضيات تجارية |
| الإدارة | واجهة ويب داخلية محمية ومنفصلة، لا جزءًا من APK العام | P0 وفق PRD §14.1. إجراءات التشغيل بحاجة إلى اعتماد |
| الويب العام | لا ملفات بروفايل أو Marketplace ويب؛ صفحة تحميل/iOS Waitlist ثابتة خيار إضافي غير معتمد | المنتج Android-first |
| الاختبارات | PRD §18 هو **المصدر الوحيد AT-01..AT-63** وFR→AT؛ لا V12/V13 test IDs مغايرة | ملزم |

**قاعدة غلبة:** PRD v1.4 هو المرجع الوظيفي للـStatuses/FR/AT. هذه الوثيقة مرجع تصميم قاعدة البيانات وSupabase Runtime، ولا تنشئ enum مخالفًا. القرارات القانونية/المالية المعلقة تظل Open ولا تُحلّ صامتًا.

---

### تحديث القرارات v1.6 — تنفيذ لا تغيير في نطاق الإطلاق

- **Retention & Re-engagement (V1):** Rebook، محفوظات، Actions Dashboard، قياس Cohorts مع احترام الأذونات.
- **Internal Admin Growth Console (V1):** CMS/Moderation/Manual Promotional Grants/Founder Codes في P0، وGrowth Campaigns الآلية في P1، صلاحيات MFA وAudit.
- **Beauty Shop/Pro Supply (post-V1):** ليسا في APK الأول ولا في DB/Backend التشغيلي حاليًا؛ Roadmap فقط.
- **Promotional Grant:** يختلف عن Trial وPaid Subscription ويستهدف كيانًا ودورًا مؤهلين؛ لا خصم تلقائي.

---

## 3. اختيار الـBackend ومسار التطور

**V1: Supabase بالكامل — بدون خادم FastAPI/NestJS قائم.** استخدام Firebase Cloud Messaging للإشعارات على Android لا يجعله Backend بديلًا؛ العمليات والبيانات والسياسات في Supabase.

**لماذا:** PostgreSQL يدعم العلاقات الصارمة والمعاملات والقيود؛ Supabase Auth/Storage تقلل وقت التشغيل، Edge Functions تنظم أوامر المجال وتكامل المزودين، Queues/Cron تعالجان التذكيرات. لا يُستخدم Realtime كطبقة اتساق للحجوزات.

**حدود الخدمة المستقبلية:** كل أمر Domain Command معرّف باسم ثابت (مثل `booking.confirm`, `collaboration.confirmAgreement`)، ورقم إصدار JSON Request/Response ثابت وتسجيل Domain Events. لا يستدعي Flutter جداول حساسة مباشرة؛ وعند نمو المنتج يمكن نقل Orchestration فقط إلى Backend مخصص، مع الاحتفاظ بوظائف SQL ذرية أو إعادة تطبيقها في خدمة تملك Transaction واحدة، ومنع Dual-write.

**تصميم بديل مرفوض حاليًا:** بناء نفس منطق الحجز في Edge Function + RPC + Flutter بصورة مكررة، أو الاعتماد على Firestore بجانب Postgres كمصدرين للحجوزات. يمكن وجود مزود خارجي لـOTP أو Liveness/FCM، لكنه ليس Source of Truth.

---

## 4. المستخدمون والثقة والعزل

### 4.1 أدوار المنتج
**الطبقة العليا للتجربة (UX):** `Client` و`Professional`؛ وبداخل Professional ثلاثة أنواع مستقلة `MAKEUP_ARTIST`, `BEAUTY_CENTER`, `MODEL`. الهوية الأساسية `User` واحدة، لكن لا يتحول حساب Model إلى Brand تلقائيًا، ولا يستطيع حساب Client اكتشاف بيانات الموديلز المهنية.
- **Guest:** تصفح البراندات والخدمات والمعارض والتقييمات والفلاتر؛ لا يستطيع الحجز أو نشر تقييم.
- **Client:** Guest + الحجز والمتابعة والإلغاء وإعادة الجدولة ضمن السياسات، تفضيلات الحساب والمفضلة، وتقييم الحجوزات المؤهلة.
- **Professional Model:** حساب مستقل بملف Portfolio وصور أساسية وطلبات Open to Collaborate وتقديم على Casting ودعوات واتفاقات وتقييمات تعاون. لا يملك `Brand` أو `Branch` لمجرد كونه Model.
- **Business Owner:** يمتلك براندًا (أو عدة براندات إذا سمح المنتج لاحقًا؛ في MVP افتراضيًا براند واحد لكل مساحة Business)، يتحكم بالهوية والخدمات والفروع والصلاحيات والحجوزات والعملاء.
- **Branch Manager:** عضو ضمن الـBusiness لا نوع مستخدم جديد؛ يرى فقط الفروع والعمليات المسموح له بها.
- **Platform Operations Admin [P0]:** دور داخلي غير ظاهر ضمن خيارات التسجيل؛ معالجة بلاغات السلامة والانتحال والتقييمات والمخالفات والمشاكل التشغيلية، بما فيها بلاغات Collaborations، من دون مراجعة يدوية إلزامية لكل محاولة Live Selfie فاشلة. وجود ضوابط إدارية لا يعني مراجعة كل براند قبل النشر.

### 4.2 الصلاحيات الافتراضية
- Owner: كامل السلطة داخل برانده، مع عدم تخطي ضوابط المنصة.
- Manager: إدارة حجوزات فرع معيّن وتقويمه افتراضيًا؛ منح تعديل الأسعار أو الخدمات أو تأكيد العربون أو تعديل السعة يتم بصلاحيات صريحة من الـOwner.
- Managers لا يغيرون الملكية ولا يدعون مديرين آخرين ولا يطلعون على فروع غير مكلّفين بها. **Collaborations permissions مستقلة**: نشر Casting، إدارة الطلبات، توقيع/تأكيد الاتفاق باسم البراند، متابعة المقابل، الوصول لرقم التواصل. لا يكفي تفويض الحجوزات العادية لإدارة تعاونات أو الاطلاع على ملفات الموديلز إن لم يكن مخوّلًا.
- يُحظر الاكتفاء بإخفاء الأزرار؛ فحص الصلاحية و`brand_id` و`branch_id` يجب أن يحصل لكل عملية قراءة وتغيير على الخادم.

### 4.3 الحدود الأمنية
كل بيانات البراند الحساسة مرتبطة بـ`brand_id`؛ والبيانات التشغيلية الخاصة بالفرع كذلك بـ`branch_id`. يجب أن تكون استعلامات الخادم والقيود والسياسات مؤمّنة ضد الوصول بين البراندات، وأن توجد اختبارات آلية لمحاولات الوصول بتغيير المعرفات. بيانات Marketplace العامة قليلة ومصنفة للنشر، وليست نفس كائنات بيانات الإدارة الخاصة. **بيانات الموديلز المهنية ليست جزءًا من Discovery العام:** يُفحص دور المستخدم وصلاحية البراند على مستوى API وكذلك Deep Link. تعرض الروابط للغير شاشة تسجيل/تحويل للتطبيق لا الملف الكامل. كل اتفاق متعدد الموديلز معزول عن المشاركات الأخرى، ولا يرى موديل مقابل/رقم/مستندات موديل أخرى.

---

## 5. التدفقات وتجربة الاستخدام UX

### 5.1 بدء التطبيق والتصفح
- شاشة ترحيبية مختصرة؛ دخول مباشر لتصفح خدمات التجميل، أو اختيار حساب **Professional** مع أنواع Makeup Artist / Beauty Center / Model. تبقى الموديلز خارج تصفح الضيف ومسار Client.
- تبويب Client مقترح: **استكشف، المفضلة، حجوزاتي، حسابي**. المفضلة المحفوظة والحجوزات تتطلب تسجيلًا.
- الصفحة الرئيسية: بحث باسم براند/خدمة، تصنيفات Makeup Artists/Beauty Centers، براندات وخدمات متاحة. **Hero/Collections مرخّصة للأعمال المهنية تربط Look/Portfolio item بخدمة قابلة للحجز، ولا تتحول إلى Social Feed.**
- الفلاتر في V1: التخصص/الخدمة، المدينة/المنطقة، الخدمة داخل الفرع/منزل العميلة، نطاق السعر، تقييمات موثّقة. **لا فلتر تاريخ توافر عام في Discovery V1**؛ اختيار الموعد داخل مسار الحجز بعد اختيار الخدمة/الفرع. *(Errata v1.6.1 DOC-01: وفق PRD FR-D06 لا يُعد «تقييمات موثّقة» فلترًا في V1؛ يمكن عرض التقييم الموثق على البطاقة عند كفاية العينة فقط — §42.)*
- النتائج: اسم البراند، الصورة الرئيسية، التخصص، المنطقة، أسعار استرشادية تبدأ من الحد الأدنى الفعلي للخدمات المتاحة، متوسط تقييم موثّق عند وجود بيانات، وفتح البروفايل.
- لا نظهر تقييمًا افتراضيًا أو ترتيبًا بمراجعات غير موجودة؛ الفرع المغلق أو الخدمة غير المتاحة لا تظهر كقابلة للحجز.

### 5.2 صفحة البراند العامة
- هوية البراند: اسم فريد، لوجو، غلاف، نبذة، تخصص، مناطق الخدمة، بيانات تواصل عامة.
- تبويبات: **الخدمات، أعمالنا، الفروع، التقييمات**؛ زر «احجز الآن»، وزر WhatsApp.
- لا توصيات منافسين أو إعلانات منافسة داخل صفحة البراند؛ اكتشاف المنافسين محصور في صفحات Marketplace العامة.
- إذا للبراند عدة فروع، العميلة تختار الفرع قبل عرض السعر النهائي والوقت المتاح؛ يمكن عرض نطاق سعري عام قبل الاختيار مع توضيح أنه يتغير حسب الفرع.
- عند فتح عمل Portfolio مرتبط بخدمة، يعرض «احجزي هذه الخدمة» مع التحقق من الفروع المتاحة؛ العمل غير المرتبط بخدمة لا يظهر فيه زر حجز مباشر. **يسجل النظام مصدر النقرة `portfolio_item_id` و`service_id/branch_id` في سياق الحجز بعد موافقة Analytics عند الاقتضاء، لكن البروفايل لا يعرض تفاصيل موافقات حقوق الصورة لأطراف غير مخوّلين.**

### 5.3 الحجز كـClient
1. اختيار خدمة ثم فرع/موقع تشغيل مناسب (أو تحديد موقع العميلة ضمن نطاق التغطية).
2. تحديد المنطقة ورسوم الانتقال عند الخدمة المنزلية؛ العنوان التفصيلي يُجمع في مرحلة الحجز ولا يُعرض للعموم.
3. عرض السعر النهائي والعربون وسياسة الإلغاء وطريقة تأكيد الحجز قبل الالتزام.
4. اختيار وقت متاح محسوب من جدول الفرع والاستثناءات والسعة ومدة الخدمة وحواجز السفر.
5. عند الضغط على متابعة الحجز، يُطلب الدخول إذا كانت زائرة، ثم يعود المستخدم إلى السياق ويُعاد **فحص التوافر والسعر** قبل إنشاء الحجز.
6. إذا كانت الخدمة **تأكيدًا فوريًا** و**بدون عربون**، يُؤكّد الحجز بعد نجاح الحفظ الذري. إذا تتطلب موافقة أو عربونًا، ينتقل إلى الحالة المناسبة حتى اكتمال الشروط.
7. متابعة الحالة من «حجوزاتي»؛ إعادة الجدولة والإلغاء وفق نسخة السياسة المرفقة بالحجز.
8. بعد اكتمال خدمة داخل المنصة مؤهلة للتقييم، يظهر طلب تقييم واحد.

### 5.4 إنشاء البراند Owner Onboarding
1. إنشاء حساب Business والتحقق من رقم هاتف عبر OTP.
2. اختيار Makeup Artist أو Beauty Center.
3. اسم براند فريد و`slug` ولوجو وغلاف/صورة بديلة ووصف وWhatsApp وموقع عمل أساسي.
4. إضافة فرع أو موقع تشغيل أساسي؛ للـBeauty Center يمكن إضافة عدة فروع مستقلة منذ البداية.
5. إضافة خدمة نشطة واحدة على الأقل إلى الكتالوج المركزي، ثم تفعيلها في فرع واحد أو موقع تشغيل واحد على الأقل مع السعر والمدة.
6. تحديد مكان تقديم الخدمة، جدول ساعات العمل، قواعد الموارد المشتقة للفرع والخدمة، نمط الحجز، سياسة الإلغاء، إعدادات العربون، ومناطق الخدمة المنزلية إن استُخدمت.
7. شاشة معاينة + فحص متطلبات النشر؛ التفعيل تلقائي بعد التحقق الأساسي واكتمال البيانات، دون مراجعة عامة إلزامية.
8. التوثيق الأعلى (ملكية الهوية/النشاط) اختياري، ولا تُعرض شارة «موثّق» إلا إذا تم تحقق حقيقي مناسب.

**حالات البراند [مقترح]:** `DRAFT`, `PUBLISHED`, `PAUSED`, `RESTRICTED`. يظل منشورًا إذا لا توجد مواعيد متاحة، لكن يظهر أن الحجز غير متاح؛ يمكن إيقاف استقبال حجوزات جديدة دون فقد السجل.

### 5.5 واجهات Business الأساسية
- **Collaborations:** Casting Calls وطلبات الموديلز وملفات Professional Models، الاتفاقات وقائمة المشاركات في Session، المواعيد والحقوق والتسليم والتقييمات؛ لا يظهر لمدير فرع دون الصلاحية المناسبة.
- **Overview:** حجوزات اليوم، موافقات مطلوبة، عربون بحاجة تأكيد، مواعيد قادمة؛ فلتر كل الفروع أو فرع محدد. **Quick Action أساسي: «إضافة حجز خارجي»**، وعداد منفصل لحجوزات `Marketplace` و`Brand Link` و`Manual`، دون عرض GMV على أنه إيراد تطبيق مكتسب.
- **Bookings & Calendar:** قائمة وتقويم، تفاصيل الحجز، قبول/رفض/إعادة جدولة/إلغاء، إضافة حجز خارجي، فتح WhatsApp للتذكير.
- **Services:** كتالوج خدمات مركزي وتهيئة لكل فرع، أسعار ومدد وسعات ومكان الخدمة.
- **Branches:** عناوين وتغطية وساعات العمل واستثناءات وسعة ودعوة مدير/تعيينه.
- **Portfolio:** رفع صور وألبومات في P0؛ فيديو قصير P1 وتصفية حسب خدمة وفرع ونشر/إخفاء؛ إمكانية ربط العمل بخدمة/فرع، وحالة ترخيص النشر، وحدود رفع/ضغط/صور مصغرة تمنع التكلفة المفتوحة.
- **Customers:** قائمة عملاء خاصة بالبراند وملف عميلة وتاريخ حجوزاتها فيه؛ إتاحة مدير الفرع للحجوزات المصرح بها فقط.
- **Reviews:** عرض تقييمات موثقة والرد عليها والإبلاغ عن المخالفات.
- **Permissions:** الدعوات والصلاحيات وسجل النشاط.
- **Brand Settings:** الهوية والرابط وWhatsApp وسياسات الحجز والعربون والتوثيق.

### 5.6 تجربة Model ضمن Professional [معتمد + واجهات مقترحة]
- **Onboarding لا يتطلب Live Selfie فورًا:** الاسم ورقم هاتف موثق وصورة أساسية واحدة وتاريخ ميلاد وإقرار 18+ وقبول الشروط وفق PRD §4.3؛ الإيميل ومعلومات Portfolio التفصيلية اختيارية، مع طلب بيانات ناقصة عند الحاجة فقط.
- **Model navigation المقترح:** فرص Casting، طلباتي/دعواتي، My Collaborations، Portfolio/Profile. زر Open to Collaborate واضح، ونموذجه مختصر.
- **التقديم:** ضغطة تقديم + رسالة/ملاحظة قصيرة اختيارية؛ لا يلزم ملء عقد طويل. الاتفاق النهائي يظهر فقط عند الاختيار.
- **Verification on demand:** عند انتقال الاتفاق إلى التأكيد النهائي يُطلب Live Selfie إن لم يُنجز سابقًا، دون تعطيل التصفح أو إرسال الطلبات. إعادة المحاولة متاحة بفواصل تقنية لمكافحة الإساءة.
- **Profile share link:** Deep Link إلى التطبيق، مع فحص أن المشاهد Professional مصرح له؛ لا صفحة ويب عامة كاملة في MVP.
- **عدم تعقيد الواجهة:** أربع وجهات استخدام مباشرة؛ تفاصيل المقابل والحقوق والتسليم تظهر تدريجيًا في وقتها، وليس كلها عند التسجيل.

---

## 6. الفروع والخدمات والموارد — مصدر الحقيقة الوحيد

### 6.1 الملكية

`Brand 1..N Branches`؛ يمكن للـMakeup Artist المستقلة امتلاك فرع منطقي/موقع تشغيل واحد. الـBeauty Center متعددة الفروع في V1؛ يدير الـOwner أدوارًا فرعية وBranch-scoped Permissions مع فحص تفويض على الخادم وداخل RLS.

### 6.2 خدمة البراند في الفرع

`Service` كتالوج على مستوى البراند؛ `BranchService` تعيين في فرع بسعر ومدة وشروط ومكان التنفيذ. يجوز عرض حد تسعير/إتاحة تقريبي على البطاقة لكن **سعة الحجز لا تخزن كعداد منافس للموارد**؛ `branch.capacity` القديم إن احتجناه في واجهة الإدارة هو **مخرج مشتق** من تجميع `resources` أو Config معلن يُحوّل إلى مورد تجميعي، وليس جهة قرارات ثانية.

### 6.3 الخدمة المنزلية

`CoverageZone` + رسم سفر وتقدير `travel_buffer`/prep مستقل، يخضع لفحص مناطق التسليم. لا يظهر عنوان منزل العميلة إلا لمن يحتاجه بعد إجراء حجز مخوّل. سلامة مقدمة الخدمة المنزلية لها سياسة مستقلة وزر بلاغ.

### 6.4 موارد وتشغيل بسيط في V1

`resources` تمثل شخصًا أو غرفة أو كرسيًا أو موردًا تجميعيًا (`resource_type`, `capacity_units`, `branch_id?`). يمثل الشخص مزود طاقة حجز حتى دون بناء **Employee Shift/Payroll Engine**؛ وقت توافره يسجل استثناءات وTime Blocks بسيطة. `branch_services` تحدد قواعد تخصيص الموارد لا مخزون سعة موازٍ.

### 6.5 بنود الحجز المركب

كل `booking_item` يحمل `service_snapshot`, `quantity`, `start_at`, `end_at`, `schedule_group_id`, `execution_mode` = `SEQUENTIAL/PARALLEL`, و`booking_item_allocations` تحتوي Resource/Units/Interval. بنود المجموعة المتوازية يمكن أن تتداخل فقط إذا الموارد تسمح؛ بنود السلسلة تراعي ترتيبًا صريحًا. مدة الحجز = `max(end_at) - min(start_at)` لا مجموع مدد الخدمات. لو التوازي غير متاح لا يُحوّل النظام خفيةً للتتابع؛ يجب قبول المستخدم لخطة بديلة.

---

## 7. Booking Engine — عقد تنفيذي قابل للاختبار

### 7.1 قياس التوافر

**Inputs:** branch hours وExceptions وTime Blocks، `branch_services`، خدمات/كمية/تقسيم تتابع وتوازي، Resource allocations، Buffer/Travel، حجوزات Confirmed، Collab Sessions Confirmed/Holds النشطة. Discovery لا ينفذ فلتر تاريخ عام دقيق؛ `booking.preview` يرد بمقترحات بعد اختيار الخدمة/الفرع، و`booking.confirm` يعيد الفحص ذريًا.

### 7.2 التداخل والتخصيص

تستخدم الفترات `[start_at,end_at)` UTC. تعيين كل مورد بترتيب ثابت وتخزين `capacity_units`؛ لمورد سعة 1 يستخدم Exclusion Constraint على `tstzrange` للسجلات `ACTIVE` المحتسبة فقط. تحت قفل المورد تُنهى Holds المنتهية قبل فحص القيد؛ `CONSUMED` لا يشغل السعة، وتحل Reservation مؤكدة نشطة محل Hold ذرّيًا. للسعة >1 يغلق الـRPC صف `resources` بالترتيب `resource_id` قبل حساب **ذروة الاستهلاك عبر نقاط بداية/نهاية الفترات** بدلاً من جمع كل الحجوزات التي تتقاطع إجمالًا، ثم ينشئ allocations كلها في نفس transaction.

**ميزة مقصودة:** الـShared Studio يحجز مرة واحدة للـSession حتى إن اشتركت ثلاث موديلز؛ وقت كل Model Busy Slot داخل اتفاقها منفصل. لا يؤدي فتح Application/Offer إلى حجز أي سعة.

### 7.3 Atomic Confirmation وIdempotency

- يستخدم `confirm_booking_tx` Postgres Transaction واحدة تحتوي `idempotency_key`, actor authorization, snapshot validation, ordered resource locks, overlap/capacity checks, insert reservations, event outbox، ثم commit.
- `confirm_agreement_tx` ينفذ نفس Resource Reservation Core ويضيف شروط agreement version & eligibility & professional trust.
- `reschedule_booking_tx` يقفل الموارد القديمة والجديدة بترتيب ثابت، ويفحص السعة مع استبعاد تخصيصات الحجز الجاري استبدالها فقط، ثم يستبدلها داخل معاملة واحدة. عند الفشل يظل الموعد الأصلي قائمًا، حتى لو تداخل معه الوقت المقترح جزئيًا.
- لا يسمح للخادم بتأكيدين بعد تعطل Edge أو Retry Network؛ مفتاح unique `(actor_id, command, idempotency_key)` مع بصمة لمحتوى الطلب والهدف. بعد التحقق من الصلاحية الحالية ترجع إعادة الطلب المطابق نتيجته المحفوظة قبل فحص `expected_version`. يُرفض استخدام المفتاح نفسه لمحتوى مختلف، وتُحفظ النتيجة والأثر في معاملة واحدة.
- فشل القفل/Deadlock يكرر عددًا محدودًا بمحاولة مؤجلة ويعيد `SLOT_UNAVAILABLE` أو `CONFLICT_RETRY` واضحًا، ولا يترك Hold عالقًا.

### 7.4 حالات الحجز والعربون — Canonical from PRD §7.2

| الحقل | القيم |
|---|---|
| `booking_status` | `REQUESTED`, `AWAITING_DEPOSIT`, `CONFIRMED`, `COMPLETED`, `REJECTED`, `EXPIRED`, `CANCELLED_BY_CLIENT`, `CANCELLED_BY_BUSINESS`, `NO_SHOW` |
| `deposit_status` | `NOT_REQUIRED`, `REQUIRED`, `INSTRUCTIONS_SHOWN`, `MARKED_SENT`, `VERIFIED_MANUALLY`, `FAILED_OR_DISPUTED`, `REFUND_PENDING`, `REFUNDED` |
| `hold_status` (عرض `reservation_status` لسجل `TEMP_HOLD`) | `ACTIVE`, `RELEASED`, `EXPIRED`, `CONSUMED` |
| `booking_origin` | `MARKETPLACE_DISCOVERY`, `BRAND_SHARE_LINK`, `MANUAL_EXTERNAL`, `UNKNOWN` |
| `external_channel` | `WHATSAPP`, `PHONE`, `WALK_IN`, `OTHER` أو null |
| `customer_relationship` | `NEW`, `RETURNING`, `UNKNOWN` |

**سياسة التأكيد.** يطبق `booking.request` قاعدة PRD §7.1 على كل البنود داخل الفرع. إذا لزم اعتماد يدوي يتحول الطلب إلى `REQUESTED`، ثم ينقل `booking.confirm` الطلب المقبول إلى `AWAITING_DEPOSIT` مع Hold صالح لكامل التخصيصات أو يؤكده عند غياب العربون. في المسار الفوري يطبق `booking.request` الفحص نفسه في معاملة الإنشاء. عندما يُطلب عربون، يعيد الخادم فحص الاستلام المخوّل وصلاحية الـHold والسعة قبل `CONFIRMED`. يُحسم استحقاق التقييم وفق §7.9.

### 7.5 سياسة الطلبات المعلّقة والمهلات

يُسمح بعدة `REQUESTED` لنفس الموعد؛ **أول تأكيد ذري يفوز**، والخاسر يحصل على بدائل. Hold يتم فقط لحالات تتطلبه الأعمال وبمهلة قصيرة قابلة للضبط مع مؤشر وعد تناقص، و`pg_cron` ينظف المنتهي دون الاعتماد عليه لصحة التأكيد. إقرار استلام العربون بعد انتهاء Hold يسجل كحدث مالي ولا يؤكد الحجز؛ يلزم إعادة حجز جديدة أو استرداد أو نزاع وفق السياسة. لا تسحب السعة من طلب معلق لم يحصل على Hold. تمنع سياسات Rate Limits حجز المواعيد بغرض التعطيل، وتُجرّب مدة Hold في Pilot خصوصًا للعربون المدفوع خارج التطبيق.

### 7.6 أسعار وسياسات بنود محفوظة

Snapshots مستقلة لكل بند تشمل خدمة/فرع/وقت/مدة/سعر/عربون/منطقة/سياسة/عملة، و`booking_total_snapshot` محسوب وموثق؛ تغير الكتالوج لا يعيد تسعير الحجز تاريخيًا.

### 7.7 مصدر الحجز والقناة اليدوية

`booking_origin` **حقل Canonical** يقبل فقط `MARKETPLACE_DISCOVERY`, `BRAND_SHARE_LINK`, `MANUAL_EXTERNAL`, `UNKNOWN`؛ **لا يقبل** القيم القديمة `PLATFORM` أو `BRAND_DEEP_LINK` أو `RETURNING_CLIENT` (Returning علاقة مستقلة). الحجز اليدوي فقط له `external_channel = WHATSAPP/PHONE/WALK_IN/OTHER`. `customer_relationship=NEW/RETURNING/UNKNOWN` مشتقة كحالة مستقلة. `booking_source_attributions` تتبع أول/آخر إحالة وحملة وثقة قرارها وسياسة نسختها، لا تعتمد على Android بوصف المصدر. لا Fee Ledger عند تعطيل Flag.

### 7.8 إعادة الجدولة والإلغاء

تجري داخل Command واحد مع snapshots وpermission checks؛ لا Delete مباشر لحجز أو تعديل يدوي لفترة محجوزة؛ الإلغاء يُحرر الموارد بما يتوافق مع شروط الحجز وتُرسل إشعارات عبر Outbox.

### 7.9 إثبات الخدمة وأهلية Service Review

مؤهلة فقط حجوزات Client المُنشأة من التطبيق و`booking_origin IN (MARKETPLACE_DISCOVERY, BRAND_SHARE_LINK)` والمرتبطة بحساب مؤكد؛ الحجز `MANUAL_EXTERNAL` **غير مؤهل دائمًا** حتى لو أدخله مالك البراند وأكمله. `COMPLETED` من جهة البراند وحدها لا تكفي، بل تأكيد العميلة أو مرور نافذة اعتراض بدون نزاع وفحوص مكافحة التلاعب. تفاصيل الـReview مشتركة مع PRD §12.

---

## 8. معرض الأعمال والتقييمات
**تمييز المصدر:** وسائط Portfolio الموديل خاصة بصاحبتها والمهني المصرح له؛ لا يكشفها النشر العام للبراند. نشر عمل في Portfolio البراند يتطلب عنصرًا منفصلًا وترخيصًا صالحًا بعد فحص حقوق كل شخص ظاهر والمصور/صاحب الحقوق ونطاق الترخيص. لا تُنقل تقييمات التعاونات المهنية إلى جدول متوسط تقييم خدمات Client.

### 8.1 Portfolio
`PortfolioItem` براند مركزي يحمل `media_type` صورة/فيديو، العنوان، الوصف، ترتيب العرض، الغلاف، حالة النشر، `linked_service_id` اختياري، `branch_ids` صفر أو أكثر. عند عرض عمل يرتبط بفرع، يظهر فلتر الفرع. عند عرض الخدمة المرتبطة، تحقق من وجودها في الفرع المعني قبل إتاحة زر الحجز.

**[P1 خلف Feature Flag]** تمكين الفيديوهات القصيرة بحدود زمن/حجم معتدلة، وتوليد Thumbnail ومعالجة ضغط/تحويل في الخلفية، وفحص الصيغ والمحتوى المخالف. لا يتم بناء Feed تمرير فيديو مستقل في MVP.

**حقوق المحتوى:** إقرار الناشر بحق النشر وبالحصول على موافقة الأشخاص، وسهولة الإبلاغ/الإزالة؛ عدم افتراض أن كل الصور حقيقية لمجرد وجودها في البروفايل.

### 8.2 Verified Reviews
يُسمح بتقييم واحد لكل حجز مؤهل ومكتمل من Client صاحب الحجز، مع تقييم نجوم ونص اختياري، وربط واضح بخدمة/براند وربما فرع. يظهر المتوسط عند وجود حد أدنى من البيانات، ولا يُسمح لصاحب البراند بحذف التقييمات المخالفة له شخصيًا؛ بإمكانه الرد والإبلاغ، ولإدارة المنصة قرار الإخفاء وفق سياسة معلنة. لا توجد تقييمات مشتراة أو محسوبة من حجوزات خارجية.

---

## 9. إدارة العملاء Customer Management

### 9.1 مفهوم سجل العميلة
`User` حساب الهوية على المنصة، بينما `BrandCustomer` سجل علاقة العميلة ببراند معيّن. يمكن أن يرتبط السجل بـ`user_id` موثّق اختياريًا أو يبقى جهة اتصال خارجية. تاريخ الحجوزات والبيانات التي أدخلها البراند ضمن نطاق ذلك البراند، لا تُعرض لأي براند آخر.

### 9.2 حقول أساسية
اسم، وسائل الاتصال المسموح بها، مصدر العلاقة، تاريخ آخر حجز، قائمة الحجوزات داخل البراند، وملاحظات غير حساسة خاضعة للصلاحيات وسياسة الخصوصية. لا تُخزن تفاصيل طبية/حساسة أو صور عميلة شخصية في الملاحظات بلا غرض مشروع وموافقة لازمة.

### 9.3 سياسات إظهار معلومات العميلة
Owner يرى سجل البراند. مدير الفرع يرى بيانات تتعلق بالحجوزات التي تخص فروع تكليفه فقط، لا جميع زيارات العميلة عبر فروع أخرى إلا إذا منحته السياسة ذلك وفق الحاجة المشروعة. أرقام التواصل والعناوين لا تظهر في القوائم العامة ولا في بحث Marketplace.

---

## 10. الإشعارات والتواصل
- تعاونات مهنية: نشر فرصة/تقديم/دعوة/عرض/تعديل اتفاق/توثيق عند الحاجة/تذكير جلسة/تسليم مستحق/تقييم متبادل؛ داخل التطبيق وPush عندما تسمح إعدادات الجهاز. لا نعِد بوصول كل Push.
- رقم WhatsApp المهني أو الشخصي الخاص بطرف التعاون لا يظهر بمجرد تقديم الطلب؛ بعد اعتماد الاتفاق يطلب كل طرف موافقة صريحة مستقلة على مشاركة رقمه. فتح واتساب ليس إثباتًا لإرسال رسالة.

- إشعار داخل التطبيق + Push (عند إذن الجهاز) للحجوزات الجديدة والموافقات والعربون والتغييرات واقتراب الموعد واكتمال الخدمة وطلب التقييم.
- `Notification` مرتبط بالمستلم والحدث، مع قناة ووقت وتكرار؛ لا يُفترض أن تسليم Push مضمون؛ مركز الإشعارات يحتفظ بسجل مناسب.
- زر WhatsApp يفتح الرابط الرسمي `wa.me` برقم البراند المعتمد ورسالة جاهزة، ولا ينفّذ إرسالًا تلقائيًا، ولا يصح عرض «تم الإرسال» عند مجرد فتح التطبيق.
- من لوحة Owner/Manager، زر «تذكير WhatsApp» يجهّز رسالة لحجز معيّن؛ يستخدم رقم التواصل المتاح وفق الصلاحيات، ومع احترام خيار العميلة للتواصل.
- الحجوزات الخارجية غير المرتبطة بحساب Client لا تتلقى Push، ويمكن لصاحب الصلاحية استخدام تذكير WhatsApp يدوي فقط.

---

## 11. Supabase Runtime Architecture — V1 Adopted

### 11.1 مسار الطلبات

```text
Flutter Android — 4 role-aware experiences
  ├── Supabase Auth (Phone OTP + optional trusted factors)
  ├── RLS-scoped read APIs / safe read-only views / Storage signed access
  └── Supabase Edge Functions (Deno TypeScript) — Domain Command Gateway
       ├── validates JWT / actor / input / idempotency / rate-limits
       ├── calls Postgres RPC for atomic booking/agreement/state transitions
       ├── external adapters: OTP hook, verification provider, FCM push, analytics
       └── writes Domain Event / Outbox in same DB transaction (via RPC)
                ↓
       Supabase PostgreSQL — Domain Truth + RLS + Constraints
       ├── public exposed read tables/views with RLS and grants
       ├── private command tables/functions with restricted privileges
       ├── Supabase Storage — private/consented portfolios, signed URLs
       └── Supabase Queues + Cron — retry, expiry, reminders, moderation jobs

Internal Operations Console (separate protected UI, MFA)
  └── Supabase Auth + trusted Edge Admin Commands + restrictive roles/audit
```

### 11.2 مسؤولية كل خدمة

| Supabase component | V1 usage | ما لا تستخدم له |
|---|---|---|
| Auth | Phone OTP وsessions/recovery وJWT | إثبات عمر تجاري أو ملكية براند بمجرد OTP |
| Postgres | علاقات وسجلات وحجز موارد وحقوق ونزاعات ومعاملات | حساب سعة من التطبيق أو عدة مصادر حقيقة |
| RLS/Data API | قراءات وعمليات CRUD بسيطة مفوضة فقط | تنفيذ تأكيد Booking عبر update client-side متعدد الخطوات |
| Edge Functions | Domain command entry, provider adapters, validation, throttling | transaction موزعة عبر network round-trips بدون RPC |
| RPC/SQL | Confirm/Reschedule/Agreement/Eligibility وبيانات تدقيق atomic | `SECURITY DEFINER` مفتوح لمستخدمين بلا ضوابط |
| Storage | Portfolio، ملفات بموافقة وSigned URLs قصيرة | سيلفي خام Public أو روابط تسليم صور أصلية داخل V1 |
| Queues/Cron | Event delivery، retries، hold expiry، reminders، scheduled review gates | ضمان exactly-once خارجي بلا idempotency |
| Realtime | تحديث واجهة حالات خفيفة ومؤشرات بدون كشف PII | قفل مواعيد أو إثبات دفع أو ضمان ترتيب أحداث |
| Supabase Logs/Advisors | صحة النظام/انتهاكات الأمان وتكاليف | بديل Incident Response/Test Restore |

### 11.3 سهولة التوسع دون تغيير المصدر

- Domain API versioned (`/functions/v1/booking-command`, `/collab-command`) بعقود JSON وError Codes موحدة، لا كشف مباشر للـDB schema في Flutter.
- افصل Business Rules في SQL Atomic Commands/Domain Services، وعمليات التكامل في TypeScript modules/Adapters قابلة للنقل إلى Backend مستقل لاحقًا.
- Outbox + Event IDs تتيح Workers/مشتركين إضافيين مستقبلًا؛ لا Dual-Writes ولا Eventual Consistency لتأكيد الحجز.
- استضافة Supabase مدارة بالكامل عند الإطلاق؛ إذا كثرت طلبات CPU-heavy/Media، يمكن إضافة خدمة معالجة منفصلة لاحقًا أو مزود تحويل وسائط **دون** نقل تسجيل المستخدمين وBookings أولًا.
- CI/CD: `supabase/migrations` + Edge Functions + TypeScript types + SQL tests؛ بيئات dev/staging/prod منفصلة ومفاتيح مستقلّة وRollback/restore مجرب.

### 11.4 ضوابط خصوصية Supabase

- كل exposed table في Data API له RLS + explicit GRANT؛ `TO authenticated` وحدها ليس Authorize. لا تعتمد على `raw_user_meta_data` القابلة للتعديل، استخدم DB memberships/permissions أو claims آمنة محدثة.
- Default: `SECURITY INVOKER` للوظائف و`security_invoker=true` للـViews. استثناء `SECURITY DEFINER` فقط لوحدة صغيرة مدققة في **schema غير مكشوف**، مع `REVOKE EXECUTE FROM PUBLIC`, `search_path` مقيد، فحص Actor وصلاحيات/حالة داخل المعاملة، واستدعاء من Edge موثوق؛ لا public privileged RPC callable مباشرةً بلا حماية.
- مفتاح Supabase publishable فقط في Flutter، والـSecret/Service credentials داخل Edge Secrets عند الضرورة القصوى؛ كل User reads تحت JWT/RLS، لا تشغيل `service_role` تلقائيًا لكل request.
- Supabase Storage policies bucket-scope/read rights، Signed URL مؤقتة للملفات المقيدة، منع تزوير media ownership، عدم كشف السيلفي للعميل أو البراند.
- حماية session revocation للأوامر الحساسة وفق مستوى الخطر، MFA للـAdmin، يحفظ `push_devices` معرّف توجيه FCM مشفرًا وقابلًا للاسترجاع للإرسال مع بصمة لمنع التكرار. يُحدّث عند تدويره ويُفصل عن الحساب عند الخروج أو إبطال الجهاز. يراجع عامل الإرسال notification preferences وoutbox idempotency.

### 11.5 تكاليف وحدود تشغيل

لا يُعد «Supabase-only» وعدًا بأن التكلفة اشتراك واحد فقط. تظهر تكاليف Pro/Compute/Storage/Egress/Edge/Realtime/OTP SMS/FCM delivery provider/verification/Backup/PITR ومراجعة الصور. ميزانية شهرية وحدود Alert لكل خدمة ودراسة الأداء على شبكات مصر. لا نعتمد على Edge Function لتنفيذ فيديو ثقيل أو عمليات طويلة تتجاوز حدود وقتها؛ تقوم بجدولة Event Processing خارج زمن الطلب أو تقتصر على thumbnails/صور مضغوطة.

---

## 12. Logical Data Model — Supabase PostgreSQL (قبل كتابة DDL)

**Source of Truth:** الجداول التالية **تصميم منطقي** لا SQL Migration جاهزة. أسماء المفاتيح الأجنبية وIndex/Constraint يضبطها ERD/DDL لاحقًا، مع Mapping صريح لمتطلبات PRD v1.4.

| Schema/Domain | Entities | Cardinality / Constraints |
|---|---|---|
| `auth` / Identity | Supabase `auth.users`, `public.profiles`, `user_consents`, `user_roles` | هوية 1:1 مع Profile؛ لا RBAC من user_metadata |
| Business | `brands`, `brand_memberships`, `branches`, `branch_permissions`, `brand_trust_checks` | Branch تنتمي لBrand وMember permissions scoped |
| Catalog | `services`, `branch_services`, `coverage_zones`, `branch_working_hours`, `policies` | سعر/مدة لكل فرع، Snapshot على الحجز |
| Capacity | `resources`, `resource_capacity_rules`, `resource_reservations`, `time_blocks` | **Reservation + TEMP_HOLD source الوحيد**؛ حقول نوع/حالة/TTL على `resource_reservations`، لا `booking_holds` |
| Bookings | `service_bookings`, `booking_items`, `booking_item_allocations`, `booking_events`, `booking_deposits` | واحد إلى بنود متعددة/Allocations؛ صنف execution mode per group |
| Attribution | `booking_source_attributions`, `customer_relationship_snapshots`, `attribution_policy_versions` | origin/channel/relationship/commission مستقلة؛ `RETURNING` (customer_relationship فقط) ليس origin |
| CRM | `brand_customers`, `brand_customer_notes`, `customer_consents` | عزل Tenant؛ External Customer ليس Auth User |
| Model | `model_profiles`, `model_portfolio_items`, `model_open_calls`, `verification_checks` | نموذج صلاحية/صور منفصل عن Business Provider |
| Casting | `castings`, `casting_applications`, `collaboration_sessions` | Casting 1..N Applications؛ Session تشارك موارد مرة |
| Agreement | `collaboration_agreements`, `agreement_versions`, `agreement_signatures`, `agreement_rights`, `agreement_disputes` | Session 1..N Agreements؛ Version immutable وموافقتان على نفس النسخة |
| Fulfillment | `collaboration_deliverables`, `agreement_fulfillments`, `fulfillment_events`, `agreement_payment_events`, `agreement_payment_summaries`, `collaboration_reviews` | حالات وأحداث مستقلة لكل Agreement وموديل |
| Media | `media_assets`, `portfolio_items`, `portfolio_service_links`, `rights_evidence` | صور خاصة ومخولة؛ صلاحيات كل شخص/مصوّر |
| Safety/Operations | `moderation_cases`, `content_reports`, `audit_events` | Admin لا يغير السجلات التاريخية بصمت؛ First Casting moderation |
| Monetization | `pricing_plans`, `plan_entitlements`, `subscription_states`, `feature_flags` | أساس P0؛ `fee_ledger`, `invoices`, `refund_adjustments` P1 فقط |
| Messaging | `notifications`, `push_devices`, `outbox_events`, `webhook_inbox` | dedupe/event_id, retry/queue |

### 12.1 نموذج `booking_items` / allocations الحاسم

- `service_bookings(id UUID, brand_id, branch_id, client_user_id?, brand_customer_id?, booking_status, booking_origin, customer_relationship, external_channel?, scheduled_start_at, scheduled_end_at, currency, total_snapshot, idempotency_key, policy_version, created_at)`. *(Errata v1.6.1 DOC-05/06/22: `booking_origin` و`customer_relationship` هنا هما العمودان المرجعيان؛ حالة العربون في `booking_deposits`؛ القائمة الكاملة للأعمدة في `docs/architecture/data-dictionary.md` — §42.)*
- `booking_items(id, booking_id, branch_service_id, quantity, start_at, end_at, execution_mode, schedule_group_id, predecessor_item_id?, unit_price_snapshot, duration_snapshot, ...)`.
- `booking_item_allocations(id, booking_item_id, resource_id, units, reserved_start_at, reserved_end_at)`.
- `resource_reservations(id, resource_id, units, start_at, end_at, source_type, source_id, reservation_kind, reservation_status, hold_expires_at?)`.
- عند فشل أي Allocation ضمن Confirm تُلغى المعاملة كاملة، ولا توجد خدمات مؤكدة جزئيًا دون قرار Business متفق عليه.

**Canonical capacity/hold contract (v1.6):** `resource_reservations` alone records `reservation_kind={TEMP_HOLD,CONFIRMED_BOOKING,CONFIRMED_SESSION}`, `reservation_status={ACTIVE,RELEASED,EXPIRED,CONSUMED}`, and `hold_expires_at` required for TEMP_HOLD and null for confirmed reservations. `booking_holds` is NOT a table in V1. Expired TTL never counts toward availability; under resource lock, expire stale holds before exclusion checks. Confirm atomically consumes the hold and writes an active confirmed reservation; consumed holds do not count. Daily availability and admin capacity use the same SQL decision, not separate branch counters.

**Canonical naming note:** `user_saves` is the only persistence for saved Looks/Brands; `favorites` is an Android UI label only. Agreement signatures/rights/payment use exact names from PRD v1.4 §16.2. `content_reports` is the source for user submissions and `moderation_cases` for review decisions; generic `reports` table is deprecated.

### 12.2 حالات Agreement / Session / Fulfillment / Payment / Dispute مستقلة

- `collaboration_agreements(id, session_id, model_user_id, agreement_status, active_version_id, ...)`: لا يحمل `SESSION_COMPLETED/FULFILLED` في status.
- `collaboration_sessions(id, casting_id, branch_id?, session_status, ...)`: Session execution واحد للحدث.
- `agreement_fulfillments(agreement_id, fulfillment_status, due_at, ...)`: OPEN → DELIVERY_PENDING → FULFILLED/CLOSED_BY_RESOLUTION بحسب الأدلة.
- `agreement_disputes(agreement_id, dispute_status, resolution_code, resolved_at, ...)`: `NONE/OPEN/UNDER_REVIEW/RESOLVED/REJECTED` (الـNONE في read projection إذا لم يوجد سجل)، مع Reviewer/Audit وإتاحة المراجعة.
- `castings`: `DRAFT/PUBLISHED/CLOSED/CANCELLED` فقط؛ واجهة `FILLED` **مشتقة** من `confirmed_slots >= model_slots`، مع قفل صف Casting وفحص عدد المشاركات عند التأكيد، حتى عندما تختلف موارد الموديلز، وليست Enum مخزنة. اتفاق مؤكد دخل نزاعًا يبقى شاغلًا حتى إلغاء أو قرار مخوّل يحرره.
- `agreement_payment_summaries(agreement_id, payment_status, ...)`: حالة مستقلة مشتقة من `agreement_payment_events`؛ لا Confirmation مصرفي.
- `agreement_signatures(agreement_version_id, actor_user_id, signed_at, ...)` و`agreement_rights` مع Policy snapshot، لا تبديل النسخة دون موافقتين.

### 12.3 SQL Constraints وتصميم تزامن

- Composite FKs/Unique Checks تمنع خلط `brand_id` مع `branch_id` من براند مختلف؛ JSON UI لا يحل محل FK.
- `CHECK (end_at > start_at)` و`units > 0` وحفظ UTC؛ `GiST EXCLUDE` ممكن لسعة واحد على interval overlap بشرط حالات Reservation الصحيحة وإعداد Extension مناسب، **ويُثبت بالـPoC**.
- Capacity >1: لا يكفي `SUM(units)` على كل السجلات المتقاطعة ككل؛ يُحسب Peak Concurrent Consumption عبر كل Segment مع Resource Row Lock.
- كل Transition له `expected_version` و`idempotency_key` خاص بالـCommand، مع `audit_events` و`outbox_events` محفوظين داخل نفس Transaction.
- ERD النهائي يجب أن يوضّح FK/Index/On Delete/Retention لكل جدول قبل إنتاج Migrations.

### 12.4 سياسات العزل

- Public Published Brand/Portfolio فقط بعرض حقوق مناسب؛ لا Model Discovery عام. Private Model Profile/Agreements/CRM/Verification داخل RLS لكل صاحب/براند موثوق وحسب سبب الوصول.
- `agreement_payment_events` طرفا الاتفاق فقط مع استثناء Moderation مفوض؛ لا يرى موديل مقابلات الموديلز الآخرين.
- `storage.objects` policies تمنع الوصول العابر للبراندات/الموديلز؛ signed URLs قصيرة ولا تحمل بيانات هوية نصية حساسة في المسارات.

---

## 13. Domain Command API Contracts — Supabase Edge/RPC
**One canonical Command Registry — V1/P1.** الـEdge Function هي Entry Gate مع تحقق JWT/active actor scope/inputs/idempotency/rate-limits، والـRPC تنفذ التغيير الذري والأحداث. أمر `request` لا يعني Confirm؛ أمرا `review.submitService` و`review.submitCollaboration` يفحصان eligibility عبر SQL؛ Owner Admin ليس Business Owner. كل الأوامر ذات الحساسية تستخدم `expected_version` و`audit_event_id` وerror codes قابلة للمعالجة.

| Command | V1/P1 | Edge Route (logical) | Atomic SQL / enforcement | Allowed actor |
|---|---|---|---|---|
| `booking.preview` | P0 | `booking-command` | Availability projection, read-only | Guest/Client authorized |
| `booking.request` | P0 | `booking-command` | `request_booking_tx` | Client or scoped Brand Manual |
| `booking.confirm` | P0 | `booking-command` | `confirm_booking_tx` | Auto policy or owner/scoped manager |
| `booking.reject` | P0 | `booking-command` | `reject_booking_tx` | Owner/scoped manager under policy |
| `booking.reschedule` | P0 | `booking-command` | `reschedule_booking_tx` | Booking party under policy |
| `booking.cancel` | P0 | `booking-command` | `cancel_booking_tx` | Booking party under policy |
| `booking.complete` | P0 | `booking-command` | `complete_booking_tx` + evidence/window | Authorized business + confirmation policy |
| `booking.markNoShow` | P0 | `booking-command` | `mark_no_show_tx` + challenge window | Authorized business |
| `booking.reportDispute` | P0 | `booking-command` | `open_booking_dispute_tx` | Booking party or Trust Safety |
| `booking.depositEvent` | P0 | `booking-command` | `record_deposit_event_tx` | Sender claim / receiver acknowledgment separately |
| `booking.refundEvent` | P0 | `booking-command` | `record_refund_event_tx` | Authorized counterpart + moderator escalation |
| `brand.inviteMember` | P0 | `brand-command` | `invite_brand_member_tx` | Owner with branch scope |
| `brand.setMemberAccess` | P0 | `brand-command` | `set_brand_permission_tx` | Business owner, cannot escalate self |
| `portfolio.save` | P0 | `retention-command` | set desired saved/removed state via `save_item_tx` on `user_saves` | Authorized saver |
| `retention.rebookService` | P0 | `retention-command` | `create_rebook_draft_tx` then booking checks | Client authorized for own booking or accessible saved brand/look |
| `retention.rebookCollaboration` | P0 | `retention-command` | `create_new_collab_from_history_tx` | Authorized prior business/model |
| `retention.updatePreferences` | P0 | `retention-command` | `set_engagement_preferences_tx` | Account owner |
| `model.setOpenCall` | P0 | `collab-command` | Create, edit or deactivate own professional listing | Model |
| `casting.publish` | P0 | `collab-command` | Check active brand trust and scoped permission. Keep first or flagged casting in DRAFT pending approval of this revision. | Authorized Brand |
| `casting.respondToApplication` | P0 | `collab-command` | Enforce allowed transitions by actor. Withdrawal or offer acceptance alone allocates no resources. | Applicant or authorized Brand according to action |
| `casting.inviteModel` | P0 | `collab-command` | Check directory access, scopes, duplicates and rate limits | Authorized Brand |
| `casting.submitForReview` | P0 | `collab-command` | `submit_casting_review_tx` | Trusted Brand |
| `casting.close` | P0 | `collab-command` | `close_casting_tx` | Authorized Brand |
| `casting.cancel` | P0 | `collab-command` | `cancel_casting_tx` | Authorized Brand under policy |
| `casting.apply` | P0 | `collab-command` | `submit_casting_application_tx` | Eligible Model |
| `collaboration.offerOrCounter` | P0 | `collab-command` | `submit_or_counter_offer_tx` | Agreement counterparty |
| `collaboration.approveTerms` | P0 | `collab-command` | `approve_version_tx` | Each party on same version |
| `collaboration.confirmAgreement` | P0 | `collab-command` | `confirm_agreement_tx` (eligibility/capacity) | Authorized signer + both approvals |
| `collaboration.amendAgreement` | P0 | `collab-command` | `amend_agreement_tx` with approvals and atomic replacement | Affected counterparties |
| `collaboration.cancelAgreement` | P0 | `collab-command` | `cancel_agreement_tx` and release eligible allocations | Agreement party under policy |
| `collaboration.amendSession` | P0 | `collab-command` | `amend_session_tx` with all affected approvals and atomic replacement | Authorized signer and affected counterparties |
| `collaboration.cancelSession` | P0 | `collab-command` | `cancel_session_tx` and release eligible allocations | Brand signer with Session scope under policy. A Model may cancel only her agreement. |
| `collaboration.completeSession` | P0 | `collab-command` | `complete_session_tx` | Authorized business, evidence/window |
| `collaboration.submitDeliverable` | P0 | `collab-command` | `submit_deliverable_tx` | Deliverable owner |
| `collaboration.acknowledgeDeliverable` | P0 | `collab-command` | `acknowledge_deliverable_tx` | Receiving counterparty |
| `collaboration.paymentEvent` | P0 | `collab-command` | `record_agreement_payment_event_tx` | Payer marks, payee acknowledges |
| `collaboration.openDispute` | P0 | `collab-command` | `open_agreement_dispute_tx` | Agreement party or Trust Safety |
| `rights.changeOrReport` | P0 | `rights-command` | `change_rights_state_tx` with version/evidence | Rights holder/moderator by policy |
| `review.submitService` | P0 | `review-command` | `submit_service_review_tx` with verified eligibility | Verified Client with completed eligible booking |
| `review.submitCollaboration` | P0 | `review-command` | `submit_collab_review_tx` with blind-reveal gate | Agreement counterparty when eligible |
| `verification.start` | P0 | `verification-command` | Create a check for the current applicant and reference version | Applicant |
| `verification.complete` | P0 | Provider callback | Verify signature, bind check, deduplicate event, then `record_verification_tx` | Approved provider adapter |
| `admin.searchAccounts` | P0 | `ops-command` | scoped views + access check | Owner / permitted Trust Safety |
| `admin.moderateContent` | P0 | `ops-command` | `moderate_content_tx` + audit | Owner / Trust Safety |
| `admin.reviewCasting` | P0 | `ops-command` | `moderate_casting_tx` + audit | Owner / Trust Safety |
| `admin.restrictAccount` | P0 | `ops-command` | `restrict_account_tx` + appeal | Owner / Trust Safety scope |
| `admin.publishEditorial` | P0 | `ops-command` | `publish_editorial_tx` with license check | Owner only |
| `founder.claimInvite` | P0 | `founder-command` | `claim_founder_invite_tx` checks seat limits. A claim is separate from a grant. | Signed-in invitee |
| `admin.revokeFounderInvite` | P0 | `ops-command` | Revoke future claims and audit the decision | Owner only |
| `admin.issueFounderInvite` | P0 | `ops-command` | `issue_founder_invite_tx` | Owner only |
| `admin.grantPromo` | P0 | `ops-command` | `grant_promotion_tx` + audit/limits | Owner only, manual single target |
| `admin.extendOrRevokePromo` | P0 | `ops-command` | `update_grant_tx` + reason/audit | Owner only, manual single target |
| `admin.readAuditAndHealth` | P0 | `ops-command` | scoped, read-only projections | Owner / authorized Trust Safety subset |
| `admin.buildCampaign` | P1 | `ops-command` | campaign validation/approvals | Growth role future |
| `admin.scheduleMessage` | P1 | `ops-command` | consent+send caps+job queue | Approved Growth role future |
| `admin.getAdvancedAnalytics` | P1 | `ops-command` | privacy-safe BI projections | Owner/Analytics role future |
| `admin.bulkGrant` | P1 | `ops-command` | dual approval + cost caps | Owner + second approver future |
| `entitlement.check` | P0 | RLS/authorized read | server-resolved effective entitlements | Grant beneficiary / authorized Owner |

**مسارات الاستدعاء.** يستطيع الضيف استدعاء `booking.preview` لبيانات منشورة محدودة. تتطلب أوامر المستخدم جلسة صالحة. يتحقق مسار المزود من توقيع الحدث وربطه بطلب التحقق. تتصل Edge بالدوال الخاصة عبر اتصال Postgres مجمّع بدور خادمي محدود التنفيذ. تمرر هوية الممثل من الجلسة المتحقق منها، وتعيد الدالة فحص العضوية والصلاحية داخل المعاملة. يختبر الفريق هذا المسار في PoC ويتحقق من رفض الاستدعاء المباشر من APK والمتصفح. [اتصالات Supabase لبيئات Edge](https://supabase.com/docs/guides/database/connecting-to-postgres)

**Wire contract example:**

```json
{
  "command": "booking.confirm",
  "request_id": "uuid",
  "idempotency_key": "uuid",
  "aggregate_id": "uuid",
  "expected_version": 3,
  "payload": {"confirmed_slot_id": "uuid"}
}
```

**Responses:** `{request_id, entity_id, state, version, next_action, audit_event_id}` or typed `{error:{code,message_key,retryable}}`. For a committed late deposit, the response also includes `next_action:"REBOOK_OR_REFUND"` alongside the non-retryable `HOLD_EXPIRED` error. Replaying the request returns the stored response. Common errors: `UNAUTHENTICATED`, `FORBIDDEN_SCOPE`, `MFA_REQUIRED`, `NOT_TRUSTED`, `ELIGIBILITY_PENDING`, `SLOT_UNAVAILABLE`, `HOLD_EXPIRED`, `CASTING_FULL`, `TERMS_VERSION_CHANGED`, `GRANT_OVERLAP`, `BUDGET_EXCEEDED`, `REVIEW_NOT_ELIGIBLE`, `CONFLICT_RETRY`, `CONTENT_RIGHTS_DENIED`, `RATE_LIMITED`, `VALIDATION_ERROR`.

**Security invariant:** الممثل لا يؤخذ من payload؛ يتحقق Edge/RPC من Auth والعضوية النشطة، ولا يكشف DB أو public Data API RPC privileged مباشرة. لا `service_role` في Flutter/Admin. عند ارتفاع عدد الوظائف يمكن فصل Edge Orchestration مستقبلًا دون تشغيل FastAPI/NestJS في V1؛ المعاملة في Postgres واحدة لا distributed transaction. Events وOutbox/Queues/Cron لا يثبتان دفعًا أو قفلًا بديلًا عن PostgreSQL.

## 14. Security/Privacy/Safety — Supabase + مصر

1. **Data API:** لا exposed tables بلا RLS وGRANT مدروس؛ عزل متغيرات الـTenant وBranch/Model/Agreement، وفحص IDOR وAuthorization على كل Domain Command.
2. **User vs Server:** مفاتيح Publishable فقط داخل Flutter. Secrets وProvider webhooks داخل Edge/Project Secrets، والـAdmin console لا تستقبل أسرار قاعدة البيانات.
3. **Functions:** `SECURITY INVOKER` افتراضيًا؛ privileged `SECURITY DEFINER` داخل Schema غير معروض، revoke PUBLIC execute، search_path مقيد، audit، واختبارات Privilege Escalation.
4. **RLS tests:** `TO authenticated` لا يكفي؛ تعرّف ownership/brand memberships/branch scope، و`UPDATE` تُراجع USING + WITH CHECK. views `security_invoker` فوق جداول projection عامة تحوي فقط بيانات قابلة للنشر، مع SELECT مباشر للـanon/authenticated دون كشف الجداول الخام؛ تُحدَّث أو تُحذف projections وتوابعها داخل معاملة تغيير المصدر عند سحب النشر أو التقييد أو الحقوق، والقراءة ترى snapshots ملتزمة. بدون `raw_user_meta_data` في Authorization.
5. **Storage:** private Buckets للوثائق الحساسة/حقوق/التحقق ووسائط Portfolio الموديل؛ النشر العام لعنصر Portfolio البراند منفصل ويشترط حقوقًا كافية وموافقة المعنيين، Signed URLs محدود lifetime وتفويض عند الإصدار، حذف/إخفاء قانوني قابل للتدقيق.
6. **PDPL:** مراجعة معالجة بيانات الوجه، نقلها، Retention/Deletion وDPA مع مزود Liveness، وقواعد التعامل مع عميلات البراند ورقم هاتفهن؛ ليس مجرد checkbox.
7. **Eligibility:** DOB declaration لا تساوي أهلية؛ لا يتجاوز 18–20 الاختبار بدون رأي قانوني أو Policy 21+ يوافق عليها Owner. بديل تحقق يدوي يحتاج مستوى Assurance وApproval مكتوبًا؛ لا اعتبار «مكالمة فيديو» إثباتًا كافيًا افتراضيًا.
8. **Brand trust:** لا دخول دليل Model بمجرد Phone OTP؛ أول Casting لبراند جديد يراجع بشرًا، وموقع التصوير في مكان مهني، وسلامة الخدمة المنزلية موثقة مستقلة.
9. **Admin:** واجهة عمليات منفصلة بـMFA إلزامي مع إمكانية إضافة SSO في P1، Allowlist وAudit لجميع actions؛ emergency break-glass مسجل ومقيد، لا Admin داخل APK الرئيسي.
10. **Backups:** تستعيد نسخة Postgres بيانات الجداول وبيانات Storage الوصفية فقط. توضع نسخة مستقلة للملفات التي تسمح سياسة الاحتفاظ باستعادتها. يختبر الفريق في staging استرداد ملف ومطابقة مرجعه وصلاحياته وتطبيق الحذف وسحب النشر قبل إعادة إتاحة القراءة. [توثيق نسخ Supabase](https://supabase.com/docs/guides/platform/backups)
11. **Moderation/content:** سياسة صور وفيديو خاصة بمصر وحقوق الأشخاص والمصورين، Account Suspension، Appeals، عدم وعد بمراجعة تلقائية كاملة بلا بنية تشغيلية.

---

## 15. NFRs / Observability / Operational Targets

| المجال | المعيار المطلوب قبل الإطلاق | طريقة القياس |
|---|---|---|
| Availability correctness | **صفر حجز مؤكد مزدوج** لنفس المورد تحت اختبارات التزامن | SQL race tests + load tests |
| PII isolation | صفر كشف عابر للـBrand/Branch/Model/Agreement في RLS/Storage/Edge | pgTAP/RLS API adversarial tests |
| Retry correctness | إعادة أي Edge/Queue command لا تنتج duplicate booking أو duplicate charge/event | idempotency and outbox tests |
| Recovery | استعادة DB وملف Storage فعلي من نسختيهما والتحقق من الحقوق المطبّقة بعد الاسترجاع | restore drill |
| Egypt DST | UTC event storage وIANA Africa/Cairo local rules | DST transition fixtures |
| OTP | حد معدلات/نفقات، قياس delivery rate لمزوّد مصر | instrumentation/alerting |
| Media | quotas/thumbnail/format/rights ورفض الملفات غير الآمنة | upload and moderation tests |
| Verification | Provider callbacks signed، spoof/replay مع بديل approved if used | security and legal signoff |
| Android usability | RTL وأداء مقبول على أجهزة مصرية منخفضة المواصفات | beta test and crash reports |
| Supabase budgets | قياس DB size, egress, Storage, edge usage, SMS, Verify | monthly billing dashboard |
| Logs / Privacy | request IDs وAudit بدون صور وجه أو أرقام هاتف كاملة | security log review |
| Reliability | لا P0/P1 مفتوح في Booking/Privacy/Safety؛ Crash-free Beta target موثق | release gate & incidents |

قيم SLO الرقمية، مهلات HTTP والـEdge quotas، وموازنة الحمل تُثبت بتجربة حقيقية، لا بفرض أرقام لا تدعمها Supabase الحالية.

---

## 16. Risk Register — تقنية وتجارية وتشغيلية

| الخطورة | الخطر | التصحيح التنفيذي |
|---|---|---|
| حرجة | تعدد محركات سعة/Status | PostgreSQL resource reservations وCanonical enums فقط |
| حرجة | تسريب Model Directory/CRM | RLS+Edge auth+permissions+Storage testing |
| حرجة | عمر/Face Data legal gate | counsel review مبكر وVerificationAdapter وConfirmation Block |
| حرجة | انتحال براند ودعوة موديل لموقع خطير | Brand Trust + First Casting Review + Location Policy + Report |
| مرتفعة | عدم استحقاق/تحصيل عمولة الدفع الخارجي | Base Case subscriptions-only، Fee Ledger P1 Off |
| مرتفعة | عدم ثبات اشتراكات/ارتفاع CAC | WTP/Trial→Paid Cohorts وunit economics قبل إنفاق كبير |
| مرتفعة | Supabase Edge limits/Queue duplicate | Transactions في DB, Outbox, Retry & Monitoring, Future extraction seams |
| مرتفعة | ORM migrations وRLS privilege regression | versioned SQL, advisors, pgTAP, staged deploy |
| مرتفعة | الحجز المنزلي/حقوق صور متعددة | Safety workflow + consent rights per subject and photographer |
| متوسطة | جهاز iPhone يفتح رابط Android غير مفيد | صفحة تنزيل/انتظار ثابتة اختيارية بقرار مالك |
| متوسطة | زيادة تكلفة الوسائط/OTP | compression quotas, CDN cost gates, local OTP quotes |

---

## 17. Tests — قبول التنفيذ وفق سجل PRD

**مصدر الاختبارات الوحيد:** `Beauty_Marketplace_PRD_v1.4_IMPLEMENTATION_READY.md` §18 ويشمل **AT-01..AT-63** وتغطية كل `FR-*` المذكور. لا يجوز استعمال `AT-01...` محليًا بمعانٍ مختلفة، أو `V12-AT`, `V13-AT` كاختبارات منفصلة.

اختبارات التنفيذ تحت نفس معرف AT تشمل ثلاث طبقات:

- **Database:** Constraints/RLS/transactions، فحص `booking_items` وResource locks تحت التزامن، خصومات العدد، وإغلاق الـSlots.
- **Edge/API:** JWT, RBAC, actor, idempotency, retry, signed verification callbacks, feature flags, onboarding gates.
- **Flutter E2E:** اكتشاف Portfolio→Booking، Business Manual Booking، Beauty Center branches، Model Casting، Multi-model agreement، Rights and Reviews، Report.

**Smoke suite إلزامية للقرار المعماري:** `AT-10` سباق المورد، `AT-12` First-confirm-wins، `AT-36` التحقق من الهوية التقنية والـPDPL، `AT-49` العزل/الـRLS، `AT-50` انقطاع Supabase والـRetry. راجع §35 للمطابقة دون إعادة تعريف المعنى.

---

## 18. ترتيب التنفيذ داخل الفريق — إطلاق كامل

1. **Supabase Foundation:** local dev/staging/prod، SQL migrations، RLS and storage, role memberships, Auth OTP provider, CI.
2. **Business OS / Catalog / Booking** مع إعادة حجز الخدمة والمحفوظات (§38) وملخص ما يحتاج إجراء اليوم. تشمل المخرجات بيانات البراند والفروع والموارد والحجوزات المركبة والتقويم وCRM والـPortfolio.
3. **Professional Collaborations:** Model profiles/castings/open calls، Agreements متعددة، الحقوق والمال والتسليم/التقييم، التحقق والثقة والمراجعة، وإعادة التعاون بموافقات جديدة.
4. **التشغيل والإدارة الداخلية:** تكتمل هنا أدوات §39 للدعوات والمنح الفردية وCMS وعمليات السلامة. تبدأ عضويات الإدارة وMFA والتدقيق في Foundation ويعمل مسار مراجعة أول Casting قبل أي نشر مهني. بقية المخرجات تشمل Content/Brand Moderation، تقارير السلامة المنزلية، Backup/recovery، Monitoring.
5. **Commercial feature readiness:** P0 Entitlements/Origin، اختبار الاشتراكات وتفعيلها فقط عند اعتماد Billing، عمولة/Featured خلف Flags.
6. **Closed Beta ثم Public Android:** كل الأدوار الأربعة ومساري Booking/Collaborations مفعلين بأمان. لا إطلاق تجاري بحجوزات فقط.

**غير داخل V1:** iOS App، Marketplace ويب أو بروفايل ويب عامة، Chat داخلي، Escrow/خدمات دفع العملاء، Payroll/Staff Shift Engine متقدم، Social Feed كامل، حملات Push التسويقية الآلية وإرسال WhatsApp تلقائيًا. الإشعارات المعاملية عبر Inbox وPush بإذن الجهاز ضمن P0.

---

## 19. القرارات المفتوحة التي لا يجوز تخمينها

| المسألة | الوضع | اختبار/اعتماد |
|---|---|---|
| Supabase Backend V1 | **معتمد** | PoC معماري لا يعيد فتح خيار Firebase/NestJS/ FastAPI لتشغيل V1 |
| السن 18–20 / 21+ | Open legal | رأي محامٍ مصري + موافقة المالك |
| Liveness provider / Manual fallback | Open legal/security | تجربة أجهزة مصرية، PDPL/Data Flow، Assurance Levels |
| Pricing وGoogle Play Billing وTrial | Open business/compliance | اختبار WTP وقناة تحصيل مطابقة |
| عمولة أول اكتساب من Discovery | Off P1 | دليل attribution وقابلية التحصيل والمحاسبة |
| Admin web interface | سطح P0 معتمد في §39 | موافقة Ops/Owner وMFA |
| Download page + iOS waitlist | خيار نمو غير معتمد | موافقة Owner ومراجعة الخصوصية |
| Hold TTL / Review durations / Media quotas | معايير تشغيل تحتاج معايرة | Beta/Incident runbooks |
| أول منطقة اكتساب في القاهرة الكبرى | اقتراح تجريبي | مقابلات supply/demand ومقاييس سيولة محلية |

---

## 20. شروط بدء التصميم وتفعيل المسارات

**بدء الخطة وبيئة الاختبار.** يبدأ الفريق بالقرارات المثبتة أدناه ويراجع عقود §25.4 قبل ترحيلات الإنتاج. يمكن إعداد ERD وبيئة محلية واختبار الحالات ببيانات اصطناعية بينما تجري الموافقات الأخرى.

- [x] Android واحد مع كل الفئات + Booking + Collaborations.
- [x] **Supabase Backend V1**: Auth/Postgres/Edge/RPC/Storage/Queues/Cron، قابل للتوسع لاحقًا.
- [x] توحيد `booking_origin`, `external_channel`, `customer_relationship`, `commission_eligible`.
- [x] فصل `agreement_status/session_status/fulfillment_status/payment_status`.
- [x] Resource-based booking + Composite item allocations + first confirm wins policy.
- [x] مرجع FR→AT واحد في PRD v1.4 §18؛ لا ترقيم محلي متضارب.
**قبل تشغيل المسار المعني على بيانات حقيقية.** تُطبّق كل بوابة على مسارها، وتبقى الميزات المدفوعة مغلقة عند غياب اعتماد التحصيل.

- [ ] توقيع سياسة أهلية الاتفاقات في مصر للفئة 18–20 أو 21+.
- [ ] اعتماد Liveness provider أو بديل مؤهل وممارسات PDPL.
- [ ] اعتماد مسار تحصيل الاشتراكات والضرائب وPlay Billing إذا ستبدأ المدفوعات.
- [ ] اعتماد Ops Admin MFA/RBAC ولائحة مراجعة أول Casting وخطة البلاغات.
- [ ] اعتماد Policy Retention/CRM data controller + content moderation + home services safety.
- [ ] إثبات Race Test/PoC وRLS/Storage اختبار وتصحيح ملاحظات Security قبل الإنتاج.

---

## 21. مواصفات Beauty Collaborations التفصيلية — إضافة v1.1

### 21.1 الهدف والنطاق [معتمد]
**المشكلة:** صاحبات الـMakeup Artist والـBeauty Center يحتجن Model لتجارب Makeup وTutorials وتصوير أعمال تزيد الـPortfolio في فترات قلة الحجوزات؛ وموديلز مبتدئات يحتجن فرصًا مهنية لبناء أعمالهن، مدفوعة أو TFP. مشاركة الفرص عبر مجموعات WhatsApp/Facebook لا توثق الاتفاقات ولا تقلل تضارب المواعيد أو الانسحاب أو سوء فهم حقوق المحتوى.

**المخرج المقصود:** سوق تعاونات مهني **داخل التطبيق الموحّد**، وليس تطبيق Casting مستقلًا أو منصة وظائف أو Chat أو E-commerce. كل عمليات العميلة في Booking تبقى منفصلة. الوظائف المعتمدة: حساب Model؛ فرص Casting من البراند؛ إعلانات Open to Collaborate من الموديل؛ تقديم/دعوات وعروض؛ اتفاق ذو موافقات ثنائية؛ عدة موديلز لكل Casting؛ استهلاك موعد ومورد؛ تحقق متدرج؛ مقابل مدفوع أو TFP؛ مشاركة WhatsApp بموافقة؛ تتبع تسليم خارجي؛ حقوق محتوى؛ تقييمات متبادلة وبلاغات.

### 21.2 أنواع الحسابات والصلاحيات [معتمد]
- **Client:** استكشاف وحجز خدمات التجميل فقط؛ لا عرض قائمة الموديلز ولا فرص Open to Collaborate ولا معلومات التعاون الخاصة.
- **Professional / Makeup Artist وBeauty Center:** يملكان براندًا؛ يمكنهما نشر Casting، مشاهدة موديلز وOpen Calls، إرسال عروض وإدارة مشاركات البراند في Sessions طبقًا للصلاحيات.
- **Professional / Model:** ملف مهني مستقل، ليس براندًا ولا مورد تجميل للعميلات؛ يشاهد Casting ويقدم وينشر Open to Collaborate ويتلقى دعوات ويتابع اتفاقاته وتسليمه وتقييماته.
- **Owner:** كامل التحكم في تعاونات برانده؛ **Branch Manager:** فقط صلاحيات Collaborations التي فوضها الـOwner وبالنطاق `branch_id`، ويحتاج الشخص المصرح له بالاتفاق إلى هاتف موثق والمتطلبات المناسبة للتعاون. لا يحق له الاطلاع على أجور/حقوق موديلات سيشن أخرى خارج نطاق تكليفه.
- **Admin platform:** يراجع البلاغات والانتحال والاعتراضات وحالات النشر المخالف أو مخاطر السلامة؛ ليس طرفًا في الصفقة ولا يضمن تنفيذها ولا يراجع كل سيلفي فاشلة يدويًا.

### 21.3 الهوية والثقة والتحقق التدريجي — بعد التصحيح

تسجل الموديل ببيانات PRD §4.3 وتستعرض وتقدم قبل Liveness. قبل **تأكيد أول اتفاق** يلزم مسار تحقق على مستوى Assurance معتمد قانونيًا وتقنيًا (أساسه Liveness + Face Match)، لا تستخدم نتيجة Android غير الموقعة؛ مكالمة فيديو أو مراجعة بشرية **فقط إن تحققت ملاءمتها القانونية والأمنية** ووافق مسؤول الامتثال. الموديل ليست `Age Verified` من السيلفي.

البراند له Trust Gate مستقل قبل الوصول إلى Model Directory أو نشر Casting؛ المسؤول عن توقيع الاتفاق يحتاج رقم هاتف موثق وMembership فعلية وCapability `SIGN_COLLABORATION`، وتقييم مخاطر/إثبات نشاط عند اللزوم، ولا يفرض عليه نظام Liveness مماثل افتراضيًا. أول Casting لبراند جديد يخضع لمراجعة بشرية، بينما نشر الخدمات العامة يمكن أن يتم بصورة أسرع وفق سياسة المخاطر.

الأهلية التجارية للفئة 18–20 **معلقة** على محامي مصري/قرار مالك. عند النتيجة غير المؤهلة يظل التصفح والتقديم متاحًا، لكن `confirmAgreement` يرجع `ELIGIBILITY_PENDING` بلا حجز موارد.

### 21.4 واجهات الاستخدام القصيرة UX [معتمد + مقترح]
**Model:** `Opportunities | Applications | My Collaborations | Profile` مع CTA لـ`Open to Collaborate`.
**Beauty Business:** داخل لوحة الإدارة `Collaborations` → `Castings | Model Directory | Applications | Sessions`، ولا تُضاف أي خطوة إلى Booking المعتاد للعميلات.

1. تسجيل Model: حقول PRD §4.3، وتشمل الهاتف الموثق والصورة وتاريخ الميلاد وإقرار العمر والشروط.
2. نشر Casting: عنوان/فكرة، نطاق موعد/المدة، منطقة/فرع، **عدد الموديلز**, نوع المقابل، وصف قصير؛ باقي التفاصيل عند الاتفاق.
3. نشر Open to Collaborate: نوع السيشن المرغوب، المنطقة، التوافر، Paid/TFP، ملاحظة وصور من Portfolio القائم.
4. التقديم أو الدعوة: CTA واضح + رسالة قصيرة اختيارية، ولا يطلب Live Selfie بعد.
5. عرض الاتفاق: ملخص بسيط؛ يُكشف تفصيل شروط المحتوى قبل الموافقة الثنائية لا في كل شاشة.
6. قبل التأكيد الأول: تحقق حي مرة واحدة؛ ثم حجز وقت Model والموارد بشكل ذري، وإتاحة طلب مشاركة أرقام WhatsApp.
7. بعد التنفيذ: فصل تصوير/مقابل/تسليم/تقييم.

**الفلاتر الأولية:** المدينة/المنطقة، نوع التصوير/Makeup، Paid/TFP، التوافر التقريبي، وملف أعمال. لا ادعاء Matching AI أو Screening مهني في MVP. يمكن حدّ عدد الإعلانات والطلبات لكل حساب للحد من السبام.

### 21.5 العروض والاتفاقات — حالات منفصلة لا تُدمج

**Application/Offer:** `SUBMITTED`, `SHORTLISTED`, `OFFERED`, `COUNTER_PROPOSED`, `DECLINED`, `WITHDRAWN`, `EXPIRED`, `ACCEPTED`.

**Agreement:** `DRAFT`, `AWAITING_APPROVALS`, `AWAITING_VERIFICATION`, `READY_TO_CONFIRM`, `CONFIRMED`, `CANCELLED`, `DISPUTED`.

**Session execution:** `SCHEDULED`, `SESSION_COMPLETED`, `CANCELLED`.

**Fulfillment:** `OPEN`, `DELIVERY_PENDING`, `FULFILLED`, `DISPUTED`, `CLOSED_BY_RESOLUTION`.

**Payment:** `NOT_APPLICABLE`, `AWAITING_PAYMENT`, `MARKED_SENT`, `RECEIVED_CONFIRMED`, `DISPUTED`, `REFUND_PENDING`, `REFUNDED`.

كل موديل توافق على النسخة نفسها من الشروط مع البراند. أي تغيير جوهري يُنشئ `AgreementVersion` جديدة ويلغي فقط الموافقات المتأثرة ثم يعيد الموافقة، لا يغير بقية الموديلز في نفس Session. لا Application/Offer تحجز وقتًا؛ confirmation وحده بعد التحقق يضيف ResourceReservation ذريًا.

### 21.6 Session متعددة الموديلز [معتمد]
- `CastingCall` يحدد عدد الشواغر، ويمكن أن ينتج `CollaborationSession` واحدة و1..N `CollaborationAgreement` وفق كل موديل.
- الموعد العام للـSession يحدد حجز المكان/الموارد؛ يمكن لكل موديل أن تملك نافذة عمل فرعية (`model_start/end`) داخلها. إذا كانت تحتاج موقعًا أو زمنًا مختلفًا خارج حدود الجلسة العامة، يعاد حساب المورد والاتفاق.
- **اتفاق مستقل**: مقابل، مواعيد، رسوم، حقوق استخدام، تسليم، مراجعة، بلاغ، حالة دفع، وهاتف لكل Model على حدة.
- أول Agreement مؤكدة تحجز موارد Session المشتركة مرة واحدة؛ آخر مشاركة فعالة ملغاة تحررها. إلغاء مشاركة Model يطلق خانتها/فترة توافرها الفردية، ولا يُلغي بقية الاتفاقات تلقائيًا. تعديل الموعد أو المورد المشترك يحتاج موافقة جميع المتأثرين واستبدالًا ذريًا؛ تبقى النسخة المؤكدة القديمة ومواردها عند غياب الموافقة أو فشل التخصيص البديل.
- الصور المشتركة أو المقاطع التي يظهر فيها عدة أشخاص تحتاج حقوق استخدام لكل من يظهر فيها وحامل حقوق إنتاجها؛ موافقة موديل واحدة لا تُجيز نشر الجميع.
- لا يرى أي Model معلومات مالية أو أرقام تواصل أو ملاحظات خاصة بموديل أخرى.

### 21.7 المقابل المالي وTFP [معتمد]
**Paid:** يسجل الاتفاق من يدفع لمن، المبلغ والعملة وتوقيت الاستحقاق وإمكان التقسيط/عربون خارجي حسب الاتفاق. **لا Payment Gateway ولا Escrow ولا اعتماد لعملية مصرفية.**

**القاموس المالي المعتمد من PRD v1.4 §9.7 فقط:** `NOT_APPLICABLE`, `AWAITING_PAYMENT`, `MARKED_SENT`, `RECEIVED_CONFIRMED`, `DISPUTED`, `REFUND_PENDING`, `REFUNDED`؛ تتبع أقساط مستقلة عند وجودها. لا تتغير حالة «مستلم» بناء على إقرار الدافع وحده. الطرف المستلم يؤكد بنفسه، ويمكنه الاعتراض؛ يوضح UI أن الحالة إقرار يدوي وليس إثباتًا بنكيًا.

**TFP:** حتى لو المبلغ صفر، يجب أن يُسجل المقابل غير النقدي، مثل عدد الصور المعدلة/مقطع فيديو/موعد التسليم/طريقة نشر الأعمال؛ المجانية لا تعني إسقاط الحق في الموافقة على نشر الصورة. لا تُضاف دفعات نقدية بغير موافقة جديدة.

### 21.8 Content Usage Rights والتسليم [معتمد]
**نطاقات موافقة منفصلة قبل التصوير:** `PORTFOLIO`, `SOCIAL_MEDIA`, `PAID_ADVERTISING`, `OTHER_COMMERCIAL`. لكل نطاق `allowed`, `party_consents`, إصدار شروط، مدة/قيود/منصات إن اتُّفق عليها. الإعلانات الممولة والاستخدام التجاري الآخر **غير مسموحين افتراضيًا** حتى موافقة صريحة. يسمح بتعيين موعد تسليم مخرجات TFP وإعطاء نسخة الاتفاق للطرفين.

**التسليم الخارجي:** رابط Google Drive/خدمة تخزين/WhatsApp، داخل `Deliverable` مع نوع، عدد، تاريخ مستهدف، مَن عليه الالتزام، تاريخ تسليم فعلي، حالة `AWAITING_DELIVERY`, `LINK_SUBMITTED`, `RECEIVED`, `REVISION_REQUESTED`, `DISPUTED`, `WAIVED` بحسب الاتفاق. يمكن للمستلم تأكيد الاستلام أو طلب تعديل أو تقديم اعتراض؛ **رفع ملفات التسليم الأصلية إلى المنصة مؤجل**، ولا يفترض أن الرابط محفوظ دائمًا أو أن المنصة تتحكم بصلاحيات مزود خارجي.

**Portfolio:** رفع صور مختارة في P0، وفيديوهات عند تفعيل P1، مرة أخرى كـPortfolio media يتم بصورة مستقلة؛ يفحص النظام `ContentUsageGrant` المرتبط بالأشخاص المعنيين، إضافة لحقوق المصور/المنتج إن وجد. لا يُفتح استخدام تجاري تلقائي بمجرد اكتمال التعاون. يجب عدم اعتبار الشارة/الاتفاق بديلًا للمراجعة القانونية لترخيص الصورة عند الاستخدام الإعلاني الحقيقي.

**اكتمال العمل:** `SESSION_COMPLETED` (التصوير انتهى) مختلف عن `FULFILLED` (التسليم والمستحقات وفق الاتفاق انتهت أو أغلقت بقرار نزاع/تنازل موثَّق). الانتقال للتقييمات مرتبط بمعيار إغلاق مهني مُعرّف، وليس ضغطة واحدة من طرف بمفرده.

### 21.9 المواعيد والموارد ومنع التعارض [معتمد + تصميم معماري]
- طلبات Castings المعلّقة لا تحجز الموعد. عند تأكيد الاتفاق يُفحص منع التداخل في `model_user_id` عبر جميع جلسات التعاون المؤكدة، بما فيها الوقت الانتقالي/التجهيزي المعلن عندما يلزم.
- إذا Session تستخدم فرعًا مملوكًا للبراند، يحجز **مورد الجلسة الفعلي** (غرفة تصوير، استوديو، أو جزء سعة محدد) **مرة واحدة على مستوى Session**، لا مرة لكل Model. لكن إذا تعددت محطات/غرف العمل المستقلة حُجز العدد الحقيقي من الوحدات.
- تقويم حجوزات العميلات وSessions المهنية يستندان إلى مصدر واحد لحساب سعة/موارد الفرع؛ لا ندمج بيانات `Booking` و`Agreement` ولا نسمح لأي اتفاق بتقييم Client.
- تأكيد الموديل وحجز مورد الفرع يحدث داخل معاملة ذرية أو بأسلوب Reservations محمي بتفاؤل وإعادة تحقق، مع `idempotency_key` لمنع الازدواج. إذا كان حجز الفرع الكامل تعارضًا، يفشل التأكيد ويقترح وقتًا بديلًا.
- تعديل وقت موديل واحدة: إذا تغيّر مورد/Session يجب إعادة فحص كل الأعضاء المتأثرين، وإعادة الموافقة على الاتفاقات المتغيرة. لا تُلغى الحجوزات المؤكدة الأخرى بصمت.

### 21.10 WhatsApp والمراسلات [معتمد]
ليس هناك Chat داخلي في MVP. طلبات/عروض/تعديل شروط/قبول/رفض تُدار كنماذج وأحداث ذات سجل تدقيق داخل التطبيق. **رقم كل طرف خاص** حتى يقبل الاتفاق وتصدر موافقة مستقلة من صاحب الرقم على مشاركته؛ قد يشارك طرف رقمه دون الآخر، فلا يجوز اعتبار ذلك تصريحًا تلقائيًا متبادلًا. زر WhatsApp يفتح المحادثة برسالة جاهزة ولا يُرسل أو يؤكد وصولها. لا نعتمد محتوى النقاش الخارجي كجزء من الاتفاق ما لم يُحدّث الطرفان الشروط داخل التطبيق ويقبلاها.

### 21.11 مراجعات التعاون والنزاعات — حدث واحد

تاريخ **فتح التقييم المهني** يخص Agreement لموديل شاركت فعليًا، ومستمد من `session_status=SESSION_COMPLETED` **وبعد** `fulfillment_status=FULFILLED/CLOSED_BY_RESOLUTION`، أو حد أقصى مقترح 14 يومًا بعد انتهاء السيشن بشرط عدم نزاع مؤثر مفتوح. Agreement الملغاة لا ترث اكتمال Session لمشاركات أخريات. مدة تقديم التقييم المقترحة 7 أيام، مع Blind Reveal بعد الطرفين أو انقضاء المهلة. النزاع المؤثر يوقف النشر ويتصاعد إلى قرار Moderation خلال مراجعة قصوى مقترحة 30 يومًا، ولا يجعل حالة Agreement وحدها سببًا آليًا لنشر التقييم. المهل افتراضات تشغيلية تُثبّت بعد Beta ومراجعة السياسة.

`NO_SHOW` أو ادعاء إنهاء جلسة من طرف واحد لا يساوي حكمًا نهائيًا؛ سجل أدلة وتصعيد وحق رد. متوسط تقييم Collaboration منفصل عن Verified Service Reviews وتُظهر الواجهة حجم العينة.

### 21.12 الملكية والخصوصية ومتطلبات السلامة [معتمد + بوابات تشغيل]
- ملفات الموديلز لا تدخل بحث Marketplace العام للعميلات، ولا تظهر للـGuest. رابط Model متاح للمشاركة، لكن API يطلب دخولًا ودورًا مهنيًا مخولًا. تقليل فهرسة أسماء وأرقام الموديلز خارجيًا.
- حساب Model وبياناته/تعاوناته ليست ضمن CRM العملاء للبراند إلا إذا كانت هناك علاقة منفصلة فعلية؛ أرقام الهواتف لا تُستخدم لتطابق أو كشف حساب Client تلقائيًا.
- لا تُظهر الإدارة أو طرف آخر صور Live Selfie. يجب الفصل بين صورة بروفايل للنشر وبين دليل تحقق سري/مؤقت؛ لا نعطي شارة تتجاوز ما تم فحصه.
- تدفق إبلاغ وحظر للحسابات/الفرص/الصور/التقييمات، وتسجيل Audit عند إلغاء اتفاق أو تعديل حق محتوى. ينبغي أن يوضّح التطبيق أن Photo Verification يقلل انتحال الصورة ولا يضمن هوية قانونية أو سلامة المقابلات.
- ينطبق PRD §10 على التجارب مع أشخاص حقيقيين. يتطلب تأكيد الاتفاق سند أهلية ونتيجة تحقق معتمدة، بما في ذلك الـPilot.

### 21.13 حدود MVP مقابل التوسعات
**ضمن MVP المعتمد:** تسجيل Model وفق PRD §4.3 بملف وصورة واحدة وهاتف موثق؛ فرص Casting وOpen Calls؛ بحث بسيط؛ عروض وطلبات ودعوات وقبول؛ `multi-model`؛ اتفاق واضح؛ تحقق صورة حية عند أول تأكيد؛ زمن/موارد؛ مقابل Paid/TFP خارجي؛ حقوق نشر تفصيلية؛ روابط تسليم؛ مراجعات متبادلة؛ إشعارات وبلاغات.

**مؤجل:** Chat داخلي، آلية دفع محجوز لدى المنصة، تحويلات إلكترونية، رفع RAW أو فيديوهات تصوير أصلية داخل عقد التعاون، Matching AI، توصيات تنبؤية، توظيف مصورين وفيديوجرافرز ومساعدين كأنواع حسابات مستقلة، إدارة مشاريع إنتاج احترافية، تحقق حكومي إلزامي عام.

**التفعيل الداخلي:** `collaborations_enabled` و`model_registration_enabled` Feature Flags للاختبار وبيئة staging فقط. **شرط الإطلاق العام المعتمد:** تظهر الفئات الأربع ويعمل مسارا الحجز والتعاون للمستخدمين المؤهلين؛ لا يجوز اعتبار الإطلاق بدون Model أو Collaborations مستوفيًا للمواصفات.

---

## 22. مصفوفة ربط Collaborations بباقي النظام — v1.1

| النظام الأصلي | ما أضيف إليه | ما يجب ألا يتغير |
|---|---|---|
| Identity / Accounts | Professional `MODEL` وPhoto Verification تدريجي | Guest/Client لا يريان موديلز، والنشر الأساسي للبراند لا يتحول إلى KYC إلزامي |
| RBAC / Managers | `COLLAB_CASTING_WRITE`, `COLLAB_AGREEMENT_APPROVE`, `COLLAB_FINANCE_ACK`, `COLLAB_CONTACT_VIEW` ونطاق فرع | المدير لا يرث صلاحيات تعاون من مجرد `BOOKING_EDIT` |
| Brand / Branches | Casting تابع لبراند، وله فرع أو موقع خارجي | استقلال كتالوج الخدمات وأسعار الفروع |
| Calendar / Capacity | Session Resource Reservations + Model Busy Slots | حجز العميلة وBooking Source/Review يبقيان منفصلين |
| Portfolio | رفع أعمال تعاون مصرح بها للنشر، وربط خدمة/فرع | لا نقل تلقائي من رابط تسليم أو منح حقوق ناقصة |
| Payments | إقرار دفع خارجي خاص باتفاقات التعاون | عربون حجز العميلة ليس Payment تعاون؛ لا تحصيل بنكي ولا Escrow |
| Customer CRM | لا شيء مباشر؛ Model ليست BrandCustomer | عزل علاقات العميلات بين البراندات |
| Reviews | CollaborationReview ككيان جديد ومتوسط منفصل | Service Review يتحصل من Client Booking مؤهل فقط |
| Notifications | طلب/قبول/تحقق/موعد/تسليم/تقييم تعاون | WhatsApp لا يُعتبر تلقائيًا مرسَلًا |
| Deep Links | `/models/{id}` و`/collaborations/{id}` داخل التطبيق حسب الصلاحية | لا Web Profile كامل عام بدون اعتماد جديد |
| Operations Admin | شكاوى تعاون وحقوق/سلامة وتقييمات | لا مراجعة يدوية مفروضة لكل Live Selfie فاشلة |

---

## 23. بوابات تنفيذية قبل الإطلاق — ليست مزايا إضافية

1. **قرار SDK التحقق:** تجربة عملية على Android لحل Liveness + Face Match يحقق الخصوصية والمقاومة المعقولة للتزوير، مع فهم ما إذا كان عدم رفع السيلفي مضمونًا حقًا. لا يطلق `Photo Verified` إن تعذر توثيق النتيجة بشكل موثوق.
2. **صلاحيات وصول دقيقة:** اختبارات API لعزل Client/Model/Brand/Manager، وفصل معلومات كل موديل في Casting متعدد الأعضاء، وعدم كشف أرقام الهواتف قبل الموافقة.
3. **منع ازدواج الجداول:** اختبارات سباق بين Client Booking وSession في فرع واحد، وبين عرضين مؤكدين لنفس Model، مع سعة الموارد وتعدد الفروع.
4. **استقلال حقوق الصور:** حالات تصوير جماعي، Paid Ads بلا تصريح، ومصور يملك صورًا؛ سياسة سحب/اعتراض واضحة لا تفترض أن النظام يحكم في حقوق الملكية قانونيًا.
5. **إكمال التعاون والتسليم:** سياسة زمنية معقولة للقبول والتسليم والاعتراض وتفعيل التقييم بحيث لا يتعطل المستخدم إلى الأبد.
6. **التجريب الداخلي قبل الإطلاق العام:** نختبر خدمة الحجز وCollaborations على حسابات ومجموعات تجريبية، ثم ننشر إصدار Android عامًا يحتوي الجميع معًا؛ لا يُطرح أحد المسارين ناقصًا أو مؤجلًا عن الإطلاق الأول.

**ملاحظات نطاق:** القرارات أعلاه جزء من **تصميم المنتج**. اختيار SDK/Provider وتثبيت إصداراته، أوقات المهلات، سياسة ترخيص الصور التفصيلية، نموذج مستحقات المنصة، وآلية التوسع قرار تنفيذ/تشغيل لاحق، ولا يصح تقديمه وكأنه مُعتمد من صاحب المشروع.


---

## 24. نطاق إطلاق V1 بعد التصحيح

- **لا تغيير:** إطلاق Android عام واحد يحتوي Client, Makeup Artist, Beauty Center, Model وService Bookings وCollaborations بكامل المسارات الأساسية.
- **Backend محسوم:** Supabase Auth/PostgreSQL/Storage/Edge Functions/SQL RPC/Queues/Cron؛ عدم بناء FastAPI/NestJS/Node server في أول إصدار.
- **Web:** لا Marketplace ولا Public Brand/Model Profiles؛ Operations Admin Console داخلية محمية ومنفصلة عن APK العام. صفحة تحميل ثابتة مع iOS Waitlist خيار تسويقي معلق، لا تزيد نطاق واجهة الحجوزات.
- **فصل البيانات:** Model Profile ليست Brand Profile، والأدوار المختلفة ضمن User ID واحد عند الحاجة، مع صلاحيات RLS مستقلة.
- **إطلاق مصر:** حملات التفعيل تتركز في منطقة عملية بالقاهرة الكبرى؛ معادلة `18–20 vs 21+` وPDPL وPlay Billing تحتاج موافقات قبل حالات التأكيد/البيع الحساسة.
- **متطلبات لا تُختصر:** Rights matrix، الاتفاقات المتعددة، Verification Gate، Moderator/Report، Manual Bookings والـCRM والتقويم؛ تأجيل إضافات P1 فقط.

---

## 25. قرار Data Contracts وTransaction Enforcement قبل DDL

### 25.1 Bookings

`service_bookings` 1..N `booking_items` 1..N `booking_item_allocations`; كل Allocation تستهلك ResourceReservation واحدًا/أكثر، وحالته محكومة بصف Owner وUTC range. `requested` لا يحتجز موردًا افتراضيًا؛ `hold` سجل مؤقت في `resource_reservations`. لا توجد ثلاثة عدادات سعة: الفرع/الخدمة/Resource — **المورد وحده مصدر حقيقة السعة**.

### 25.2 Collaborations

`casting` 1..N `applications` و`collaboration_session` 1..N `agreements`; كل Agreement لها `versions/rights/payment/deliverable/fulfillment/review` مستقل. `session_status` للحدث المشترك، و`agreement_status` لقبول/تأكيد الاتفاق، ولا يحمل `FULFILLED` أو `SESSION_COMPLETED` بداخله.

### 25.3 Atomic core

`confirm_booking_tx` و`confirm_agreement_tx` و`reschedule_booking_tx` يجب أن تحجز resources بعد sorted locks وRetry محدود وحساب peak capacity. Session shared studio reservations تُحجز once. كل حالة مالية/حق/حجز تغير عبر Command فقط لا Table Update من Flutter.

### 25.4 متطلبات توثيق قبل SQL

1. رسم ERD مع PK/FK/Cascade/Unique/Index/Retention/Schema exposure.
2. توثيق انتقالات كل حقل مستقل في قاموسي PRD §§7.2 و9.7، مع الجهة المخولة والشرط والأثر على السعة والأحداث. تُختبر الانتقالات المسموحة والمرفوضة ومهلاتها.
3. كتابة SQL race test لـ2 clients × 1 slot و2 services × multiple units وSession overlap.
4. كتابة اختبار RBAC/RLS/Storage per role + tenant + branch + model.
5. Versioning للموافقة والحقوق والعمولات وFeature Flags وIdempotency/Outbox.

لا يُكتب SQL production دون مراجعة هذه العقود مع PRD §18.

---

## 26. Model & Provider Safety — مراجعة واجبة قبل الإطلاق

- Model profile وCasting gated بالمهنة والثقة، Rate Limits، لا كشف هاتف أو عنوان خاص أو بيانات نموذج آخر.
- أي براند جديد/عالي المخاطر: **مراجعة بشرية لأول Casting قبل الظهور**، مع تدقيق اسم/نشاط/مكان ومحتوى الفرصة، وتقييم قدرته على الدخول لدليل الموديلز.
- Session للموديل في مقر عمل/صالون/استوديو/موقع مهني لا داخل منزل خاص في V1؛ لا إثبات حضور من طرف واحد بلا قنوات اعتراض.
- زيارة Makeup Artist منزل عميلة مسار مختلف يتطلب اختيار تغطية آمن، إظهار تفاصيل العنوان بعد تأكيد ووجود زر بلاغ/إلغاء آمن وخطة استجابة.
- `VerificationAdapter`: أساسي Liveness + Face Match قبل أول Confirm، بديل manual أو vendor آخر فقط بعد Legal/Security Assurance؛ لا سيلفي «Age Verified» ولا تخزين Raw Face في Public Storage.
- **18–20:** الحساب/التقديم ممكنان حسب سياسة الاستخدام، لكن `confirmAgreement` يمنع حتى اعتماد رأي قانوني مسموح أو سياسة 21+ باعتماد صريح للمالك.
- عمليات Admin في واجهة منفصلة محمية، وليس داخل APK؛ يتاح Approve/Reject/Appeal/Report وإجراءات طوارئ مع Audit.
- سياسة محتوى مصرية وقواعد تقديم صور الأشخاص/المصورين وحقوق الترخيص وتراجع الاستخدام؛ البيانات الشخصية لعميلات CRM محكومة بأغراض الجمع وRetention وحقوق صاحب البيانات.

---

## 27. واجهات/أحداث ناقصة يجب تضمينها في API specification [مقترح]

- `Auth/Profile`: استرجاع الحساب، تحديث/توثيق الهاتف، سجل الموافقة على الشروط والسن، إدارة الأدوار والملفات، رفع صور Model/Brand.
- `Media/Moderation`: رفع وتهيئة الميديا، المراجعة والحذف والإبلاغ والحظر، تصعيد Admin.
- `Booking`: تفاصيل `booking_items` و`units`، إرسال إثبات تحويل يدوي من Client، تأكيد استلام Owner، complete/no-show/dispute، hold/expiry، سياسة review eligibility.
- `Collaborations`: publish/close Casting، Open Call، apply/withdraw/invite، offer/counteroffer/accept/decline، تنفيذ الموافقة على نسخة الاتفاق، manage 1..N model agreements، payment sent/received/disputed، deliverable external link/ack/dispute، blind reviews.
- `Notification/Operations`: push tokens، قوالب إشعارات، سجل الإشعارات، Admin flags/reports/appeals، auditing.

هذه قائمة تغطية وظيفية وليست ترخيصًا بإنشاء CRUD endpoint لكل جدول؛ بعض العمليات تُنفّذ عبر domain actions ذرية مع فحص صلاحيات واضح. **لا تُستخدم JWT user_metadata القابلة للتعديل لاتخاذ قرارات أذونات**؛ نستخدم أدوار عضوية معتمدة من السيرفر وRLS في Supabase المعتمد لـV1.

## 28. Integration/Release Tests — Canonical PRD IDs فقط

**لا إعادة ترقيم:** تستعمل هذه الوثيقة اختبارات `AT-01` إلى `AT-63` كما وردت حصريًا في PRD v1.4 §18؛ أمثلة المتطلبات المعمارية الحرجة:

| PRD AT ID | مسؤولية التنفيذ في Supabase |
|---|---|
| AT-09 | `booking_items`/Allocations وحساب التتابع/التوازي بالـSQL |
| AT-10 | Resource Lock + Exclusion/Capacity constraint + 0 double confirm |
| AT-11 | Peak capacity عند تداخل جزئي لوحدات >1 |
| AT-12 | First-Confirm-Wins وREQUESTED بلا احتجاز افتراضي |
| AT-13 | Holds وCron انتهاء وعربون يدوي |
| AT-18 | `booking_origin` واستقلال `external_channel/customer_relationship` |
| AT-26 | Multi-Model Agreement/Resources/rights مستقلة |
| AT-31 | منع Confirm عند أهلية 18–20 غير محسومة |
| AT-36 | Verification Adapter والـProof غير قابل للتزوير |
| AT-49 | RLS عزل Role/Branch/Agreement/Storage |
| AT-50 | Edge timeout/Queue retry/idempotency/Restore |

**بوابة الجودة:** 100% من P0 الأساسية تنفذ فعليًا في staging وتختبر ضد بيانات متماثلة مع حالات الإنتاج، ولا تعتمد نتيجة test ID موروث باسم مختلف.

---

## 29. تصنيف القرارات النهائية قبل Implementation

**اعتماد مالك المشروع (حالي):** Android مع الأدوار الأربعة، Booking + Collaborations معًا، Backend **Supabase بالكامل** في V1، دخول تدريجي للموديل، مصـر السوق الأول، عدم وجود مدفوعات خدمات/TFP داخل التطبيق أو Marketplace ويب عامة.

**اختيارات تقنية قبل كتابة SQL:** اختيار `Supabase Flutter SDK` بإصدار ثابت، APIs Auth/API Keys الحالية، Resource Constraints/RLS/Queue retry، صلاحيات التعاقد، قنوات الحجز، Idempotency design، Storage Rights، ضبط Performance وموازنة Supabase. لا FastAPI ضمن التشغيل الأول.

**معلق قانونيًا/تجاريًا/تشغيليًا:** أهلية 18–20، مزود Liveness والبيانات الحساسة والبدائل، نموذج تحصيل الاشتراكات والضرائب، تحديد أول مناطق تجنيد، تفاصيل MFA وStaff Moderation، قرار صفحة تنزيل ثابتة وiOS waitlist. لا تمنع هذه التبعيات بناء أساس النظام لكنها تمنع نشر المسارات الحساسة قبل اعتمادها.

---

## 30. Architecture Decision Records — v1.4

| ID | القرار | الحالة |
|---|---|---|
| ADR-01 | Flutter Android V1 مع قابلية iOS فيما بعد | الاتجاه المعتمد |
| ADR-02 | **Supabase-only V1** (Postgres/Auth/Storage/Edge Functions/RPC/Queues/Cron) | **معتمد من Owner 18-11-2026** |
| ADR-03 | Postgres Resource Reservations atomic، الـRLS/SQL لا Flutter مصدر الحقيقة | تصميم إلزامي يحتاج PoC |
| ADR-04 | Private schemas وsecurity invoker by default، Secrets لا تُنشر في Android | إلزامي |
| ADR-05 | Boundary/DTO/Event interfaces تتيح استخراج FastAPI أو خدمة في المستقبل دون Dual writes | تصميم مستقبلي، لا Server الآن |
| ADR-06 | مراجعة Brand Trust/First Casting وProvider VerificationAdapter | P0 Safety + Legal Gate |
| ADR-07 | Policy للأعمار 18–20 أو خيار 21+ بعد Owner approval | **Open** |
| ADR-08 | اشتراكات مصدر الإيراد الأساسي المفترض؛ fee ledger/Promotions behind flags | WTP & Billing Gate |
| ADR-09 | Operations Admin Console منفصلة عن APK / No Public Web Marketplace | P0، مع اعتماد إجراءات التشغيل |
| ADR-10 | صفحة تنزيل ثابتة وiOS Waitlist فقط إذا اعتمد Owner | Open Growth |
| ADR-11 | Canonical FR→AT في PRD §18؛ لا اختبارات محلية باسم AT-01 | ملزم |

**لا يعني إقرار Supabase الاعتماد التلقائي لرسومه الفعلية أو حدود SDK أو أمن RLS؛ النسخ المثبتة وPoC شرط البدء الصحيح.**

---

## 31. تصميم Portfolio-led Conversion وBusiness Daily Value

### 31.1 اكتشاف عملي بصري

- الشاشة الرئيسية/بحث Client: `Editorial Collections → Portfolio Card → Brand/Profile → Associated Service → Branch/Mode → Availability → Booking Review`، وصور المعرض ليست feed اجتماعيًا.
- `portfolio_service_links` يسمح بعدة خدمات متناسبة فقط، ويرفض الربط بين فرع/خدمة وبراند آخر، ويشترط `rights_grant` فعالًا للنشر العام. عند عدم وجود خدمة مرتبطة، CTA = «عرض الخدمات/أعمال مشابهة» وليس «احجزي هذا اللوك».
- لا تُعلن إمكانية حجز موعد من مجرد تفاعل مع Portfolio؛ تُحسب التوافر والرسوم لحظة اختيار الفرع/المكان وتُعاد مراجعتها بعد OTP.
- العمل الناتج من Collaboration: يمر أولًا باختبار حقوق Portfolio *لكل شخص ظاهر* وحقوق المصور قبل النسخ إلى معرض براند أو موديل؛ سحب حق/بلاغ مؤثر يجمّد العرض المتأثر دون حذف دليل الموافقة.
- التنقل العربي RTL ومحتوى Editorial أصلي ومرخّص؛ لا نسخ تلقائي لأعمال Instagram دون إذن؛ لا عرض ملف Model في Client Search.

### 31.2 إجراءات Business التي تحافظ على الاستخدام

- شاشة Calendar تُظهر الحجوزات الداخلية والخارجية في timeline واحد مع source badge خفيف وإعدادات فلترة. «إضافة حجز خارجي» Action رئيسي في Overview/Calendar وليس قائمة عميقة.
- نقل Portfolio والخدمات عند onboarding بصورة مساعدة وبموافقة صريحة؛ إدخال جماعي CSV/ملف مصرح به خيار P1 إن أثبته الاختبار، دون scraping خارجي.
- سجل Client داخل tenant مع رقم/ملاحظات مخفيّة حسب RBAC؛ روابط WhatsApp يفتحها المستخدم يدويًا؛ لا توثيق مراجعة لعميلة Manual Booking.
- Insights التشغيلية: حجوزات اليوم والتأكيدات والإلغاءات، مصادر الحجز، معدل الحضور/العودة ومدة الاستجابة؛ لا تُحسب `MANUAL_EXTERNAL` ضمن Conversion الـMarketplace ولا الرسوم المدفوعة.

### 31.3 تجارب قابلية الاستخدام المقترحة

`UX-RC-01`: عميلة تجد صورة سوارية وتصل لتفاصيل الخدمة والموعد دون خيارات مضللة.

`UX-RC-02`: Makeup Artist تستقبل طلب WhatsApp وتضيفه للتقويم في خطوات قصيرة دون إنشاء Client platform account.

`UX-RC-03`: موديل تطلع على Casting وتقدم مجانًا قبل selfie؛ إذا انتقلت لتأكيد اتفاق يُظهر شرط السن/التوثيق بلغة واضحة.

`UX-RC-04`: مركز يدير ثلاث موديلز في جلسة واحدة؛ لا تنتقل شروط/أجر أو صور التحقق الخاصة بإحداهن للأخرى.

---

## 32. Monetization Domain Contracts — Subscription-first

### 32.1 Revenue sources منفصلة عن مصادر الحجز

*(Errata v1.6.1 DOC-05: العمود المرجعي الوحيد هو `service_bookings.booking_origin`؛ `booking_source_attributions` تحفظ تفاصيل اللمسات والثقة و`commission_eligible` فقط — §42.)* `booking_origin` = `MARKETPLACE_DISCOVERY/BRAND_SHARE_LINK/MANUAL_EXTERNAL/UNKNOWN` فقط. `external_channel` مطلوب فقط للـManual، و`customer_relationship` NEW/RETURNING/UNKNOWN منفصل، و`first_touch/last_touch/attribution_confidence` مع Policy Version منفصلة. `commission_eligible` نتيجة Server Policy لا سببًا ولا قيمة Client-provided.

**أهلية العمولة الأولية**: فقط Marketplace Discovery لحجز أول اكتساب مؤكد مع اتفاقية رسوم مسبقة، وقابلية نزاع وتحصل؛ لا عمولة على Share Link أو Manual أو Unknown أو Returning بدون اكتساب جديد. `MARKETPLACE_COMMISSION` Flag = OFF افتراضيًا في V1. `fee_ledger` P1 لا يخلق Revenue من GMV خارجي غير محصل.

### 32.2 Plans وEntitlements

P0: `pricing_plans`, `plan_entitlements`, `subscription_states`, `trial_expires_at`, `promotion_grants`, `feature_flags`; الفصل بين Free Promotional Grants وPaid Subscription إلزامي؛ لا حذف اتفاق/CRM/حقوق عند انتهاء الاشتراك. P1: بيع رقمي فعلي عبر مسار فوترة معتمد Play Policy/Tax، مع Server Verification/Restore/Refund وAccounting. `PAID_SUBSCRIPTIONS` = OFF إلى حين توقيع القرار؛ لا إظهار Paywall مدفوع غير قابل للعمل.

أرقام 299–399 EGP للـMakeup Artist و599–899 EGP للـCenter افتراضات تسعير، **وليست عقودًا**؛ Base Case يعتمد فقط على Paid Subscriptions الفعلية، ويحسب الضرائب وتكلفة الدعم والرسائل وCAC القابل للاسترداد.

### 32.3 Feature Flags وأحداث التحليلات

`subscription_trial_started`, `subscription_paid_confirmed`, `booking_marketplace_attribution_locked`, `portfolio_to_booking_intent`, `booking_completed`, `casting_applied`, `agreement_confirmed`, `deliverable_fulfilled`، كلها بأسماء/IDs ثابتة ومشاركة PII منخفضة. لا تصدر أنظمة التحليل أرقامًا حساسة عن الصور/المدفوعات/الهواتف.

---

## 33. Age, Biometrics, Contractual Safety — Legal Gate v1.4

- مصر سوق الإطلاق. لا تعتبر Supabase Auth/OTP إثباتًا للعمر، ولا Liveness إثبات هوية حكومية/سن قانوني.
- `adult_declaration` يتيح التسجيل المقصود 18+؛ تأكيد الاتفاق التجاري للأعمار 18–20 معلّق على رأي قانوني مكتوب أو اعتماد سياسة 21+ صراحةً.
- `VerificationAdapter` يصدر `assurance_level/method/provider/expiry/status`، ويمنع Confirm عندما لا يحقق المستوى المطلوب للحالة. المراجعة اليدوية لا تسقط متطلبات PDPL/التحقق أو النقل والحذف.
- `verification_checks` تخزن نتيجة غير بيومترية قابلة للتدقيق ولا تخزن raw selfie في public storage؛ مراجعة اختيار مزود مستضافة خارج مصر يحتاج أسس نقل ومعالجة ملائمة.
- `brand_trust_status` مستقل، وتوقيع الممثل يحتاج Membership+Capability مع مراجعة أول Casting. لا يُسمح للمالك بمراجعة بلاغ يخصه أو تجاوز صلاحية من طرف Flutter.
- حقوق Portfolio/Social/Paid Ads/Commercial منفصلة حتى في TFP؛ استخدام مدفوع وإعلاني Off افتراضيًا، والتراجع/الإزالة حسب سياسة الحقوق.
- أي مشكلة حاسمة في السن أو الامتثال تؤجل **التأكيد** لا تُحل بتفعيل flag مخفي يسمح بإتمام اتفاق غير صالح.

---

## 34. مصر: خطة الوصول للسوق وتجارب ما قبل إطلاق Android العام

| فترة عمل تجريبية | المهمة | شرط المراجعة |
|---|---|---|
| Discovery قبل التعاقد الكبير | 30–50 مقابلة مهنيين + نماذج عميلات وموديلز + اختبار Prototype/التسعير | إثبات مشكلة حقيقية واستخدام أسبوعي واهتمام جاد بالدفع |
| Early Beta مغلقة | 50–70 Professional و100–150 Model مع إدخال Portfolio وتقويم وحجوزات خارجية | اكتمال الحسابات واستمرارية الحجز/الاتفاق |
| Beta موسعة قبل العام | 150+ Professional و300+ Model و30–50 فرص تعاون حقيقية/مُجرَّبة | أمان وجودة السيولة المحلية، لا أرقام بروفايلات فارغة |
| أسبوع اختبار/قرار النشر | Qualified Booking Conversion ≥10%، Weekly Brand Return ≥60–70%، Crash-free ≥99.5%، دون P0/P1 double-booking/privacy | Gate فريق المنتج/الأمان/التشغيل |
| التسويق العام بعد الإطلاق | Cluster شرقي Greater Cairo أولًا، غربها ثم الإسكندرية عند وجود retention/cac جيدين | لا تنتقل لمدينة جديدة بناء على installs فقط |

*(Errata v1.6.1 DOC-04: أرقام Conversion/Return في الجدول أعلاه فرضيات Pilot وليست بوابات إطلاق؛ بوابات الإطلاق التقنية في `docs/implementation/milestones-and-release-gates.md` — §42.)* التقديرات تمثل **سقفًا/هدفًا تجريبيًا وليس التزامًا تعاقديًا**؛ المعايير المتعلقة بالسلامة والتكامل لا يتم إسقاطها إذا لم يتحقق الهدف التجاري. **التقديرات المالية والزمنية القديمة أصبحت deprecated ولا يمكن استخدامها كميزانية أو موعد.** يطلب إعداد WBS وقائمة تكاليف خارجية و3 سيناريوهات كما في PRD v1.4 §27، مع عزل P0/P1 وعروض أسعار فعلية وإثبات WTP. كل ذلك مشروط بمقابلات/بيانات ميدانية وعروض أسعار فعلية.

---

## 35. الإحالة الوحيدة إلى مصفوفة FR→AT — لا إعادة تعريف للـAT

**المصفوفة المرجعية الوحيدة** موجودة في `Beauty_Marketplace_PRD_v1.4_IMPLEMENTATION_READY.md` **§18**، وتضم **AT-01..AT-63** وتم ربط كل متطلب مرقم من FR. هذه الوثيقة تقبل نفس أسماء AT وFR؛ لا تنشئ `V12-AT-*` أو `V13-AT-*` محلية، ولا تحوّل `FR-BO10` إلى مصدر حجز مختلف.

**مخرجات قبول الـTech Lead المقابلة للمصفوفة:**

1. SQL migrations + seed/data fixtures + schema versioning.
2. Test Suite pgTAP للـRLS/Database constraints وتحقق `security_invoker`.
3. Concurrency Race Tests للحجز الواحد والمتعدد والتعاون متعدد الموديلز.
4. Edge Integration Tests للـJWT/Idempotency/Provider Webhooks/Feature Flags.
5. Android E2E tests لكل فئة، وManual Bookings/Portfolio-led flow/Casting/Privacy.
6. Incident Playbooks/Admin Recovery/Backup Restore، مع إشارات تحقق تشغيلية لا مجرد Screenshots.

**العناصر التي تحتاج توقيعًا ولا يجوز فرض قيمها من هذه المسودة:** Policy 18–20، مزود/بديل التحقق، قناة اشتراكات رقمية، مدد review/hold، عمليات Admin منفصلة/معايير المشرفين، صفحة تنزيل ثابتة اختيارية.

---

## 36. مراجع معمارية وتشغيلية — راجع الإصدارات قبل التنفيذ

### وثائق المنتج والسوق

- `Beauty_Marketplace_PRD_v1.4_IMPLEMENTATION_READY.md` (مصدر FR/Enums/AT الوحيد).
- دراسة جدوى مصرية لـBeauty Services Marketplace — 17 نوفمبر 2026 (سيناريوهات وليست التزامات مالية؛ المستند الأصلي غير موجود ضمن ملفات المستودع ويجب توفيره للتحقق).
- المنافسة: https://www.fresha.com/pricing ، https://beautyspace.io/ ، https://lyora.beauty/ ، https://vuryapp.com/ .
- حماية البيانات المصرية: قانون 151 لسنة 2020 واللائحة التنفيذية؛ مراجعة محامٍ محلي مطلوبة. القانون المدني المصري وأهلية الاتفاقات.
- Google Play Billing: https://support.google.com/googleplay/android-developer/answer/10281818?hl=en .

### Supabase — مراجع رسمية تمت مراجعتها في 18 نوفمبر 2026

- Changelog / breaking changes: https://supabase.com/changelog?types=breaking-change (توجد تحديثات Flutter SDK وData API؛ يجب تثبيت SDK/API keys قبل الكود).
- Auth/OTP: https://supabase.com/docs/guides/auth/phone-login .
- RLS: https://supabase.com/docs/guides/database/postgres/row-level-security .
- API Security: https://supabase.com/docs/guides/api/securing-your-api .
- Database functions/Invoker: https://supabase.com/docs/guides/database/functions .
- Edge Functions: https://supabase.com/docs/guides/functions وLimits: https://supabase.com/docs/guides/functions/limits .
- Queues: https://supabase.com/docs/guides/queues ؛ Cron: https://supabase.com/docs/guides/cron .
- Backups/PITR: https://supabase.com/docs/guides/platform/backups .
- Secrets/Key rotation: https://supabase.com/docs/guides/functions/secrets .

**هذه وثيقة تصميم، وليست SQL قابلًا للتشغيل؛ يجب التحقق من API versions ومتطلبات البلد/مزود OTP وكل Security Checklist قبل الإطلاق.**

---


---

## 37. قواعد توافق مراجع الإصدار — v1.6

1. أي نص تاريخي بقي في تفاصيل التصميم يصف `agreement_status` بأنه `SESSION_COMPLETED` أو `FULFILLED` لا يعمل به؛ **PRD v1.4 §9.7** وDesign v1.6 §§7,12,21.5 هما المرجع.
2. أي وصف قديم `branch_capacity + service_capacity` كمحركين مستقلين ملغى؛ مصدر الحقيقة الوحيد `ResourceReservation` وفق §6/7/12.
3. لا يحق لـ`Flutter` إرسال أمر تعديل حالة بنجاح إلا عبر Edge Function/SQL RPC المفوض المعتمد؛ لا Backend خارجي مستقل في الإصدار الأول.
4. اختبار انطلاق Features P1 يكون عند فتح Flags وإثبات سياسة الدفع؛ لا تُفسر أهداف نموذج البحث كأرباح مؤكدة.
5. النقاط القانونية والتجارية المعلّقة موثقة بصراحة؛ لا يعني التوحيد المعماري أن المنتج جاهز للإنتاج بدون موافقات.

---



## 38. Retention Domain — Rebook & Re-engagement [V1 P0 / optional P1]

### 38.1 ترابط الوظائف مع الدومينات القائمة

```text
Client saved look / completed booking
   -> retention.rebookService (Edge)
   -> validate active branch_service + current price/policy + availability
   -> present current quote and let Client choose a slot, then booking.request
   -> apply current policy (REQUESTED, AWAITING_DEPOSIT or atomic CONFIRMED)
   -> emit rebook_service_confirmed only on actual confirmation of this new booking

Completed collaboration with same parties
   -> retention.rebookCollaboration (Edge)
   -> NEW collaboration_session + invitations + individual agreement draft
   -> new approvals / new usage-rights version / capacity checks
   -> confirmation only after verification & eligibility gates
```

- لا يُعاد استخدام توقيع أو إذن صورة من Collaboration سابقة؛ تُنقل **اقتراحات حقول غير ملزمة فقط** إلى Draft جديدة.
- Portfolio saves لا تنسخ ملكية المحتوى ولا تفتح دليل Model لعميلة؛ عند حذف/سحب الحق يظهر عنصر غير متاح بدل صورة خاصة.
- أساس Dashboard المستمر هو العمل الجاري: مواعيد/طلبات/عروض/تسليمات؛ لا يُصنع Feed بلا محتوى حقيقي.
- محرك التذكيرات يستخدم أحداث Domain Outbox وQueues/Cron، مع `engagement_preferences`, `marketing_consent`, `quiet_hours`, `last_sent_at`, `dedupe_key`, `send_budget`؛ الرسائل المعاملية والأمنية منفصلة عن التسويق. تنفيذ WhatsApp الفعلي ما زال user initiated فقط.

### 38.2 جداول وعقود إضافية مقترحة

| الجدول/الكيان | الغرض | RLS/سياسة |
|---|---|---|
| `user_saves` | Saved Looks/Brands ضمن دور صاحب الحساب | Read/Write للمالك؛ حماية Model Directory |
| `rebook_source_links` | ربط طلب إعادة جديد بسجل سابق دون نسب عمولة وهمي | لا كشف CRM طرف ثالث؛ UUID غير قابل للتخمين |
| `engagement_preferences` | Channels, marketing opt-in, frequency/quiet hours | مالك الحساب + Audited Admin محدود |
| `retention_event_facts` | حقائق Cohorts غير حساسة، deduped | لا Client-side write للحقائق المالية/العقود |
| `campaign_attributions` | Source/campaign/claim/activation events | لا رقم هاتف واضح في analytics؛ tenant isolation |

**Edge commands:** `retention.rebookService`, `retention.rebookCollaboration`, `portfolio.save`, `retention.updatePreferences`. تعتمد على RPCs Domain الحالية لتأكيد الحجز/الاتفاق. لا تتجاوز الحماية بسبب `source_booking_id`.

### 38.3 تعريف مؤشرات BI

يفصل Activity Window بحسب الدور، ويحسب `weekly_active_professional` فقط إذا نفذ Actor أمرًا مفيدًا. كما يفصل `free_grant`, `trial`, `paid subscription`, و`baseline free` في Cohort metrics؛ لا يساوي مجرد فتح التطبيق أو قبول دعوة بالـRetention أو الإيراد.

---

## 39. Internal Admin & Growth Console — Detailed Supabase Contract [V1 P0]
**Platform Owner Admin فقط — ليس Dashboard لبراند المستخدم.** Web app داخلية مستقلة بنفس Supabase Backend، بدون Web Marketplace عام. كل عمل يحتاج MFA وactive `admin_staff_memberships`, scoped checks in Edge/RPC, audit and reason code؛ لا Secrets في المتصفح.

### 39.1 V1 P0 surface — small but operational

| Admin surface | V1 P0 operations | P1 deferred |
|---|---|---|
| Owner Overview | accounts by role, pending reports/first Castings, OTP/Queue error summary, active/expiring grants | Advanced Financial BI / custom analytics |
| Users & Account 360 | search, view privacy-scoped account, restrict/suspend, appeal, restore with guard/audit | Bulk segmentation and account automation |
| Safety / Casting | first casting manual review, reports, takedowns, rights issue routing | Automated risk scoring/complex workflow |
| CMS Basic | content owned/licensed by platform; simple banner/category/editorial collection Draft→Published→Archived + Android preview | approval chains/scheduling/editorial versioning |
| Founder Invites | issue/revoke limited codes or links, count claimed/activated | full Campaign Builder, targeting, budget automation |
| Pro Grants | grant/extend/revoke individual brand benefit with expiry and logged reason | bulk grants, delegated growth approvals, entitlement cache |
| System & Audit | role checks, MFA, audit history, health and rollback-safe flags | SSO advanced enterprise integration / policy orchestration |

**Admin Roles:** P0 = `OWNER_SUPERADMIN` (the platform founder/operator) + `TRUST_SAFETY` (delegated risk handling). Sensitive recovery requires a second authorized reviewer independent of the requester and target. If unavailable, keep the case pending with Operations. Platform Owner can manage **the entire platform through authorized workflows**, not by direct SQL editing. Trust Safety has no marketing grant or payment/rights-rewrite capabilities. `CONTENT_MANAGER/GROWTH_MARKETER/SUPPORT/FINANCE_READ` are P1 designs only. `Business Owner`, `Branch Manager`, `Model`, `Client` never see this console.

### 39.2 Supabase tables, sources and privileges

| Table | V1/P1 | Operational notes |
|---|---|---|
| `admin_staff_memberships`, `admin_permission_grants` | P0 | membership active check + MFA; staff roles are not user_meta; support revocation |
| `editorial_collections`, `editorial_items` | P0 | draft/published/archived, clear image rights, owner-only publish |
| `campaign_invites` | P0 | token hash, seat limit, expires_at, revocation and optional batch ID |
| `campaign_invite_claims` | P0 | One claim per invite and verified actor. Under the invite lock, check expiry, revocation and remaining seats before inserting. A retry returns the existing claim. |
| `promotion_grants` | P0 | `BRAND` eligible / limited `USER` role-perk; versioned bundle, grant source, start/end, reason, actor |
| `audit_events`, `moderation_cases`, `content_reports` | P0 | append-only events, dispute evidence, least-privilege view |
| `pricing_plans`, `plan_entitlements`, `subscription_states`, `feature_flags` | P0 schema / guarded view | no paid-charge inferred from a grant |
| `growth_campaigns`, `admin_action_requests`, `notification_campaign_jobs` | P1 | rich campaign automation and multi-step approvals excluded from P0 |
| `effective_entitlement_cache` | P1 optional | cannot become source of truth; no need for grant expiry correctness |

**Security design:** frontend uses publishable key + actor JWT. Edge verifies the JWT and derives actor, aal and verified MFA time, then sets them transaction-locally on the same pooled connection as the command. SQL fails closed on missing context and checks current permission and required MFA freshness; request body claims and session-scoped pooled state are never trusted (ADR-17). Direct Data API RLS uses verified JWT context. RLS for every exposed table; secure views via `security_invoker` when available. Any narrowly permitted `SECURITY DEFINER` routine lives in a non-exposed schema, with explicit search_path, restricted schema usage and execute grants, and actor/scope checks; none resides in exposed `public`. No public direct write to `promotion_grants` or moderation/admin tables.

### 39.3 Effective entitlements and beta benefit matrix

- `Pro` must resolve to a **versioned `benefit_bundle_id`** before any active grant; PRD v1.4 §33.3 contains the **illustrative beta limits**, not approved prices: Portfolio 12 vs 60 images, Center branches 2 vs 5, Managers 1 vs 5, Casting publishes 2 vs 10 monthly, basic vs expanded Insights. Actual values require owner approval before public promise. These limits must be tested in staging.
- `grant_status`, `starts_at`, `expires_at` enforced in SQL based on server clock each gated operation; Cron only handles reminders/cleanup, not expiry truth. `paid verified > valid promotional grant > baseline`, without stacking grants, and without bypassing verification/legal/RLS rules.
- Expiration stops creating **new over-limit actions**; never delete an existing branch/media/booking/agreement or prevent reporting/access to rights. Existing appointments stay intact. Grant no charge, no conversion to paid subscription, not recognized as MRR.
- Do not grant `Professional Pro` as a UI label to Client/Model. Non-brand benefit must be role-appropriate, separately gated, and not imply Model Directory permissions.

### 39.4 Founding Professionals — minimal P0 journey

```text
Owner creates single-use/multi-seat limited founder invite batch
  -> optional 30/60-day Pro promotion or selected 90-day partner example
  -> prospective Makeup Artist / Beauty Center self-registers via OTP
  -> founder.claimInvite records one claim for the verified actor
  -> eligibility, brand trust and profile-completion checks
  -> Owner issues grant to eligible BRAND using admin.grantPromo
  -> RPC persists grant + audit + outbox atomically
  -> professional sees versioned benefits / expiry in Android
  -> usage measured from meaningful activities and invite counts
  -> expiry to Free with notice; no auto-charge/no silent deletion
```

**If billing remains OFF:** run explicitly free pilot, record WTP signals separately, offer baseline Free or a transparent individually approved extension. Do not claim trial-to-paid conversion or require purchase from a nonexistent checkout. Before *paid* rollout approve prices, taxes and compliant digital-subscription purchase path; unresolved Google Play Billing applicability requires documented review.

**No bulk grants in P0**; Owner manual grants must include scope, reason, idempotency_key, and expiry. Sensitive account restores/rights issues use defined independent review; owner cannot silently edit signed terms, verification conclusions or payment records.

### 39.5 Analytics and engagement boundaries

- P0: accounts active by role, invitation issue/claim/activation counts, grants active/expiring, action-based weekly retention, alerts, first booking/casting. Never call free grants MRR.
- P0: safe transactional notification preferences, quiet hours, opt-out for marketing; sender does not receive raw Model biometric or unrelated business CRM data.
- P1: marketing campaigns, scheduled messages, segmentation/cohorts, multi-role staff, financial dashboards and bulk campaign tools.
- Every Admin page includes safe search, empty/loading/error, confirmation, reason on destructive actions, audit timeline, and permission denied. Strongly distinguish actions from read-only audit facts.

## 40. Beauty Commerce Boundary — Post-V1 ONLY [P2]

### 40.1 No-Shop guarantee in current Android build

No `shop`, `sell-products`, product checkout, merchant order, payout/refund/shipping pages, or product listing feed in V1. Only scope guard `FR-SC01` and test `AT-63` live in PRD; `EC-01..EC-08` are documented in `Beauty_Commerce_Post_V1_Roadmap.md`. Product sales are not part of the original beauty service portfolio. Keep product supply/commerce work in a separate future epic with standalone legal, payment, and operational go/no-go.

### 40.2 Future Domain split

```text
V1: beauty_services.* + bookings.* + collaborations.* + identity.*
Future release: commerce.catalog.* + commerce.sellers.* + commerce.inventory.*
              + commerce.orders.* + commerce.payments.* + commerce.fulfillment.*
```

- No shared `service_bookings` table for orders; physical product refunds/payouts are separate from outside-app beauty deposits and individual TFP collaboration money events.
- seller KYB, lawful listings and regulatory evidence for cosmetics, inventory, physical goods delivery, returns, consumer complaints, escrow/settlement needs, and margin economics **must be evaluated then**.
- Seller is a capability on a verified identity/business, not an additional public role required to use the current Android app.
- A future `Look -> Products Used` link is editorial/commercially labeled and rights-aware, with neither invented product claims nor automatic paid ad rights.

### 40.3 Scalability path with Supabase-only V1

Leave contracts modular enough to migrate Commerce to a service later, but do not deploy Commerce tables/functions or choose a payment/shipping vendor until launch decision. Old V1 services remain intact; Commerce access scopes and quotas must be separate. Supabase remains source of truth in V1.

---

## 41. Test Mapping & ADR Updates for v1.6
**Single canonical PRD v1.4 §18 registry = `AT-01..AT-63`.** No separate tests or duplicate names in Design. Previous `AT-64` is future roadmap only and removed from V1 AT registry.

| Design Area | PRD Requirements | PRD AT |
|---|---|---|
| Rebook Service/Client, Save | FR-RT01, FR-RT03, FR-D07 | AT-51 |
| Rebook Collaboration / New Rights | FR-RT02 | AT-52 |
| Daily dashboard / Preferences / Role retention | FR-RT04..FR-RT10, FR-C03 | AT-53..AT-56 |
| Admin Ownership / Staff / Audit | FR-A11, FR-A12, FR-A19, FR-A25 | AT-57 |
| Basic CMS / Moderation / Safe Flags | FR-A13, FR-A14, FR-A21 | AT-58 |
| Founder Invite / Single Pro Grant / Expiration | FR-A15..FR-A18, FR-A24 | AT-59, AT-60, AT-62 |
| Founder basic counts P0 / Advanced Campaigns P1 | FR-A15, FR-A20, FR-A22, FR-A23 | AT-61 |
| Commerce Exclusion in V1 | FR-SC01 | AT-63 |

**Unique ADR IDs:** ADR-01…ADR-11 appear once in §30; ADR-12…ADR-15 are new decisions below. Do not create an additional competing ADR ledger.

**ADR-12 — V1 retention:** rebook, saves and shared action dashboard; meaningful usage is measured, not forced off-platform penalties.

**ADR-13 — Platform Owner Admin minimal:** Owner/Trust Safety P0, basic licensed CMS, manual founder invites and single-target Pro grants, MFA and audit; advanced marketing and staff roles P1.

**ADR-14 — Beauty Commerce deferred:** no merchant, checkout, shipping or product data in V1; roadmap document `Beauty_Commerce_Post_V1_Roadmap.md` only.

**ADR-15 — Paid/Trial/Promo separated:** a free promotional grant is a versioned entitlement and never auto-renews to a paid plan or contributes to MRR. Billing/WTP decision gate before first actual paid purchase.

**بوابات التنفيذ.** ينتج الفريق في مرحلة التأسيس ERD ومصفوفة الصلاحيات وPoC للحجز وRLS والإدارة. تتطلب تجربة التعاون الفعلية اعتماد سياسة الأهلية والخصوصية ومزود التحقق. يسبق إطلاق عرض المؤسسين اعتماد مزايا المنحة، ويسبق البيع اعتماد التسعير والفوترة والضرائب. يعتمد المالك WBS وتقدير التكلفة ومدة التمويل قبل الالتزام بالميزانية.

---

## 42. Errata v1.6.1 — Implementation Alignment (20 Nov 2026)

From `docs/audit/documentation-audit.md`. PRD v1.4 (with Errata v1.4.1 §36) remains the functional authority. No ADR-01…ADR-15 decision is changed; ADR-16 onward continue the same ledger in `docs/architecture/architecture-decisions.md`.

| ID | Alignment |
|---|---|
| DOC-01 | §5.1: verified ratings are not a V1 Discovery filter (PRD FR-D06). |
| DOC-05 | §12.1/§32.1: `service_bookings.booking_origin` is canonical and immutable; `booking_source_attributions` holds touch details only. |
| DOC-06 | §12: `customer_relationship` is a column on `service_bookings`; `customer_relationship_snapshots` is not created in V1. |
| DOC-07, DOC-21…DOC-25 | §12 table set is completed by `docs/architecture/data-dictionary.md` (adds idempotency, rate limits, user blocks, phone-share consents, ownership recovery, benefit bundles, areas, categories, share links, review responses, app config, eligibility policies, legal documents; defines `resource_capacity_rules`; places deposit status in `booking_deposits`; keeps `portfolio_items` and `model_portfolio_items` separate). |
| DOC-04 | §34: commercial thresholds are pilot hypotheses, not release gates. |
| DOC-09…DOC-16 | Transition tables required by §25.4 item 2 are in `docs/architecture/state-machines.md`. |
| DOC-26…DOC-30 | Command execution path, admin stack/auth, link domain, and location model are ADR-17…ADR-23. |
| §13 registry | Commands needed for P0 but missing from the registry are listed (marked "added v1.4.1") in `docs/architecture/system-architecture.md` §2. |

**نهاية وثيقة System Design v1.6 (مع Errata v1.6.1) — 19/20 نوفمبر 2026؛ Supabase-only V1، Retention/Admin Growth P0، Beauty Commerce مؤجل، Legal/Billing approvals معلّقة.**

