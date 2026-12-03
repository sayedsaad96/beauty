import React, { useMemo, useState } from "react";
import {
  Activity,
  AlertTriangle,
  Building2,
  Calendar,
  CheckCircle2,
  ChevronLeft,
  Database,
  EyeOff,
  Gift,
  Lock,
  Megaphone,
  Search,
  ShieldAlert,
  ShieldCheck,
  Smartphone,
  Sparkles,
  Users,
  X,
} from "lucide-react";
import { ADMIN_ROLE_META } from "../../data/adminAndRetentionData";
import { normalizeArabic, usePrototype } from "../../store/PrototypeContext";
import {
  AgreementStatusBadge,
  BookingOriginBadge,
  BookingStatusBadge,
  Button,
  ContractEligibilityBadge,
  DepositStatusBadge,
  EntitlementOriginBadge,
  FilterChip,
  formatEgp,
  PromotionalGrantStatusBadge,
} from "../ui/DesignSystem";
import { SensitiveActionConfirmModal } from "./AdminAuthScreens";

// ——— SECTION 1: ADMIN EXECUTIVE OVERVIEW DASHBOARD ———
export const AdminOverviewSection: React.FC = () => {
  const {
    brands,
    models,
    bookings,
    sessions,
    moderationCases,
    growthCampaigns,
    promotionalGrants,
    setAdminSection,
    setAdminSelectedUserTargetId,
    setWorkspaceMode,
    switchRole,
  } = usePrototype();

  const [timeRange, setTimeRange] = useState<"7d" | "30d" | "pilot">("30d");

  const activeGrants = promotionalGrants.filter(
    (g) => g.status === "ACTIVE" || g.status === "EXPIRING_SOON",
  );
  const expiringSoonGrants = promotionalGrants.filter((g) => g.status === "EXPIRING_SOON");
  const pendingModCount = moderationCases.filter((c) => c.status === "PENDING_REVIEW").length;
  const activeCampaignsCount = growthCampaigns.filter((c) => c.status === "ACTIVE").length;
  const artistsCount = brands.filter((b) => b.type === "makeup_artist").length;
  const centersCount = brands.filter((b) => b.type === "beauty_center").length;

  const scaleFactor = timeRange === "7d" ? 0.35 : timeRange === "30d" ? 1 : 1.65;
  const scaled = (base: number) => Math.max(1, Math.round(base * scaleFactor));

  return (
    <div className="space-y-6">
      {/* Header & Demo Data Disclosure + Time Range */}
      <div className="flex flex-wrap items-center justify-between gap-4 bg-white p-5 rounded-3xl border border-[#DFD2CB]">
        <div className="space-y-1">
          <div className="flex items-center gap-2 flex-wrap">
            <span className="px-2.5 py-0.5 rounded-full bg-[#FAF1E4] border border-[#94601E]/30 text-[#94601E] text-[11px] font-semibold">
              DEMO DATA • بيانات تجريبية للمحاكاة (ليست أرقام إنتاج حقيقية)
            </span>
            <span className="px-2.5 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[11px] font-medium">
              Supabase V1 Connected Architecture
            </span>
          </div>
          <h2 className="font-editorial text-[26px] font-bold text-[#262124]">
            نظرة المنصة التنفيذية والعمليات اليومية
          </h2>
          <p className="text-[12.5px] text-[#6E6268]">
            مراقبة موحدة للأدوار الأربعة، الحجوزات، التعاونات، حملات المؤسسين، وطوابير السلامة مع فصل
            صارم بين المنح المجانية والإيرادات المدفوعة.
          </p>
        </div>

        <div className="flex items-center gap-1.5 bg-[#F7F3EF] p-1.5 rounded-2xl border border-[#DFD2CB]">
          {(
            [
              { id: "7d", label: "آخر ٧ أيام" },
              { id: "30d", label: "آخر ٣٠ يوماً" },
              { id: "pilot", label: "إجمالي فترة الـ Pilot" },
            ] as const
          ).map((r) => (
            <button
              key={r.id}
              type="button"
              onClick={() => setTimeRange(r.id)}
              className={`px-3.5 py-1.5 rounded-xl text-[12px] font-medium transition ${
                timeRange === r.id
                  ? "bg-[#2B2028] text-[#F7F3EF]"
                  : "text-[#6E6268] hover:text-[#262124]"
              }`}
            >
              {r.label}
            </button>
          ))}
        </div>
      </div>

      {/* Primary KPI Grid (12 Core Metrics with Drill-Downs) */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3.5">
        <button
          type="button"
          onClick={() => setAdminSection("users")}
          className="p-4 rounded-2xl bg-white border border-[#DFD2CB] text-right space-y-1.5 hover:border-[#AA8065] transition"
        >
          <div className="flex items-center justify-between text-[11.5px] text-[#6E6268]">
            <span>إجمالي الحسابات المسجلة (تجريبي)</span>
            <Users className="w-4 h-4 text-[#AA8065]" />
          </div>
          <p className="text-[26px] font-bold text-[#2B2028] tabular-nums">{scaled(1480)}</p>
          <p className="text-[11px] text-[#6E6268]">
            عميلات: {scaled(1190)} • خبيرات: {scaled(142)} • سنترز: {scaled(46)} • موديلز:{" "}
            {scaled(102)}
          </p>
        </button>

        <button
          type="button"
          onClick={() => setAdminSection("professionals")}
          className="p-4 rounded-2xl bg-white border border-[#DFD2CB] text-right space-y-1.5 hover:border-[#AA8065] transition"
        >
          <div className="flex items-center justify-between text-[11.5px] text-[#6E6268]">
            <span>المحترفون والسنترز النشطون</span>
            <Building2 className="w-4 h-4 text-[#AA8065]" />
          </div>
          <p className="text-[26px] font-bold text-[#2B2028] tabular-nums">
            {artistsCount + centersCount} براند عينة ({scaled(84)} نشط أسبوعياً)
          </p>
          <p className="text-[11px] text-[#2C6650]">
            {artistsCount} خبيرات مكياج • {centersCount} بيوتي سنتر • {models.length} موديلز نشطة
          </p>
        </button>

        <button
          type="button"
          onClick={() => setAdminSection("bookings_collabs")}
          className="p-4 rounded-2xl bg-white border border-[#DFD2CB] text-right space-y-1.5 hover:border-[#AA8065] transition"
        >
          <div className="flex items-center justify-between text-[11.5px] text-[#6E6268]">
            <span>نشاط الحجوزات والتعاونات</span>
            <Calendar className="w-4 h-4 text-[#AA8065]" />
          </div>
          <p className="text-[26px] font-bold text-[#2B2028] tabular-nums">
            {bookings.length} حجوزات • {sessions.length} جلسات
          </p>
          <p className="text-[11px] text-[#6E6268]">
            معدل إعادة حجز العميلة (60d): <strong className="text-[#2C6650]">٣١٪</strong> • تكرار
            التعاون: <strong>٢٧٪</strong>
          </p>
        </button>

        <button
          type="button"
          onClick={() => setAdminSection("moderation")}
          className="p-4 rounded-2xl bg-white border border-[#DFD2CB] text-right space-y-1.5 hover:border-[#9B3737] transition"
        >
          <div className="flex items-center justify-between text-[11.5px] text-[#6E6268]">
            <span>طابور الإشراف والسلامة المعلق</span>
            <ShieldAlert className="w-4 h-4 text-[#9B3737]" />
          </div>
          <p className="text-[26px] font-bold text-[#9B3737] tabular-nums">{pendingModCount}</p>
          <p className="text-[11px] text-[#94601E]">
            يشمل مراجعة أول Casting لبراند جديد وبلاغات المواقع
          </p>
        </button>
      </div>

      {/* Strict Revenue vs Free Promotional Grants Split (ADR-12 / Rule 11) */}
      <div className="grid lg:grid-cols-3 gap-4">
        <div className="p-5 rounded-3xl bg-[#2B2028] text-[#F7F3EF] space-y-3">
          <div className="flex items-center justify-between">
            <span className="text-[11px] font-semibold text-[#E8CDB8]">
              الإيراد التجاري المدفوع والموثق (Paid MRR)
            </span>
            <span className="px-2 py-0.5 rounded-full bg-white/15 text-[10px]">
              فوترة معلقة بـ Flag
            </span>
          </div>
          <p className="text-[30px] font-bold tabular-nums">٠ ج.م</p>
          <p className="text-[11.5px] text-[#DFD2CB] leading-relaxed">
            لا يتم احتساب المنح الترويجية المجانية أو الفترات التجريبية ضمن الإيرادات المحققة (MRR)
            التزاماً بـ ADR-12. يبدأ التحصيل الفعلي فقط بعد تفعيل بوابة الفوترة المعتمدة.
          </p>
        </div>

        <div
          onClick={() => setAdminSection("promotional_pro")}
          className="p-5 rounded-3xl bg-white border border-[#AA8065]/45 space-y-3 cursor-pointer hover:shadow-md transition"
        >
          <div className="flex items-center justify-between">
            <span className="text-[11.5px] font-semibold text-[#AA8065] flex items-center gap-1.5">
              <Gift className="w-4 h-4" />
              المنح الترويجية المجانية النشطة (Promotional Grants)
            </span>
            <span className="px-2 py-0.5 rounded-full bg-[#FAF1E4] text-[#94601E] text-[10.5px] font-semibold">
              {expiringSoonGrants.length} تنتهي قريباً
            </span>
          </div>
          <p className="text-[28px] font-bold text-[#2B2028] tabular-nums">
            {activeGrants.length} منح سارية (٠ ج.م إيراد)
          </p>
          <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
            منها «برنامج المحترفين المؤسسين» (٩٠ يوماً مجاناً)؛ تنتهي تلقائياً دون أي خصم مالي ومع بقاء
            السجلات متاحة.
          </p>
        </div>

        <div
          onClick={() => setAdminSection("campaigns")}
          className="p-5 rounded-3xl bg-white border border-[#DFD2CB] space-y-3 cursor-pointer hover:border-[#2B2028] transition"
        >
          <div className="flex items-center justify-between">
            <span className="text-[11.5px] font-semibold text-[#2B2028] flex items-center gap-1.5">
              <Megaphone className="w-4 h-4 text-[#AA8065]" />
              حملات الاستقطاب واحتفاظ الأسبوع الرابع
            </span>
            <span className="px-2 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[10.5px] font-semibold">
              {activeCampaignsCount} حملات نشطة
            </span>
          </div>
          <p className="text-[28px] font-bold text-[#2B2028] tabular-nums">٧٨٪ احتفاظ مهني</p>
          <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
            يقيس الأفعال المفيدة (إضافة حجز يدوي، نشر عمل بالمعرض، أو إدارة تعاون) وليس مجرد فتح
            التطبيق.
          </p>
        </div>
      </div>

      {/* Operational Alerts & Cross-System Quick Links */}
      <div className="grid lg:grid-cols-2 gap-4">
        <div className="p-5 rounded-3xl bg-white border border-[#DFD2CB] space-y-3">
          <h3 className="text-[15.5px] font-bold text-[#262124] flex items-center gap-2">
            <AlertTriangle className="w-4 h-4 text-[#94601E]" />
            تنبيهات التشغيل الحرجة اليوم
          </h3>
          <div className="space-y-2.5 text-[12.5px]">
            <div className="p-3 rounded-2xl bg-[#FAF1E4] border border-[#94601E]/25 flex items-center justify-between gap-3">
              <div>
                <p className="font-semibold text-[#262124]">
                  أول Casting لبراند جديد بانتظار المراجعة (#MOD-901)
                </p>
                <p className="text-[11.5px] text-[#6E6268]">
                  دار فيلفت للتجميل — سرايات المعادي • لا يظهر للموديلز قبل الموافقة
                </p>
              </div>
              <Button size="sm" variant="secondary" onClick={() => setAdminSection("moderation")}>
                مراجعة الآن
              </Button>
            </div>

            <div className="p-3 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] flex items-center justify-between gap-3">
              <div>
                <p className="font-semibold text-[#262124]">
                  منحة «ميزون ليالي بيوتي سنتر» تنتهي خلال ٥ أيام
                </p>
                <p className="text-[11.5px] text-[#6E6268]">
                  سيتم العودة للباقة الأساسية تلقائياً دون أي خصم مالي ما لم يعتمد المالك تمديداً صريحاً
                </p>
              </div>
              <Button
                size="sm"
                variant="outline"
                onClick={() => {
                  setAdminSelectedUserTargetId("brand-layali");
                  setAdminSection("users");
                }}
              >
                فتح الحساب
              </Button>
            </div>
          </div>
        </div>

        <div className="p-5 rounded-3xl bg-white border border-[#DFD2CB] space-y-3">
          <h3 className="text-[15.5px] font-bold text-[#262124] flex items-center gap-2">
            <Database className="w-4 h-4 text-[#2C6650]" />
            صحة معمارية Supabase V1 والربط مع أندرويد
          </h3>
          <div className="grid grid-cols-2 gap-2.5 text-[12px]">
            <div className="p-3 rounded-2xl bg-[#E9F3EE]/70 border border-[#2C6650]/20">
              <p className="font-semibold text-[#2C6650]">PostgreSQL + RLS</p>
              <p className="text-[11px] text-[#262124]">عزل الفروع ودليل الموديلز ١٠٠٪ مفعل</p>
            </div>
            <div className="p-3 rounded-2xl bg-[#E9F3EE]/70 border border-[#2C6650]/20">
              <p className="font-semibold text-[#2C6650]">Edge ops-command</p>
              <p className="text-[11px] text-[#262124]">
                متوسط استجابة ١٤٠ مللي ثانية • صفر تسرب مفاتيح
              </p>
            </div>
          </div>
          <div className="pt-1 flex flex-wrap items-center gap-2">
            <Button
              size="sm"
              variant="outline"
              icon={<Smartphone className="w-3.5 h-3.5" />}
              onClick={() => {
                switchRole("makeup_artist");
                setWorkspaceMode("android");
              }}
            >
              معاينة حساب «نور الشافعي» في أندرويد
            </Button>
            <Button
              size="sm"
              variant="outline"
              icon={<Smartphone className="w-3.5 h-3.5" />}
              onClick={() => {
                switchRole("client");
                setWorkspaceMode("android");
              }}
            >
              معاينة رئيسية العميلة في أندرويد
            </Button>
          </div>
        </div>
      </div>
    </div>
  );
};

// ——— SECTION 2: USERS & PROFESSIONAL ACCOUNT MANAGEMENT (WITH 8-TAB DETAIL) ———
export const AdminUsersSection: React.FC = () => {
  const {
    brands,
    models,
    bookings,
    agreements,
    promotionalGrants,
    campaignInvites,
    moderationCases,
    adminAuditEvents,
    adminRole,
    adminSelectedUserTargetId,
    setAdminSelectedUserTargetId,
    issuePromotionalGrant,
    revokePromotionalGrant,
    setAdminPermissionDeniedBanner,
    showToast,
  } = usePrototype();

  const [query, setQuery] = useState("");
  const [roleFilter, setRoleFilter] = useState<string>("all");
  const [detailTab, setDetailTab] = useState<
    | "overview"
    | "profile"
    | "activity"
    | "benefits"
    | "campaigns"
    | "verification"
    | "moderation"
    | "admin_log"
  >("overview");

  const [suspendedIds, setSuspendedIds] = useState<string[]>([]);
  const [internalNotesMap, setInternalNotesMap] = useState<Record<string, string[]>>({
    "brand-noor": [
      "شريك مؤسس في الزمالك — سجل التزام ممتاز بمواعيد العميلات ومصفوفة حقوق الموديلز.",
    ],
    "brand-velvet": ["براند نشط في خدمات الصالون؛ قدم أول Casting وبانتظار اعتماد فريق السلامة."],
  });
  const [newNoteText, setNewNoteText] = useState("");
  const [confirmModal, setConfirmModal] = useState<null | {
    action: "suspend" | "restore" | "grant90";
    targetId: string;
    targetName: string;
    targetRoleType: "BRAND" | "MODEL" | "CLIENT";
  }>(null);

  const unifiedAccounts = useMemo(() => {
    const brandRows = brands.map((b) => {
      const grant = promotionalGrants.find((g) => g.targetType === "BRAND" && g.targetId === b.id);
      return {
        id: b.id,
        name: b.name,
        roleCode: b.type,
        roleLabel: b.type === "makeup_artist" ? "خبيرة مكياج" : "بيوتي سنتر",
        targetType: "BRAND" as const,
        area: `${b.city} • ${b.primaryDistrict}`,
        regDate: "أكتوبر ٢٠٢٦",
        verifSummary: b.professionalAccessEnabled
          ? "هاتف موثق + تعاونات مفعّلة"
          : "هاتف موثق • التعاونات قيد المراجعة",
        activitySummary: `${bookings.filter((bk) => bk.brandId === b.id).length} حجوزات • ${b.branches.length} فرع`,
        grant,
        restricted: suspendedIds.includes(b.id) || !b.professionalAccessEnabled,
      };
    });

    const modelRows = models.map((m) => {
      const grant = promotionalGrants.find((g) => g.targetType === "MODEL" && g.targetId === m.id);
      return {
        id: m.id,
        name: m.name,
        roleCode: "model",
        roleLabel: "موديل (١٨+)",
        targetType: "MODEL" as const,
        area: `${m.city} • ${m.district} (نطاق عام فقط)`,
        regDate: "أكتوبر ٢٠٢٦",
        verifSummary: m.photoVerified
          ? `صورة مطابقة • ${m.contractEligibilityState || "مؤهلة"}`
          : "هاتف موثق • الصورة عند أول اتفاق",
        activitySummary: `${m.completedCollabs} تعاون مكتمل`,
        grant,
        restricted:
          suspendedIds.includes(m.id) || m.contractEligibilityState !== "ELIGIBLE_FOR_AGREEMENT",
      };
    });

    const clientRow = {
      id: "client-laila",
      name: "ليلى عبد الحميد",
      roleCode: "client",
      roleLabel: "عميلة",
      targetType: "CLIENT" as const,
      area: "القاهرة الجديدة",
      regDate: "نوفمبر ٢٠٢٦",
      verifSummary: "هاتف موثق بـ OTP",
      activitySummary: "٣ حجوزات داخل التطبيق • ٤ محفوظات",
      grant: undefined,
      restricted: suspendedIds.includes("client-laila"),
    };

    return [...brandRows, ...modelRows, clientRow];
  }, [bookings, brands, models, promotionalGrants, suspendedIds]);

  const filtered = unifiedAccounts.filter((acc) => {
    if (roleFilter !== "all" && acc.roleCode !== roleFilter) return false;
    if (!query.trim()) return true;
    const hay = normalizeArabic(`${acc.name} ${acc.id} ${acc.area} ${acc.roleLabel}`);
    return hay.includes(normalizeArabic(query));
  });

  const selectedAccount = unifiedAccounts.find((a) => a.id === adminSelectedUserTargetId) || null;

  const canRestrictAccounts =
    adminRole === "OWNER_SUPERADMIN" || adminRole === "TRUST_SAFETY" || adminRole === "OPS_MANAGER";

  return (
    <div className="space-y-5">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="font-editorial text-[24px] font-bold text-[#262124]">
              إدارة المستخدمين والحسابات المهنية
            </h2>
            <p className="text-[12.5px] text-[#6E6268]">
              بحث موحّد وفحص آمن للحالة والمزايا مع حجب تلقائي لملاحظات CRM الخاصة وبيانات التحقق
              البيومترية الخام.
            </p>
          </div>
          <span className="px-3 py-1 rounded-full bg-[#F7F3EF] border border-[#DFD2CB] text-[11.5px] font-medium text-[#2B2028]">
            لا يُسمح بانتحال جلسة المستخدم (No Impersonation)
          </span>
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <div className="relative flex-1 min-w-[260px]">
            <Search className="w-4 h-4 text-[#6E6268] absolute right-3.5 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="ابحث بالاسم، المعرف (ID)، أو المنطقة العامة..."
              className="w-full min-h-[42px] pr-10 pl-4 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            />
          </div>
          <div className="flex items-center gap-1.5 flex-wrap">
            {[
              { id: "all", label: "كل الأدوار" },
              { id: "makeup_artist", label: "خبيرات المكياج" },
              { id: "beauty_center", label: "البيوتي سنترز" },
              { id: "model", label: "الموديلز" },
              { id: "client", label: "العميلات" },
            ].map((f) => (
              <FilterChip
                key={f.id}
                label={f.label}
                active={roleFilter === f.id}
                onClick={() => setRoleFilter(f.id)}
              />
            ))}
          </div>
        </div>

        {/* Accounts Table */}
        <div className="overflow-x-auto rounded-2xl border border-[#DFD2CB]">
          <table className="w-full text-right text-[12.5px]">
            <thead className="bg-[#F7F3EF] text-[#2B2028] border-b border-[#DFD2CB]">
              <tr>
                <th className="py-3 px-4 font-semibold">الحساب والمعرف</th>
                <th className="py-3 px-3 font-semibold">الدور</th>
                <th className="py-3 px-3 font-semibold">النطاق الجغرافي العام</th>
                <th className="py-3 px-3 font-semibold">ملخص التحقق والأهلية</th>
                <th className="py-3 px-3 font-semibold">حالة المنحة / المزايا</th>
                <th className="py-3 px-3 font-semibold">الحالة</th>
                <th className="py-3 px-4 font-semibold">إجراء</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#DFD2CB]/60 bg-white">
              {filtered.map((acc) => {
                const isSusp = suspendedIds.includes(acc.id);
                return (
                  <tr
                    key={acc.id}
                    className={`hover:bg-[#F7F3EF]/60 transition ${
                      selectedAccount?.id === acc.id ? "bg-[#F4ECE5]/70" : ""
                    }`}
                  >
                    <td className="py-3 px-4">
                      <p className="font-semibold text-[#262124]">{acc.name}</p>
                      <p className="text-[11px] text-[#6E6268] font-mono">{acc.id}</p>
                    </td>
                    <td className="py-3 px-3 font-medium text-[#2B2028]">{acc.roleLabel}</td>
                    <td className="py-3 px-3 text-[#6E6268]">{acc.area}</td>
                    <td className="py-3 px-3 text-[11.5px]">{acc.verifSummary}</td>
                    <td className="py-3 px-3">
                      {acc.grant ? (
                        <PromotionalGrantStatusBadge status={acc.grant.status} />
                      ) : (
                        <span className="text-[11px] text-[#6E6268]">الباقة الأساسية</span>
                      )}
                    </td>
                    <td className="py-3 px-3">
                      {isSusp ? (
                        <span className="px-2 py-0.5 rounded-full bg-[#FAEDED] text-[#9B3737] text-[11px] font-semibold">
                          معلق للمراجعة
                        </span>
                      ) : (
                        <span className="px-2 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[11px] font-medium">
                          نشط
                        </span>
                      )}
                    </td>
                    <td className="py-3 px-4">
                      <Button
                        size="sm"
                        variant="outline"
                        onClick={() => {
                          setAdminSelectedUserTargetId(acc.id);
                          setDetailTab("overview");
                        }}
                      >
                        فتح الملف (٨ تبويبات)
                      </Button>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </div>

      {/* 8-Tab Account Detail Panel */}
      {selectedAccount && (
        <div className="bg-white rounded-3xl border-2 border-[#2B2028] shadow-lg overflow-hidden">
          <div className="p-5 bg-[#2B2028] text-[#F7F3EF] flex flex-wrap items-center justify-between gap-3">
            <div>
              <span className="text-[11px] text-[#E8CDB8] font-mono">{selectedAccount.id}</span>
              <h3 className="font-editorial text-[23px] font-bold">
                تفاصيل الحساب: {selectedAccount.name} ({selectedAccount.roleLabel})
              </h3>
              <p className="text-[12px] text-[#DFD2CB]">{selectedAccount.area}</p>
            </div>
            <div className="flex items-center gap-2">
              {selectedAccount.targetType === "BRAND" && (
                <Button
                  size="sm"
                  variant="secondary"
                  onClick={() =>
                    setConfirmModal({
                      action: "grant90",
                      targetId: selectedAccount.id,
                      targetName: selectedAccount.name,
                      targetRoleType: selectedAccount.targetType,
                    })
                  }
                >
                  منح ٩٠ يوماً Pro مجاناً
                </Button>
              )}
              <Button
                size="sm"
                variant="outline"
                className="!border-white/30 !text-white"
                onClick={() => {
                  if (!canRestrictAccounts) {
                    setAdminPermissionDeniedBanner(
                      `FORBIDDEN_ADMIN_SCOPE: دور «${ADMIN_ROLE_META[adminRole].labelAr}» لا يملك صلاحية تعليق أو فك تقييد الحسابات.`,
                    );
                    return;
                  }
                  setConfirmModal({
                    action: suspendedIds.includes(selectedAccount.id) ? "restore" : "suspend",
                    targetId: selectedAccount.id,
                    targetName: selectedAccount.name,
                    targetRoleType: selectedAccount.targetType,
                  });
                }}
              >
                {suspendedIds.includes(selectedAccount.id) ? "استعادة الحساب" : "تقييد / تعليق"}
              </Button>
              <button
                type="button"
                onClick={() => setAdminSelectedUserTargetId(null)}
                className="w-9 h-9 rounded-full bg-white/15 flex items-center justify-center text-white"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
          </div>

          {/* 8 Tabs Navigation (Section 14 Exact Spec!) */}
          <div className="px-5 pt-3 bg-[#F7F3EF] border-b border-[#DFD2CB] flex items-center gap-1.5 overflow-x-auto no-scrollbar">
            {(
              [
                { id: "overview", label: "١. نظرة عامة" },
                { id: "profile", label: "٢. الملف المهني" },
                { id: "activity", label: "٣. النشاط" },
                { id: "benefits", label: "٤. الاشتراك والمزايا" },
                { id: "campaigns", label: "٥. سجل الحملات" },
                { id: "verification", label: "٦. ملخص التحقق" },
                { id: "moderation", label: "٧. سجل الإشراف" },
                { id: "admin_log", label: "٨. نشاط الإدارة" },
              ] as const
            ).map((t) => (
              <button
                key={t.id}
                type="button"
                onClick={() => setDetailTab(t.id)}
                className={`px-3.5 py-2.5 rounded-t-xl text-[12px] font-semibold border-b-2 transition shrink-0 ${
                  detailTab === t.id
                    ? "bg-white text-[#2B2028] border-[#2B2028]"
                    : "text-[#6E6268] border-transparent hover:text-[#262124]"
                }`}
              >
                {t.label}
              </button>
            ))}
          </div>

          <div className="p-5 space-y-4">
            {detailTab === "overview" && (
              <div className="grid md:grid-cols-2 gap-4">
                <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2 text-[12.5px]">
                  <h4 className="font-bold text-[#2B2028]">بطاقة التعريف الآمنة</h4>
                  <p>
                    <strong>تاريخ الانضمام:</strong> {selectedAccount.regDate}
                  </p>
                  <p>
                    <strong>النطاق العام:</strong> {selectedAccount.area}
                  </p>
                  <p>
                    <strong>ملخص التفاعل:</strong> {selectedAccount.activitySummary}
                  </p>
                  <p className="text-[11.5px] text-[#2C6650] flex items-center gap-1.5 pt-1">
                    <EyeOff className="w-3.5 h-3.5 shrink-0" />
                    تم حجب ملاحظات العميلات الخاصة (CRM) ومستندات التحقق الخام تلقائياً وفق سياسة
                    الخصوصية.
                  </p>
                </div>

                <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2.5">
                  <h4 className="text-[13px] font-bold text-[#2B2028]">
                    ملاحظات فريق الإدارة الداخلية
                  </h4>
                  {(
                    internalNotesMap[selectedAccount.id] || ["لا توجد ملاحظات داخلية مسجلة بعد."]
                  ).map((nt, idx) => (
                    <p
                      key={idx}
                      className="p-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[12px]"
                    >
                      {nt}
                    </p>
                  ))}
                  <div className="flex gap-2">
                    <input
                      type="text"
                      value={newNoteText}
                      onChange={(e) => setNewNoteText(e.target.value)}
                      placeholder="إضافة ملاحظة تشغيلية موثقة..."
                      className="flex-1 min-h-[38px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[12px]"
                    />
                    <Button
                      size="sm"
                      disabled={newNoteText.trim().length < 3}
                      onClick={() => {
                        setInternalNotesMap((prev) => ({
                          ...prev,
                          [selectedAccount.id]: [
                            newNoteText.trim(),
                            ...(prev[selectedAccount.id] || []),
                          ],
                        }));
                        setNewNoteText("");
                        showToast("تم حفظ الملاحظة الداخلية في سجل الحساب", "success");
                      }}
                    >
                      حفظ
                    </Button>
                  </div>
                </div>
              </div>
            )}

            {detailTab === "profile" && (
              <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2 text-[12.5px]">
                <h4 className="font-bold text-[#2B2028]">ملخص الملف المنشور</h4>
                {selectedAccount.targetType === "BRAND" ? (
                  <>
                    <p>
                      يعرض هذا التبويب البيانات العامة للبراند وفروعه وكتالوج خدماته فقط دون تعديل
                      تعسفي لأسعار أو عقود البراند.
                    </p>
                    <p>
                      <strong>بوابة الوصول لدليل الموديلز:</strong>{" "}
                      {brands.find((b) => b.id === selectedAccount.id)?.professionalAccessEnabled
                        ? "مفعّلة بعد التحقق من النشاط المهني"
                        : "مقيدة لحين اعتماد أول Casting"}
                    </p>
                  </>
                ) : (
                  <p>
                    ملف مهني مستقل؛ في حالة الموديل يظل مخفياً تماماً عن تصفح العميلات العام ولا تُكشف
                    وسائل التواصل إلا بموافقة مستقلة داخل الاتفاق.
                  </p>
                )}
              </div>
            )}

            {detailTab === "activity" && (
              <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2 text-[12.5px]">
                <h4 className="font-bold text-[#2B2028]">ملخص النشاط الفعلي (بدون بيانات خاصة)</h4>
                <p>• إجمالي النشاط المسجل: {selectedAccount.activitySummary}</p>
                <p>
                  • الاتفاقات المرتبطة:{" "}
                  {
                    agreements.filter(
                      (ag) =>
                        ag.brandId === selectedAccount.id || ag.modelId === selectedAccount.id,
                    ).length
                  }{" "}
                  اتفاقات مستقلة
                </p>
              </div>
            )}

            {detailTab === "benefits" && (
              <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-3">
                <div className="flex items-center justify-between flex-wrap gap-2">
                  <h4 className="text-[14px] font-bold text-[#2B2028]">
                    المزايا المتاحة حاليًا لهذا الحساب
                  </h4>
                  {selectedAccount.grant &&
                  (selectedAccount.grant.status === "ACTIVE" ||
                    selectedAccount.grant.status === "EXPIRING_SOON") ? (
                    <EntitlementOriginBadge kind="PROMOTIONAL_GRANT" />
                  ) : (
                    <EntitlementOriginBadge kind="FREE_BASE" />
                  )}
                </div>
                {selectedAccount.grant ? (
                  <div className="p-3.5 rounded-xl bg-white border border-[#DFD2CB] space-y-2 text-[12.5px]">
                    <p className="font-semibold text-[#262124]">
                      {selectedAccount.grant.benefitTitle}
                    </p>
                    <p className="text-[#6E6268]">
                      الكود: {selectedAccount.grant.code} • المتبقي:{" "}
                      <strong>{selectedAccount.grant.daysRemaining} يوماً</strong> • تنتهي:{" "}
                      {selectedAccount.grant.endDateLabel}
                    </p>
                    <div className="flex items-center gap-2 pt-1">
                      {selectedAccount.grant.status !== "REVOKED" &&
                        selectedAccount.grant.status !== "EXPIRED" && (
                          <Button
                            size="sm"
                            variant="destructive"
                            onClick={() =>
                              revokePromotionalGrant(
                                selectedAccount.grant!.id,
                                "سحب إداري مبرر من ملف الحساب",
                              )
                            }
                          >
                            سحب المنحة مع حفظ السجلات
                          </Button>
                        )}
                    </div>
                  </div>
                ) : (
                  <p className="text-[12.5px] text-[#6E6268]">
                    يعمل الحساب حالياً على الباقة الأساسية المجانية دون أي منحة ترويجية نشطة.
                  </p>
                )}
              </div>
            )}

            {detailTab === "campaigns" && (
              <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2 text-[12.5px]">
                <h4 className="font-bold text-[#2B2028]">
                  نسب الحملات والدعوات (Campaign Attribution)
                </h4>
                {campaignInvites
                  .filter((i) => i.claimedEntityId === selectedAccount.id)
                  .map((inv) => (
                    <div
                      key={inv.id}
                      className="p-3 rounded-xl bg-white border border-[#DFD2CB] flex items-center justify-between"
                    >
                      <span>
                        حملة: <strong>{inv.campaignName}</strong> • كود: {inv.inviteCode}
                      </span>
                      <span className="text-[#2C6650] font-semibold">{inv.status}</span>
                    </div>
                  ))}
                {campaignInvites.filter((i) => i.claimedEntityId === selectedAccount.id).length ===
                  0 && <p className="text-[#6E6268]">تسجيل عضوي مباشر بدون كود دعوة حملة.</p>}
              </div>
            )}

            {detailTab === "verification" && (
              <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2.5 text-[12.5px]">
                <h4 className="font-bold text-[#2B2028]">
                  ملخص حالة التحقق (بدون وسائط بيومترية خام)
                </h4>
                <p>{selectedAccount.verifSummary}</p>
                <div className="p-3 rounded-xl bg-white border border-[#DFD2CB] text-[11.5px] text-[#6E6268] flex items-center gap-2">
                  <Lock className="w-4 h-4 text-[#AA8065] shrink-0" />
                  <span>
                    لا تتيح لوحة الإدارة تحميل صور السيلفي الخام أو تعديل نتيجة «تم التحقق من الصورة»
                    يدوياً خارج مسار المزود المعتمد (PRD §14.3).
                  </span>
                </div>
              </div>
            )}

            {detailTab === "moderation" && (
              <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2 text-[12.5px]">
                <h4 className="font-bold text-[#2B2028]">سجل البلاغات والإشراف المرتبط</h4>
                {moderationCases
                  .filter((c) => c.targetEntityId === selectedAccount.id)
                  .map((mc) => (
                    <div key={mc.id} className="p-3 rounded-xl bg-white border border-[#DFD2CB]">
                      <p className="font-semibold">
                        {mc.caseCode} — {mc.subjectTitle}
                      </p>
                      <p className="text-[11.5px] text-[#6E6268]">الحالة: {mc.status}</p>
                    </div>
                  ))}
                {moderationCases.filter((c) => c.targetEntityId === selectedAccount.id).length ===
                  0 && <p className="text-[#2C6650]">سجل نظيف — لا توجد قضايا إشراف مفتوحة.</p>}
              </div>
            )}

            {detailTab === "admin_log" && (
              <div className="space-y-2">
                {adminAuditEvents.slice(0, 4).map((ev) => (
                  <div
                    key={ev.id}
                    className="p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12px] flex items-center justify-between gap-2"
                  >
                    <div>
                      <p className="font-semibold text-[#262124]">{ev.actionLabelAr}</p>
                      <p className="text-[11px] text-[#6E6268]">
                        بواسطة {ev.actorName} • {ev.targetLabel}
                      </p>
                    </div>
                    <span className="font-mono text-[10.5px] text-[#AA8065]">{ev.requestId}</span>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      )}

      <SensitiveActionConfirmModal
        open={Boolean(confirmModal)}
        title={
          confirmModal?.action === "grant90"
            ? `إصدار منحة Pro مجانية ٩٠ يوماً لـ ${confirmModal.targetName}`
            : confirmModal?.action === "restore"
              ? `استعادة أهلية الحساب: ${confirmModal?.targetName}`
              : `تقييد / تعليق الحساب: ${confirmModal?.targetName}`
        }
        description={
          confirmModal?.action === "grant90"
            ? "تُفعل هذه المنحة الترويجية مزايا Pro لمدة ٩٠ يوماً مجاناً (٠ ج.م) دون احتسابها كإيراد مدفوع ودون أي سحب مالي تلقائي بعد الانتهاء."
            : "يُسجل هذا القرار في سجل التدقيق غير القابل للتعديل مع إرسال إشعار رسمي وإتاحة حق التظلم (Appeal)."
        }
        confirmLabel="تأكيد وتوثيق في Audit Log"
        onClose={() => setConfirmModal(null)}
        onConfirm={(reason) => {
          if (!confirmModal) return;
          if (confirmModal.action === "grant90") {
            issuePromotionalGrant({
              targetType: "BRAND",
              targetId: confirmModal.targetId,
              targetName: confirmModal.targetName,
              targetRoleLabel: "براند تجميل محترف",
              benefitTitle: "مزايا Professional Pro — منحة ترويجية ٩٠ يوماً مجاناً",
              isProfessionalPro: true,
              durationDays: 90,
              campaignId: "cmp-founding-pros-90",
              campaignName: "برنامج المحترفين المؤسسين",
              reason,
            });
          } else if (confirmModal.action === "suspend") {
            setSuspendedIds((prev) => [...prev, confirmModal.targetId]);
            showToast(`تم تقييد الحساب ${confirmModal.targetName} وتسجيل السبب`, "warning");
          } else {
            setSuspendedIds((prev) => prev.filter((x) => x !== confirmModal.targetId));
            showToast(`تمت استعادة الحساب ${confirmModal.targetName}`, "success");
          }
        }}
      />
    </div>
  );
};

// ——— SECTION 3: PROFESSIONALS & MULTI-BRANCH BUSINESSES ———
export const AdminProfessionalsSection: React.FC = () => {
  const { brands, services, promotionalGrants, setAdminSection, setAdminSelectedUserTargetId } =
    usePrototype();

  return (
    <div className="space-y-5">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div>
          <h2 className="font-editorial text-[24px] font-bold text-[#262124]">
            خبيرات المكياج والبيوتي سنترز متعددة الفروع
          </h2>
          <p className="text-[12.5px] text-[#6E6268]">
            متابعة جاهزية الكتالوج، الفروع، أهلية التعاونات المهنية، ونطاق المنح الترويجية المرتبطة
            بكل براند.
          </p>
        </div>

        <div className="grid md:grid-cols-2 gap-4">
          {brands.map((b) => {
            const activeSrvs = services.filter((s) => s.brandId === b.id && s.active).length;
            const grant = promotionalGrants.find(
              (g) => g.targetType === "BRAND" && g.targetId === b.id,
            );
            return (
              <div
                key={b.id}
                className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-3"
              >
                <div className="flex items-start justify-between gap-3">
                  <div className="flex items-center gap-3">
                    <img
                      src={b.avatarUrl}
                      alt={b.name}
                      className="w-12 h-12 rounded-2xl object-cover border border-[#DFD2CB]"
                    />
                    <div>
                      <span className="text-[10.5px] font-semibold text-[#AA8065]">
                        {b.type === "beauty_center"
                          ? `بيوتي سنتر • ${b.branches.length} فروع`
                          : "خبيرة مكياج مستقلة"}
                      </span>
                      <h3 className="text-[15px] font-bold text-[#262124]">{b.name}</h3>
                      <p className="text-[11.5px] text-[#6E6268]">{b.primaryDistrict}</p>
                    </div>
                  </div>
                  {grant && <PromotionalGrantStatusBadge status={grant.status} />}
                </div>

                <div className="grid grid-cols-3 gap-2 text-center text-[11.5px]">
                  <div className="p-2 rounded-xl bg-white">
                    <p className="font-bold text-[#2B2028] tabular-nums">{b.branches.length}</p>
                    <p className="text-[#6E6268]">فروع نشطة</p>
                  </div>
                  <div className="p-2 rounded-xl bg-white">
                    <p className="font-bold text-[#2B2028] tabular-nums">{activeSrvs}</p>
                    <p className="text-[#6E6268]">خدمات منشورة</p>
                  </div>
                  <div className="p-2 rounded-xl bg-white">
                    <p className="font-bold text-[#2C6650]">
                      {b.professionalAccessEnabled ? "مفعّلة" : "قيد الاعتماد"}
                    </p>
                    <p className="text-[#6E6268]">بوابة الموديلز</p>
                  </div>
                </div>

                <div className="flex items-center justify-between pt-1">
                  <span className="text-[11px] text-[#6E6268]">
                    فريق مفوّض: {b.team.length} عضوة بصلاحيات معزولة
                  </span>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => {
                      setAdminSelectedUserTargetId(b.id);
                      setAdminSection("users");
                    }}
                  >
                    إدارة البراند والمزايا
                  </Button>
                </div>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
};

// ——— SECTION 4: PRIVACY-PRESERVING MODELS OVERVIEW ———
export const AdminModelsSection: React.FC = () => {
  const { models, adminRole, setAdminPermissionDeniedBanner, setModelContractEligibility } =
    usePrototype();

  const canReviewSafety = adminRole === "OWNER_SUPERADMIN" || adminRole === "TRUST_SAFETY";

  return (
    <div className="space-y-5">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="font-editorial text-[24px] font-bold text-[#262124]">
              إشراف حسابات الموديلز المحمي بالخصوصية
            </h2>
            <p className="text-[12.5px] text-[#6E6268]">
              يُعرض النطاق الجغرافي العام وحالة الأهلية فقط. لا يُكشف الهاتف الشخصي أو لقطات التحقق الحي
              لموظفي التسويق أو الدعم العام.
            </p>
          </div>
          <span className="px-3 py-1 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[11px] font-semibold">
            التقديم الأساسي مجاني ١٠٠٪ • معزول عن العميلات
          </span>
        </div>

        <div className="grid md:grid-cols-2 gap-4">
          {models.map((m) => (
            <div
              key={m.id}
              className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-3"
            >
              <div className="flex items-center justify-between gap-3">
                <div className="flex items-center gap-3">
                  <img
                    src={m.avatarUrl}
                    alt={m.name}
                    className="w-12 h-14 rounded-2xl object-cover border border-[#DFD2CB]"
                  />
                  <div>
                    <h3 className="text-[15px] font-bold text-[#262124]">{m.name}</h3>
                    <p className="text-[11.5px] text-[#6E6268]">
                      المنطقة العامة: {m.city} • {m.district}
                    </p>
                  </div>
                </div>
                <ContractEligibilityBadge state={m.contractEligibilityState} />
              </div>

              <div className="flex flex-wrap gap-2 text-[11.5px]">
                <span className="px-2.5 py-1 rounded-lg bg-white border border-[#DFD2CB]">
                  حالة الصورة: <strong>{m.photoVerified ? "تم التحقق" : "عند أول اتفاق"}</strong>
                </span>
                <span className="px-2.5 py-1 rounded-lg bg-white border border-[#DFD2CB]">
                  تعاونات مكتملة: <strong>{m.completedCollabs}</strong>
                </span>
              </div>

              <div className="pt-2 border-t border-[#DFD2CB]/70 flex items-center justify-between gap-2">
                <span className="text-[11px] text-[#6E6268]">مراجعة الأهلية القانونية (١٨–٢٠):</span>
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() => {
                    if (!canReviewSafety) {
                      setAdminPermissionDeniedBanner(
                        `FORBIDDEN_ADMIN_SCOPE: دور «${ADMIN_ROLE_META[adminRole].labelAr}» ممنوع من الوصول لسجلات أهلية الموديلز أو تعديل حالتها.`,
                      );
                      return;
                    }
                    setModelContractEligibility(
                      m.id,
                      m.contractEligibilityState === "ELIGIBLE_FOR_AGREEMENT"
                        ? "PENDING_REVIEW"
                        : "ELIGIBLE_FOR_AGREEMENT",
                    );
                  }}
                >
                  تحديث حالة الأهلية (للمخولين فقط)
                </Button>
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

// ——— SECTION 5: BOOKINGS & COLLABORATIONS OVERSIGHT ———
export const AdminBookingsCollabsSection: React.FC = () => {
  const { bookings, agreements, adminRole, setAdminPermissionDeniedBanner } = usePrototype();
  const [subView, setSubView] = useState<"bookings" | "agreements">("bookings");

  return (
    <div className="space-y-5">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="font-editorial text-[24px] font-bold text-[#262124]">
              الرقابة التشغيلية على الحجوزات والتعاونات
            </h2>
            <p className="text-[12.5px] text-[#6E6268]">
              متابعة مصادر الحجوزات وحالات الاتفاقات المستقلة؛ لا يجوز لأي مدير تزوير إيصال عربون أو
              تعديل بنود عقد موقع أو حقوق صور بالنيابة عن الموديل.
            </p>
          </div>
          <div className="flex items-center gap-1.5 bg-[#F7F3EF] p-1 rounded-xl border border-[#DFD2CB]">
            <button
              type="button"
              onClick={() => setSubView("bookings")}
              className={`px-3.5 py-1.5 rounded-lg text-[12px] font-semibold ${
                subView === "bookings" ? "bg-[#2B2028] text-white" : "text-[#6E6268]"
              }`}
            >
              حجوزات الخدمات ({bookings.length})
            </button>
            <button
              type="button"
              onClick={() => setSubView("agreements")}
              className={`px-3.5 py-1.5 rounded-lg text-[12px] font-semibold ${
                subView === "agreements" ? "bg-[#2B2028] text-white" : "text-[#6E6268]"
              }`}
            >
              اتفاقات التعاون المستقلة ({agreements.length})
            </button>
          </div>
        </div>

        {subView === "bookings" ? (
          <div className="overflow-x-auto rounded-2xl border border-[#DFD2CB]">
            <table className="w-full text-right text-[12.5px]">
              <thead className="bg-[#F7F3EF] text-[#2B2028] border-b border-[#DFD2CB]">
                <tr>
                  <th className="py-3 px-4">الكود</th>
                  <th className="py-3 px-3">البراند والفرع</th>
                  <th className="py-3 px-3">مصدر الحجز (Attribution)</th>
                  <th className="py-3 px-3">الموعد</th>
                  <th className="py-3 px-3">الإجمالي</th>
                  <th className="py-3 px-3">حالة الحجز والعربون</th>
                  <th className="py-3 px-3">ضابط الحوكمة</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#DFD2CB]/60">
                {bookings.map((bk) => (
                  <tr key={bk.id} className="hover:bg-[#F7F3EF]/50">
                    <td className="py-3 px-4 font-mono font-semibold text-[#2B2028]">{bk.code}</td>
                    <td className="py-3 px-3">
                      <p className="font-semibold text-[#262124]">{bk.brandName}</p>
                      <p className="text-[11px] text-[#6E6268]">{bk.branchName}</p>
                    </td>
                    <td className="py-3 px-3">
                      <BookingOriginBadge origin={bk.originSource} />
                    </td>
                    <td className="py-3 px-3 text-[11.5px]">
                      {bk.dateLabel} • {bk.timeSlot}
                    </td>
                    <td className="py-3 px-3 font-bold tabular-nums">{formatEgp(bk.totalEgp)}</td>
                    <td className="py-3 px-3 space-y-1">
                      <BookingStatusBadge status={bk.status} />
                      <div>
                        <DepositStatusBadge status={bk.depositStatus} />
                      </div>
                    </td>
                    <td className="py-3 px-3">
                      <button
                        type="button"
                        onClick={() =>
                          setAdminPermissionDeniedBanner(
                            `IMMUTABLE_PAYMENT_FACT: لا يحق للإدارة (${ADMIN_ROLE_META[adminRole].labelAr}) تأكيد استلام عربون خارجي بدلاً من البراند (PRD §14.3).`,
                          )
                        }
                        className="text-[11px] text-[#94601E] underline"
                      >
                        اختبار منع تعديل العربون
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <div className="overflow-x-auto rounded-2xl border border-[#DFD2CB]">
            <table className="w-full text-right text-[12.5px]">
              <thead className="bg-[#F7F3EF] text-[#2B2028] border-b border-[#DFD2CB]">
                <tr>
                  <th className="py-3 px-4">معرف الاتفاق</th>
                  <th className="py-3 px-3">البراند ↔ الموديل</th>
                  <th className="py-3 px-3">الإصدار وحالة الاتفاق</th>
                  <th className="py-3 px-3">المقابل</th>
                  <th className="py-3 px-3">إعلانات ممولة</th>
                  <th className="py-3 px-3">حماية العقد</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#DFD2CB]/60">
                {agreements.map((ag) => (
                  <tr key={ag.id} className="hover:bg-[#F7F3EF]/50">
                    <td className="py-3 px-4 font-mono text-[11.5px]">{ag.id}</td>
                    <td className="py-3 px-3">
                      <p className="font-semibold text-[#262124]">{ag.brandName}</p>
                      <p className="text-[11px] text-[#AA8065]">مع الموديل: {ag.modelName}</p>
                    </td>
                    <td className="py-3 px-3">
                      <span className="px-2 py-0.5 rounded bg-[#EDE5E0] text-[10.5px] font-mono ml-1.5">
                        v{ag.version}
                      </span>
                      <AgreementStatusBadge status={ag.status} />
                    </td>
                    <td className="py-3 px-3">
                      {ag.compensationType === "TFP" ? "TFP" : formatEgp(ag.amountEgp || 0)}
                    </td>
                    <td className="py-3 px-3">
                      <span
                        className={`px-2 py-0.5 rounded-full text-[10.5px] font-semibold ${
                          ag.permissions.paidAdvertising
                            ? "bg-[#E9F3EE] text-[#2C6650]"
                            : "bg-[#FAEDED] text-[#9B3737]"
                        }`}
                      >
                        {ag.permissions.paidAdvertising ? "مصرح بالعقد" : "مغلق افتراضياً"}
                      </span>
                    </td>
                    <td className="py-3 px-3">
                      <button
                        type="button"
                        onClick={() =>
                          setAdminPermissionDeniedBanner(
                            "IMMUTABLE_CONTRACT_RIGHTS: لا تملك لوحة الإدارة صلاحية تفعيل أذونات إعلانات أو تعديل بنود عقد موقع نيابة عن الطرفين.",
                          )
                        }
                        className="text-[11px] text-[#9B3737] underline"
                      >
                        اختبار منع تعديل الحقوق
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
};
