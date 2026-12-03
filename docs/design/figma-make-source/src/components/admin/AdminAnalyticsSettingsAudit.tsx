import React, { useState } from "react";
import {
  Activity,
  Bell,
  Check,
  Database,
  FileText,
  KeyRound,
  Lock,
  Plus,
  Search,
  Send,
  Shield,
  ShieldAlert,
  ShieldCheck,
  Sliders,
  TrendingUp,
  UserPlus,
  X,
} from "lucide-react";
import { ADMIN_ROLE_META } from "../../data/adminAndRetentionData";
import { usePrototype } from "../../store/PrototypeContext";
import { AdminStaffRole } from "../../types/prototype";
import { Button, FilterChip, formatEgp } from "../ui/DesignSystem";

// ——— SECTION 10: ANALYTICS & RETENTION BI DASHBOARD ———
export const AdminAnalyticsSection: React.FC = () => {
  const { growthCampaigns, promotionalGrants } = usePrototype();
  const [roleFilter, setRoleFilter] = useState<string>("all");
  const [campaignFilter, setCampaignFilter] = useState<string>("all");

  const cohorts = [
    {
      roleId: "makeup_artist",
      roleLabel: "خبيرات المكياج (Makeup Artists)",
      campaign: "cmp-founding-pros-90",
      activated: 24,
      week1Meaningful: "٨٨٪",
      day30Meaningful: "٧٩٪",
      rebookOrRepeatRate: "٣٤٪ إعادة حجز عميلة",
      meaningfulActionDef: "إضافة موعد يدوي / نشر عمل بالمعرض / قبول حجز أو تعاون",
    },
    {
      roleId: "beauty_center",
      roleLabel: "البيوتي سنترز متعددة الفروع",
      campaign: "cmp-founding-pros-90",
      activated: 9,
      week1Meaningful: "٩١٪",
      day30Meaningful: "٨٤٪",
      rebookOrRepeatRate: "٣٨٪ عميلات عائدات عبر الفروع",
      meaningfulActionDef: "إدارة تقويم فرع / تأكيد عربون / جلسة تعاون",
    },
    {
      roleId: "model",
      roleLabel: "الموديلز المحترفات (١٨+)",
      campaign: "cmp-model-launch-60",
      activated: 22,
      week1Meaningful: "٨٢٪",
      day30Meaningful: "٧٣٪",
      rebookOrRepeatRate: "٢٧٪ دعوة تعاون متكرر بعقد جديد",
      meaningfulActionDef: "تقديم على فرصة / اعتماد اتفاق مستقل / تأكيد مخرجات",
    },
    {
      roleId: "client",
      roleLabel: "العميلات (Service Marketplace)",
      campaign: "organic",
      activated: 410,
      week1Meaningful: "٦٤٪",
      day30Meaningful: "٤٢٪",
      rebookOrRepeatRate: "٣١٪ إعادة حجز خلال ٦٠ يوماً",
      meaningfulActionDef: "حفظ إطلالة مرتبطة بخدمة / إتمام حجز أو إعادة حجز",
    },
  ].filter((c) => {
    if (roleFilter !== "all" && c.roleId !== roleFilter) return false;
    if (campaignFilter !== "all" && c.campaign !== campaignFilter) return false;
    return true;
  });

  return (
    <div className="space-y-6">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <div className="flex items-center gap-2 mb-1">
              <span className="px-2.5 py-0.5 rounded-full bg-[#FAF1E4] border border-[#94601E]/30 text-[#94601E] text-[11px] font-semibold">
                DEMO ANALYTICS • بيانات محاكاة مفصولة عن القياس الفعلي
              </span>
              <span className="px-2.5 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[11px] font-medium">
                لا إرسال لبيانات شخصية PII إلى التحليلات
              </span>
            </div>
            <h2 className="font-editorial text-[25px] font-bold text-[#262124]">
              تحليلات الاستقطاب، التفاعل الحقيقي، والاحتفاظ (Retention Cohorts)
            </h2>
            <p className="text-[12.5px] text-[#6E6268]">
              لا نخلط مجرد فتح التطبيق بالتفاعل المفيد، ولا نحتسب منح Pro المجانية ضمن الإيرادات
              المدفوعة (MRR).
            </p>
          </div>
        </div>

        {/* Role & Campaign Filters */}
        <div className="flex flex-wrap items-center justify-between gap-3 pt-2 border-t border-[#DFD2CB]">
          <div className="flex items-center gap-1.5 flex-wrap">
            {[
              { id: "all", label: "كل الأدوار الأربعة" },
              { id: "makeup_artist", label: "خبيرات المكياج" },
              { id: "beauty_center", label: "البيوتي سنترز" },
              { id: "model", label: "الموديلز" },
              { id: "client", label: "العميلات" },
            ].map((r) => (
              <FilterChip
                key={r.id}
                label={r.label}
                active={roleFilter === r.id}
                onClick={() => setRoleFilter(r.id)}
              />
            ))}
          </div>

          <select
            value={campaignFilter}
            onChange={(e) => setCampaignFilter(e.target.value)}
            className="min-h-[38px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12px] font-medium"
          >
            <option value="all">كل مصادر الاستقطاب والحملات</option>
            {growthCampaigns.map((c) => (
              <option key={c.id} value={c.id}>
                حملة: {c.name}
              </option>
            ))}
            <option value="organic">اكتساب عضوي مباشر</option>
          </select>
        </div>
      </div>

      {/* Acquisition -> Activation -> Week-4 -> Paid Funnel */}
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <h3 className="text-[16px] font-bold text-[#262124]">
          ١. قمع الاستقطاب والتفعيل لبرنامج المحترفين المؤسسين (Acquisition & Activation Funnel)
        </h3>
        <div className="grid grid-cols-2 md:grid-cols-6 gap-2.5">
          {[
            { step: "١. دعوات صادرة", val: "137", pct: "١٠٠٪", note: "روابط مشفرة" },
            { step: "٢. تسجيل بـ OTP", val: "86", pct: "٦٣٪", note: "هاتف موثق" },
            { step: "٣. إكمال الملف", val: "71", pct: "٥٢٪", note: "خدمات + أعمال" },
            { step: "٤. محترفون مفعلون", val: "67", pct: "٤٩٪", note: "أول إجراء مفيد" },
            { step: "٥. نشط في الأسبوع ٤", val: "53", pct: "٧٩٪ من المفعلين", note: "عودة حقيقية" },
            { step: "٦. اشتراك مدفوع", val: "0", pct: "بانتظار الفوترة", note: "منفصل عن المنح" },
          ].map((f) => (
            <div
              key={f.step}
              className="p-3.5 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-1 text-center"
            >
              <p className="text-[11px] font-semibold text-[#6E6268]">{f.step}</p>
              <p className="text-[22px] font-bold text-[#2B2028] tabular-nums">{f.val}</p>
              <p className="text-[11px] font-semibold text-[#AA8065]">{f.pct}</p>
              <p className="text-[10px] text-[#6E6268]">{f.note}</p>
            </div>
          ))}
        </div>
      </div>

      {/* Role Retention Cohorts Table */}
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <h3 className="text-[16px] font-bold text-[#262124]">
          ٢. مصفوفة الاحتفاظ والأفعال المفيدة حسب الدور (Meaningful Retention Cohorts)
        </h3>
        <div className="overflow-x-auto rounded-2xl border border-[#DFD2CB]">
          <table className="w-full text-right text-[12.5px]">
            <thead className="bg-[#F7F3EF] text-[#2B2028] border-b border-[#DFD2CB]">
              <tr>
                <th className="py-3 px-4">شريحة الدور</th>
                <th className="py-3 px-3">حجم الكوهورت</th>
                <th className="py-3 px-3">احتفاظ ٧ أيام</th>
                <th className="py-3 px-3">احتفاظ ٣٠ يوماً</th>
                <th className="py-3 px-3">معدل إعادة الحجز / التعاون</th>
                <th className="py-3 px-3">معيار الحدث المفيد المعتمد (وليس فتح التطبيق)</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#DFD2CB]/60">
              {cohorts.map((row) => (
                <tr key={row.roleId} className="hover:bg-[#F7F3EF]/50">
                  <td className="py-3.5 px-4 font-bold text-[#262124]">{row.roleLabel}</td>
                  <td className="py-3.5 px-3 font-mono font-semibold">{row.activated}</td>
                  <td className="py-3.5 px-3 font-bold text-[#2C6650]">{row.week1Meaningful}</td>
                  <td className="py-3.5 px-3 font-bold text-[#2B2028]">{row.day30Meaningful}</td>
                  <td className="py-3.5 px-3 text-[#AA8065] font-semibold">
                    {row.rebookOrRepeatRate}
                  </td>
                  <td className="py-3.5 px-3 text-[11.5px] text-[#6E6268]">
                    {row.meaningfulActionDef}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* Monetization Integrity Summary */}
      <div className="grid md:grid-cols-3 gap-4">
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-1">
          <span className="text-[11px] font-semibold text-[#2C6650]">إشتراكات مدفوعة موثقة</span>
          <p className="text-[24px] font-bold text-[#262124] tabular-nums">٠ ج.م (٠ مشترك)</p>
          <p className="text-[11px] text-[#6E6268]">قناة Google Play Billing قيد الاعتماد</p>
        </div>
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-1">
          <span className="text-[11px] font-semibold text-[#AA8065]">
            منح ترويجية نشطة (غير مدفوعة)
          </span>
          <p className="text-[24px] font-bold text-[#2B2028] tabular-nums">
            {
              promotionalGrants.filter((g) => g.status === "ACTIVE" || g.status === "EXPIRING_SOON")
                .length
            }{" "}
            منح
          </p>
          <p className="text-[11px] text-[#6E6268]">لا تُسجل كإيرادات ولا تتحول لدفع تلقائي</p>
        </div>
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-1">
          <span className="text-[11px] font-semibold text-[#8D545A]">
            تحويل حجز من الإطلالات المحفوظة
          </span>
          <p className="text-[24px] font-bold text-[#2B2028] tabular-nums">١٨.٤٪</p>
          <p className="text-[11px] text-[#6E6268]">نسبة Saved Look → طلب حجز خدمة نشطة</p>
        </div>
      </div>
    </div>
  );
};

// ——— SECTION 11: NOTIFICATIONS & RE-ENGAGEMENT MANAGEMENT ———
export const AdminNotificationsSection: React.FC = () => {
  const { notificationJobs, scheduleNotificationJob, showToast } = usePrototype();

  const [msgTitle, setMsgTitle] = useState("تذكير موسمي هادئ بحجوزات خطوبة ديسمبر");
  const [msgSegment, setMsgSegment] = useState(
    "عميلات بالقاهرة الكبرى بموافقة تسويق صريحة (Opt-in)",
  );
  const [msgBody, setMsgBody] = useState(
    "إطلالات خطوبة وسواريه جديدة من البراندات المحفوظة في قائمتكِ — استعرضي التوافر والأسعار الحالية متى شئتِ.",
  );
  const [dryRunResult, setDryRunResult] = useState<string | null>(null);

  return (
    <div className="space-y-5">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-2">
        <h2 className="font-editorial text-[25px] font-bold text-[#262124]">
          إدارة الإشعارات، رسائل العودة، وضوابط عدم الإزعاج
        </h2>
        <p className="text-[12.5px] text-[#6E6268]">
          فصل كامل بين القوالب التشغيلية (المواعيد والأمان) والرسائل التسويقية الخاضعة للموافقة
          الصريحة وساعات الهدوء وسقف التكرار. يُمنع إرسال رسائل جماعية لأرقام واتساب الشخصية.
        </p>
      </div>

      <div className="grid lg:grid-cols-12 gap-5">
        <div className="lg:col-span-5 bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-3.5">
          <h3 className="text-[15.5px] font-bold text-[#2B2028]">
            منشئ إشعار حملة مضبوط (مع فحص Dry-Run)
          </h3>
          <div className="space-y-1">
            <label className="text-[11.5px] font-semibold">عنوان الرسالة</label>
            <input
              type="text"
              value={msgTitle}
              onChange={(e) => setMsgTitle(e.target.value)}
              className="w-full min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
            />
          </div>
          <div className="space-y-1">
            <label className="text-[11.5px] font-semibold">شريحة الاستهداف المؤهلة</label>
            <input
              type="text"
              value={msgSegment}
              onChange={(e) => setMsgSegment(e.target.value)}
              className="w-full min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
            />
          </div>
          <div className="space-y-1">
            <label className="text-[11.5px] font-semibold">نص الإشعار (معاينة FCM)</label>
            <textarea
              rows={3}
              value={msgBody}
              onChange={(e) => setMsgBody(e.target.value)}
              className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
            />
          </div>

          <div className="p-3 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 text-[11.5px] space-y-1">
            <p className="font-semibold text-[#2B2028]">ضوابط الحماية المطبقة إجبارياً:</p>
            <p>• ساعات الهدوء الليلية: ١٠:٠٠ م – ٠٩:٠٠ ص (توقيت القاهرة)</p>
            <p>• سقف التكرار: رسالتان ترويجيتان أسبوعياً كحد أقصى لكل مستخدمة</p>
            <p>• استبعاد تلقائي لكل من أوقفت التسويق (دون مساس بإشعارات حجوزاتها)</p>
          </div>

          {dryRunResult && (
            <div className="p-3 rounded-xl bg-[#E9F3EE] text-[#2C6650] text-[11.5px]">
              {dryRunResult}
            </div>
          )}

          <div className="grid grid-cols-2 gap-2.5">
            <Button
              size="sm"
              variant="outline"
              onClick={() =>
                setDryRunResult(
                  "نتيجة الفحص المسبق (Dry-Run): ٢٨٤ مستلمة مؤهلة بموافقة تسويق • تم استبعاد ٩٤ منسحبة و١٢ لتجاوز السقف الأسبوعي.",
                )
              }
            >
              تشغيل فحص مسبق (Dry-Run)
            </Button>
            <Button
              size="sm"
              icon={<Send className="w-3.5 h-3.5" />}
              onClick={() => {
                const ok = scheduleNotificationJob({
                  title: msgTitle,
                  channelType: "OPT_IN_MARKETING",
                  targetSegment: msgSegment,
                  eligibleCount: 284,
                  suppressedOptOutCount: 94,
                  quietHoursEnforced: true,
                  frequencyCapLabel: "حد أقصى ٢/أسبوع • هدوء ليلي مفعل",
                  scheduledLabel: "غداً • ٠٥:٠٠ م",
                  status: "SCHEDULED",
                  bodyPreviewAr: msgBody,
                });
                if (ok) showToast("تم جدولة الإشعار بعد فحص الموافقات وساعات الهدوء!", "success");
              }}
            >
              اعتماد وجدولة الإرسال
            </Button>
          </div>
        </div>

        <div className="lg:col-span-7 bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-3.5">
          <h3 className="text-[15.5px] font-bold text-[#262124]">
            القوالب التشغيلية وحملات الإشعارات المجدولة
          </h3>
          <div className="space-y-3">
            {notificationJobs.map((nj) => (
              <div
                key={nj.id}
                className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2"
              >
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <span
                      className={`px-2.5 py-0.5 rounded-full text-[10.5px] font-semibold ${
                        nj.channelType === "TRANSACTIONAL"
                          ? "bg-[#2B2028] text-white"
                          : "bg-[#F4ECE5] text-[#AA8065] border border-[#AA8065]/40"
                      }`}
                    >
                      {nj.channelType === "TRANSACTIONAL"
                        ? "تشغيلي / معاملي (أساسي)"
                        : "تسويقي اختياري (Opt-in)"}
                    </span>
                    <h4 className="text-[13.5px] font-bold text-[#262124]">{nj.title}</h4>
                  </div>
                  <span className="text-[11px] font-semibold text-[#2C6650]">{nj.status}</span>
                </div>
                <p className="text-[12px] text-[#262124] bg-white p-2.5 rounded-xl border border-[#DFD2CB]/80">
                  «{nj.bodyPreviewAr}»
                </p>
                <div className="flex flex-wrap items-center justify-between text-[11px] text-[#6E6268]">
                  <span>
                    المؤهلات: <strong>{nj.eligibleCount}</strong> • مستبعد (Opt-out):{" "}
                    <strong>{nj.suppressedOptOutCount}</strong>
                  </span>
                  <span>{nj.frequencyCapLabel}</span>
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
};

// ——— SECTION 12: ADMIN STAFF, RBAC PERMISSION MATRIX & MFA ———
export const AdminStaffPermissionsSection: React.FC = () => {
  const { adminStaff, inviteAdminStaffMember, updateAdminStaffRole, showToast } = usePrototype();
  const [invName, setInvName] = useState("");
  const [invEmail, setInvEmail] = useState("");
  const [invRole, setInvRole] = useState<AdminStaffRole>("GROWTH_MARKETER");

  const matrixRows = [
    {
      cap: "إدارة حملات النمو وأكواد الدعوات ومنح Pro الفردية ضمن السقف",
      owner: true,
      growth: true,
      cms: false,
      safety: false,
      ops: false,
      analyst: false,
    },
    {
      cap: "اعتماد المنح الجماعية أو تمديد المنح الترويجية",
      owner: true,
      growth: false,
      cms: false,
      safety: false,
      ops: false,
      analyst: false,
    },
    {
      cap: "تحرير ونشر مجموعات الصفحة الرئيسية (CMS) بعد فحص الحقوق",
      owner: true,
      growth: false,
      cms: true,
      safety: false,
      ops: true,
      analyst: false,
    },
    {
      cap: "مراجعة أول Casting، الفصل في البلاغات، وحقوق الصور",
      owner: true,
      growth: false,
      cms: false,
      safety: true,
      ops: true,
      analyst: false,
    },
    {
      cap: "تعديل رايات الميزات وإدارة صلاحيات فريق الإدارة",
      owner: true,
      growth: false,
      cms: false,
      safety: false,
      ops: false,
      analyst: false,
    },
    {
      cap: "تعديل تقييم موثق، أو تزوير إيصال دفع، أو تعديل عقد موديل",
      owner: false,
      growth: false,
      cms: false,
      safety: false,
      ops: false,
      analyst: false,
    },
  ];

  return (
    <div className="space-y-6">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="font-editorial text-[25px] font-bold text-[#262124]">
              فريق الإدارة، مصفوفة الصلاحيات (RBAC)، والمصادقة الثنائية
            </h2>
            <p className="text-[12.5px] text-[#6E6268]">
              تُحفظ عضويات الإدارة في <code className="text-[11px]">admin_staff_memberships</code> على
              الخادم مع فرض MFA إلزامي؛ لا تُخزن الصلاحيات أبداً في{" "}
              <code className="text-[11px]">user_metadata</code> القابلة للتعديل.
            </p>
          </div>
        </div>

        {/* Invite Admin Form */}
        <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] grid md:grid-cols-4 gap-3 items-end">
          <div>
            <label className="text-[11px] font-semibold">اسم العضو</label>
            <input
              type="text"
              value={invName}
              onChange={(e) => setInvName(e.target.value)}
              placeholder="مثال: هبة عبد العزيز"
              className="w-full min-h-[38px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[12.5px]"
            />
          </div>
          <div>
            <label className="text-[11px] font-semibold">البريد المؤسسي</label>
            <input
              type="email"
              dir="ltr"
              value={invEmail}
              onChange={(e) => setInvEmail(e.target.value)}
              placeholder="heba@beautystudio.internal"
              className="w-full min-h-[38px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[12.5px]"
            />
          </div>
          <div>
            <label className="text-[11px] font-semibold">الدور الإداري</label>
            <select
              value={invRole}
              onChange={(e) => setInvRole(e.target.value as AdminStaffRole)}
              className="w-full min-h-[38px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[12px]"
            >
              {(Object.keys(ADMIN_ROLE_META) as AdminStaffRole[]).map((r) => (
                <option key={r} value={r}>
                  {ADMIN_ROLE_META[r].labelAr}
                </option>
              ))}
            </select>
          </div>
          <Button
            size="sm"
            icon={<UserPlus className="w-4 h-4" />}
            disabled={invName.trim().length < 3 || !invEmail.includes("@")}
            onClick={() => {
              if (inviteAdminStaffMember(invName.trim(), invEmail.trim(), invRole)) {
                setInvName("");
                setInvEmail("");
                showToast("تم إرسال دعوة الإدارة المشروطة بتفعيل MFA", "success");
              }
            }}
          >
            دعوة عضو إدارة
          </Button>
        </div>

        {/* Staff Directory */}
        <div className="grid md:grid-cols-2 lg:grid-cols-3 gap-3.5">
          {adminStaff.map((st) => (
            <div
              key={st.id}
              className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2.5"
            >
              <div className="flex items-start justify-between gap-2">
                <div>
                  <h3 className="text-[14.5px] font-bold text-[#262124]">{st.name}</h3>
                  <p className="text-[11.5px] text-[#6E6268] font-mono">{st.email}</p>
                </div>
                <span className="px-2 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[10px] font-semibold">
                  MFA مفعل
                </span>
              </div>
              <p className="text-[11.5px] text-[#6E6268] leading-relaxed">{st.scopeSummary}</p>
              <div className="pt-2 border-t border-[#DFD2CB]/70 flex items-center justify-between gap-2">
                <span className="text-[10.5px] text-[#AA8065]">{st.lastActiveLabel}</span>
                <select
                  value={st.role}
                  onChange={(e) => updateAdminStaffRole(st.id, e.target.value as AdminStaffRole)}
                  className="px-2 py-1 rounded-lg bg-white border border-[#DFD2CB] text-[11px]"
                >
                  {(Object.keys(ADMIN_ROLE_META) as AdminStaffRole[]).map((r) => (
                    <option key={r} value={r}>
                      {ADMIN_ROLE_META[r].labelAr}
                    </option>
                  ))}
                </select>
              </div>
            </div>
          ))}
        </div>
      </div>

      {/* RBAC Matrix */}
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-3">
        <h3 className="text-[16px] font-bold text-[#262124]">
          مصفوفة الصلاحيات والحدود غير القابلة للتجاوز
        </h3>
        <div className="overflow-x-auto rounded-2xl border border-[#DFD2CB]">
          <table className="w-full text-right text-[12px]">
            <thead className="bg-[#F7F3EF] text-[#2B2028] border-b border-[#DFD2CB]">
              <tr>
                <th className="py-3 px-4">القدرة / الإجراء التشغيلي</th>
                <th className="py-3 px-3 text-center">Super Admin</th>
                <th className="py-3 px-3 text-center">Growth</th>
                <th className="py-3 px-3 text-center">CMS</th>
                <th className="py-3 px-3 text-center">Safety</th>
                <th className="py-3 px-3 text-center">Ops</th>
                <th className="py-3 px-3 text-center">Analyst</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#DFD2CB]/60">
              {matrixRows.map((row, idx) => (
                <tr key={idx} className="hover:bg-[#F7F3EF]/50">
                  <td className="py-3 px-4 font-medium text-[#262124]">{row.cap}</td>
                  {[row.owner, row.growth, row.cms, row.safety, row.ops, row.analyst].map(
                    (allowed, cIdx) => (
                      <td key={cIdx} className="py-3 px-3 text-center">
                        {allowed ? (
                          <Check className="w-4 h-4 text-[#2C6650] mx-auto" />
                        ) : (
                          <X className="w-4 h-4 text-[#9B3737]/50 mx-auto" />
                        )}
                      </td>
                    ),
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
};

// ——— SECTION 13: IMMUTABLE AUDIT LOGS ———
export const AdminAuditLogsSection: React.FC = () => {
  const { adminAuditEvents } = usePrototype();
  const [query, setQuery] = useState("");

  const shown = adminAuditEvents.filter((ev) => {
    if (!query.trim()) return true;
    const hay =
      `${ev.actorName} ${ev.actionCode} ${ev.actionLabelAr} ${ev.targetLabel} ${ev.reason}`.toLowerCase();
    return hay.includes(query.toLowerCase());
  });

  return (
    <div className="space-y-5">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="font-editorial text-[25px] font-bold text-[#262124]">
              سجل التدقيق الأمني غير القابل للتعديل (Append-Only Audit Logs)
            </h2>
            <p className="text-[12.5px] text-[#6E6268]">
              كل أمر إداري يمر عبر <code className="text-[11px]">ops-command</code> يُسجل كحدث تاريخي
              ثابت (Actor, Action, Target, Reason, Before/After, Request ID) ولا يقبل التعديل أو
              الحذف.
            </p>
          </div>
          <span className="px-3 py-1 rounded-full bg-[#2B2028] text-[#F7F3EF] text-[11px] font-semibold">
            {adminAuditEvents.length} حدث موثق
          </span>
        </div>

        <div className="relative max-w-md">
          <Search className="w-4 h-4 text-[#6E6268] absolute right-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="ابحث بالموظف، الكود (admin.grantPromo)، أو الحساب المستهدف..."
            className="w-full min-h-[40px] pr-10 pl-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
          />
        </div>

        <div className="space-y-3">
          {shown.map((ev) => (
            <div
              key={ev.id}
              className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2.5"
            >
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div className="flex items-center gap-2 flex-wrap">
                  <span className="px-2.5 py-0.5 rounded-md bg-[#2B2028] text-[#E8CDB8] font-mono text-[11px]">
                    {ev.actionCode}
                  </span>
                  <span className="text-[13.5px] font-bold text-[#262124]">{ev.actionLabelAr}</span>
                </div>
                <span className="text-[11px] text-[#6E6268] font-mono">
                  {ev.timestampLabel} • {ev.requestId}
                </span>
              </div>

              <div className="grid md:grid-cols-3 gap-2 text-[12px]">
                <p>
                  <strong>المنفذ:</strong> {ev.actorName} ({ADMIN_ROLE_META[ev.actorRole].labelAr})
                </p>
                <p>
                  <strong>الهدف:</strong> {ev.targetLabel}
                </p>
                <p>
                  <strong>الاعتماد:</strong> {ev.approvalRef || "صلاحية دور مباشرة"}
                </p>
              </div>

              <p className="text-[12px] text-[#6E6268]">
                <strong>السبب الموثق:</strong> {ev.reason}
              </p>

              <div className="grid sm:grid-cols-2 gap-2 pt-1 text-[11px] font-mono">
                <div className="p-2 rounded-xl bg-white border border-[#DFD2CB] text-[#6E6268]">
                  BEFORE: {ev.beforeState}
                </div>
                <div className="p-2 rounded-xl bg-[#E9F3EE]/70 border border-[#2C6650]/20 text-[#2C6650]">
                  AFTER: {ev.afterState}
                </div>
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

// ——— SECTION 14: SETTINGS, FEATURE FLAGS & SUPABASE V1 ARCHITECTURE ———
export const AdminSettingsFlagsSection: React.FC = () => {
  const { featureFlags, toggleAdminFeatureFlag } = usePrototype();

  return (
    <div className="space-y-6">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div>
          <h2 className="font-editorial text-[25px] font-bold text-[#262124]">
            إعدادات المنصة، رايات الميزات (Feature Flags)، ومعمارية Supabase V1
          </h2>
          <p className="text-[12.5px] text-[#6E6268]">
            تحكم آمن في إطلاق المزايا الاختيارية دون نشر APK جديد؛ بوابات السلامة وعزل RLS مقفلة دائماً
            ولا تقبل التعطيل عبر Feature Flags.
          </p>
        </div>

        <div className="space-y-3">
          {featureFlags.map((ff) => (
            <div
              key={ff.id}
              className={`p-4 rounded-2xl border flex flex-wrap items-center justify-between gap-4 ${
                ff.isSafetyCriticalLocked
                  ? "bg-[#2B2028] text-[#F7F3EF] border-[#2B2028]"
                  : "bg-[#F7F3EF] border-[#DFD2CB]"
              }`}
            >
              <div className="space-y-1 max-w-2xl">
                <div className="flex items-center gap-2 flex-wrap">
                  <span className="font-mono text-[11px] text-[#AA8065]">{ff.key}</span>
                  <span className="px-2 py-0.5 rounded-full bg-white/15 border border-[#DFD2CB]/40 text-[10px] font-semibold">
                    {ff.stage} • {ff.environment}
                  </span>
                </div>
                <h3 className="text-[14.5px] font-bold">{ff.titleAr}</h3>
                <p
                  className={`text-[12px] ${
                    ff.isSafetyCriticalLocked ? "text-[#DFD2CB]" : "text-[#6E6268]"
                  }`}
                >
                  {ff.descriptionAr}
                </p>
              </div>

              <div className="flex items-center gap-3">
                <span className="text-[11.5px] font-semibold">
                  {ff.enabled ? `مفعل (${ff.rolloutPct}٪)` : "متوقف (٠٪)"}
                </span>
                <Button
                  size="sm"
                  variant={
                    ff.isSafetyCriticalLocked ? "secondary" : ff.enabled ? "outline" : "primary"
                  }
                  icon={ff.isSafetyCriticalLocked ? <Lock className="w-3.5 h-3.5" /> : undefined}
                  onClick={() => toggleAdminFeatureFlag(ff.id)}
                >
                  {ff.isSafetyCriticalLocked
                    ? "قفل أمان أساسي"
                    : ff.enabled
                      ? "إيقاف الميزة"
                      : "تفعيل الميزة"}
                </Button>
              </div>
            </div>
          ))}
        </div>
      </div>

      {/* Supabase-Only V1 Architecture Card (Section 23 Alignment!) */}
      <div className="bg-white p-6 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div className="flex items-center gap-2.5">
          <Database className="w-5 h-5 text-[#AA8065]" />
          <h3 className="font-editorial text-[22px] font-bold text-[#262124]">
            توثيق المعمارية المعتمدة في V1: Supabase-Only Backend
          </h3>
        </div>
        <p className="text-[12.5px] text-[#6E6268] leading-relaxed">
          يعتمد الإصدار الأول بالكامل على Supabase دون خوادم FastAPI أو NestJS وسيطة، مع حدود وحدات
          (Modular Boundaries) واضحة تسمح بالتوسع المستقبلي:
        </p>
        <div className="grid sm:grid-cols-2 lg:grid-cols-4 gap-3 text-[12px]">
          {[
            {
              t: "Supabase Auth + MFA",
              d: "OTP لمستخدمي أندرويد + MFA إلزامي (aal2) لعضويات لوحة الإدارة.",
            },
            {
              t: "PostgreSQL + RLS + RPC",
              d: "حجز ذري للموارد، عزل صارم للفروع ودليل الموديلز، ومنع التضارب.",
            },
            {
              t: "Edge Functions (ops-command)",
              d: "بوابة أوامر الإدارة الموثقة والمفحوصة بالصلاحيات دون كشف service_role.",
            },
            {
              t: "Storage + Queues + FCM",
              d: "وسائط المعرض المرخصة، جدولة تذكيرات الهدوء، وإشعارات أندرويد.",
            },
          ].map((item) => (
            <div
              key={item.t}
              className="p-3.5 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-1"
            >
              <p className="font-bold text-[#2B2028]">{item.t}</p>
              <p className="text-[11.5px] text-[#6E6268] leading-relaxed">{item.d}</p>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};
