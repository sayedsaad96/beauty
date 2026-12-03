import React, { useState } from "react";
import {
  AlertCircle,
  Ban,
  Calendar,
  Check,
  CheckCircle2,
  ChevronLeft,
  ExternalLink,
  FileCheck2,
  Flag,
  Link2,
  Lock,
  MapPin,
  MessageCircle,
  Plus,
  RefreshCw,
  Send,
  Shield,
  ShieldCheck,
  Sparkles,
  Star,
  Users,
} from "lucide-react";
import { normalizeArabic, usePrototype } from "../../store/PrototypeContext";
import { CompensationType, ContentPermissions, StudioVenueType } from "../../types/prototype";
import {
  AgreementStatusBadge,
  AppBar,
  BottomSheet,
  Button,
  ConfirmationDialog,
  ContractEligibilityBadge,
  DeliverableStatusBadge,
  EmptyStateView,
  FilterChip,
  formatEgp,
  PaymentTrackBadge,
  RestrictedAccessView,
  SearchField,
  SectionHeading,
  SegmentedTabs,
  Sparkle,
  TrustBadge,
} from "../ui/DesignSystem";

// 1. Business Collaborations Hub (Tab: التعاونات)
export const BusinessCollaborationsTabScreen: React.FC = () => {
  const {
    activeRole,
    brands,
    activeArtistBrandId,
    activeCenterBrandId,
    selectedCenterBranchId,
    setSelectedCenterBranchId,
    centerStaffPersona,
    setCenterStaffPersona,
    simulateUntrustedBusiness,
    setSimulateUntrustedBusiness,
    castings,
    sessions,
    agreements,
    applications,
    repeatCollabInvites,
    safetyReports,
    pushScreen,
    setRoleSwitcherOpen,
    showToast,
  } = usePrototype();

  const isCenter = activeRole === "beauty_center";
  const brand =
    brands.find((b) => b.id === (isCenter ? activeCenterBrandId : activeArtistBrandId)) ||
    brands[0];
  const activeBranch =
    brand.branches.find((br) => br.id === selectedCenterBranchId) || brand.branches[0];

  // Independent Collaborations permission check for Beauty Center non-owner staff!
  if (isCenter && centerStaffPersona !== "owner") {
    return (
      <div className="pb-24">
        <AppBar
          title="التعاونات والـ Casting"
          subtitle="صلاحيات التعاونات مستقلة عن الحجوزات"
          roleBadge={activeRole}
          onOpenRoleSwitcher={() => setRoleSwitcherOpen(true)}
        />
        <RestrictedAccessView
          title="صلاحية التعاونات ودليل الموديلز غير مفوّضة لهذا الحساب"
          description="وفق مصفوفة الصلاحيات المعتمدة: إدارة حجوزات الفرع لا تمنح تلقائياً صلاحية استعراض دليل الموديلز أو توقيع اتفاقات التعاون باسم البراند إلا بتفويض مستقل من المالكة."
          primaryActionLabel="التبديل لصلاحية المالكة (Owner) للمعاينة"
          onPrimaryAction={() => setCenterStaffPersona("owner")}
        />
      </div>
    );
  }

  const isUntrusted = simulateUntrustedBusiness || !brand.professionalAccessEnabled;
  const brandCastings = castings.filter((c) => c.brandId === brand.id);
  const brandSessions = sessions.filter((s) => s.brandId === brand.id);
  const pastBrandModels = agreements.filter((ag) => ag.brandId === brand.id);
  const brandRepeatInvites = repeatCollabInvites.filter((r) => r.brandId === brand.id);

  if (isUntrusted) {
    return (
      <div className="pb-24">
        <AppBar
          title="التعاونات والـ Casting"
          subtitle="بوابة الثقة المهنية"
          roleBadge={activeRole}
          onOpenRoleSwitcher={() => setRoleSwitcherOpen(true)}
        />
        <RestrictedAccessView
          title="صلاحية التعاونات ودليل الموديلز قيد التفعيل"
          description="لحماية الموديلز من الانتحال، لا تُمنح صلاحية استعراض دليل الموديلز أو نشر Casting بمجرد توثيق رقم الهاتف (OTP). يلزم استيفاء معايير النشاط المهني:"
          checklist={[
            "استكمال ملف البراند وصور الأعمال الحقيقية",
            "نشر خدمة تجميل واحدة نشطة على الأقل للعميلات",
            "توثيق عنوان مقر عمل مهني (استوديو أو صالون — لا مساكن خاصة)",
            "خلو الحساب الجديد من مؤشرات المخاطر",
          ]}
          primaryActionLabel="استيفاء المعايير وتفعيل الصلاحية الآن (محاكاة)"
          onPrimaryAction={() => {
            setSimulateUntrustedBusiness(false);
            showToast("تم تفعيل صلاحية التعاونات المهنية للبراند بنجاح", "success");
          }}
        />
      </div>
    );
  }

  return (
    <div className="pb-24">
      <AppBar
        title="استوديو التعاونات الإبداعية"
        subtitle={
          isCenter ? `إدارة تعاونات ${activeBranch.district}` : "Casting • الموديلز • الاتفاقات"
        }
        roleBadge={activeRole}
        onOpenRoleSwitcher={() => setRoleSwitcherOpen(true)}
      />

      {isCenter && (
        <div className="px-4 py-2.5 bg-[#2B2028] text-[#F7F3EF] flex items-center gap-2 overflow-x-auto no-scrollbar">
          <span className="text-[11px] text-[#DFD2CB] shrink-0">فرع التعاون:</span>
          {brand.branches.map((br) => (
            <button
              key={br.id}
              type="button"
              onClick={() => setSelectedCenterBranchId(br.id)}
              className={`shrink-0 px-3 py-1 rounded-full text-[11px] font-medium transition ${
                br.id === activeBranch.id ? "bg-[#AA8065] text-white" : "bg-white/10 text-[#DFD2CB]"
              }`}
            >
              {br.district}
            </button>
          ))}
        </div>
      )}

      <div className="p-4 space-y-5">
        {/* Primary Action Cards */}
        <div className="grid grid-cols-2 gap-2.5">
          <Button
            size="sm"
            icon={<Plus className="w-4 h-4" />}
            onClick={() => pushScreen({ name: "collab_create_casting" })}
          >
            نشر فرصة تعاون
          </Button>
          <Button
            size="sm"
            variant="outline"
            icon={<Users className="w-4 h-4" />}
            onClick={() => pushScreen({ name: "collab_model_directory" })}
          >
            استكشفي الموديلز
          </Button>
          <Button
            size="sm"
            variant="secondary"
            fullWidth
            className="col-span-2"
            icon={<RefreshCw className="w-4 h-4" />}
            onClick={() => pushScreen({ name: "collab_repeat_invite" })}
          >
            دعوة موديل مرة تانية (جلسة واتفاق جديدان مستقلان)
          </Button>
        </div>

        {/* Repeat Collaboration History & Independent Consent Card (FR-RT02 / AT-52) */}
        <section className="p-4 rounded-3xl bg-[linear-gradient(135deg,#2B2028_0%,#3D2E39_100%)] text-[#F7F3EF] space-y-3 grain overflow-hidden relative">
          <div className="flex items-start justify-between gap-2">
            <div>
              <span className="inline-flex items-center gap-1.5 text-[11px] text-[#E8CDB8] font-semibold">
                <Sparkle className="w-2.5 h-2.5" animated />
                تكرار التعاون الآمن • {pastBrandModels.length} موديلز في سجلكِ
              </span>
              <h3 className="font-editorial text-[19px] font-bold mt-0.5">
                أعيدي التعاون مع موديل موثوقة
              </h3>
            </div>
            <span className="px-2 py-0.5 rounded-full bg-white/15 text-[10px] text-[#DFD2CB]">
              {brandRepeatInvites.length} دعوة مرسلة
            </span>
          </div>
          <p className="text-[11.5px] text-[#DFD2CB] leading-relaxed">
            ينشئ تكرار التعاون جلسة واتفاقاً جديدين مستقلين (الإصدار v1)؛ لا تُنسخ التوقيعات القديمة ولا
            تمتد أذونات الصور أو الإعلانات السابقة تلقائياً.
          </p>
          <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pt-1">
            {pastBrandModels.slice(0, 3).map((ag) => (
              <button
                key={ag.id}
                type="button"
                onClick={() =>
                  pushScreen({ name: "collab_repeat_invite", preselectedModelId: ag.modelId })
                }
                className="shrink-0 px-3 py-1.5 rounded-full bg-white/12 border border-white/15 flex items-center gap-2 text-[11px] hover:bg-white/20 transition"
              >
                <img
                  src={ag.modelAvatar}
                  alt={ag.modelName}
                  className="w-5 h-5 rounded-full object-cover"
                />
                <span>دعوة {ag.modelName.split(" ")[0]} مجدداً</span>
              </button>
            ))}
          </div>
        </section>

        {/* Quick Link to Disputes & Moderation Reports */}
        <button
          type="button"
          onClick={() => pushScreen({ name: "moderation_center" })}
          className="w-full p-3.5 rounded-2xl bg-white border border-[#DFD2CB] flex items-center justify-between text-right hover:border-[#AA8065]"
        >
          <div>
            <p className="text-[13px] font-semibold text-[#262124]">
              سجل النزاعات وبلاغات حقوق المحتوى ({safetyReports.length})
            </p>
            <p className="text-[11px] text-[#6E6268]">
              متابعة بلاغات السلامة، المخرجات، والتزامات حقوق الصور
            </p>
          </div>
          <ChevronLeft className="w-4 h-4 text-[#6E6268] shrink-0" />
        </button>

        {/* Shared Multi-Model Sessions */}
        <section className="space-y-3">
          <SectionHeading
            eyebrow="Shared Sessions"
            title="جلسات التصوير والاتفاقات المستقلة"
            className=""
          />

          {brandSessions.map((sess) => (
            <div
              key={sess.id}
              onClick={() => pushScreen({ name: "collab_session_detail", sessionId: sess.id })}
              className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5 cursor-pointer hover:border-[#AA8065] transition"
            >
              <div className="flex items-start justify-between gap-2">
                <div>
                  <span
                    className={`inline-block px-2.5 py-0.5 rounded-full text-[10.5px] font-medium mb-1 ${
                      sess.executionStatus === "SESSION_COMPLETED"
                        ? "bg-[#2B2028]/10 text-[#2B2028]"
                        : "bg-[#E9F3EE] text-[#2C6650]"
                    }`}
                  >
                    {sess.executionStatus === "SESSION_COMPLETED"
                      ? "اكتمل التصوير • متابعة المخرجات"
                      : "جلسة مجدولة"}
                  </span>
                  <h4 className="text-[14.5px] font-semibold text-[#262124]">{sess.title}</h4>
                </div>
                <span className="px-2.5 py-1 rounded-xl bg-[#F4ECE5] text-[#AA8065] text-[11px] font-semibold shrink-0 tabular-nums">
                  {sess.agreementIds.length} موديلز
                </span>
              </div>
              <p className="text-[12px] text-[#6E6268]">
                {sess.dateLabel} • {sess.timeWindow}
              </p>
              <p className="text-[11.5px] text-[#6E6268] flex items-center gap-1">
                <MapPin className="w-3.5 h-3.5 text-[#AA8065]" />
                {sess.venueName} ({sess.venueType})
              </p>
            </div>
          ))}
        </section>

        {/* Published Casting Calls */}
        <section className="space-y-3">
          <h3 className="text-[16px] font-semibold text-[#262124]">إعلانات الـ Casting المنشورة</h3>
          {brandCastings.map((cast) => {
            const apps = applications.filter((a) => a.castingId === cast.id);
            return (
              <div
                key={cast.id}
                className="rounded-2xl bg-white border border-[#DFD2CB] overflow-hidden"
              >
                <div className="relative h-36">
                  <img
                    src={cast.coverUrl}
                    alt={cast.title}
                    className="w-full h-full object-cover"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028]/85 via-transparent to-transparent" />
                  <div className="absolute bottom-3 right-3.5 left-3.5 flex items-end justify-between text-white">
                    <div>
                      <p className="text-[11px] text-[#DFD2CB]">{cast.category}</p>
                      <h4 className="text-[14.5px] font-semibold">{cast.title}</h4>
                    </div>
                    <span className="px-2.5 py-1 rounded-full bg-[#AA8065] text-[11px] font-medium tabular-nums">
                      مطلوب {cast.modelSlots} موديلز
                    </span>
                  </div>
                </div>
                <div className="p-3.5 flex items-center justify-between">
                  <div className="text-[12px] text-[#6E6268]">
                    <span className="font-semibold text-[#2B2028] tabular-nums">{apps.length}</span>{" "}
                    متقدمات •{" "}
                    {cast.compensationType === "Paid"
                      ? `مدفوع ${formatEgp(cast.cashAmountEgp || 0)}`
                      : "تبادل فني TFP"}
                  </div>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() =>
                      pushScreen({ name: "collab_casting_manage", castingId: cast.id })
                    }
                  >
                    مراجعة الطلبات
                  </Button>
                </div>
              </div>
            );
          })}
        </section>
      </div>
    </div>
  );
};

// 2. Authorized Model Directory Screen (Protected by Professional Trust Gate!)
export const ModelDirectoryScreen: React.FC = () => {
  const {
    models,
    simulateUntrustedBusiness,
    setSimulateUntrustedBusiness,
    blockedIds,
    popScreen,
    pushScreen,
    setTrustExplainBadge,
    showToast,
  } = usePrototype();

  const [query, setQuery] = useState("");
  const [hijabFilter, setHijabFilter] = useState<string>("all");
  const [openOnly, setOpenOnly] = useState(false);

  if (simulateUntrustedBusiness) {
    return (
      <div className="min-h-full bg-[#F7F3EF]">
        <AppBar title="دليل الموديلز المهني" onBack={popScreen} />
        <RestrictedAccessView
          title="يتطلب استعراض الموديلز تفعيل بوابة الثقة المهنية للبراند"
          description="تم حجب دليل الموديلز لأن هذا البراند في وضع «حساب جديد بـ OTP فقط». نستلزم اكتمال ملف النشاط وخدمة منشورة وموقع تصوير مهني لحماية الموديلز."
          checklist={[
            "ملف براند مكتمل الهوية وصور أعمال حقيقية",
            "خدمة تجميل نشطة منشورة",
            "مقر نشاط مهني موصوف (غير سكني)",
          ]}
          primaryActionLabel="تفعيل الصلاحية المهنية الآن (تجريبي)"
          onPrimaryAction={() => {
            setSimulateUntrustedBusiness(false);
            showToast("تم تفعيل بوابة الثقة المهنية بنجاح!", "success");
          }}
          secondaryActionLabel="رجوع"
          onSecondaryAction={popScreen}
        />
      </div>
    );
  }

  const filtered = models.filter((m) => {
    if (blockedIds.includes(m.id)) return false;
    if (hijabFilter !== "all" && m.hijabStyling !== hijabFilter) return false;
    if (openOnly && !m.openToCollaborate.active) return false;
    if (!query.trim()) return true;
    const hay = normalizeArabic(`${m.name} ${m.city} ${m.district} ${m.specialties.join(" ")}`);
    return hay.includes(normalizeArabic(query));
  });

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-20">
      <AppBar
        title="دليل الموديلز المعتمد"
        subtitle="نطاق مهني معزول عن سوق العميلات العام"
        onBack={popScreen}
      />
      <div className="p-4 space-y-4">
        <SearchField
          value={query}
          onChange={setQuery}
          placeholder="ابحثي بالاسم، التخصص، أو المنطقة..."
        />

        <div className="flex items-center gap-2 overflow-x-auto no-scrollbar">
          {["all", "تقبل الإطلالتين", "محجبة", "غير محجبة"].map((h) => (
            <FilterChip
              key={h}
              label={h === "all" ? "كل الإطلالات" : h}
              active={hijabFilter === h}
              onClick={() => setHijabFilter(h)}
            />
          ))}
          <FilterChip
            label="متاحة للتعاون الآن"
            active={openOnly}
            onClick={() => setOpenOnly(!openOnly)}
          />
        </div>

        <div className="space-y-3.5">
          {filtered.map((model) => (
            <div
              key={model.id}
              onClick={() => pushScreen({ name: "collab_model_detail", modelId: model.id })}
              className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3 cursor-pointer hover:border-[#AA8065] transition"
            >
              <div className="flex items-start gap-3.5">
                <img
                  src={model.avatarUrl}
                  alt={model.name}
                  className="w-20 h-24 rounded-2xl object-cover shrink-0"
                />
                <div className="flex-1 min-w-0 space-y-1.5">
                  <div className="flex items-center justify-between gap-2">
                    <h3 className="text-[15.5px] font-semibold text-[#262124] truncate">
                      {model.name}
                    </h3>
                    <span className="inline-flex items-center gap-1 text-[12px] font-semibold text-[#262124] tabular-nums">
                      <Star className="w-3.5 h-3.5 fill-[#AA8065] text-[#AA8065]" />
                      {model.collabRating.toFixed(1)}
                    </span>
                  </div>
                  <p className="text-[12px] text-[#6E6268]">
                    {model.city} • {model.district} • {model.hijabStyling}
                  </p>
                  <div className="flex flex-wrap gap-1.5" onClick={(e) => e.stopPropagation()}>
                    {model.photoVerified ? (
                      <TrustBadge kind="photo" onClick={() => setTrustExplainBadge("photo")} />
                    ) : (
                      <TrustBadge kind="phone" onClick={() => setTrustExplainBadge("phone")} />
                    )}
                  </div>
                </div>
              </div>

              {model.openToCollaborate.active && (
                <div className="p-2.5 rounded-xl bg-[#F4ECE5] text-[11.5px] text-[#2B2028]">
                  <strong>متاحة للتعاون:</strong> {model.openToCollaborate.headline}
                </div>
              )}

              <div className="flex items-center justify-between pt-2 border-t border-[#DFD2CB]/60 text-[12px]">
                <span className="text-[#6E6268]">{model.compensationPreference}</span>
                <span className="font-semibold text-[#2B2028] flex items-center gap-0.5">
                  عرض البورتريه وإرسال دعوة <ChevronLeft className="w-3.5 h-3.5" />
                </span>
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

// 3. Model Professional Profile Detail (Viewed by Authorized Beauty Professional)
export const ProfessionalModelProfileScreen: React.FC<{ modelId: string }> = ({ modelId }) => {
  const {
    models,
    portfolio,
    castings,
    collabReviews,
    popScreen,
    inviteModelToCollaborate,
    setTrustExplainBadge,
    setReportSheetTarget,
    blockEntity,
  } = usePrototype();

  const model = models.find((m) => m.id === modelId) || models[0];
  const modelPics = portfolio.filter((p) => p.ownerType === "model" && p.ownerId === model.id);
  const reviews = collabReviews.filter((r) => r.toId === model.id && r.visible);

  const [inviteOpen, setInviteOpen] = useState(false);
  const [selectedCastingId, setSelectedCastingId] = useState(castings[0]?.id || "");
  const [inviteNote, setInviteNote] = useState(
    "أعجبتنا أعمالك في البورتريه القريب ونود دعوتكِ للمشاركة في جلستنا القادمة.",
  );

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      <AppBar
        title={model.name}
        subtitle="ملف موديل مهني معتمد (١٨+)"
        onBack={popScreen}
        trailing={
          <div className="flex items-center gap-1">
            <button
              type="button"
              aria-label="إبلاغ"
              onClick={() => setReportSheetTarget({ label: model.name, type: "account" })}
              className="w-9 h-9 rounded-full bg-white border border-[#DFD2CB] flex items-center justify-center text-[#6E6268]"
            >
              <Flag className="w-4 h-4" />
            </button>
            <button
              type="button"
              aria-label="حظر"
              onClick={() => {
                blockEntity(model.id, model.name);
                popScreen();
              }}
              className="w-9 h-9 rounded-full bg-white border border-[#DFD2CB] flex items-center justify-center text-[#9B3737]"
            >
              <Ban className="w-4 h-4" />
            </button>
          </div>
        }
      />

      <div className="p-4 space-y-4">
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3.5">
          <div className="flex items-center gap-3.5">
            <img
              src={model.avatarUrl}
              alt={model.name}
              className="w-20 h-24 rounded-2xl object-cover"
            />
            <div className="space-y-1">
              <p className="font-wordmark text-[11px] tracking-[0.2em] text-[#AA8065]">
                {model.englishTag}
              </p>
              <h2 className="font-editorial text-[23px] font-bold text-[#262124]">{model.name}</h2>
              <p className="text-[12px] text-[#6E6268]">
                {model.city} • {model.district} • {model.completedCollabs} تعاون مكتمل
              </p>
            </div>
          </div>

          <div className="flex flex-wrap gap-2">
            <TrustBadge kind="phone" onClick={() => setTrustExplainBadge("phone")} />
            {model.photoVerified ? (
              <TrustBadge kind="photo" onClick={() => setTrustExplainBadge("photo")} />
            ) : (
              <TrustBadge kind="photo_pending" onClick={() => setTrustExplainBadge("photo")} />
            )}
          </div>

          <p className="text-[13px] text-[#262124] leading-relaxed">{model.bio}</p>

          <div className="flex flex-wrap gap-1.5">
            {model.specialties.map((sp) => (
              <span
                key={sp}
                className="px-2.5 py-1 rounded-full bg-[#F7F3EF] text-[11.5px] text-[#2B2028]"
              >
                {sp}
              </span>
            ))}
          </div>
        </div>

        {/* Portrait Portfolio */}
        <div className="space-y-2.5">
          <h3 className="text-[15px] font-semibold text-[#262124]">معرض البورتريه والأعمال</h3>
          <div className="grid grid-cols-2 gap-2.5">
            {modelPics.map((pic, idx) => (
              <div
                key={pic.id}
                className={`relative rounded-2xl overflow-hidden ${
                  idx === 0 ? "col-span-2 h-64" : "h-48"
                }`}
              >
                <img src={pic.imageUrl} alt={pic.title} className="w-full h-full object-cover" />
                <div className="absolute inset-x-0 bottom-0 p-3 bg-gradient-to-t from-black/75 to-transparent text-white">
                  <p className="text-[12.5px] font-semibold">{pic.title}</p>
                  <p className="text-[10.5px] text-[#DFD2CB]">{pic.category}</p>
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Mutual Collaboration Reviews */}
        {reviews.length > 0 && (
          <div className="space-y-2.5">
            <h3 className="text-[15px] font-semibold text-[#262124]">
              تقييمات الالتزام المهني (منفصلة عن خدمات العميلات)
            </h3>
            {reviews.map((r) => (
              <div
                key={r.id}
                className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-1.5"
              >
                <div className="flex items-center justify-between">
                  <span className="text-[13px] font-semibold text-[#262124]">{r.fromName}</span>
                  <span className="text-[11px] text-[#AA8065]">★ {r.rating.toFixed(1)}</span>
                </div>
                <p className="text-[12.5px] text-[#6E6268]">{r.professionalismNote}</p>
              </div>
            ))}
          </div>
        )}
      </div>

      <div className="sticky bottom-0 p-3.5 bg-white/95 backdrop-blur-md border-t border-[#DFD2CB]">
        <Button fullWidth onClick={() => setInviteOpen(true)}>
          إرسال دعوة تعاون مهنية
        </Button>
      </div>

      <BottomSheet
        open={inviteOpen}
        onClose={() => setInviteOpen(false)}
        title={`إرسال دعوة إلى ${model.name}`}
        subtitle="لا يظهر رقم هاتف الموديل إلا بعد قبول الاتفاق والموافقة المستقلة على مشاركة الرقم"
      >
        <div className="space-y-3.5">
          <div className="space-y-1">
            <label className="text-[12px] font-medium">اختاري فرصة الـ Casting</label>
            <select
              value={selectedCastingId}
              onChange={(e) => setSelectedCastingId(e.target.value)}
              className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
            >
              {castings.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.title} ({c.dateLabel})
                </option>
              ))}
            </select>
          </div>
          <textarea
            rows={3}
            value={inviteNote}
            onChange={(e) => setInviteNote(e.target.value)}
            className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            onClick={() => {
              inviteModelToCollaborate(model.id, selectedCastingId, inviteNote);
              setInviteOpen(false);
            }}
          >
            إرسال الدعوة الآن
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// 8. Repeat Collaboration Invite Wizard (Section 07 / FR-RT02 / AT-52)
// Flow: Collaboration History -> Previous Model -> Invite Again -> New Session Details -> New Agreement -> New Permissions -> Confirm
export const RepeatCollaborationInviteScreen: React.FC<{ preselectedModelId?: string }> = ({
  preselectedModelId,
}) => {
  const {
    activeRole,
    brands,
    activeArtistBrandId,
    activeCenterBrandId,
    models,
    agreements,
    createRepeatCollabInvite,
    popScreen,
    pushScreen,
  } = usePrototype();

  const isCenter = activeRole === "beauty_center";
  const brand =
    brands.find((b) => b.id === (isCenter ? activeCenterBrandId : activeArtistBrandId)) ||
    brands[0];

  // Previously collaborated models for this brand (with fallback to all eligible models)
  const pastModelIds = Array.from(
    new Set(agreements.filter((ag) => ag.brandId === brand.id).map((ag) => ag.modelId)),
  );
  const candidateModels =
    pastModelIds.length > 0 ? models.filter((m) => pastModelIds.includes(m.id)) : models;

  const [selectedModelId, setSelectedModelId] = useState(
    preselectedModelId || candidateModels[0]?.id || models[0].id,
  );
  const selectedModel = models.find((m) => m.id === selectedModelId) || models[0];

  const [step, setStep] = useState<1 | 2 | 3>(1);
  const [newTitle, setNewTitle] = useState("جلسة تصوير كتالوج زفاف وسواريه شتاء ٢٠٢٧");
  const [newDateLabel, setNewDateLabel] = useState("الخميس ٤ ديسمبر ٢٠٢٦");
  const [newTimeWindow, setNewTimeWindow] = useState("٠١:٠٠ م – ٠٥:٠٠ م");
  const [venueName, setVenueName] = useState(brand.branches[0]?.name || "أتيليه الزمالك الرئيسي");
  const [venueType, setVenueType] = useState<StudioVenueType>("مقر صالون / بيوتي سنتر");
  const [compType, setCompType] = useState<CompensationType>("Paid");
  const [amountEgp, setAmountEgp] = useState<number>(3500);
  const [deliverables, setDeliverables] = useState(
    "١٠ صور بورتريه معدلة عالية الدقة + ريلز كواليس واحد خلال ٧ أيام من الجلسة",
  );
  const [perms, setPerms] = useState<ContentPermissions>({
    portfolio: true,
    socialMedia: true,
    paidAdvertising: false,
    otherCommercial: false,
    durationNote: "اتفاق جديد مستقل (v1) — الإعلانات الممولة والاستخدام التجاري مغلقان افتراضياً.",
  });

  const prevAgreementsWithModel = agreements.filter(
    (ag) => ag.brandId === brand.id && ag.modelId === selectedModel.id,
  );

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      <AppBar
        title="دعوة موديل مرة تانية"
        subtitle={`تعاون جديد باتفاق وحقوق مستقلة • خطوة ${step} من ٣`}
        onBack={() => {
          if (step > 1) setStep((step - 1) as 1 | 2);
          else popScreen();
        }}
      />

      <div className="p-4 space-y-4">
        {/* Non-Carryover Rights Safeguard Banner */}
        <div className="p-3.5 rounded-2xl bg-[#FAF1E4] border border-[#94601E]/30 flex items-start gap-2.5 text-[11.5px] text-[#262124] leading-relaxed">
          <ShieldCheck className="w-4 h-4 text-[#94601E] shrink-0 mt-0.5" />
          <span>
            <strong>قاعدة حماية الحقوق المستقلة (FR-RT02):</strong> التعاون السابق لا يمنح تفويضاً
            تلقائياً لجلسة جديدة أو حقوق إعلانات. ينشئ هذا المسار جلسة جديدة ومسودة اتفاق جديدة (v1)
            تتطلب موافقة الموديل الصريحة وفحص الأهلية الحالي.
          </span>
        </div>

        {/* Stepper */}
        <div className="grid grid-cols-3 gap-2">
          {[
            { n: 1, label: "١. الموديل والجلسة" },
            { n: 2, label: "٢. المقابل والمخرجات" },
            { n: 3, label: "٣. الحقوق والتأكيد" },
          ].map((s) => (
            <div key={s.n} className="space-y-1">
              <div
                className={`h-1.5 rounded-full ${step >= s.n ? "bg-[#2B2028]" : "bg-[#DFD2CB]"}`}
              />
              <p
                className={`text-[10.5px] ${step === s.n ? "font-semibold text-[#2B2028]" : "text-[#6E6268]"}`}
              >
                {s.label}
              </p>
            </div>
          ))}
        </div>

        {step === 1 && (
          <div className="space-y-4">
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <h3 className="text-[14px] font-semibold text-[#262124]">
                اختاري الموديل من سجل تعاوناتكِ السابقة:
              </h3>
              <div className="space-y-2">
                {candidateModels.map((m) => {
                  const active = m.id === selectedModel.id;
                  return (
                    <button
                      key={m.id}
                      type="button"
                      onClick={() => setSelectedModelId(m.id)}
                      className={`w-full p-3 rounded-2xl border text-right flex items-center justify-between gap-3 transition ${
                        active ? "bg-[#F4ECE5] border-[#2B2028]" : "bg-[#F7F3EF] border-[#DFD2CB]"
                      }`}
                    >
                      <div className="flex items-center gap-3 min-w-0">
                        <img
                          src={m.avatarUrl}
                          alt={m.name}
                          className="w-12 h-12 rounded-full object-cover shrink-0"
                        />
                        <div className="min-w-0">
                          <p className="text-[13.5px] font-semibold text-[#262124] truncate">
                            {m.name}
                          </p>
                          <p className="text-[11px] text-[#6E6268] truncate">
                            {m.city} • {m.hijabStyling} • ★ {m.collabRating.toFixed(1)}
                          </p>
                        </div>
                      </div>
                      {active && <CheckCircle2 className="w-4 h-4 text-[#2B2028] shrink-0" />}
                    </button>
                  );
                })}
              </div>
              {prevAgreementsWithModel.length > 0 && (
                <p className="text-[11px] text-[#2C6650] bg-[#E9F3EE] p-2.5 rounded-xl">
                  سبق لكِ إتمام تعاون موثق مع {selectedModel.name} — سيتم تهيئة المقترح بدون نسخ أي
                  موافقة أو توقيع سابق.
                </p>
              )}
            </div>

            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <h3 className="text-[14px] font-semibold text-[#262124]">تفاصيل الجلسة الجديدة:</h3>
              <div className="space-y-1">
                <label className="text-[11.5px] text-[#6E6268]">عنوان الجلسة الجديدة</label>
                <input
                  type="text"
                  value={newTitle}
                  onChange={(e) => setNewTitle(e.target.value)}
                  className="w-full min-h-[44px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
                />
              </div>
              <div className="grid grid-cols-2 gap-2.5">
                <div className="space-y-1">
                  <label className="text-[11.5px] text-[#6E6268]">التاريخ المقترح</label>
                  <input
                    type="text"
                    value={newDateLabel}
                    onChange={(e) => setNewDateLabel(e.target.value)}
                    className="w-full min-h-[44px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
                  />
                </div>
                <div className="space-y-1">
                  <label className="text-[11.5px] text-[#6E6268]">الفترة الزمنية</label>
                  <input
                    type="text"
                    value={newTimeWindow}
                    onChange={(e) => setNewTimeWindow(e.target.value)}
                    className="w-full min-h-[44px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
                  />
                </div>
              </div>
              <div className="space-y-1">
                <label className="text-[11.5px] text-[#6E6268]">
                  الموقع المهني المعتمد (تُحظر الشقق السكنية الخاصة)
                </label>
                <select
                  value={venueType}
                  onChange={(e) => setVenueType(e.target.value as StudioVenueType)}
                  className="w-full min-h-[44px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
                >
                  <option value="مقر صالون / بيوتي سنتر">مقر صالون / بيوتي سنتر</option>
                  <option value="استوديو تصوير معتمد">استوديو تصوير معتمد</option>
                  <option value="فندق / قاعة فعاليات رسمية">فندق / قاعة فعاليات رسمية</option>
                </select>
              </div>
              <input
                type="text"
                value={venueName}
                onChange={(e) => setVenueName(e.target.value)}
                className="w-full min-h-[44px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
              />
            </div>

            <Button fullWidth onClick={() => setStep(2)}>
              متابعة لتحديد المقابل والمخرجات
            </Button>
          </div>
        )}

        {step === 2 && (
          <div className="space-y-4">
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <h3 className="text-[14px] font-semibold text-[#262124]">
                نوع المقابل للجلسة الجديدة:
              </h3>
              <div className="flex gap-2">
                {(
                  [
                    { id: "Paid", label: "أجر مالي مدفوع" },
                    { id: "TFP", label: "تبادل فني TFP" },
                    { id: "Negotiable", label: "قابل للتفاوض" },
                  ] as const
                ).map((c) => (
                  <FilterChip
                    key={c.id}
                    label={c.label}
                    active={compType === c.id}
                    onClick={() => setCompType(c.id)}
                  />
                ))}
              </div>

              {compType !== "TFP" && (
                <div className="space-y-1">
                  <label className="text-[11.5px] text-[#6E6268]">قيمة الأجر المقترح (ج.م)</label>
                  <input
                    type="number"
                    value={amountEgp}
                    onChange={(e) => setAmountEgp(Number(e.target.value) || 0)}
                    className="w-full min-h-[44px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[14px] font-semibold tabular-nums"
                  />
                </div>
              )}

              <div className="space-y-1">
                <label className="text-[11.5px] text-[#6E6268]">
                  المخرجات المتوقعة ومهلة التسليم للموديل
                </label>
                <textarea
                  rows={3}
                  value={deliverables}
                  onChange={(e) => setDeliverables(e.target.value)}
                  className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
                />
              </div>
            </div>

            <Button fullWidth onClick={() => setStep(3)}>
              متابعة لمصفوفة حقوق الصور المستقلة
            </Button>
          </div>
        )}

        {step === 3 && (
          <div className="space-y-4">
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-[14px] font-semibold text-[#262124]">
                  أذونات استخدام الصور للجلسة الجديدة (v1):
                </h3>
                <span className="px-2 py-0.5 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[10px] font-semibold">
                  موافقة جديدة مطلوبة
                </span>
              </div>

              {(
                [
                  {
                    key: "portfolio",
                    label: "١. النشر في معرض الأعمال داخل التطبيق",
                    desc: "عرض الصور ضمن بورتفوليو البراند والموديل",
                  },
                  {
                    key: "socialMedia",
                    label: "٢. الحسابات الرسمية على السوشيال ميديا (عضوي)",
                    desc: "إنستجرام وتيك توك بدون تمويل إعلاني",
                  },
                  {
                    key: "paidAdvertising",
                    label: "٣. الإعلانات الممولة (مغلقة افتراضياً)",
                    desc: "تتطلب موافقة صريحة ومستقلة لهذه الجلسة تحديداً",
                  },
                  {
                    key: "otherCommercial",
                    label: "٤. الاستخدام التجاري أو المطبوعات الخارجية (مغلق افتراضياً)",
                    desc: "لا يُفعل إلا باتفاق صريح",
                  },
                ] as const
              ).map((perm) => (
                <label
                  key={perm.key}
                  className="p-3 rounded-xl bg-[#F7F3EF] flex items-start justify-between gap-3 cursor-pointer"
                >
                  <div className="space-y-0.5">
                    <p className="text-[12.5px] font-semibold text-[#262124]">{perm.label}</p>
                    <p className="text-[11px] text-[#6E6268]">{perm.desc}</p>
                  </div>
                  <input
                    type="checkbox"
                    checked={perms[perm.key]}
                    onChange={(e) =>
                      setPerms((prev) => ({ ...prev, [perm.key]: e.target.checked }))
                    }
                    className="w-4 h-4 accent-[#2B2028] mt-1"
                  />
                </label>
              ))}
            </div>

            <div className="p-4 rounded-2xl bg-[#2B2028] text-[#F7F3EF] space-y-1.5 text-[12px]">
              <p className="font-semibold text-[#E8CDB8]">ملخص الدعوة المستقلة:</p>
              <p>• الموديل المدعوة: {selectedModel.name}</p>
              <p>
                • الجلسة: {newTitle} ({newDateLabel})
              </p>
              <p>
                • المقابل:{" "}
                {compType === "TFP" ? "تبادل فني TFP" : `${formatEgp(amountEgp)} (${compType})`}
              </p>
              <p className="text-[11px] text-[#DFD2CB] pt-1">
                بإرسال الدعوة يتم إنشاء اتفاق جديد برقم إصدار v1 بانتظار موافقة {selectedModel.name}
                .
              </p>
            </div>

            <Button
              variant="secondary"
              fullWidth
              icon={<Send className="w-4 h-4" />}
              onClick={() => {
                const created = createRepeatCollabInvite({
                  brandId: brand.id,
                  modelId: selectedModel.id,
                  newSessionTitle: newTitle,
                  newDateLabel,
                  newTimeWindow,
                  venueName,
                  venueType,
                  compensationType: compType,
                  amountEgp: compType === "TFP" ? undefined : amountEgp,
                  deliverablesSummary: deliverables,
                  proposedPermissions: perms,
                });
                if (created.linkedNewAgreementId) {
                  pushScreen({
                    name: "collab_agreement_detail",
                    agreementId: created.linkedNewAgreementId,
                  });
                } else {
                  popScreen();
                }
              }}
            >
              إرسال الدعوة ومسودة الاتفاق الجديد للموديل
            </Button>
          </div>
        )}
      </div>
    </div>
  );
};

// 4. Create Multi-Model Casting Call Screen (1..3 models, Paid/TFP/Negotiable, Non-Residential Venue!)
export const CreateCastingCallScreen: React.FC = () => {
  const {
    activeRole,
    brands,
    activeArtistBrandId,
    activeCenterBrandId,
    selectedCenterBranchId,
    createCastingCall,
    popScreen,
    pushScreen,
  } = usePrototype();

  const isCenter = activeRole === "beauty_center";
  const brand =
    brands.find((b) => b.id === (isCenter ? activeCenterBrandId : activeArtistBrandId)) ||
    brands[0];
  const branch = brand.branches.find((b) => b.id === selectedCenterBranchId) || brand.branches[0];

  const [title, setTitle] = useState("جلسة تصوير إطلالات شتاء ٢٠٢٦ — ٣ موديلز");
  const [purpose, setPurpose] = useState("إنتاج كتالوج عرائس وسواريه لمعرض البراند");
  const [brief, setBrief] = useState(
    "تصوير ثلاث إطلالات مكياج وتصفيف مختلفة داخل الاستوديو المعتمد؛ لكل موديل اتفاق وموعد تحضير مستقل.",
  );
  const [venueType, setVenueType] = useState<StudioVenueType>("استوديو تصوير معتمد");
  const [venueName, setVenueName] = useState(`${branch.name} — ${branch.address}`);
  const [dateLabel, setDateLabel] = useState("الخميس ٢٦ نوفمبر ٢٠٢٦");
  const [modelSlots, setModelSlots] = useState<number>(3);
  const [compType, setCompType] = useState<CompensationType>("Paid");
  const [cashEgp, setCashEgp] = useState<number>(3500);
  const [deliverables, setDeliverables] = useState(
    "٨ صور معدلة عالية الدقة عبر رابط خارجي خلال ١٠ أيام",
  );
  const [visibility, setVisibility] = useState<"public_pro" | "invite_only">("public_pro");
  const [allowPortfolio, setAllowPortfolio] = useState(true);
  const [allowSocial, setAllowSocial] = useState(true);
  const [allowPaidAds, setAllowPaidAds] = useState(false); // Disabled by default!
  const [allowCommercial, setAllowCommercial] = useState(false); // Disabled by default!

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-20">
      <AppBar
        title="نشر فرصة تعاون (Casting Call)"
        subtitle="يدعم موديل واحدة أو عدة موديلز باتفاقات منفصلة"
        onBack={popScreen}
      />
      <div className="p-4 space-y-4">
        <div className="p-3.5 rounded-xl bg-[#E9F3EE] text-[#2C6650] text-[12px] flex items-start gap-2">
          <ShieldCheck className="w-4 h-4 shrink-0 mt-0.5" />
          <span>
            قاعدة سلامة V1: يُسمح فقط بمقرات النشاط المهنية أو الاستوديوهات والفنادق المعتمدة. لا يُسمح
            إطلاقاً بالمساكن الخاصة.
          </span>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3.5">
          <div className="space-y-1">
            <label className="text-[12px] font-medium">عنوان مشروع التصوير</label>
            <input
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            />
          </div>

          <div className="space-y-1">
            <label className="text-[12px] font-medium">الغرض من الجلسة</label>
            <input
              type="text"
              value={purpose}
              onChange={(e) => setPurpose(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            />
          </div>

          <div className="space-y-1">
            <label className="text-[12px] font-medium">
              مفهوم الجمال والتصوير (Creative Concept)
            </label>
            <textarea
              rows={3}
              value={brief}
              onChange={(e) => setBrief(e.target.value)}
              className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            />
          </div>

          <div className="space-y-1.5">
            <label className="text-[12px] font-medium">
              عدد الموديلز المطلوبات في الجلسة المشتركة
            </label>
            <div className="grid grid-cols-3 gap-2">
              {[1, 2, 3].map((cnt) => (
                <button
                  key={cnt}
                  type="button"
                  onClick={() => setModelSlots(cnt)}
                  className={`min-h-[44px] rounded-xl border text-[13px] font-semibold transition ${
                    modelSlots === cnt
                      ? "bg-[#2B2028] text-white border-[#2B2028]"
                      : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                  }`}
                >
                  {cnt === 1 ? "موديل واحدة" : cnt === 2 ? "٢ موديلز" : "٣ موديلز"}
                </button>
              ))}
            </div>
          </div>

          <div className="space-y-1">
            <label className="text-[12px] font-medium">نوع الموقع المهني المعتمد</label>
            <select
              value={venueType}
              onChange={(e) => setVenueType(e.target.value as StudioVenueType)}
              className="w-full min-h-[44px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            >
              <option value="استوديو تصوير معتمد">استوديو تصوير معتمد</option>
              <option value="مقر صالون / بيوتي سنتر">مقر صالون / بيوتي سنتر</option>
              <option value="فندق / قاعة فعاليات رسمية">فندق / قاعة فعاليات رسمية</option>
            </select>
          </div>

          <div className="space-y-1">
            <label className="text-[12px] font-medium">اسم وعنوان الاستوديو / الفرع</label>
            <input
              type="text"
              value={venueName}
              onChange={(e) => setVenueName(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            />
          </div>

          <div className="space-y-1.5">
            <label className="text-[12px] font-medium">نوع المقابل (Paid / TFP / Negotiable)</label>
            <div className="grid grid-cols-3 gap-2">
              {(
                [
                  { id: "Paid", label: "مدفوع Paid" },
                  { id: "TFP", label: "مقابل صور TFP" },
                  { id: "Negotiable", label: "قابل للتفاوض" },
                ] as const
              ).map((opt) => (
                <button
                  key={opt.id}
                  type="button"
                  onClick={() => setCompType(opt.id)}
                  className={`min-h-[42px] rounded-xl border text-[12px] font-medium ${
                    compType === opt.id
                      ? "bg-[#AA8065] text-white border-[#AA8065]"
                      : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                  }`}
                >
                  {opt.label}
                </button>
              ))}
            </div>
          </div>

          {compType !== "TFP" && (
            <div className="space-y-1">
              <label className="text-[12px] font-medium">الأجر الاسترشادي لكل موديل (ج.م)</label>
              <input
                type="number"
                value={cashEgp}
                onChange={(e) => setCashEgp(Number(e.target.value))}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13.5px] tabular-nums"
              />
            </div>
          )}

          <div className="space-y-1">
            <label className="text-[12px] font-medium">المخرجات والتاريخ</label>
            <input
              type="text"
              value={dateLabel}
              onChange={(e) => setDateLabel(e.target.value)}
              className="w-full min-h-[42px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px] mb-2"
            />
            <input
              type="text"
              value={deliverables}
              onChange={(e) => setDeliverables(e.target.value)}
              className="w-full min-h-[42px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            />
          </div>

          {/* Default Content Usage Permissions */}
          <div className="p-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-2">
            <p className="text-[12px] font-semibold text-[#2B2028]">
              نطاق حقوق استخدام الصور المقترح مبدئياً (يُراجع في اتفاق كل موديل):
            </p>
            <div className="grid grid-cols-2 gap-2 text-[11.5px]">
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={allowPortfolio}
                  onChange={(e) => setAllowPortfolio(e.target.checked)}
                  className="accent-[#2B2028]"
                />
                <span>المعرض المهني</span>
              </label>
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={allowSocial}
                  onChange={(e) => setAllowSocial(e.target.checked)}
                  className="accent-[#2B2028]"
                />
                <span>سوشيال ميديا عضوي</span>
              </label>
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={allowPaidAds}
                  onChange={(e) => setAllowPaidAds(e.target.checked)}
                  className="accent-[#2B2028]"
                />
                <span>إعلانات ممولة (مغلق افتراضياً)</span>
              </label>
              <label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={allowCommercial}
                  onChange={(e) => setAllowCommercial(e.target.checked)}
                  className="accent-[#2B2028]"
                />
                <span>تجاري آخر (مغلق افتراضياً)</span>
              </label>
            </div>
          </div>

          {/* Publication & Visibility Settings */}
          <div className="space-y-1.5">
            <label className="text-[12px] font-medium">إعدادات النشر والظهور</label>
            <div className="grid grid-cols-2 gap-2">
              <FilterChip
                label="منشور للموديلز المسجلات"
                active={visibility === "public_pro"}
                onClick={() => setVisibility("public_pro")}
              />
              <FilterChip
                label="خاص بالدعوة المباشرة فقط"
                active={visibility === "invite_only"}
                onClick={() => setVisibility("invite_only")}
              />
            </div>
          </div>

          <Button
            fullWidth
            onClick={() => {
              const created = createCastingCall({
                brandId: brand.id,
                branchId: branch.id,
                title,
                creativeBrief: `${purpose} — ${brief}`,
                category: "زفاف وعرائس • Editorial",
                venueName,
                venueType,
                dateLabel,
                timeWindow: "١١:٠٠ ص – ٠٥:٠٠ م",
                modelSlots,
                compensationType: compType,
                cashAmountEgp: compType === "TFP" ? undefined : cashEgp,
                tfpDeliverablesSummary: deliverables,
                visibility,
                defaultPermissions: {
                  portfolio: allowPortfolio,
                  socialMedia: allowSocial,
                  paidAdvertising: allowPaidAds,
                  otherCommercial: allowCommercial,
                  durationNote: "تخضع لموافقة مستقلة في اتفاق كل موديل.",
                },
              });
              pushScreen({ name: "collab_casting_manage", castingId: created.id });
            }}
          >
            نشر الفرصة للموديلز المسجلات
          </Button>
        </div>
      </div>
    </div>
  );
};

// 5. Review Casting Applications, Shortlist & Send Individual Proposals
export const ManageCastingApplicationsScreen: React.FC<{ castingId: string }> = ({ castingId }) => {
  const {
    castings,
    applications,
    sessions,
    popScreen,
    pushScreen,
    updateApplicationStatus,
    sendProposalAndCreateAgreement,
    seedDemoApplicationsForCasting,
  } = usePrototype();

  const casting = castings.find((c) => c.id === castingId) || castings[0];
  const apps = applications.filter((a) => a.castingId === casting.id);
  const linkedSession = sessions.find((s) => s.castingId === casting.id);

  const [appFilter, setAppFilter] = useState<"all" | "shortlist" | "offers">("all");
  const [proposalTargetAppId, setProposalTargetAppId] = useState<string | null>(null);
  const [declineTargetAppId, setDeclineTargetAppId] = useState<string | null>(null);
  const [callTime, setCallTime] = useState("٠١:٣٠ م – ٠٤:٣٠ م");
  const [offerAmount, setOfferAmount] = useState(casting.cashAmountEgp || 3500);

  const visibleApps = apps.filter((a) => {
    if (appFilter === "shortlist") return a.status === "SHORTLISTED";
    if (appFilter === "offers") return a.status === "OFFERED" || a.status === "ACCEPTED";
    return true;
  });

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-20">
      <AppBar
        title="مراجعة المتقدمات والترشيح"
        subtitle={`${casting.title} (${casting.modelSlots} شواغر)`}
        onBack={popScreen}
        trailing={
          <Button
            size="sm"
            variant="outline"
            onClick={() => pushScreen({ name: "collab_model_directory" })}
          >
            دعوة موديل
          </Button>
        }
      />
      <div className="p-4 space-y-4">
        {linkedSession && (
          <div className="p-4 rounded-2xl bg-[#2B2028] text-[#F7F3EF] flex items-center justify-between gap-3">
            <div>
              <p className="text-[12.5px] font-semibold">{linkedSession.title}</p>
              <p className="text-[11px] text-[#DFD2CB]">
                افتحي وعاء الجلسة المشتركة لإدارة اتفاق كل موديل على حدة
              </p>
            </div>
            <Button
              size="sm"
              variant="secondary"
              onClick={() =>
                pushScreen({ name: "collab_session_detail", sessionId: linkedSession.id })
              }
            >
              إدارة الجلسة
            </Button>
          </div>
        )}

        <SegmentedTabs
          value={appFilter}
          onChange={(v) => setAppFilter(v as typeof appFilter)}
          options={[
            { id: "all", label: "الكل", count: apps.length },
            {
              id: "shortlist",
              label: "المختصرة",
              count: apps.filter((a) => a.status === "SHORTLISTED").length,
            },
            {
              id: "offers",
              label: "العروض",
              count: apps.filter((a) => a.status === "OFFERED" || a.status === "ACCEPTED").length,
            },
          ]}
        />

        {apps.length === 0 ? (
          <EmptyStateView
            title="لا توجد طلبات تقديم بعد على هذه الفرصة الجديدة"
            description="يمكنكِ محاكاة وصول ٣ طلبات تقديم الآن لتجربة قبول ٣ موديلز باتفاقات مستقلة، أو دعوتهن من الدليل."
            actionLabel="محاكاة وصول ٣ طلبات من موديلز"
            onAction={() => seedDemoApplicationsForCasting(casting.id)}
          />
        ) : (
          <div className="space-y-3">
            {visibleApps.map((app) => (
              <div
                key={app.id}
                className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3"
              >
                <div className="flex items-start justify-between gap-3">
                  <div
                    className="flex items-center gap-3 cursor-pointer"
                    onClick={() =>
                      pushScreen({ name: "collab_model_detail", modelId: app.modelId })
                    }
                  >
                    <img
                      src={app.modelAvatar}
                      alt={app.modelName}
                      className="w-13 h-13 rounded-xl object-cover"
                    />
                    <div>
                      <h4 className="text-[14.5px] font-semibold text-[#262124]">
                        {app.modelName}
                      </h4>
                      <p className="text-[11.5px] text-[#6E6268]">
                        {app.modelCity} • {app.appliedAtLabel}
                      </p>
                    </div>
                  </div>
                  <span className="px-2.5 py-1 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[11px] font-medium">
                    {app.status === "SUBMITTED"
                      ? "طلب جديد"
                      : app.status === "SHORTLISTED"
                        ? "مرشحة مختصرة"
                        : app.status === "OFFERED"
                          ? "أُرسل عرض اتفاق"
                          : app.status === "DECLINED"
                            ? "تم الاعتذار"
                            : "مؤكدة بالجلسة"}
                  </span>
                </div>

                <p className="text-[12.5px] text-[#262124] p-2.5 rounded-xl bg-[#F7F3EF]">
                  {app.note}
                </p>

                <div className="flex flex-wrap gap-2">
                  {app.agreementId ? (
                    <Button
                      size="sm"
                      fullWidth
                      variant="outline"
                      onClick={() =>
                        pushScreen({
                          name: "collab_agreement_detail",
                          agreementId: app.agreementId!,
                        })
                      }
                    >
                      فتح الاتفاق المستقل لهذه الموديل
                    </Button>
                  ) : app.status !== "DECLINED" ? (
                    <>
                      <Button
                        size="sm"
                        className="flex-1"
                        onClick={() => setProposalTargetAppId(app.id)}
                      >
                        إرسال عرض واتفاق مستقل
                      </Button>
                      {app.status === "SUBMITTED" && (
                        <Button
                          size="sm"
                          variant="nude"
                          onClick={() => updateApplicationStatus(app.id, "SHORTLISTED")}
                        >
                          قائمة مختصرة
                        </Button>
                      )}
                      <Button
                        size="sm"
                        variant="destructive"
                        onClick={() => setDeclineTargetAppId(app.id)}
                      >
                        اعتذار
                      </Button>
                    </>
                  ) : null}
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      <ConfirmationDialog
        open={declineTargetAppId !== null}
        onClose={() => setDeclineTargetAppId(null)}
        title="الاعتذار عن طلب الموديل"
        description="سيتم إخطار المرشحة باعتذار مهني مهذب دون حجز أي موعد في التقويم."
        confirmLabel="تأكيد الاعتذار"
        onConfirm={() => {
          if (declineTargetAppId) updateApplicationStatus(declineTargetAppId, "DECLINED");
        }}
      />

      <BottomSheet
        open={proposalTargetAppId !== null}
        onClose={() => setProposalTargetAppId(null)}
        title="إرسال عرض واتفاق مستقل للمرشحة"
        subtitle="يُخصص لكل موديل موعد حضورها ومقابلها وحقوق صورها بمعزل عن الأخريات"
      >
        <div className="space-y-3.5">
          <div className="space-y-1">
            <label className="text-[12px] font-medium">وقت التحضير والتصوير الفردي للموديل</label>
            <input
              type="text"
              value={callTime}
              onChange={(e) => setCallTime(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
            />
          </div>
          {casting.compensationType !== "TFP" && (
            <div className="space-y-1">
              <label className="text-[12px] font-medium">المقابل الفردي المتفق عليه (ج.م)</label>
              <input
                type="number"
                value={offerAmount}
                onChange={(e) => setOfferAmount(Number(e.target.value))}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
              />
            </div>
          )}
          <Button
            fullWidth
            onClick={() => {
              if (!proposalTargetAppId) return;
              const created = sendProposalAndCreateAgreement(
                proposalTargetAppId,
                callTime,
                offerAmount,
              );
              setProposalTargetAppId(null);
              if (created) {
                pushScreen({ name: "collab_agreement_detail", agreementId: created.id });
              }
            }}
          >
            إنشاء وإرسال الاتفاق للموافقة
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// 6. Multi-Model Shared Photoshoot Session Overview (3 Models in 1 Session! Flow 5!)
export const MultiModelSessionDetailScreen: React.FC<{ sessionId: string }> = ({ sessionId }) => {
  const {
    sessions,
    agreements,
    models,
    popScreen,
    pushScreen,
    cancelSingleModelAgreement,
    markSessionCompleted,
  } = usePrototype();

  const session = sessions.find((s) => s.id === sessionId) || sessions[0];
  const participantAgreements = agreements.filter((ag) => session.agreementIds.includes(ag.id));
  const [cancelTargetAgreementId, setCancelTargetAgreementId] = useState<string | null>(null);

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-20">
      <AppBar
        title="إدارة الجلسة متعددة الموديلز"
        subtitle={`${participantAgreements.length} مشاركات مستقلة داخل جلسة واحدة`}
        onBack={popScreen}
      />

      <div className="p-4 space-y-4">
        {/* Shared Session Header */}
        <div className="p-4 rounded-2xl bg-[#2B2028] text-[#F7F3EF] space-y-2.5">
          <div className="flex items-center justify-between">
            <span className="px-2.5 py-0.5 rounded-full bg-[#AA8065] text-[11px] font-medium">
              {session.executionStatus === "SESSION_COMPLETED"
                ? "اكتمل يوم التصوير (SESSION_COMPLETED)"
                : "جلسة مجدولة (SCHEDULED)"}
            </span>
            <span className="text-[11px] text-[#DFD2CB]">{session.venueType}</span>
          </div>
          <h2 className="font-editorial text-[22px] font-bold">{session.title}</h2>
          <p className="text-[12px] text-[#DFD2CB]">
            {session.dateLabel} • {session.timeWindow}
          </p>
          <div className="p-2.5 rounded-xl bg-white/10 text-[11.5px] text-[#F7F3EF]">
            {session.sharedResourceLabel}
          </div>
        </div>

        {/* Isolation Principle Notice */}
        <div className="p-3.5 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 text-[12px] text-[#262124] leading-relaxed">
          <strong>عزل الخصوصية والالتزامات:</strong> لكل موديل بطاقة اتفاق وحقوق ومقابل مستقل. لا ترى
          أي موديل أجر أو رقم هاتف الموديلز الأخريات، وإلغاء مشاركة واحدة لا يلغي الجلسة تلقائياً
          للبقية.
        </div>

        {/* Three Independent Model Participant Cards */}
        <div className="space-y-3">
          <h3 className="text-[15px] font-semibold text-[#262124]">
            بطاقات المشاركات في الجلسة ({participantAgreements.length})
          </h3>

          {participantAgreements.map((ag, idx) => {
            const modelObj = models.find((m) => m.id === ag.modelId);
            return (
              <div
                key={ag.id}
                className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3"
              >
                <div className="flex items-start justify-between gap-2">
                  <div className="flex items-center gap-3">
                    <img
                      src={ag.modelAvatar}
                      alt={ag.modelName}
                      className="w-13 h-13 rounded-xl object-cover"
                    />
                    <div>
                      <span className="text-[10.5px] font-semibold text-[#AA8065]">
                        مشاركة #{idx + 1} • شروط v{ag.version}
                      </span>
                      <h4 className="text-[14.5px] font-semibold text-[#262124]">{ag.modelName}</h4>
                      <p className="text-[11.5px] text-[#6E6268]">{ag.personalCallTime}</p>
                    </div>
                  </div>
                  <AgreementStatusBadge status={ag.status} />
                </div>

                {/* 8 Independent Attributes Summary Grid */}
                <div className="grid grid-cols-2 gap-2 text-[11px] p-3 rounded-xl bg-[#F7F3EF]">
                  <div>
                    <span className="text-[#6E6268]">المقابل الفردي: </span>
                    <strong className="text-[#2B2028] tabular-nums">
                      {ag.compensationType === "TFP"
                        ? "تبادل صور TFP"
                        : formatEgp(ag.amountEgp || 0)}
                    </strong>
                  </div>
                  <div>
                    <span className="text-[#6E6268]">التحقق: </span>
                    <strong
                      className={modelObj?.photoVerified ? "text-[#2C6650]" : "text-[#94601E]"}
                    >
                      {modelObj?.photoVerified ? "تم التحقق من الصورة" : "عند التأكيد"}
                    </strong>
                  </div>
                  <div>
                    <span className="text-[#6E6268]">حقوق النشر: </span>
                    <strong className="text-[#262124]">
                      {[
                        ag.permissions.portfolio ? "معرض" : null,
                        ag.permissions.socialMedia ? "سوشيال" : null,
                      ]
                        .filter(Boolean)
                        .join(" + ") || "مخصص"}{" "}
                      • الإعلانات:{" "}
                      <span
                        className={
                          ag.permissions.paidAdvertising ? "text-[#2C6650]" : "text-[#9B3737]"
                        }
                      >
                        {ag.permissions.paidAdvertising ? "مفعّلة" : "مغلقة"}
                      </span>
                    </strong>
                  </div>
                  <div>
                    <span className="text-[#6E6268]">التقييم المتبادل: </span>
                    <strong className="text-[#262124]">
                      {ag.brandSubmittedReview && ag.modelSubmittedReview
                        ? "منشور"
                        : ag.brandSubmittedReview || ag.modelSubmittedReview
                          ? "طرف واحد (مخفي)"
                          : "بعد التسليم"}
                    </strong>
                  </div>
                </div>

                <div className="flex flex-wrap gap-1.5">
                  <DeliverableStatusBadge status={ag.deliverableStatus} />
                  <PaymentTrackBadge status={ag.paymentStatus} />
                </div>

                <div className="flex items-center gap-2">
                  <Button
                    size="sm"
                    className="flex-1"
                    onClick={() =>
                      pushScreen({ name: "collab_agreement_detail", agreementId: ag.id })
                    }
                  >
                    تفاصيل الاتفاق والحقوق
                  </Button>
                  {ag.status !== "CANCELLED" && participantAgreements.length > 1 && (
                    <Button
                      size="sm"
                      variant="destructive"
                      onClick={() => setCancelTargetAgreementId(ag.id)}
                    >
                      إلغاء مستقل
                    </Button>
                  )}
                </div>
              </div>
            );
          })}
        </div>

        {session.executionStatus === "SCHEDULED" && (
          <Button fullWidth onClick={() => markSessionCompleted(session.id)}>
            تسجيل اكتمال يوم التصوير (يفتح مسار تسليم المخرجات)
          </Button>
        )}
      </div>

      <ConfirmationDialog
        open={cancelTargetAgreementId !== null}
        onClose={() => setCancelTargetAgreementId(null)}
        title="إلغاء مشاركة هذه الموديل بشكل مستقل"
        description="سيتم تحرير وقت هذه الموديل فقط دون إلغاء الجلسة أو المساس باتفاقات الموديلز الأخريات المشاركات."
        confirmLabel="تأكيد الإلغاء المستقل"
        onConfirm={() => {
          if (cancelTargetAgreementId) cancelSingleModelAgreement(cancelTargetAgreementId);
        }}
      />
    </div>
  );
};

// 7. Collaboration Agreement, 4-Category Rights, Deliverables, Payment & Mutual Blind Review Screen
export const CollaborationAgreementDetailScreen: React.FC<{ agreementId: string }> = ({
  agreementId,
}) => {
  const {
    activeRole,
    agreements,
    sessions,
    models,
    collabReviews,
    popScreen,
    resetToTab,
    updateAgreementPermissions,
    proposeAgreementCounterOffer,
    approveAgreementByModel,
    approveAgreementByBrand,
    submitDeliverableLink,
    confirmDeliverableReceipt,
    requestDeliverableRevision,
    markCollabPaymentSent,
    confirmCollabPaymentReceived,
    toggleWhatsAppConsent,
    submitCollaborationReview,
    setReportSheetTarget,
    showToast,
  } = usePrototype();

  const ag = agreements.find((a) => a.id === agreementId) || agreements[0];
  const sess = sessions.find((s) => s.id === ag.sessionId);
  const modelObj = models.find((m) => m.id === ag.modelId);
  const isModelViewer = activeRole === "model";
  const eligState = modelObj?.contractEligibilityState || "ELIGIBLE_FOR_AGREEMENT";

  const [counterOpen, setCounterOpen] = useState(false);
  const [counterNote, setCounterNote] = useState(
    "أقترح تعديل وقت الحضور إلى ٠٢:٣٠ م وزيادة المقابل ٤٠٠ ج.م.",
  );
  const [counterAmount, setCounterAmount] = useState(ag.amountEgp || 3500);

  const [linkInput, setLinkInput] = useState(
    ag.deliverableExternalUrl || "https://drive.google.com/drive/folders/bridal-editorial-hd",
  );
  const [revisionOpen, setRevisionOpen] = useState(false);
  const [revisionNote, setRevisionNote] = useState(
    "يرجى إضافة الصورتين القريبتين المتفق عليهما بجودة أصلية.",
  );

  const [reviewOpen, setReviewOpen] = useState(false);
  const [reviewRating, setReviewRating] = useState(5);
  const [reviewNote, setReviewNote] = useState(
    "التزام راقٍ بالمواعيد وجودة العمل واحترام كامل لجميع بنود الاتفاق وحقوق النشر.",
  );

  const bothContactConsented = ag.brandContactConsent && ag.modelContactConsent;
  const relatedReviews = collabReviews.filter((r) => r.agreementId === ag.id);

  const togglePerm = (key: keyof Omit<ContentPermissions, "durationNote">) => {
    updateAgreementPermissions(ag.id, {
      ...ag.permissions,
      [key]: !ag.permissions[key],
    });
  };

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      <AppBar
        title="تفاصيل اتفاق التعاون والمخرجات"
        subtitle={`إصدار الاتفاق v${ag.version} • ${ag.brandName} × ${ag.modelName}`}
        onBack={popScreen}
        trailing={
          <button
            type="button"
            aria-label="الإبلاغ عن مشكلة"
            onClick={() =>
              setReportSheetTarget({
                id: ag.id,
                label: `اتفاق ${ag.brandName} و${ag.modelName}`,
                type: "casting",
              })
            }
            className="w-9 h-9 rounded-full bg-white border border-[#DFD2CB] flex items-center justify-center text-[#6E6268]"
          >
            <Flag className="w-4 h-4" />
          </button>
        }
      />

      <div className="p-4 space-y-4">
        {/* Privacy Isolation Banner for Model in Multi-model Session */}
        {isModelViewer && sess && sess.agreementIds.length > 1 && (
          <div className="p-3 rounded-xl bg-[#2B2028] text-[#F7F3EF] text-[11.5px] flex items-center gap-2">
            <Lock className="w-4 h-4 text-[#AA8065] shrink-0" />
            <span>
              هذه الجلسة تضم موديلز أخريات، وتظهر لكِ هنا بنودكِ وأجركِ ووقتكِ الخاص فقط بمعزل تام.
            </span>
          </div>
        )}

        {/* Separate Multi-Track Status Summary */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div className="flex items-center justify-between flex-wrap gap-2">
            <AgreementStatusBadge status={ag.status} />
            <span className="text-[11px] text-[#6E6268]">
              الوفاء بالالتزامات:{" "}
              <strong className="text-[#2B2028]">
                {ag.fulfillmentStatus === "FULFILLED"
                  ? "مكتمل بالكامل (FULFILLED)"
                  : ag.fulfillmentStatus === "DELIVERY_PENDING"
                    ? "بانتظار إغلاق التسليم/المستحقات"
                    : "مفتوح"}
              </strong>
            </span>
          </div>

          <div className="grid grid-cols-1 gap-2 pt-2 border-t border-[#DFD2CB]/60 text-[12.5px]">
            <p>
              <strong>التاريخ ووقت الحضور الفردي:</strong> {ag.dateLabel} • {ag.personalCallTime}
            </p>
            <p>
              <strong>الموقع المهني المعتمد:</strong> {ag.venueName} ({ag.venueType})
            </p>
            <p>
              <strong>المقابل وشروط التسليم:</strong>{" "}
              {ag.compensationType === "TFP"
                ? "تبادل فني TFP"
                : `مدفوع خارجياً (${formatEgp(ag.amountEgp || 0)})`}{" "}
              — {ag.deliverablesDescription} (الموعد النهائي: {ag.deliveryDeadlineLabel})
            </p>
          </div>

          {ag.counterOfferNote && (
            <div className="p-3 rounded-xl bg-[#FAF1E4] text-[#94601E] text-[12px]">
              <strong>تعديل مقترح مسجل على النسخة v{ag.version}:</strong> {ag.counterOfferNote}
            </div>
          )}
        </div>

        {/* Four Separate Content Usage Permission Categories (Paid Ads & Commercial Default OFF!) */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div>
            <h3 className="text-[14.5px] font-semibold text-[#262124]">
              مصفوفة حقوق استخدام الصور (٤ فئات منفصلة — v{ag.version})
            </h3>
            <p className="text-[11.5px] text-[#6E6268]">
              تأكيد الجلسة لا يمنح حقوق نشر مفتوحة تلقائياً. الإعلانات الممولة والاستخدام التجاري مغلقان
              افتراضياً، وأي تعديل يرفع رقم الإصدار ويتطلب إعادة موافقة الطرفين.
            </p>
          </div>

          {(
            [
              {
                key: "portfolio",
                title: "١. معرض الأعمال داخل التطبيق (Portfolio)",
                sub: "العرض في بروفايل البراند والموديل المهني",
              },
              {
                key: "socialMedia",
                title: "٢. النشر العضوي على منصات التواصل الاجتماعي",
                sub: "حسابات البراند الرسمية بدون ترويج مدفوع",
              },
              {
                key: "paidAdvertising",
                title: "٣. الإعلانات الممولة والترويج المدفوع (افتراضياً مغلق)",
                sub: "حملات الإعلانات الممولة ورعاية المنشورات",
              },
              {
                key: "otherCommercial",
                title: "٤. الاستخدام التجاري الآخر والمطبوعات (افتراضياً مغلق)",
                sub: "لوحات خارجية، عبوات منتجات، أو ترخيص لطرف ثالث",
              },
            ] as const
          ).map((perm) => {
            const checked = ag.permissions[perm.key];
            return (
              <div
                key={perm.key}
                onClick={() => togglePerm(perm.key)}
                className="p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB]/70 flex items-center justify-between gap-3 cursor-pointer"
              >
                <div>
                  <p className="text-[12.5px] font-semibold text-[#262124]">{perm.title}</p>
                  <p className="text-[11px] text-[#6E6268]">{perm.sub}</p>
                </div>
                <span
                  className={`px-2.5 py-1 rounded-full text-[11px] font-semibold shrink-0 ${
                    checked ? "bg-[#2C6650] text-white" : "bg-[#EDE5E0] text-[#6E6268]"
                  }`}
                >
                  {checked ? "مسموح" : "غير مسموح"}
                </span>
              </div>
            );
          })}

          <div className="p-2.5 rounded-xl bg-[#F4ECE5] text-[11px] text-[#2B2028] leading-relaxed">
            تنبيه الصور المشتركة: أي صورة يظهر فيها أكثر من موديل تتطلب موافقة جميع الظاهرات وحقوق
            المصور؛ لا تُجيز موافقة موديل واحدة نشر صورة جماعية في إعلان ممول.
          </div>
        </div>

        {/* Agreement Acceptance, Eligibility Gate & First-Time Live Selfie Trigger */}
        {ag.status !== "CONFIRMED" && ag.status !== "CANCELLED" && (
          <div className="p-4 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/40 space-y-3">
            <div className="flex items-center justify-between flex-wrap gap-2">
              <p className="text-[12.5px] font-semibold text-[#2B2028]">
                موافقات الإصدار الحالي v{ag.version}:
              </p>
              <ContractEligibilityBadge state={eligState} />
            </div>

            <div className="grid grid-cols-2 gap-2 text-[11.5px] p-2.5 rounded-xl bg-white/80">
              <span>
                البراند:{" "}
                {ag.brandApproved ? "وافق على v" + ag.version + " ✓" : "بانتظار إعادة الموافقة"}
              </span>
              <span>
                الموديل:{" "}
                {ag.modelApproved ? "وافقت على v" + ag.version + " ✓" : "في انتظار التأكيد"}
              </span>
            </div>

            {eligState !== "ELIGIBLE_FOR_AGREEMENT" && (
              <div className="p-3 rounded-xl bg-[#FAEDED] border border-[#9B3737]/25 text-[11.5px] text-[#9B3737] space-y-2">
                <p>
                  تأكيد الاتفاق متوقف مؤقتاً لأن حالة الأهلية التعاقدية للموديل هي «
                  {eligState === "PENDING_REVIEW" ? "قيد المراجعة القانونية ١٨–٢٠" : "غير مكتملة"}
                  ». لا يُسمح بتثبيت الاتفاق قبل استيفاء فحص الأهلية.
                </p>
                {isModelViewer && (
                  <Button
                    size="sm"
                    variant="outline"
                    fullWidth
                    onClick={() => resetToTab("model_account")}
                  >
                    مراجعة إعدادات الأهلية في ملفي
                  </Button>
                )}
              </div>
            )}

            {isModelViewer ? (
              <div className="grid grid-cols-2 gap-2">
                <Button
                  disabled={eligState !== "ELIGIBLE_FOR_AGREEMENT"}
                  onClick={() => approveAgreementByModel(ag.id)}
                >
                  {modelObj?.photoVerified ? "تأكيد الاتفاق" : "تحقق الصورة وتأكيد الاتفاق"}
                </Button>
                <Button variant="outline" onClick={() => setCounterOpen(true)}>
                  اقتراح تعديل
                </Button>
              </div>
            ) : (
              !ag.brandApproved && (
                <Button fullWidth onClick={() => approveAgreementByBrand(ag.id)}>
                  إعادة اعتماد النسخة المعدّلة v{ag.version} من البراند
                </Button>
              )
            )}
          </div>
        )}

        {/* Separate Mutual Contact Consent for WhatsApp (PRD FR-CL11) */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <h3 className="text-[14px] font-semibold text-[#262124]">
            موافقة مشاركة رقم الهاتف للتنسيق اليدوي عبر واتساب
          </h3>
          <p className="text-[11.5px] text-[#6E6268]">
            لا يُتاح فتح واتساب إلا بعد موافقة الطرفين بشكل مستقل على مشاركة وسيلة الاتصال:
          </p>
          <div className="flex items-center justify-between text-[12px] p-2.5 rounded-xl bg-[#F7F3EF]">
            <span>موافقة البراند: {ag.brandContactConsent ? "ممنوحة ✓" : "غير ممنوحة"}</span>
            <span>موافقة الموديل: {ag.modelContactConsent ? "ممنوحة ✓" : "غير ممنوحة"}</span>
          </div>
          <div className="grid grid-cols-2 gap-2">
            <Button
              size="sm"
              variant="outline"
              onClick={() => toggleWhatsAppConsent(ag.id, isModelViewer ? "model" : "brand")}
            >
              {isModelViewer
                ? ag.modelContactConsent
                  ? "إلغاء مشاركة رقمي"
                  : "أوافق على مشاركة رقمي"
                : ag.brandContactConsent
                  ? "إلغاء مشاركة الرقم"
                  : "موافقة البراند على المشاركة"}
            </Button>
            <Button
              size="sm"
              disabled={!bothContactConsented}
              icon={<MessageCircle className="w-4 h-4" />}
              onClick={() =>
                showToast("تم فتح واتساب برسالة تنسيق الجلسة بعد اكتمال موافقة الطرفين", "success")
              }
            >
              فتح واتساب
            </Button>
          </div>
        </div>

        {/* Post-Session Separate Tracks: Deliverables & External Compensation (Flow 6) */}
        {ag.status === "CONFIRMED" && (
          <div className="space-y-4">
            {/* Track A: Deliverables */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-[14px] font-semibold text-[#262124]">
                  ١. مسار تسليم المخرجات (رابط خارجي)
                </h3>
                <DeliverableStatusBadge status={ag.deliverableStatus} />
              </div>

              {ag.deliverableExternalUrl && (
                <div
                  className="p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12px] break-all"
                  dir="ltr"
                >
                  {ag.deliverableExternalUrl}
                </div>
              )}

              {ag.revisionNote && ag.deliverableStatus === "REVISION_REQUESTED" && (
                <div className="p-2.5 rounded-xl bg-[#F3E7E8] text-[#8D545A] text-[12px]">
                  ملاحظة التعديل المطلوبة: {ag.revisionNote}
                </div>
              )}

              {!isModelViewer ? (
                <div className="space-y-2">
                  <input
                    type="url"
                    dir="ltr"
                    value={linkInput}
                    onChange={(e) => setLinkInput(e.target.value)}
                    placeholder="https://drive.google.com/..."
                    className="w-full min-h-[42px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12.5px]"
                  />
                  <Button
                    size="sm"
                    fullWidth
                    icon={<Link2 className="w-4 h-4" />}
                    onClick={() => submitDeliverableLink(ag.id, linkInput)}
                  >
                    إرسال / تحديث رابط المخرجات الخارجي
                  </Button>
                </div>
              ) : (
                ag.deliverableStatus === "LINK_SUBMITTED" && (
                  <div className="grid grid-cols-2 gap-2">
                    <Button size="sm" onClick={() => confirmDeliverableReceipt(ag.id)}>
                      تأكيد الاستلام
                    </Button>
                    <Button size="sm" variant="outline" onClick={() => setRevisionOpen(true)}>
                      طلب تعديل
                    </Button>
                  </div>
                )
              )}
            </div>

            {/* Track B: Separate External Payment Status */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <div className="flex items-center justify-between">
                <h3 className="text-[14px] font-semibold text-[#262124]">
                  ٢. مسار المقابل المالي (منفصل عن التسليم)
                </h3>
                <PaymentTrackBadge status={ag.paymentStatus} />
              </div>
              <p className="text-[11.5px] text-[#6E6268]">
                المدفوعات تتم خارج التطبيق. يضع الدافع «أرسلت» ويؤكد المستلم وحده «استلمت».
              </p>

              {!isModelViewer && ag.paymentStatus === "PENDING" && (
                <Button
                  size="sm"
                  variant="secondary"
                  fullWidth
                  onClick={() => markCollabPaymentSent(ag.id)}
                >
                  تسجيل «تم إرسال المستحقات خارجياً»
                </Button>
              )}

              {isModelViewer && ag.paymentStatus === "MARKED_SENT" && (
                <Button size="sm" fullWidth onClick={() => confirmCollabPaymentReceived(ag.id)}>
                  تأكيد استلام المقابل المالي
                </Button>
              )}
            </div>

            {/* Track C: Mutual Blind Professional Review */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <h3 className="text-[14px] font-semibold text-[#262124]">
                ٣. التقييم المهني المتبادل (مخفي حتى يقيّم الطرفان)
              </h3>
              <p className="text-[11.5px] text-[#6E6268]">
                تقييم البراند: {ag.brandSubmittedReview ? "تم التقديم ✓" : "لم يُقدّم بعد"} • تقييم
                الموديل: {ag.modelSubmittedReview ? "تم التقديم ✓" : "لم يُقدّم بعد"}
              </p>

              {((isModelViewer && !ag.modelSubmittedReview) ||
                (!isModelViewer && !ag.brandSubmittedReview)) && (
                <Button
                  size="sm"
                  variant="outline"
                  fullWidth
                  icon={<Star className="w-4 h-4" />}
                  onClick={() => setReviewOpen(true)}
                >
                  إرسال تقييم التعاون المهني
                </Button>
              )}

              {relatedReviews.map((rev) => (
                <div key={rev.id} className="p-3 rounded-xl bg-[#F7F3EF] text-[12px] space-y-1">
                  {rev.visible ? (
                    <>
                      <p className="font-semibold text-[#2B2028]">
                        {rev.fromName} — ★ {rev.rating.toFixed(1)}
                      </p>
                      <p className="text-[#262124]">{rev.professionalismNote}</p>
                    </>
                  ) : (
                    <p className="text-[#94601E]">
                      تقييم محفوظ ومخفي حالياً — سيُنشر للطرفين فور تقديم الطرف المقابل تقييمه أو
                      انتهاء المهلة.
                    </p>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}
      </div>

      {/* Counter-Offer Sheet */}
      <BottomSheet
        open={counterOpen}
        onClose={() => setCounterOpen(false)}
        title="اقتراح تعديل على بنود الاتفاق"
        subtitle="ينشئ نسخة جديدة من الاتفاق تتطلب موافقة الطرف الآخر"
      >
        <div className="space-y-3.5">
          {ag.compensationType !== "TFP" && (
            <div className="space-y-1">
              <label className="text-[12px] font-medium">المبلغ المقترح (ج.م)</label>
              <input
                type="number"
                value={counterAmount}
                onChange={(e) => setCounterAmount(Number(e.target.value))}
                className="w-full min-h-[44px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px] tabular-nums"
              />
            </div>
          )}
          <textarea
            rows={3}
            value={counterNote}
            onChange={(e) => setCounterNote(e.target.value)}
            className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            onClick={() => {
              proposeAgreementCounterOffer(ag.id, counterNote, counterAmount);
              setCounterOpen(false);
            }}
          >
            إرسال المقترح للبراند
          </Button>
        </div>
      </BottomSheet>

      {/* Request Deliverable Revision Sheet */}
      <BottomSheet
        open={revisionOpen}
        onClose={() => setRevisionOpen(false)}
        title="طلب استكمال أو تعديل المخرجات"
      >
        <div className="space-y-3.5">
          <textarea
            rows={3}
            value={revisionNote}
            onChange={(e) => setRevisionNote(e.target.value)}
            className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            onClick={() => {
              requestDeliverableRevision(ag.id, revisionNote);
              setRevisionOpen(false);
            }}
          >
            إرسال طلب التعديل
          </Button>
        </div>
      </BottomSheet>

      {/* Mutual Professional Review Sheet */}
      <BottomSheet
        open={reviewOpen}
        onClose={() => setReviewOpen(false)}
        title="التقييم المهني للتعاون"
        subtitle="منفصل تماماً عن تقييمات خدمات العميلات ومخفي حتى تقييم الطرفين"
      >
        <div className="space-y-4">
          <div className="flex items-center justify-center gap-2">
            {[1, 2, 3, 4, 5].map((n) => (
              <button key={n} type="button" onClick={() => setReviewRating(n)} className="p-1">
                <Star
                  className={`w-8 h-8 ${
                    n <= reviewRating ? "fill-[#AA8065] text-[#AA8065]" : "text-[#DFD2CB]"
                  }`}
                />
              </button>
            ))}
          </div>
          <textarea
            rows={3}
            value={reviewNote}
            onChange={(e) => setReviewNote(e.target.value)}
            className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            onClick={() => {
              submitCollaborationReview(
                ag.id,
                isModelViewer ? "model" : "brand",
                reviewRating,
                reviewNote,
              );
              setReviewOpen(false);
            }}
          >
            حفظ التقييم المهني
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};
