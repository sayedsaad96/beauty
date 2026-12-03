import React, { useState } from "react";
import {
  AlertTriangle,
  Calendar,
  CheckCircle2,
  Eye,
  EyeOff,
  FileCheck,
  Image as ImageIcon,
  Lock,
  Plus,
  Send,
  ShieldAlert,
  ShieldCheck,
  Smartphone,
  Sparkles,
} from "lucide-react";
import { EXTRA_EDITORIAL_PHOTOS } from "../../data/adminAndRetentionData";
import { PHOTOS } from "../../data/mockData";
import { usePrototype } from "../../store/PrototypeContext";
import { CmsPlacement, CmsPublishStatus, ServiceCategory } from "../../types/prototype";
import { Button, FilterChip, Wordmark } from "../ui/DesignSystem";

const LICENSED_IMAGE_GALLERY = [
  { label: "عروس الطرحة الكلاسيكية (مرخصة)", url: PHOTOS.veilEditorial },
  { label: "مخمل السواريه الدافئ (مرخصة)", url: PHOTOS.softRedLip },
  { label: "أناقة الحجاب الحريري (مرخصة)", url: PHOTOS.hijabWhiteBridal },
  { label: "كواليس استوديو المحترفين (مرخصة)", url: EXTRA_EDITORIAL_PHOTOS.proStudioBrushAction },
  { label: "نضارة البشرة الزجاجية (مرخصة)", url: PHOTOS.makeupTexture },
];

// ——— SECTION 6: CMS & EDITORIAL CONTENT MANAGER WITH LIVE ANDROID PREVIEW ———
export const AdminCmsSection: React.FC = () => {
  const { cmsItems, saveAndPublishCmsItem, setWorkspaceMode, switchRole, showToast } =
    usePrototype();

  const [selectedId, setSelectedId] = useState<string>(
    cmsItems.find((i) => i.status === "DRAFT")?.id || cmsItems[0].id,
  );
  const current = cmsItems.find((i) => i.id === selectedId) || cmsItems[0];

  const [title, setTitle] = useState(current.title);
  const [subtitle, setSubtitle] = useState(current.subtitle);
  const [badge, setBadge] = useState(current.badge);
  const [placement, setPlacement] = useState<CmsPlacement>(current.placement);
  const [audience, setAudience] = useState<"all" | "client" | "professionals" | "models">(
    current.audience,
  );
  const [areaScope, setAreaScope] = useState(current.areaScope);
  const [imageUrl, setImageUrl] = useState(current.imageUrl);
  const [linkedCategory, setLinkedCategory] = useState<ServiceCategory>(
    current.linkedCategory || "سواريه وخطوبة",
  );
  const [rightsVerified, setRightsVerified] = useState(current.rightsVerified);
  const [rightsNote, setRightsNote] = useState(current.rightsLicenseNote);
  const [scheduledFor, setScheduledFor] = useState(
    current.scheduledForLabel || "٢٢ نوفمبر ٢٠٢٦ • ١٠:٠٠ ص",
  );

  const loadItemIntoEditor = (id: string) => {
    const found = cmsItems.find((x) => x.id === id);
    if (!found) return;
    setSelectedId(found.id);
    setTitle(found.title);
    setSubtitle(found.subtitle);
    setBadge(found.badge);
    setPlacement(found.placement);
    setAudience(found.audience);
    setAreaScope(found.areaScope);
    setImageUrl(found.imageUrl);
    setLinkedCategory(found.linkedCategory || "سواريه وخطوبة");
    setRightsVerified(found.rightsVerified);
    setRightsNote(found.rightsLicenseNote);
    setScheduledFor(found.scheduledForLabel || "٢٢ نوفمبر ٢٠٢٦ • ١٠:٠٠ ص");
  };

  const handleCreateNewDraft = () => {
    setSelectedId("");
    setTitle("إطلالات عروس الشتاء المخملية ٢٠٢٧");
    setSubtitle("مجموعة تحريرية منتقاة لباقات الزفاف والخطوبة المعتمدة في القاهرة الكبرى");
    setBadge("مجموعة جديدة");
    setPlacement("CAMPAIGN_BANNER");
    setAudience("client");
    setAreaScope("القاهرة الكبرى");
    setImageUrl(PHOTOS.bridalRoyal);
    setRightsVerified(true);
    setRightsNote("موافقة عرض وترويج سارية من البراند صاحب العمل — دون نقل ملكية الصورة للمنصة.");
  };

  const handleSaveStatus = (nextStatus: CmsPublishStatus) => {
    const ok = saveAndPublishCmsItem({
      id: selectedId || undefined,
      title,
      subtitle,
      badge,
      placement,
      audience,
      areaScope,
      imageUrl,
      linkedCategory,
      rightsVerified,
      rightsLicenseNote: rightsNote,
      status: nextStatus,
      scheduledForLabel: nextStatus === "SCHEDULED" ? scheduledFor : undefined,
    });
    if (ok) {
      showToast(
        nextStatus === "PUBLISHED"
          ? "تم نشر المحتوى التحريري فوراً في واجهة أندرويد!"
          : `تم حفظ العنصر بحالة ${nextStatus}`,
        "success",
      );
    }
  };

  return (
    <div className="space-y-5">
      {/* Header & Copyright Non-Ownership Safeguard */}
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] flex flex-wrap items-center justify-between gap-4">
        <div className="space-y-1">
          <h2 className="font-editorial text-[25px] font-bold text-[#262124]">
            نظام إدارة المحتوى التحريري والصفحة الرئيسية (CMS)
          </h2>
          <p className="text-[12.5px] text-[#6E6268]">
            تحكم في المجموعات التحريرية، البانرات، التصنيفات، وأقسام الاكتشاف المحلي مع معاينة
            أندرويد حية وفحص إلزامي لتراخيص الصور.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button
            size="sm"
            variant="outline"
            icon={<Plus className="w-4 h-4" />}
            onClick={handleCreateNewDraft}
          >
            إنشاء بانر / مجموعة جديدة
          </Button>
          <Button
            size="sm"
            variant="secondary"
            icon={<Smartphone className="w-4 h-4" />}
            onClick={() => {
              switchRole("client");
              setWorkspaceMode("android");
            }}
          >
            فتح رئيسية العميلة في أندرويد
          </Button>
        </div>
      </div>

      <div className="p-3.5 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/40 text-[12px] text-[#262124] flex items-center gap-2.5">
        <ShieldCheck className="w-4 h-4 text-[#AA8065] shrink-0" />
        <span>
          <strong>ضمان حقوق الملكية الفكرية (FR-A13 / FR-A14):</strong> إبراز أي صورة في CMS لا يمنح
          الإدارة ملكية الصورة؛ يُسمح فقط بعرض الأعمال التي تتضمن موافقة عرض وترويج سارية ومستقلة عن
          موافقات الإعلانات الخارجية.
        </span>
      </div>

      {/* Split Desktop CMS Workspace: List + Editor + Live 393px Android RTL Preview */}
      <div className="grid xl:grid-cols-12 gap-5 items-start">
        {/* Column 1: CMS Content Items List (3 cols) */}
        <div className="xl:col-span-3 bg-white p-4 rounded-3xl border border-[#DFD2CB] space-y-3">
          <h3 className="text-[14px] font-bold text-[#2B2028]">
            عناصر المحتوى ({cmsItems.length})
          </h3>
          <div className="space-y-2">
            {cmsItems.map((item) => {
              const active = item.id === selectedId;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => loadItemIntoEditor(item.id)}
                  className={`w-full p-3 rounded-2xl border text-right space-y-1.5 transition ${
                    active
                      ? "bg-[#F4ECE5] border-[#2B2028]"
                      : "bg-[#F7F3EF] border-[#DFD2CB] hover:bg-white"
                  }`}
                >
                  <div className="flex items-center justify-between gap-1">
                    <span className="text-[10px] font-mono text-[#AA8065]">{item.placement}</span>
                    <span
                      className={`px-2 py-0.5 rounded-full text-[10px] font-semibold ${
                        item.status === "PUBLISHED"
                          ? "bg-[#E9F3EE] text-[#2C6650]"
                          : item.status === "SCHEDULED"
                            ? "bg-[#FAF1E4] text-[#94601E]"
                            : "bg-[#EDE5E0] text-[#6E6268]"
                      }`}
                    >
                      {item.status}
                    </span>
                  </div>
                  <p className="text-[12.5px] font-semibold text-[#262124] line-clamp-2">
                    {item.title}
                  </p>
                  <p className="text-[10.5px] text-[#6E6268]">{item.updatedAtLabel}</p>
                </button>
              );
            })}
          </div>
        </div>

        {/* Column 2: CMS Editor Form (5 cols) */}
        <div className="xl:col-span-5 bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
          <div className="flex items-center justify-between border-b border-[#DFD2CB] pb-3">
            <h3 className="text-[16px] font-bold text-[#262124]">
              {selectedId ? "تحرير العنصر التحريري" : "إنشاء مادة تحريرية جديدة"}
            </h3>
            <span className="text-[11px] text-[#AA8065] font-medium">
              Draft → Review → Schedule / Publish
            </span>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1">
              <label className="text-[11.5px] font-semibold text-[#262124]">
                موضع العرض (Placement)
              </label>
              <select
                value={placement}
                onChange={(e) => setPlacement(e.target.value as CmsPlacement)}
                className="w-full min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
              >
                <option value="HOMEPAGE_HERO">غلاف الصفحة الرئيسية (HOMEPAGE_HERO)</option>
                <option value="CAMPAIGN_BANNER">بانر حملة تحريري (CAMPAIGN_BANNER)</option>
                <option value="EDITORIAL_COLLECTION">مجموعة إطلالات (EDITORIAL_COLLECTION)</option>
                <option value="EDUCATIONAL_TIP">نصيحة جمال تحريرية (EDUCATIONAL_TIP)</option>
                <option value="ANNOUNCEMENT_STRIP">شريط تنويه علوي (ANNOUNCEMENT)</option>
              </select>
            </div>

            <div className="space-y-1">
              <label className="text-[11.5px] font-semibold text-[#262124]">الجمهور المستهدف</label>
              <select
                value={audience}
                onChange={(e) => setAudience(e.target.value as typeof audience)}
                className="w-full min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
              >
                <option value="client">العميلات والزائرات</option>
                <option value="professionals">خبيرات المكياج والبيوتي سنترز</option>
                <option value="models">الموديلز فقط (١٨+)</option>
                <option value="all">جميع الأدوار</option>
              </select>
            </div>
          </div>

          <div className="space-y-1">
            <label className="text-[11.5px] font-semibold text-[#262124]">
              العنوان الرئيسي (عربي طبيعي)
            </label>
            <input
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              className="w-full min-h-[42px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            />
          </div>

          <div className="space-y-1">
            <label className="text-[11.5px] font-semibold text-[#262124]">الوصف المختصر</label>
            <textarea
              rows={2}
              value={subtitle}
              onChange={(e) => setSubtitle(e.target.value)}
              className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1">
              <label className="text-[11.5px] font-semibold text-[#262124]">
                شارة التصنيف (Badge)
              </label>
              <input
                type="text"
                value={badge}
                onChange={(e) => setBadge(e.target.value)}
                className="w-full min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
              />
            </div>
            <div className="space-y-1">
              <label className="text-[11.5px] font-semibold text-[#262124]">النطاق الجغرافي</label>
              <input
                type="text"
                value={areaScope}
                onChange={(e) => setAreaScope(e.target.value)}
                className="w-full min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <label className="text-[11.5px] font-semibold text-[#262124]">
              اختيار صورة مرخصة الحقوق للعرض:
            </label>
            <div className="flex gap-2 overflow-x-auto no-scrollbar pb-1">
              {LICENSED_IMAGE_GALLERY.map((img) => (
                <button
                  key={img.url}
                  type="button"
                  onClick={() => setImageUrl(img.url)}
                  className={`shrink-0 p-1 rounded-xl border-2 transition ${
                    imageUrl === img.url ? "border-[#2B2028]" : "border-transparent"
                  }`}
                >
                  <img
                    src={img.url}
                    alt={img.label}
                    className="w-16 h-16 rounded-lg object-cover"
                  />
                </button>
              ))}
            </div>
          </div>

          {/* Mandatory Rights Verification Checkbox */}
          <label className="p-3.5 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] flex items-start gap-2.5 cursor-pointer">
            <input
              type="checkbox"
              checked={rightsVerified}
              onChange={(e) => setRightsVerified(e.target.checked)}
              className="w-4 h-4 accent-[#2B2028] mt-1"
            />
            <div className="text-[11.5px] space-y-0.5">
              <p className="font-semibold text-[#2B2028]">
                إقرار التحقق من سريان ترخيص العرض والترويج (إلزامي قبل النشر)
              </p>
              <p className="text-[#6E6268]">{rightsNote}</p>
            </div>
          </label>

          <div className="space-y-1">
            <label className="text-[11.5px] font-semibold text-[#262124]">
              موعد النشر المجدول (اختياري)
            </label>
            <input
              type="text"
              value={scheduledFor}
              onChange={(e) => setScheduledFor(e.target.value)}
              className="w-full min-h-[38px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12px]"
            />
          </div>

          <div className="grid grid-cols-3 gap-2 pt-2">
            <Button size="sm" variant="outline" onClick={() => handleSaveStatus("DRAFT")}>
              حفظ كمسودة
            </Button>
            <Button size="sm" variant="nude" onClick={() => handleSaveStatus("SCHEDULED")}>
              جدولة النشر
            </Button>
            <Button
              size="sm"
              variant="primary"
              icon={<Send className="w-3.5 h-3.5" />}
              onClick={() => handleSaveStatus("PUBLISHED")}
            >
              اعتماد ونشر الآن
            </Button>
          </div>
        </div>

        {/* Column 3: Live Side-by-Side 393px Android RTL Preview (4 cols) */}
        <div className="xl:col-span-4 bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-3">
          <div className="flex items-center justify-between">
            <span className="text-[12px] font-bold text-[#2B2028] flex items-center gap-1.5">
              <Smartphone className="w-4 h-4 text-[#AA8065]" />
              معاينة أندرويد الحية (RTL • 393px)
            </span>
            <span className="px-2 py-0.5 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[10.5px] font-semibold">
              {placement}
            </span>
          </div>

          <div
            dir="rtl"
            className="mx-auto w-full max-w-[350px] rounded-[34px] border-[6px] border-[#221A20] bg-[#F7F3EF] overflow-hidden shadow-xl"
          >
            <div className="px-4 py-2.5 bg-[#F7F3EF] border-b border-[#DFD2CB] flex items-center justify-between">
              <Wordmark size="sm" foil />
              <span className="text-[10px] text-[#6E6268]">{areaScope}</span>
            </div>

            <div className="p-3.5 space-y-3">
              {placement === "HOMEPAGE_HERO" ? (
                <div className="relative h-64 rounded-3xl overflow-hidden bg-[#221A20] text-[#F7F3EF]">
                  <img
                    src={imageUrl}
                    alt={title}
                    className="w-full h-full object-cover opacity-90"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-[#221A20] via-[#221A20]/30 to-transparent" />
                  <div className="absolute top-3 right-3 px-2.5 py-0.5 rounded-full bg-white/15 backdrop-blur-md text-[10px]">
                    {badge}
                  </div>
                  <div className="absolute bottom-3.5 right-3.5 left-3.5 space-y-1">
                    <h4 className="font-editorial text-[21px] font-bold leading-tight">{title}</h4>
                    <p className="text-[11px] text-[#DFD2CB] line-clamp-2">{subtitle}</p>
                  </div>
                </div>
              ) : (
                <div className="rounded-3xl bg-[#2B2028] text-[#F7F3EF] p-3.5 flex items-center gap-3 border border-[#AA8065]/40">
                  <img
                    src={imageUrl}
                    alt={title}
                    className="w-20 h-24 arch-sm object-cover shrink-0 border border-[#E8CDB8]/50"
                  />
                  <div className="space-y-1 min-w-0">
                    <span className="inline-block px-2 py-0.5 rounded-full bg-[#AA8065]/30 text-[#E8CDB8] text-[9.5px]">
                      {badge}
                    </span>
                    <h4 className="font-editorial text-[16px] font-bold leading-snug">{title}</h4>
                    <p className="text-[10.5px] text-[#DFD2CB] line-clamp-2">{subtitle}</p>
                  </div>
                </div>
              )}

              <div className="p-2.5 rounded-2xl bg-white border border-[#DFD2CB] text-[10.5px] text-[#6E6268] flex items-center justify-between">
                <span>حالة حقوق العرض:</span>
                <strong className={rightsVerified ? "text-[#2C6650]" : "text-[#9B3737]"}>
                  {rightsVerified ? "موثقة ومصرح بها" : "موقوف لحين التحقق"}
                </strong>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};

// ——— SECTION 7: CONTENT MODERATION & CASTING SAFETY QUEUES ———
export const AdminModerationSection: React.FC = () => {
  const { moderationCases, resolveModerationCase, setWorkspaceMode, switchRole, showToast } =
    usePrototype();

  const [selectedCaseId, setSelectedCaseId] = useState<string>(moderationCases[0].id);
  const [categoryFilter, setCategoryFilter] = useState<string>("all");
  const [decisionNote, setDecisionNote] = useState(
    "تم التحقق من عنوان المقر التجاري ووضوح شروط الجلسة وإغلاق الإعلانات الممولة افتراضياً.",
  );

  const filteredCases = moderationCases.filter(
    (c) => categoryFilter === "all" || c.category === categoryFilter,
  );
  const activeCase = moderationCases.find((c) => c.id === selectedCaseId) || moderationCases[0];

  const handleDecision = (
    decision: "APPROVED" | "CHANGES_REQUESTED" | "RESTRICTED" | "REJECTED",
  ) => {
    const ok = resolveModerationCase(activeCase.id, decision, decisionNote);
    if (ok) {
      showToast(
        decision === "APPROVED" && activeCase.id === "mod-first-casting-velvet"
          ? "تم اعتماد أول Casting لدار فيلفت — أصبح مرئياً الآن للموديلز في تطبيق أندرويد!"
          : `تم تسجيل قرار المراجعة (${decision}) وتحديث سجل التدقيق`,
        decision === "RESTRICTED" || decision === "REJECTED" ? "warning" : "success",
      );
    }
  };

  return (
    <div className="space-y-5">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="font-editorial text-[25px] font-bold text-[#262124]">
              طوابير الإشراف وأمان الـ Casting وحقوق الصور
            </h2>
            <p className="text-[12.5px] text-[#6E6268]">
              مراجعة أول Casting للبراندات الجديدة، البلاغات العاجلة، ونزاعات حقوق الاستخدام مع حماية
              كاملة لهوية المبلِّغة.
            </p>
          </div>
          <Button
            size="sm"
            variant="outline"
            icon={<Smartphone className="w-4 h-4" />}
            onClick={() => {
              switchRole("model");
              setWorkspaceMode("android");
            }}
          >
            فتح فرص الموديل في أندرويد للمقارنة
          </Button>
        </div>

        <div className="flex items-center gap-1.5 flex-wrap">
          {[
            { id: "all", label: "كل القضايا" },
            { id: "FIRST_CASTING_REVIEW", label: "أول Casting لبراند جديد" },
            { id: "UNSAFE_CASTING", label: "فرص غير آمنة" },
            { id: "PORTFOLIO_RIGHTS", label: "حقوق صور وملكية" },
            { id: "APPEAL_REQUEST", label: "التماسات واسترداد ملكية" },
          ].map((f) => (
            <FilterChip
              key={f.id}
              label={f.label}
              active={categoryFilter === f.id}
              onClick={() => setCategoryFilter(f.id)}
            />
          ))}
        </div>
      </div>

      <div className="grid lg:grid-cols-12 gap-5 items-start">
        {/* Queue List (5 cols) */}
        <div className="lg:col-span-5 bg-white p-4 rounded-3xl border border-[#DFD2CB] space-y-2.5">
          {filteredCases.map((mc) => {
            const selected = mc.id === activeCase.id;
            return (
              <button
                key={mc.id}
                type="button"
                onClick={() => setSelectedCaseId(mc.id)}
                className={`w-full p-4 rounded-2xl border text-right space-y-2 transition ${
                  selected
                    ? "bg-[#F4ECE5] border-[#2B2028]"
                    : "bg-[#F7F3EF] border-[#DFD2CB] hover:bg-white"
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="font-mono text-[11px] font-bold text-[#2B2028]">
                    {mc.caseCode}
                  </span>
                  <span
                    className={`px-2 py-0.5 rounded-full text-[10.5px] font-semibold ${
                      mc.severity === "CRITICAL"
                        ? "bg-[#FAEDED] text-[#9B3737]"
                        : mc.severity === "HIGH"
                          ? "bg-[#FAF1E4] text-[#94601E]"
                          : "bg-[#EDE5E0] text-[#262124]"
                    }`}
                  >
                    {mc.severity} • {mc.status}
                  </span>
                </div>
                <p className="text-[13px] font-semibold text-[#262124] leading-snug">
                  {mc.subjectTitle}
                </p>
                <p className="text-[11px] text-[#6E6268]">{mc.createdAtLabel}</p>
              </button>
            );
          })}
        </div>

        {/* Case Detail & Decision Panel (7 cols) */}
        <div className="lg:col-span-7 bg-white p-6 rounded-3xl border border-[#DFD2CB] space-y-4">
          <div className="flex flex-wrap items-start justify-between gap-3 border-b border-[#DFD2CB] pb-4">
            <div className="space-y-1">
              <span className="text-[11px] font-semibold text-[#AA8065]">
                {activeCase.caseCode} • {activeCase.category}
              </span>
              <h3 className="font-editorial text-[22px] font-bold text-[#262124]">
                {activeCase.subjectTitle}
              </h3>
              <p className="text-[12px] text-[#2C6650] flex items-center gap-1.5">
                <EyeOff className="w-3.5 h-3.5" />
                حماية المبلِّغ: {activeCase.reporterMasked}
              </p>
            </div>
            <span className="px-3 py-1 rounded-full bg-[#2B2028] text-[#F7F3EF] text-[11.5px] font-semibold">
              الحالة: {activeCase.status}
            </span>
          </div>

          <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2 text-[13px] leading-relaxed">
            <p className="font-semibold text-[#2B2028]">ملخص القضية والسجل المرتبط:</p>
            <p>{activeCase.summary}</p>
          </div>

          {activeCase.category === "FIRST_CASTING_REVIEW" && (
            <div className="p-3.5 rounded-2xl bg-[#FAF1E4] border border-[#94601E]/30 text-[12px] text-[#262124]">
              <strong>ضابط سلامة مهم (Section 16):</strong> اعتماد الإدارة لأول إعلان Casting للبراند
              يتحقق من جدية المقر المهني فقط، <strong>ولا يُعد بديلاً</strong> عن تحقق سن الموديل ١٨+ أو
              أهليتها التعاقدية أو موافقتها المستقلة على عقد الجلسة.
            </div>
          )}

          <div className="space-y-2">
            <h4 className="text-[13px] font-bold text-[#2B2028]">الأدلة المتاحة للمراجع المختص:</h4>
            <ul className="space-y-1.5 text-[12px]">
              {activeCase.evidenceItems.map((ev, i) => (
                <li
                  key={i}
                  className="p-2.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB]/80 flex items-start gap-2"
                >
                  <FileCheck className="w-4 h-4 text-[#AA8065] shrink-0 mt-0.5" />
                  <span>{ev}</span>
                </li>
              ))}
            </ul>
          </div>

          <div className="space-y-1.5">
            <label className="text-[12px] font-semibold text-[#262124]">
              ملاحظة القرار وإشعار الطرف المعني (تُوثق في Audit Log):
            </label>
            <textarea
              rows={2}
              value={decisionNote}
              onChange={(e) => setDecisionNote(e.target.value)}
              className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
            />
          </div>

          <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 pt-1">
            <Button size="sm" variant="primary" onClick={() => handleDecision("APPROVED")}>
              اعتماد ونشر
            </Button>
            <Button size="sm" variant="nude" onClick={() => handleDecision("CHANGES_REQUESTED")}>
              طلب تعديلات
            </Button>
            <Button size="sm" variant="secondary" onClick={() => handleDecision("RESTRICTED")}>
              تقييد وقائي فوري
            </Button>
            <Button size="sm" variant="destructive" onClick={() => handleDecision("REJECTED")}>
              رفض وإغلاق
            </Button>
          </div>

          {/* Timeline */}
          <div className="pt-3 border-t border-[#DFD2CB] space-y-2">
            <h4 className="text-[12.5px] font-bold text-[#2B2028]">الخط الزمني للقضية:</h4>
            {activeCase.timeline.map((tl, idx) => (
              <div
                key={idx}
                className="p-2.5 rounded-xl bg-[#F7F3EF] text-[11.5px] flex items-center justify-between gap-2"
              >
                <span>
                  <strong>{tl.actor}:</strong> {tl.event}
                </span>
                <span className="text-[#6E6268] shrink-0">{tl.timeLabel}</span>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
};
