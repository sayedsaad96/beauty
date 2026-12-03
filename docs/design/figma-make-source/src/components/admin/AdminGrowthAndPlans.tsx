import React, { useState } from "react";
import {
  Award,
  Check,
  CheckCircle2,
  Copy,
  Gift,
  Link2,
  LockOpen,
  Megaphone,
  Plus,
  RefreshCw,
  ShieldCheck,
  Smartphone,
  Sparkles,
  X,
} from "lucide-react";
import { usePrototype } from "../../store/PrototypeContext";
import {
  Button,
  EntitlementOriginBadge,
  FilterChip,
  formatEgp,
  PromotionalGrantStatusBadge,
} from "../ui/DesignSystem";

// ——— SECTION 8: MARKETING CAMPAIGNS, 7-STEP BUILDER & INVITATIONS ———
export const AdminCampaignsSection: React.FC = () => {
  const {
    growthCampaigns,
    campaignInvites,
    adminCampaignBuilderOpen,
    setAdminCampaignBuilderOpen,
    createGrowthCampaign,
    generateCampaignInvite,
    simulateInviteRegistrationAndGrant,
    revokeCampaignInvite,
    setAdminSection,
    showToast,
  } = usePrototype();

  // 7-Step Campaign Wizard State
  const [wizardStep, setWizardStep] = useState<1 | 2 | 3 | 4 | 5 | 6 | 7>(1);
  const [cmpName, setCmpName] = useState(
    "برنامج المحترفين المؤسسين — الدفعة الثانية (القاهرة الكبرى)",
  );
  const [cmpObjective, setCmpObjective] = useState(
    "استقطاب ٥٠ خبيرة مكياج وبيوتي سنتر مكتملة الملف في الزمالك والتجمع والشيخ زايد.",
  );
  const [cmpDesc, setCmpDesc] = useState(
    "منحة ترويجية مجانية لمدة ٩٠ يوماً (قابلة للضبط وليست التزاماً تجارياً دائماً) دون أي خصم تلقائي بعد الانتهاء.",
  );
  const [cmpAudience, setCmpAudience] = useState<
    ("makeup_artist" | "beauty_center" | "model" | "client")[]
  >(["makeup_artist", "beauty_center"]);
  const [cmpArea, setCmpArea] = useState(
    "القاهرة الكبرى (التجمع • الزمالك • الشيخ زايد • مصر الجديدة)",
  );
  const [cmpRules, setCmpRules] = useState<string[]>([
    "توثيق رقم الهاتف بـ OTP باسم صاحبة البراند",
    "اكتمال ملف البراند ونشر خدمة نشطة واحدة على الأقل",
    "رفع ٣ صور أعمال مرخصة الحقوق في المعرض",
  ]);
  const [cmpDuration, setCmpDuration] = useState<30 | 60 | 90>(90);
  const [cmpMaxSeats, setCmpMaxSeats] = useState<number>(50);
  const [cmpBudget, setCmpBudget] = useState<number>(22000);

  // Quick Invite Generator State
  const [selectedCampaignForInvite, setSelectedCampaignForInvite] = useState<string>(
    growthCampaigns[0]?.id || "cmp-founding-pros-90",
  );
  const [invTargetRole, setInvTargetRole] = useState<"makeup_artist" | "beauty_center" | "model">(
    "makeup_artist",
  );
  const [invArea, setInvArea] = useState("التجمع الخامس");
  const [invHint, setInvHint] = useState("خبيرة مكياج عرائس مرشحة للانضمام");

  const derivedBenefitLabel =
    cmpAudience.includes("makeup_artist") || cmpAudience.includes("beauty_center")
      ? `${cmpDuration} يومًا من مزايا Professional Pro — مجانًا (بدون سحب تلقائي)`
      : cmpAudience.includes("model")
        ? `منفعة إبراز ملف الموديل ${cmpDuration} يومًا (مخصصة لدور الموديل — ليست Professional Pro)`
        : `قسيمة ولاء عميلة محددة الصلاحية (${cmpDuration} يوماً — ليست Professional Pro)`;

  const toggleAudience = (role: "makeup_artist" | "beauty_center" | "model" | "client") => {
    // Prevent mixing Brand Pro with Client/Model in a single entitlement bundle
    if (role === "model" || role === "client") {
      setCmpAudience([role]);
      return;
    }
    setCmpAudience((prev) => {
      const clean = prev.filter((r) => r === "makeup_artist" || r === "beauty_center");
      return clean.includes(role)
        ? clean.length > 1
          ? clean.filter((r) => r !== role)
          : clean
        : [...clean, role];
    });
  };

  return (
    <div className="space-y-6">
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] flex flex-wrap items-center justify-between gap-4">
        <div className="space-y-1">
          <span className="text-[11px] font-semibold text-[#AA8065]">
            FOUNDING PARTNERS & ACQUISITION GOVERNANCE
          </span>
          <h2 className="font-editorial text-[26px] font-bold text-[#262124]">
            إدارة الحملات التسويقية والدعوات وبرنامج المؤسسين
          </h2>
          <p className="text-[12.5px] text-[#6E6268]">
            استقطاب منضبط بأكواد دعوة مشفرة وسقف مقاعد وميزانية واضحة؛ يُقاس النجاح بالتفعيل الفعلي
            والعودة في الأسبوع الرابع لا بمجرد إرسال الدعوات.
          </p>
        </div>
        <Button
          icon={<Plus className="w-4 h-4" />}
          onClick={() => {
            setWizardStep(1);
            setAdminCampaignBuilderOpen(!adminCampaignBuilderOpen);
          }}
        >
          {adminCampaignBuilderOpen
            ? "إغلاق معالج إنشاء الحملة"
            : "إنشاء حملة جديدة (معالج ٧ خطوات)"}
        </Button>
      </div>

      {/* Interactive 7-Step Campaign Builder Wizard (Section 17 Exact Spec!) */}
      {adminCampaignBuilderOpen && (
        <div className="bg-white rounded-3xl border-2 border-[#2B2028] shadow-xl overflow-hidden">
          <div className="p-5 bg-[#2B2028] text-[#F7F3EF] space-y-3">
            <div className="flex items-center justify-between">
              <h3 className="font-editorial text-[22px] font-bold">
                معالج إنشاء حملة نمو محكومة (الخطوة {wizardStep} من ٧)
              </h3>
              <button
                type="button"
                onClick={() => setAdminCampaignBuilderOpen(false)}
                className="w-8 h-8 rounded-full bg-white/15 flex items-center justify-center text-white"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <div className="grid grid-cols-7 gap-1.5">
              {[
                "١. المعلومات",
                "٢. الجمهور",
                "٣. الأهلية",
                "٤. المزايا",
                "٥. المدة",
                "٦. الميزانية",
                "٧. الاعتماد",
              ].map((lbl, idx) => {
                const st = (idx + 1) as 1 | 2 | 3 | 4 | 5 | 6 | 7;
                return (
                  <button
                    key={lbl}
                    type="button"
                    onClick={() => setWizardStep(st)}
                    className={`py-1.5 px-2 rounded-xl text-[11px] font-semibold transition ${
                      wizardStep === st
                        ? "bg-[#AA8065] text-white"
                        : wizardStep > st
                          ? "bg-white/20 text-[#F7F3EF]"
                          : "bg-white/10 text-[#DFD2CB]/70"
                    }`}
                  >
                    {lbl}
                  </button>
                );
              })}
            </div>
          </div>

          <div className="p-6 space-y-4">
            {wizardStep === 1 && (
              <div className="space-y-3">
                <h4 className="text-[15px] font-bold text-[#262124]">
                  الخطوة ١ — معلومات الحملة والهدف التشغيلي
                </h4>
                <div className="grid md:grid-cols-2 gap-3">
                  <div className="space-y-1">
                    <label className="text-[12px] font-semibold">اسم الحملة</label>
                    <input
                      type="text"
                      value={cmpName}
                      onChange={(e) => setCmpName(e.target.value)}
                      className="w-full min-h-[42px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
                    />
                  </div>
                  <div className="space-y-1">
                    <label className="text-[12px] font-semibold">الهدف القابل للقياس</label>
                    <input
                      type="text"
                      value={cmpObjective}
                      onChange={(e) => setCmpObjective(e.target.value)}
                      className="w-full min-h-[42px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
                    />
                  </div>
                </div>
                <div className="space-y-1">
                  <label className="text-[12px] font-semibold">الوصف الداخلي لفريق الإدارة</label>
                  <textarea
                    rows={2}
                    value={cmpDesc}
                    onChange={(e) => setCmpDesc(e.target.value)}
                    className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
                  />
                </div>
              </div>
            )}

            {wizardStep === 2 && (
              <div className="space-y-3">
                <h4 className="text-[15px] font-bold text-[#262124]">
                  الخطوة ٢ — اختيار الجمهور المستهدف
                </h4>
                <p className="text-[12px] text-[#6E6268]">
                  تُفصل حملات البراندات المحترفة عن مزايا الموديلز أو العميلات لمنع خلط مسمى
                  Professional Pro.
                </p>
                <div className="grid sm:grid-cols-4 gap-3">
                  {(
                    [
                      { id: "makeup_artist", label: "خبيرات المكياج" },
                      { id: "beauty_center", label: "البيوتي سنترز" },
                      { id: "model", label: "الموديلز (١٨+)" },
                      { id: "client", label: "العميلات" },
                    ] as const
                  ).map((aud) => (
                    <button
                      key={aud.id}
                      type="button"
                      onClick={() => toggleAudience(aud.id)}
                      className={`p-4 rounded-2xl border text-right font-semibold text-[13px] transition ${
                        cmpAudience.includes(aud.id)
                          ? "bg-[#2B2028] text-white border-[#2B2028]"
                          : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                      }`}
                    >
                      {aud.label}
                    </button>
                  ))}
                </div>
              </div>
            )}

            {wizardStep === 3 && (
              <div className="space-y-3">
                <h4 className="text-[15px] font-bold text-[#262124]">
                  الخطوة ٣ — شروط الأهلية والنطاق الجغرافي
                </h4>
                <div className="space-y-1">
                  <label className="text-[12px] font-semibold">المنطقة الجغرافية المستهدفة</label>
                  <input
                    type="text"
                    value={cmpArea}
                    onChange={(e) => setCmpArea(e.target.value)}
                    className="w-full min-h-[42px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
                  />
                </div>
                <div className="space-y-2">
                  <p className="text-[12px] font-semibold">ضوابط الاستحقاق الآلي قبل تفعيل المنحة:</p>
                  {cmpRules.map((rl, i) => (
                    <div
                      key={i}
                      className="p-2.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12px] flex items-center justify-between"
                    >
                      <span>• {rl}</span>
                      <button
                        type="button"
                        onClick={() => setCmpRules((prev) => prev.filter((_, idx) => idx !== i))}
                        className="text-[#9B3737] text-[11px]"
                      >
                        إزالة
                      </button>
                    </div>
                  ))}
                </div>
              </div>
            )}

            {wizardStep === 4 && (
              <div className="space-y-3">
                <h4 className="text-[15px] font-bold text-[#262124]">
                  الخطوة ٤ — المنفعة الترويجية المتوافقة مع الدور
                </h4>
                <div className="p-4 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/40 space-y-2">
                  <p className="text-[13.5px] font-bold text-[#2B2028]">{derivedBenefitLabel}</p>
                  <p className="text-[12px] text-[#6E6268]">
                    ضابط حوكمة: المنحة الترويجية لا تتجاوز أبداً بوابات الثقة والسلامة، ولا تُحسب كإيراد
                    مدفوع (MRR = 0).
                  </p>
                </div>
              </div>
            )}

            {wizardStep === 5 && (
              <div className="space-y-3">
                <h4 className="text-[15px] font-bold text-[#262124]">
                  الخطوة ٥ — تحديد مدة المنحة الترويجية (قابلة للضبط للاختبار)
                </h4>
                <div className="grid grid-cols-3 gap-3">
                  {([30, 60, 90] as const).map((d) => (
                    <button
                      key={d}
                      type="button"
                      onClick={() => setCmpDuration(d)}
                      className={`p-4 rounded-2xl border text-center space-y-1 transition ${
                        cmpDuration === d
                          ? "bg-[#2B2028] text-white border-[#2B2028]"
                          : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                      }`}
                    >
                      <p className="text-[22px] font-bold tabular-nums">{d} يوماً</p>
                      <p className="text-[11px] opacity-80">
                        {d === 90 ? "مثال برنامج المؤسسين (٣ شهور)" : "تجربة إطلاق مرحلية"}
                      </p>
                    </button>
                  ))}
                </div>
              </div>
            )}

            {wizardStep === 6 && (
              <div className="space-y-3">
                <h4 className="text-[15px] font-bold text-[#262124]">
                  الخطوة ٦ — سقف المستفيدين والميزانية والحدود
                </h4>
                <div className="grid sm:grid-cols-2 gap-4">
                  <div className="space-y-1">
                    <label className="text-[12px] font-semibold">
                      الحد الأقصى للمستفيدين (Seats Cap)
                    </label>
                    <input
                      type="number"
                      value={cmpMaxSeats}
                      onChange={(e) => setCmpMaxSeats(Number(e.target.value) || 10)}
                      className="w-full min-h-[42px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[14px] font-bold tabular-nums"
                    />
                  </div>
                  <div className="space-y-1">
                    <label className="text-[12px] font-semibold">
                      سقف الميزانية التشغيلية التقديرية (ج.م)
                    </label>
                    <input
                      type="number"
                      value={cmpBudget}
                      onChange={(e) => setCmpBudget(Number(e.target.value) || 5000)}
                      className="w-full min-h-[42px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[14px] font-bold tabular-nums"
                    />
                  </div>
                </div>
              </div>
            )}

            {wizardStep === 7 && (
              <div className="space-y-3">
                <h4 className="text-[15px] font-bold text-[#262124]">
                  الخطوة ٧ — المراجعة النهائية والاعتماد والنشر
                </h4>
                <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] grid sm:grid-cols-2 gap-2.5 text-[12.5px]">
                  <p>
                    <strong>الحملة:</strong> {cmpName}
                  </p>
                  <p>
                    <strong>الجمهور:</strong> {cmpAudience.join(" + ")}
                  </p>
                  <p>
                    <strong>المنطقة:</strong> {cmpArea}
                  </p>
                  <p>
                    <strong>المنفعة والمدة:</strong> {derivedBenefitLabel}
                  </p>
                  <p>
                    <strong>السقف:</strong> {cmpMaxSeats} مقعداً • ميزانية {formatEgp(cmpBudget)}
                  </p>
                  <p className="text-[#2C6650] font-semibold">
                    • تنتهي تلقائياً بدون سحب مالي وبدون فقدان السجلات
                  </p>
                </div>
              </div>
            )}

            <div className="pt-3 border-t border-[#DFD2CB] flex items-center justify-between">
              <Button
                size="sm"
                variant="outline"
                disabled={wizardStep === 1}
                onClick={() => setWizardStep((wizardStep - 1) as 1 | 2 | 3 | 4 | 5 | 6 | 7)}
              >
                السابق
              </Button>
              {wizardStep < 7 ? (
                <Button
                  size="sm"
                  onClick={() => setWizardStep((wizardStep + 1) as 1 | 2 | 3 | 4 | 5 | 6 | 7)}
                >
                  الخطوة التالية ←
                </Button>
              ) : (
                <Button
                  size="sm"
                  variant="secondary"
                  onClick={() => {
                    const created = createGrowthCampaign({
                      name: cmpName,
                      objective: cmpObjective,
                      description: cmpDesc,
                      targetAudience: cmpAudience,
                      areaScope: cmpArea,
                      eligibilityRules: cmpRules,
                      benefitLabel: derivedBenefitLabel,
                      durationDays: cmpDuration,
                      maxRecipients: cmpMaxSeats,
                      budgetCapEgp: cmpBudget,
                      publishImmediately: true,
                    });
                    if (created) {
                      setAdminCampaignBuilderOpen(false);
                      setSelectedCampaignForInvite(created.id);
                      showToast(
                        `تم اعتماد ونشر حملة «${created.name}» بنجاح وتسجيلها في Audit Log!`,
                        "success",
                      );
                    }
                  }}
                >
                  اعتماد ونشر الحملة الآن
                </Button>
              )}
            </div>
          </div>
        </div>
      )}

      {/* Active Campaigns Table */}
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <h3 className="text-[16px] font-bold text-[#262124]">
          قائمة الحملات التسويقية وبرنامج المحترفين المؤسسين
        </h3>
        <div className="overflow-x-auto rounded-2xl border border-[#DFD2CB]">
          <table className="w-full text-right text-[12.5px]">
            <thead className="bg-[#F7F3EF] text-[#2B2028] border-b border-[#DFD2CB]">
              <tr>
                <th className="py-3 px-4">اسم الحملة والمنطقة</th>
                <th className="py-3 px-3">المنفعة والمدة</th>
                <th className="py-3 px-3">الدعوات ← المطالبة ← التفعيل</th>
                <th className="py-3 px-3">عودة الأسبوع ٤</th>
                <th className="py-3 px-3">الميزانية والسقف</th>
                <th className="py-3 px-3">الحالة</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#DFD2CB]/60">
              {growthCampaigns.map((cmp) => (
                <tr key={cmp.id} className="hover:bg-[#F7F3EF]/50">
                  <td className="py-3.5 px-4">
                    <p className="font-bold text-[#262124]">{cmp.name}</p>
                    <p className="text-[11px] text-[#6E6268]">{cmp.areaScope}</p>
                  </td>
                  <td className="py-3.5 px-3 text-[11.5px] font-medium text-[#2B2028]">
                    {cmp.benefitLabel}
                  </td>
                  <td className="py-3.5 px-3 tabular-nums">
                    <span className="font-semibold">{cmp.invitationsCount}</span> دعوة ←{" "}
                    <span className="font-semibold text-[#AA8065]">{cmp.claimedCount}</span> تسجيل ←{" "}
                    <span className="font-bold text-[#2C6650]">{cmp.activatedCount}</span> مفعّل
                  </td>
                  <td className="py-3.5 px-3 font-bold text-[#2B2028] tabular-nums">
                    {cmp.meaningfulWeek4Count} نشط فعلياً
                  </td>
                  <td className="py-3.5 px-3 tabular-nums text-[11.5px]">
                    {formatEgp(cmp.spentEstimateEgp)} / {formatEgp(cmp.budgetCapEgp)} (سقف{" "}
                    {cmp.maxRecipients})
                  </td>
                  <td className="py-3.5 px-3">
                    <span className="px-2.5 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[11px] font-semibold">
                      {cmp.status}
                    </span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* Invitations Generator & Founding Professionals Registration Simulator (Admin Flow 4!) */}
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h3 className="text-[16px] font-bold text-[#262124]">
              أكواد الدعوة المشفرة لمرة واحدة ومحاكاة تفعيل الـ ٩٠ يوماً (Flow 4)
            </h3>
            <p className="text-[12px] text-[#6E6268]">
              لا يتم الادعاء بإحالات مكتملة وهمية؛ تُمنح المنحة الترويجية فقط بعد تسجيل المحترفة بهاتفها
              واستيفاء شروط الأهلية.
            </p>
          </div>
          <Button size="sm" variant="outline" onClick={() => setAdminSection("promotional_pro")}>
            عرض سجل المنح النشطة ←
          </Button>
        </div>

        {/* Issue New Invite Form */}
        <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] grid md:grid-cols-5 gap-2.5 items-end">
          <div>
            <label className="text-[11px] font-semibold">الحملة</label>
            <select
              value={selectedCampaignForInvite}
              onChange={(e) => setSelectedCampaignForInvite(e.target.value)}
              className="w-full min-h-[38px] px-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[12px]"
            >
              {growthCampaigns.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.name}
                </option>
              ))}
            </select>
          </div>
          <div>
            <label className="text-[11px] font-semibold">الدور المستهدف</label>
            <select
              value={invTargetRole}
              onChange={(e) => setInvTargetRole(e.target.value as typeof invTargetRole)}
              className="w-full min-h-[38px] px-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[12px]"
            >
              <option value="makeup_artist">خبيرة مكياج</option>
              <option value="beauty_center">بيوتي سنتر</option>
              <option value="model">موديل</option>
            </select>
          </div>
          <div>
            <label className="text-[11px] font-semibold">المنطقة</label>
            <input
              type="text"
              value={invArea}
              onChange={(e) => setInvArea(e.target.value)}
              className="w-full min-h-[38px] px-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[12px]"
            />
          </div>
          <div>
            <label className="text-[11px] font-semibold">وصف المستلمة (داخلي)</label>
            <input
              type="text"
              value={invHint}
              onChange={(e) => setInvHint(e.target.value)}
              className="w-full min-h-[38px] px-2.5 rounded-xl bg-white border border-[#DFD2CB] text-[12px]"
            />
          </div>
          <Button
            size="sm"
            icon={<Link2 className="w-3.5 h-3.5" />}
            onClick={() => {
              const inv = generateCampaignInvite({
                campaignId: selectedCampaignForInvite,
                targetRole: invTargetRole,
                area: invArea,
                recipientHint: invHint,
              });
              if (inv) {
                showToast(`تم إصدار كود الدعوة الفريد ${inv.inviteCode}`, "success");
              }
            }}
          >
            توليد رابط دعوة
          </Button>
        </div>

        {/* Invitations Table */}
        <div className="overflow-x-auto rounded-2xl border border-[#DFD2CB]">
          <table className="w-full text-right text-[12px]">
            <thead className="bg-[#F7F3EF] text-[#2B2028] border-b border-[#DFD2CB]">
              <tr>
                <th className="py-3 px-4">الكود والرابط الفريد</th>
                <th className="py-3 px-3">الحملة والمنطقة</th>
                <th className="py-3 px-3">المستفيدة / Attribution</th>
                <th className="py-3 px-3">الحالة</th>
                <th className="py-3 px-3">الإجراءات التفاعلية</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#DFD2CB]/60">
              {campaignInvites.map((inv) => (
                <tr key={inv.id} className="hover:bg-[#F7F3EF]/50">
                  <td className="py-3 px-4">
                    <p className="font-mono font-bold text-[#2B2028]">{inv.inviteCode}</p>
                    <p className="text-[10.5px] text-[#6E6268] font-mono truncate max-w-[200px]">
                      {inv.inviteUrl}
                    </p>
                  </td>
                  <td className="py-3 px-3">
                    <p className="font-medium text-[#262124]">{inv.campaignName}</p>
                    <p className="text-[11px] text-[#6E6268]">{inv.area}</p>
                  </td>
                  <td className="py-3 px-3">
                    <p className="font-semibold text-[#262124]">
                      {inv.claimedEntityName || inv.recipientHint}
                    </p>
                    <p className="text-[10.5px] text-[#6E6268]">{inv.attributionChannel}</p>
                  </td>
                  <td className="py-3 px-3">
                    <span
                      className={`px-2 py-0.5 rounded-full text-[10.5px] font-semibold ${
                        inv.status === "ELIGIBLE_GRANTED"
                          ? "bg-[#E9F3EE] text-[#2C6650]"
                          : inv.status === "CLAIMED_REGISTERED"
                            ? "bg-[#FAF1E4] text-[#94601E]"
                            : inv.status === "EXPIRED" || inv.status === "REVOKED"
                              ? "bg-[#FAEDED] text-[#9B3737]"
                              : "bg-[#F4ECE5] text-[#AA8065]"
                      }`}
                    >
                      {inv.status}
                    </span>
                  </td>
                  <td className="py-3 px-3">
                    <div className="flex items-center gap-1.5">
                      {(inv.status === "ISSUED" || inv.status === "CLAIMED_REGISTERED") && (
                        <>
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() => {
                              simulateInviteRegistrationAndGrant(inv.id);
                              showToast(
                                "تم التحقق من الأهلية ومنح ٩٠ يوماً Pro مجاناً وتسجيل الحدث في Audit Log!",
                                "success",
                              );
                            }}
                          >
                            تأكيد الأهلية ومنح Pro
                          </Button>
                          <button
                            type="button"
                            onClick={() => revokeCampaignInvite(inv.id)}
                            className="px-2 py-1 rounded-lg bg-[#FAEDED] text-[#9B3737] text-[11px]"
                          >
                            إلغاء الكود
                          </button>
                        </>
                      )}
                      <button
                        type="button"
                        onClick={() => showToast(`تم نسخ الرابط ${inv.inviteUrl}`, "plum")}
                        className="p-1.5 rounded-lg bg-[#F7F3EF] text-[#2B2028]"
                        title="نسخ الرابط"
                      >
                        <Copy className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
};

// ——— SECTION 9: PROMOTIONAL PRO, TRIALS & SUBSCRIPTIONS GOVERNANCE ———
export const AdminPromotionalProSection: React.FC = () => {
  const {
    brands,
    models,
    subscriptions,
    promotionalGrants,
    issuePromotionalGrant,
    extendPromotionalGrant,
    revokePromotionalGrant,
    simulateGrantExpiration,
    restoreDemoActiveGrant,
    setWorkspaceMode,
    switchRole,
    pushScreen,
    showToast,
  } = usePrototype();

  const [statusFilter, setStatusFilter] = useState<string>("all");
  const [selectedGrantId, setSelectedGrantId] = useState<string>(promotionalGrants[0].id);
  const [previewBrandId, setPreviewBrandId] = useState<string>("brand-noor");

  // Manual Issue Form State
  const [issueTargetId, setIssueTargetId] = useState<string>("brand-salma");
  const [issueDuration, setIssueDuration] = useState<30 | 60 | 90>(90);
  const [issueReason, setIssueReason] = useState(
    "اجتياز معايير برنامج المحترفين المؤسسين واكتمال كتالوج الخدمات والأعمال.",
  );

  const filteredGrants = promotionalGrants.filter((g) => {
    if (statusFilter === "all") return true;
    if (statusFilter === "active") return g.status === "ACTIVE" || g.status === "EXPIRING_SOON";
    return g.status === "EXPIRED" || g.status === "REVOKED";
  });

  const selectedGrant =
    promotionalGrants.find((g) => g.id === selectedGrantId) || promotionalGrants[0];

  const previewBrand = brands.find((b) => b.id === previewBrandId) || brands[0];
  const previewGrant = promotionalGrants.find(
    (g) =>
      g.targetType === "BRAND" &&
      g.targetId === previewBrand.id &&
      (g.status === "ACTIVE" || g.status === "EXPIRING_SOON"),
  );
  const previewSub = subscriptions.find((s) => s.brandId === previewBrand.id);

  return (
    <div className="space-y-6">
      {/* Three Distinct Entitlement Types Header (Section 19 / ADR-12) */}
      <div className="bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
        <div>
          <h2 className="font-editorial text-[25px] font-bold text-[#262124]">
            حوكمة الباقات، الفترات التجريبية، والمنح الترويجية المجانية
          </h2>
          <p className="text-[12.5px] text-[#6E6268]">
            فصل معماري ومحاسبي كامل بين الأنواع الثلاثة أدناه (قاعدة الأسبقية:{" "}
            <code className="text-[11.5px]">
              paid verified &gt; valid promotional grant &gt; trial &gt; baseline free
            </code>
            ).
          </p>
        </div>

        <div className="grid md:grid-cols-3 gap-3.5">
          <div className="p-4 rounded-2xl bg-[#F3E7E8]/45 border border-[#B88489]/35 space-y-1.5">
            <EntitlementOriginBadge kind="TRIAL" />
            <h3 className="text-[14.5px] font-bold text-[#262124]">١. الفترة التجريبية (Trial)</h3>
            <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
              تجربة منتج قياسية (١٤ يوماً) لاستكشاف أدوات الإدارة المتقدمة دون تحصيل مالي صامت.
            </p>
          </div>

          <div className="p-4 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/45 space-y-1.5">
            <EntitlementOriginBadge kind="PROMOTIONAL_GRANT" />
            <h3 className="text-[14.5px] font-bold text-[#262124]">
              ٢. المنحة الترويجية المجانية (Promotional Grant)
            </h3>
            <p className="text-[11.5px] text-[#262124] leading-relaxed">
              ميزة مجانية مؤقتة (٣٠/٦٠/٩٠ يوماً) تصدرها حملة معتمدة أو مدير مفوض؛{" "}
              <strong>ليست عملية دفع ولا تدخل في MRR</strong> وتنتهي تلقائياً بلا خصم.
            </p>
          </div>

          <div className="p-4 rounded-2xl bg-[#E9F3EE]/60 border border-[#2C6650]/30 space-y-1.5">
            <EntitlementOriginBadge kind="PAID_VERIFIED" />
            <h3 className="text-[14.5px] font-bold text-[#262124]">
              ٣. الاشتراك المدفوع الموثق (Paid Subscription)
            </h3>
            <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
              اشتراك تجاري حقيقي بإيصال موثق من الخادم بعد اعتماد بوابة Google Play Billing
              والضرائب.
            </p>
          </div>
        </div>
      </div>

      {/* Effective Entitlement Preview («المزايا المتاحة حاليًا لهذا البراند») + Manual Grant Issuer */}
      <div className="grid lg:grid-cols-12 gap-5">
        <div className="lg:col-span-6 bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-4">
          <div className="flex items-center justify-between gap-2">
            <h3 className="text-[16px] font-bold text-[#2B2028]">
              معاينة الاستحقاق الفعلي: «المزايا المتاحة حاليًا لهذا البراند»
            </h3>
            <select
              value={previewBrandId}
              onChange={(e) => setPreviewBrandId(e.target.value)}
              className="min-h-[36px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12px] font-semibold"
            >
              {brands.map((b) => (
                <option key={b.id} value={b.id}>
                  {b.name}
                </option>
              ))}
            </select>
          </div>

          <div className="p-4 rounded-2xl bg-[#2B2028] text-[#F7F3EF] space-y-2.5">
            <div className="flex items-center justify-between flex-wrap gap-2">
              <span className="font-semibold text-[14px]">{previewBrand.name}</span>
              {previewGrant ? (
                <EntitlementOriginBadge kind="PROMOTIONAL_GRANT" />
              ) : previewSub?.state === "TRIAL_ACTIVE" ? (
                <EntitlementOriginBadge kind="TRIAL" />
              ) : previewSub?.state === "PRO_ACTIVE" ? (
                <EntitlementOriginBadge kind="PAID_VERIFIED" />
              ) : (
                <EntitlementOriginBadge kind="FREE_BASE" />
              )}
            </div>
            <p className="text-[12px] text-[#DFD2CB]">
              {previewGrant
                ? `مصدر المزايا الحالية: منحة ترويجية مجانية (${previewGrant.code}) متبقي بها ${previewGrant.daysRemaining} يوماً.`
                : "مصدر المزايا الحالية: الباقة الأساسية المجانية — جميع الحجوزات والتقويم وCRM متاحة."}
            </p>
            <div className="pt-2 border-t border-white/15 text-[11px] text-[#E8CDB8] flex items-center gap-1.5">
              <ShieldCheck className="w-4 h-4 shrink-0" />
              <span>
                بوابة ثقة الموديلز مستقلة عن الباقة:{" "}
                {previewBrand.professionalAccessEnabled
                  ? "مفعّلة"
                  : "غير مفعّلة (المنحة لا تتجاوز فحص الأمان)"}
              </span>
            </div>
          </div>

          <Button
            size="sm"
            variant="outline"
            fullWidth
            icon={<Smartphone className="w-4 h-4" />}
            onClick={() => {
              switchRole(previewBrand.type);
              pushScreen({ name: "pro_subscription", initialTab: "overview" });
              setWorkspaceMode("android");
            }}
          >
            افتح شاشة مزايا هذا البراند في بروتوتايب أندرويد للتأكد من التزامن
          </Button>
        </div>

        {/* Manual Promotional Benefit Issuer (Admin Flow 5!) */}
        <div className="lg:col-span-6 bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-3.5">
          <h3 className="text-[16px] font-bold text-[#262124]">
            إصدار منحة ترويجية مبررة لحساب مؤهل (Flow 5)
          </h3>
          <div className="grid sm:grid-cols-2 gap-3">
            <div className="space-y-1">
              <label className="text-[11.5px] font-semibold">اختر الحساب المؤهل</label>
              <select
                value={issueTargetId}
                onChange={(e) => setIssueTargetId(e.target.value)}
                className="w-full min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
              >
                <optgroup label="البراندات المحترفة (Professional Pro)">
                  {brands.map((b) => (
                    <option key={b.id} value={b.id}>
                      {b.name}
                    </option>
                  ))}
                </optgroup>
                <optgroup label="الموديلز (منفعة بورتريه خاصة بالموديل فقط)">
                  {models.map((m) => (
                    <option key={m.id} value={m.id}>
                      {m.name} (موديل)
                    </option>
                  ))}
                </optgroup>
              </select>
            </div>
            <div className="space-y-1">
              <label className="text-[11.5px] font-semibold">مدة المنحة المجانية</label>
              <select
                value={issueDuration}
                onChange={(e) => setIssueDuration(Number(e.target.value) as 30 | 60 | 90)}
                className="w-full min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
              >
                <option value={90}>٩٠ يوماً مجاناً (برنامج المؤسسين)</option>
                <option value={60}>٦٠ يوماً مجاناً</option>
                <option value={30}>٣٠ يوماً مجاناً</option>
              </select>
            </div>
          </div>
          <div className="space-y-1">
            <label className="text-[11.5px] font-semibold">سبب المنح (إلزامي لسجل التدقيق)</label>
            <input
              type="text"
              value={issueReason}
              onChange={(e) => setIssueReason(e.target.value)}
              className="w-full min-h-[40px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
            />
          </div>
          <Button
            fullWidth
            variant="secondary"
            icon={<Gift className="w-4 h-4" />}
            onClick={() => {
              const isModelTarget = issueTargetId.startsWith("model-");
              const targetBrand = brands.find((b) => b.id === issueTargetId);
              const targetModel = models.find((m) => m.id === issueTargetId);
              const ok = issuePromotionalGrant({
                targetType: isModelTarget ? "MODEL" : "BRAND",
                targetId: issueTargetId,
                targetName: targetBrand?.name || targetModel?.name || issueTargetId,
                targetRoleLabel: isModelTarget ? "موديل (١٨+)" : "براند تجميل محترف",
                benefitTitle: isModelTarget
                  ? `منفعة إبراز ملف الموديل (${issueDuration} يوماً — ليست Professional Pro)`
                  : `مزايا Professional Pro — منحة ترويجية (${issueDuration} يوماً مجاناً)`,
                isProfessionalPro: !isModelTarget,
                durationDays: issueDuration,
                campaignId: "cmp-founding-pros-90",
                campaignName: "برنامج المحترفين المؤسسين",
                reason: issueReason,
              });
              if (ok) {
                setPreviewBrandId(isModelTarget ? "brand-noor" : issueTargetId);
                showToast("تم إصدار المنحة الترويجية وتوثيقها في Audit Log بنجاح!", "success");
              }
            }}
          >
            معاينة وتأكيد إصدار المنحة المجانية (٠ ج.م)
          </Button>
        </div>
      </div>

      {/* Grants Ledger + Selected Grant Detail & Lifecycle Actions */}
      <div className="grid lg:grid-cols-12 gap-5 items-start">
        <div className="lg:col-span-6 bg-white p-5 rounded-3xl border border-[#DFD2CB] space-y-3.5">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h3 className="text-[15.5px] font-bold text-[#262124]">سجل المنح الترويجية</h3>
            <div className="flex gap-1.5">
              {[
                { id: "all", label: "الكل" },
                { id: "active", label: "نشطة / تنتهي قريباً" },
                { id: "expired", label: "منتهية / مسحوبة" },
              ].map((f) => (
                <FilterChip
                  key={f.id}
                  label={f.label}
                  active={statusFilter === f.id}
                  onClick={() => setStatusFilter(f.id)}
                />
              ))}
            </div>
          </div>

          <div className="space-y-2.5">
            {filteredGrants.map((gr) => (
              <button
                key={gr.id}
                type="button"
                onClick={() => setSelectedGrantId(gr.id)}
                className={`w-full p-3.5 rounded-2xl border text-right space-y-1.5 transition ${
                  selectedGrant.id === gr.id
                    ? "bg-[#F4ECE5] border-[#2B2028]"
                    : "bg-[#F7F3EF] border-[#DFD2CB] hover:bg-white"
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="font-mono text-[11px] font-bold text-[#AA8065]">{gr.code}</span>
                  <PromotionalGrantStatusBadge status={gr.status} />
                </div>
                <p className="text-[13.5px] font-bold text-[#262124]">{gr.targetName}</p>
                <p className="text-[11.5px] text-[#6E6268]">{gr.benefitTitle}</p>
                <p className="text-[11px] text-[#2B2028] tabular-nums">
                  المتبقي: <strong>{gr.daysRemaining} يوماً</strong> • تنتهي: {gr.endDateLabel}
                </p>
              </button>
            ))}
          </div>
        </div>

        {/* Pro Grant Detail & Safeguarded Actions (Section 18 Exact Fields!) */}
        <div className="lg:col-span-6 bg-white p-6 rounded-3xl border border-[#DFD2CB] space-y-4">
          <div className="flex items-start justify-between gap-2 border-b border-[#DFD2CB] pb-3">
            <div>
              <span className="font-mono text-[11px] text-[#AA8065]">{selectedGrant.code}</span>
              <h3 className="font-editorial text-[22px] font-bold text-[#262124]">
                تفاصيل المنحة: {selectedGrant.targetName}
              </h3>
              <p className="text-[11.5px] text-[#6E6268]">{selectedGrant.targetRoleLabel}</p>
            </div>
            <PromotionalGrantStatusBadge status={selectedGrant.status} />
          </div>

          <div className="grid grid-cols-2 gap-2.5 text-[12px] p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB]">
            <p>
              <strong>نوع المنفعة:</strong>{" "}
              {selectedGrant.isProfessionalPro ? "Professional Pro (مجاني)" : "منفعة مخصصة للدور"}
            </p>
            <p>
              <strong>مصدر المنحة:</strong> {selectedGrant.campaignName || "إصدار إداري مباشر"}
            </p>
            <p>
              <strong>تاريخ البدء:</strong> {selectedGrant.startDateLabel}
            </p>
            <p>
              <strong>تاريخ الانتهاء:</strong> {selectedGrant.endDateLabel}
            </p>
            <p>
              <strong>المُصدِر:</strong> {selectedGrant.issuedBy}
            </p>
            <p>
              <strong>المُعتمِد:</strong> {selectedGrant.approvedBy}
            </p>
            <p className="col-span-2">
              <strong>السبب الموثق:</strong> {selectedGrant.reason}
            </p>
          </div>

          <div className="flex flex-wrap gap-2">
            <Button
              size="sm"
              variant="outline"
              onClick={() => {
                const ok = extendPromotionalGrant(
                  selectedGrant.id,
                  30,
                  "تمديد معتمد ٣٠ يوماً إضافية لمتابعة موسم العرائس.",
                );
                if (ok) showToast("تم تمديد المنحة ٣٠ يوماً باعتماد المالك!", "success");
              }}
            >
              تمديد +٣٠ يوماً (يتطلب اعتماد المالك)
            </Button>

            {(selectedGrant.status === "ACTIVE" || selectedGrant.status === "EXPIRING_SOON") && (
              <>
                <Button
                  size="sm"
                  variant="nude"
                  onClick={() => simulateGrantExpiration(selectedGrant.id)}
                >
                  محاكاة انتهاء المدة الآن (Flow 12)
                </Button>
                <Button
                  size="sm"
                  variant="destructive"
                  onClick={() => {
                    const ok = revokePromotionalGrant(
                      selectedGrant.id,
                      "سحب المنحة بقرار مراجعة مع حفظ السجلات الأساسية.",
                    );
                    if (ok) showToast("تم سحب المنحة مع بقاء السجلات متاحة", "warning");
                  }}
                >
                  سحب المنحة بسبب
                </Button>
              </>
            )}

            {(selectedGrant.status === "EXPIRED" || selectedGrant.status === "REVOKED") && (
              <Button
                size="sm"
                variant="secondary"
                onClick={() => restoreDemoActiveGrant(selectedGrant.id)}
              >
                إعادة تفعيل العرض التوضيحي (٧٨ يوماً)
              </Button>
            )}
          </div>

          <div className="space-y-2 pt-2 border-t border-[#DFD2CB]">
            <h4 className="text-[12.5px] font-bold text-[#2B2028]">
              سجل تغييرات المنحة غير القابل للحذف:
            </h4>
            {selectedGrant.history.map((h, i) => (
              <div key={i} className="p-2.5 rounded-xl bg-[#F7F3EF] text-[11.5px] space-y-0.5">
                <div className="flex items-center justify-between font-semibold text-[#262124]">
                  <span>{h.action}</span>
                  <span className="text-[10.5px] text-[#6E6268]">{h.dateLabel}</span>
                </div>
                <p className="text-[#6E6268]">
                  {h.actor} — {h.note}
                </p>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
};
