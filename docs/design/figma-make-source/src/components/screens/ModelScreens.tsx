import React, { useState } from "react";
import {
  Award,
  Bell,
  Bookmark,
  Calendar,
  Camera,
  Check,
  ChevronLeft,
  Eye,
  Flag,
  HelpCircle,
  Layers,
  Lock,
  MapPin,
  Plus,
  RefreshCw,
  Shield,
  ShieldAlert,
  ShieldCheck,
  Sparkles,
  Star,
  SwitchCamera,
} from "lucide-react";
import { normalizeArabic, usePrototype } from "../../store/PrototypeContext";
import {
  CompensationType,
  ModelContractEligibilityState,
  PortfolioItem,
  RepeatCollaborationInvite,
} from "../../types/prototype";
import {
  AgreementStatusBadge,
  AppBar,
  AuthExpiredStateView,
  BottomSheet,
  Button,
  ContractEligibilityBadge,
  DeliverableStatusBadge,
  EmptyStateView,
  ErrorStateView,
  FilterChip,
  formatEgp,
  LoadingSkeletonView,
  OfflineNetworkBanner,
  PaymentTrackBadge,
  PortfolioLightbox,
  PromotionalGrantStatusBadge,
  SearchField,
  SegmentedTabs,
  Sparkle,
  TrustBadge,
} from "../ui/DesignSystem";

// 1. Model Tab 1: Model Home & Casting Opportunities (الفرص)
export const ModelCastingsDiscoverScreen: React.FC = () => {
  const {
    activeRole,
    models,
    activeModelId,
    setActiveModelId,
    castings,
    applications,
    agreements,
    portfolio,
    savedCastingIds,
    toggleSaveCasting,
    repeatCollabInvites,
    respondToRepeatCollabInvite,
    notifications,
    uiMode,
    setUiMode,
    setOnboardingStage,
    pushScreen,
    resetToTab,
    setRoleSwitcherOpen,
  } = usePrototype();

  const activeModel = models.find((m) => m.id === activeModelId) || models[0];
  const [query, setQuery] = useState("");
  const [compFilter, setCompFilter] = useState<"all" | "saved" | CompensationType>("all");
  const [selectedRepeatInvite, setSelectedRepeatInvite] =
    useState<RepeatCollaborationInvite | null>(null);

  const unreadNotifs = notifications.filter((n) => n.targetRole === "model" && !n.read).length;

  if (uiMode === "loading")
    return <LoadingSkeletonView label="جاري تحميل فرص التعاون وملف الموديل..." />;
  if (uiMode === "error") return <ErrorStateView onRetry={() => setUiMode("normal")} />;
  if (uiMode === "auth_expired") {
    return (
      <AuthExpiredStateView
        onReauthenticate={() => {
          setUiMode("normal");
          setOnboardingStage("phone_otp");
        }}
        onDismiss={() => setUiMode("normal")}
      />
    );
  }

  const myApps = applications.filter((a) => a.modelId === activeModel.id);
  const myInvites = myApps.filter((a) => a.isDirectInvitation);
  const myAgreements = agreements.filter((ag) => ag.modelId === activeModel.id);
  const pendingAgreements = myAgreements.filter(
    (ag) => ag.status === "AWAITING_APPROVALS" || ag.status === "AWAITING_VERIFICATION",
  );
  const deliverableRequests = myAgreements.filter(
    (ag) => ag.deliverableStatus === "LINK_SUBMITTED",
  );
  const myPortfolio = portfolio.filter(
    (p) => p.ownerType === "model" && p.ownerId === activeModel.id,
  );
  const myRepeatInvites = repeatCollabInvites.filter((r) => r.modelId === activeModel.id);

  const completionPct =
    60 + (myPortfolio.length >= 2 ? 20 : 10) + (activeModel.photoVerified ? 20 : 10);

  const filteredCastings = castings.filter((c) => {
    if (c.status !== "OPEN") return false;
    if (compFilter === "saved" && !savedCastingIds.includes(c.id)) return false;
    if (compFilter !== "all" && compFilter !== "saved" && c.compensationType !== compFilter)
      return false;
    if (!query.trim()) return true;
    const hay = normalizeArabic(`${c.title} ${c.brandName} ${c.city} ${c.district} ${c.category}`);
    return hay.includes(normalizeArabic(query));
  });

  return (
    <div className="pb-24">
      <AppBar
        title="فرص التعاون والـ Casting"
        subtitle={`مرحباً ${activeModel.name} • مواقع مهنية معتمدة ١٨+`}
        roleBadge={activeRole}
        onOpenRoleSwitcher={() => setRoleSwitcherOpen(true)}
        unreadNotifications={unreadNotifs}
        onOpenNotifications={() => pushScreen({ name: "notifications_inbox" })}
      />
      {uiMode === "offline" && <OfflineNetworkBanner onReconnect={() => setUiMode("normal")} />}

      {/* Quick Persona Toggle between Mariam (First-time Selfie), Malak (Deliverables), & Hagar (18-20 Eligibility Review) */}
      <div className="px-4 py-2 bg-[#EDE5E0] border-b border-[#DFD2CB] flex items-center justify-between gap-2 text-[11.5px]">
        <span className="text-[#6E6268] shrink-0">حساب المعاينة:</span>
        <div className="flex items-center gap-1.5 overflow-x-auto no-scrollbar">
          {models.map((m) => (
            <button
              key={m.id}
              type="button"
              onClick={() => setActiveModelId(m.id)}
              className={`shrink-0 px-2.5 py-1 rounded-full font-medium transition ${
                m.id === activeModel.id ? "bg-[#2B2028] text-white" : "bg-white text-[#262124]"
              }`}
            >
              {m.name.split(" ")[0]}
            </button>
          ))}
        </div>
      </div>

      {uiMode === "empty" ? (
        <EmptyStateView
          title="لا توجد فرص Casting مفتوحة في هذه المنطقة حالياً"
          description="فعّلي حالة «متاحة للتعاون» لتتمكن البراندات المعتمدة من إرسال دعوات مباشرة لكِ."
          actionLabel="استعادة الفرص"
          onAction={() => setUiMode("normal")}
        />
      ) : (
        <div className="p-4 space-y-4">
          {/* Open to Collaborate & Profile Completion Card */}
          <div className="relative p-4 rounded-3xl bg-[#2B2028] text-[#F7F3EF] space-y-3 overflow-hidden grain shadow-[0_14px_30px_rgba(43,32,40,0.18)]">
            <div className="absolute inset-0 light-bloom pointer-events-none opacity-65" />
            <div className="flex items-center justify-between">
              <span className="relative inline-flex items-center gap-1.5 text-[11px] text-[#E8CDB8] font-semibold">
                <Sparkle className="w-3 h-3" animated />
                حالتكِ في دليل الموديلز المهني
              </span>
              <span
                className={`px-2.5 py-0.5 rounded-full text-[10.5px] font-medium ${
                  activeModel.openToCollaborate.active
                    ? "bg-[#2C6650] text-white"
                    : "bg-white/15 text-[#DFD2CB]"
                }`}
              >
                {activeModel.openToCollaborate.active ? "متاحة للتعاون الآن" : "غير مفعّل"}
              </span>
            </div>
            <p className="text-[12.5px] text-[#F7F3EF] leading-relaxed">
              {activeModel.openToCollaborate.headline}
            </p>

            {/* Profile Completion Bar */}
            <div className="space-y-1 pt-1">
              <div className="flex items-center justify-between text-[11px] text-[#DFD2CB]">
                <span>اكتمال الملف المهني ({myPortfolio.length} صور أعمال)</span>
                <span className="tabular-nums font-semibold">{completionPct}٪</span>
              </div>
              <div className="h-1.5 rounded-full bg-white/15 overflow-hidden">
                <div
                  className="h-full bg-[#AA8065] rounded-full transition-all"
                  style={{ width: `${completionPct}%` }}
                />
              </div>
            </div>

            <div className="flex items-center justify-between gap-2 pt-1">
              <span className="text-[10.5px] text-[#DFD2CB]">
                التقديم مجاني دائماً • لا يظهر ملفكِ للعميلات
              </span>
              <Button
                size="sm"
                variant="secondary"
                onClick={() => pushScreen({ name: "model_open_collab_edit" })}
              >
                حالة التوافر
              </Button>
            </div>
          </div>

          {/* Repeat Collaboration Invitation Card (Section 09 / FR-RT02 / AT-52) */}
          {myRepeatInvites.map((inv) => (
            <div
              key={inv.id}
              onClick={() => setSelectedRepeatInvite(inv)}
              className="p-4 rounded-3xl bg-[linear-gradient(135deg,#FBF8F5_0%,#F4ECE5_100%)] border border-[#AA8065]/45 space-y-2.5 cursor-pointer card-lift"
            >
              <div className="flex items-start justify-between gap-2">
                <div className="flex items-center gap-2.5 min-w-0">
                  <img
                    src={inv.brandAvatar}
                    alt={inv.brandName}
                    className="w-10 h-10 rounded-full object-cover border border-[#AA8065]/40 shrink-0"
                  />
                  <div className="min-w-0">
                    <span className="inline-flex items-center gap-1 text-[10.5px] font-semibold text-[#AA8065]">
                      <RefreshCw className="w-3 h-3" />
                      دعوة تعاون جديد من براند سبق العمل معه
                    </span>
                    <h3 className="text-[14px] font-semibold text-[#262124] truncate">
                      {inv.brandName}
                    </h3>
                  </div>
                </div>
                <span
                  className={`px-2 py-0.5 rounded-full text-[10px] font-semibold shrink-0 ${
                    inv.status === "ACCEPTED_NEW_AGREEMENT"
                      ? "bg-[#E9F3EE] text-[#2C6650]"
                      : inv.status === "DECLINED"
                        ? "bg-[#FAEDED] text-[#9B3737]"
                        : "bg-[#2B2028] text-[#F7F3EF]"
                  }`}
                >
                  {inv.status === "ACCEPTED_NEW_AGREEMENT"
                    ? "تم قبول العقد الجديد"
                    : inv.status === "DECLINED"
                      ? "تم الاعتذار"
                      : "مطلوب موافقتكِ المستقلة"}
                </span>
              </div>
              <p className="text-[12.5px] font-medium text-[#2B2028]">{inv.newSessionTitle}</p>
              <p className="text-[11px] text-[#6E6268]">
                {inv.newDateLabel} •{" "}
                {inv.compensationType === "TFP"
                  ? "تبادل فني TFP"
                  : `أجر مدفوع ${formatEgp(inv.amountEgp || 0)}`}{" "}
                • اتفاق وحقوق صور جديدة مستقلة (v1)
              </p>
            </div>
          ))}

          {/* Model Home Summary Strip: Invitations, Pending Agreements, Deliverables */}
          <div className="grid grid-cols-3 gap-2">
            <button
              type="button"
              onClick={() => resetToTab("model_applications")}
              className="p-3 rounded-2xl bg-white border border-[#DFD2CB] text-right space-y-0.5 hover:border-[#AA8065]"
            >
              <p className="text-[10.5px] text-[#6E6268]">دعوات وطلبات</p>
              <p className="text-[18px] font-bold text-[#2B2028] tabular-nums">{myApps.length}</p>
              <p className="text-[10px] text-[#AA8065]">{myInvites.length} دعوة مباشرة</p>
            </button>
            <button
              type="button"
              onClick={() => resetToTab("model_schedule")}
              className="p-3 rounded-2xl bg-white border border-[#DFD2CB] text-right space-y-0.5 hover:border-[#AA8065]"
            >
              <p className="text-[10.5px] text-[#6E6268]">في انتظار التأكيد</p>
              <p className="text-[18px] font-bold text-[#94601E] tabular-nums">
                {pendingAgreements.length}
              </p>
              <p className="text-[10px] text-[#6E6268]">اتفاق معلق</p>
            </button>
            <button
              type="button"
              onClick={() => resetToTab("model_schedule")}
              className="p-3 rounded-2xl bg-white border border-[#DFD2CB] text-right space-y-0.5 hover:border-[#AA8065]"
            >
              <p className="text-[10.5px] text-[#6E6268]">استلام الصور</p>
              <p className="text-[18px] font-bold text-[#2C6650] tabular-nums">
                {deliverableRequests.length}
              </p>
              <p className="text-[10px] text-[#2C6650]">جاهز للمراجعة</p>
            </button>
          </div>

          {/* Portfolio Quick Preview Strip */}
          {myPortfolio.length > 0 && (
            <div className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="text-[12.5px] font-semibold text-[#262124]">
                  معاينة سريعة لمعرض أعمالي
                </span>
                <button
                  type="button"
                  onClick={() => resetToTab("model_portfolio")}
                  className="text-[11.5px] font-medium text-[#AA8065]"
                >
                  إدارة المعرض
                </button>
              </div>
              <div className="flex gap-2 overflow-x-auto no-scrollbar">
                {myPortfolio.map((pic) => (
                  <img
                    key={pic.id}
                    src={pic.imageUrl}
                    alt={pic.title}
                    onClick={() => resetToTab("model_portfolio")}
                    className="w-20 h-20 rounded-xl object-cover shrink-0 cursor-pointer border border-[#DFD2CB]"
                  />
                ))}
              </div>
            </div>
          )}

          <SearchField
            value={query}
            onChange={setQuery}
            placeholder="ابحثي عن جلسة تصوير، براند، أو منطقة..."
          />

          <div className="flex items-center gap-2 overflow-x-auto no-scrollbar">
            <FilterChip
              label="كل الفرص"
              active={compFilter === "all"}
              onClick={() => setCompFilter("all")}
            />
            <FilterChip
              label={`المحفوظات (${savedCastingIds.length})`}
              active={compFilter === "saved"}
              onClick={() => setCompFilter("saved")}
            />
            <FilterChip
              label="مدفوع Paid"
              active={compFilter === "Paid"}
              onClick={() => setCompFilter("Paid")}
            />
            <FilterChip
              label="تبادل فني TFP"
              active={compFilter === "TFP"}
              onClick={() => setCompFilter("TFP")}
            />
            <FilterChip
              label="قابل للتفاوض"
              active={compFilter === "Negotiable"}
              onClick={() => setCompFilter("Negotiable")}
            />
          </div>

          <div className="space-y-4">
            {filteredCastings.map((cast) => (
              <div
                key={cast.id}
                onClick={() => pushScreen({ name: "model_casting_detail", castingId: cast.id })}
                className={`rounded-2xl bg-white border overflow-hidden cursor-pointer transition ${
                  cast.moderationRestricted
                    ? "border-[#9B3737]/50 opacity-85"
                    : "border-[#DFD2CB] hover:border-[#AA8065]"
                }`}
              >
                <div className="relative h-44">
                  <img
                    src={cast.coverUrl}
                    alt={cast.title}
                    className="w-full h-full object-cover"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028]/90 via-[#2B2028]/25 to-transparent" />
                  <div className="absolute top-3 right-3 flex items-center gap-1.5 flex-wrap">
                    <span className="px-2.5 py-1 rounded-full bg-[#AA8065] text-white text-[11px] font-semibold">
                      {cast.compensationType === "Paid"
                        ? `مدفوع • ${formatEgp(cast.cashAmountEgp || 0)}`
                        : cast.compensationType === "TFP"
                          ? "مقابل صور TFP"
                          : "قابل للتفاوض"}
                    </span>
                    {cast.isPromoted && (
                      <span className="px-2 py-0.5 rounded-full bg-white/90 text-[#2B2028] text-[10px] font-semibold">
                        فرصة مُروَّجة
                      </span>
                    )}
                    {cast.moderationRestricted && (
                      <span className="px-2.5 py-0.5 rounded-full bg-[#9B3737] text-white text-[10.5px] font-semibold">
                        مقيّدة لمراجعة السلامة
                      </span>
                    )}
                  </div>
                  <button
                    type="button"
                    aria-label="حفظ الفرصة"
                    onClick={(e) => {
                      e.stopPropagation();
                      toggleSaveCasting(cast.id);
                    }}
                    className="absolute top-3 left-3 w-9 h-9 rounded-full bg-white/90 flex items-center justify-center text-[#2B2028]"
                  >
                    <Bookmark
                      className={`w-4 h-4 ${
                        savedCastingIds.includes(cast.id)
                          ? "fill-[#2B2028] text-[#2B2028]"
                          : "text-[#2B2028]"
                      }`}
                    />
                  </button>
                  <div className="absolute bottom-3 right-3.5 left-3.5 text-white space-y-1">
                    <p className="text-[11px] text-[#DFD2CB]">{cast.brandName}</p>
                    <h3 className="font-editorial text-[20px] font-bold leading-snug">
                      {cast.title}
                    </h3>
                  </div>
                </div>

                <div className="p-4 space-y-2.5">
                  <div className="flex items-center justify-between text-[12px] text-[#6E6268]">
                    <span className="flex items-center gap-1">
                      <MapPin className="w-3.5 h-3.5 text-[#AA8065]" />
                      {cast.district} • {cast.venueType}
                    </span>
                    <span className="font-medium text-[#2B2028] tabular-nums">
                      مطلوب {cast.modelSlots} موديلز
                    </span>
                  </div>
                  <p className="text-[12.5px] text-[#262124] line-clamp-2">{cast.creativeBrief}</p>
                  <div className="pt-2 border-t border-[#DFD2CB]/60 flex items-center justify-between text-[12px]">
                    <span className="text-[#6E6268]">{cast.dateLabel}</span>
                    <span className="font-semibold text-[#2B2028] flex items-center gap-0.5">
                      قدّمي على الفرصة <ChevronLeft className="w-3.5 h-3.5" />
                    </span>
                  </div>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Repeat Collaboration Invitation Detail Sheet (Section 09 Exact Spec!) */}
      <BottomSheet
        open={Boolean(selectedRepeatInvite)}
        onClose={() => setSelectedRepeatInvite(null)}
        title="دعوة تعاون جديد باتفاق مستقل"
        subtitle={
          selectedRepeatInvite
            ? `من ${selectedRepeatInvite.brandName} • عقد مستقل عن الجلسات السابقة`
            : ""
        }
      >
        {selectedRepeatInvite && (
          <div className="space-y-4">
            <div className="p-3.5 rounded-2xl bg-[#FAF1E4] border border-[#94601E]/30 text-[11.5px] text-[#262124] leading-relaxed">
              <strong>ضمان استقلال الموافقة (FR-RT02):</strong> تعاونكِ السابق في «
              {selectedRepeatInvite.previousSessionTitle}» لا يُعد موافقة تلقائية على جلسة جديدة أو
              على استخدام صوركِ في إعلانات جديدة.
            </div>

            <div className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-2 text-[12.5px]">
              <p>
                <strong>الجهة الداعية:</strong> {selectedRepeatInvite.brandName}
              </p>
              <p>
                <strong>الجلسة الجديدة:</strong> {selectedRepeatInvite.newSessionTitle}
              </p>
              <p>
                <strong>التاريخ والوقت:</strong> {selectedRepeatInvite.newDateLabel} (
                {selectedRepeatInvite.newTimeWindow})
              </p>
              <p>
                <strong>الموقع المعتمد:</strong> {selectedRepeatInvite.venueName} (
                {selectedRepeatInvite.venueType})
              </p>
              <p>
                <strong>المقابل المتفق عليه:</strong>{" "}
                {selectedRepeatInvite.compensationType === "TFP"
                  ? "تبادل فني TFP"
                  : `أجر مالي ${formatEgp(selectedRepeatInvite.amountEgp || 0)}`}
              </p>
              <p>
                <strong>المخرجات المتوقعة:</strong> {selectedRepeatInvite.deliverablesSummary}
              </p>
            </div>

            <div className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-2">
              <p className="text-[12.5px] font-semibold text-[#2B2028]">
                حقوق استخدام الصور المطلوبة للجلسة الجديدة (الإصدار v1):
              </p>
              <div className="grid grid-cols-2 gap-1.5 text-[11.5px]">
                <span className="p-2 rounded-xl bg-[#F7F3EF]">
                  المعرض:{" "}
                  <strong>
                    {selectedRepeatInvite.proposedPermissions.portfolio ? "مصرح" : "مغلق"}
                  </strong>
                </span>
                <span className="p-2 rounded-xl bg-[#F7F3EF]">
                  السوشيال العضوي:{" "}
                  <strong>
                    {selectedRepeatInvite.proposedPermissions.socialMedia ? "مصرح" : "مغلق"}
                  </strong>
                </span>
                <span className="p-2 rounded-xl bg-[#F7F3EF]">
                  إعلانات ممولة:{" "}
                  <strong className="text-[#9B3737]">
                    {selectedRepeatInvite.proposedPermissions.paidAdvertising
                      ? "مطلوب"
                      : "غير مصرح"}
                  </strong>
                </span>
                <span className="p-2 rounded-xl bg-[#F7F3EF]">
                  استخدام تجاري:{" "}
                  <strong className="text-[#9B3737]">
                    {selectedRepeatInvite.proposedPermissions.otherCommercial
                      ? "مطلوب"
                      : "غير مصرح"}
                  </strong>
                </span>
              </div>
            </div>

            {selectedRepeatInvite.status === "PENDING_MODEL_CONSENT" ? (
              <div className="grid grid-cols-2 gap-2.5">
                <Button
                  variant="outline"
                  onClick={() => {
                    respondToRepeatCollabInvite(selectedRepeatInvite.id, "decline");
                    setSelectedRepeatInvite(null);
                  }}
                >
                  اعتذار عن الدعوة
                </Button>
                <Button
                  variant="primary"
                  onClick={() => {
                    respondToRepeatCollabInvite(selectedRepeatInvite.id, "accept");
                    setSelectedRepeatInvite(null);
                  }}
                >
                  قبول وتوقيع العقد الجديد
                </Button>
              </div>
            ) : (
              <Button
                fullWidth
                variant="outline"
                onClick={() => {
                  const agrId = selectedRepeatInvite.linkedNewAgreementId;
                  setSelectedRepeatInvite(null);
                  if (agrId) {
                    pushScreen({ name: "collab_agreement_detail", agreementId: agrId });
                  }
                }}
              >
                فتح سجل الاتفاق المستقل
              </Button>
            )}
          </div>
        )}
      </BottomSheet>
    </div>
  );
};

// Subscreen: Casting Opportunity Detail + Apply + Success
export const ModelCastingDetailScreen: React.FC<{ castingId: string }> = ({ castingId }) => {
  const {
    castings,
    applications,
    safetyReports,
    activeModelId,
    popScreen,
    pushScreen,
    applyToCasting,
    resetToTab,
    setReportSheetTarget,
  } = usePrototype();

  const casting = castings.find((c) => c.id === castingId) || castings[0];
  const existingApp = applications.find(
    (a) => a.castingId === casting.id && a.modelId === activeModelId,
  );
  const relatedReport = safetyReports.find((r) => r.targetId === casting.id);

  const [applySheetOpen, setApplySheetOpen] = useState(false);
  const [note, setNote] = useState(
    "مرحباً، أنا متاحة في الموعد المحدد وأعمالي القريبة محدثة في ملف البورتريه.",
  );
  const [justSubmitted, setJustSubmitted] = useState(false);

  if (justSubmitted) {
    return (
      <div className="min-h-full bg-[#F7F3EF] p-6 flex flex-col justify-between">
        <div className="my-auto text-center space-y-4">
          <div className="w-16 h-16 rounded-full bg-[#2B2028] text-white mx-auto flex items-center justify-center">
            <Check className="w-8 h-8" />
          </div>
          <h2 className="font-editorial text-[27px] font-bold text-[#262124]">
            تم إرسال طلبكِ بنجاح
          </h2>
          <p className="text-[13px] text-[#6E6268] leading-relaxed">
            أُرسل ملف البورتريه الخاص بكِ إلى «{casting.brandName}». طلب التقديم لا يحجز وقتكِ في
            التقويم إلا عند مراجعة الاتفاق وتأكيده من الطرفين.
          </p>
        </div>
        <div className="space-y-2.5">
          <Button fullWidth onClick={() => resetToTab("model_applications")}>
            متابعة حالة الطلب في «طلباتي»
          </Button>
          <Button variant="outline" fullWidth onClick={popScreen}>
            العودة للفرص
          </Button>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      <AppBar
        title="تفاصيل فرصة الـ Casting"
        subtitle={casting.brandName}
        onBack={popScreen}
        trailing={
          <button
            type="button"
            aria-label="إبلاغ"
            onClick={() =>
              setReportSheetTarget({
                id: casting.id,
                label: casting.title,
                type: "casting",
              })
            }
            className="w-9 h-9 rounded-full bg-white border border-[#DFD2CB] flex items-center justify-center text-[#6E6268]"
          >
            <Flag className="w-4 h-4" />
          </button>
        }
      />

      <div className="relative h-56">
        <img src={casting.coverUrl} alt={casting.title} className="w-full h-full object-cover" />
        <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028] via-transparent to-transparent" />
        <div className="absolute bottom-4 right-4 left-4 text-white">
          <span className="px-2.5 py-0.5 rounded-full bg-[#AA8065] text-[11px] font-medium">
            {casting.category}
          </span>
          <h1 className="font-editorial text-[24px] font-bold mt-1">{casting.title}</h1>
        </div>
      </div>

      <div className="p-4 space-y-4">
        {/* Safety / Moderation Status Banner if Reported (Flow I!) */}
        {(casting.moderationRestricted || relatedReport) && (
          <div className="p-4 rounded-2xl bg-[#FAEDED] border border-[#9B3737]/30 space-y-2.5">
            <div className="flex items-start gap-2 text-[#9B3737]">
              <ShieldAlert className="w-4 h-4 shrink-0 mt-0.5" />
              <div>
                <p className="text-[13px] font-semibold">
                  {casting.moderationRestricted
                    ? "تم تقييد هذا الإعلان مؤقتاً من فريق السلامة"
                    : `بلاغ سلامة مسجل (${relatedReport?.referenceCode})`}
                </p>
                <p className="text-[11.5px] text-[#262124] mt-0.5 leading-relaxed">
                  {casting.moderationRestricted
                    ? "أُوقف التقديم الجديد على هذه الفرصة لحماية الموديلز لحين التحقق من قانونية مقر التصوير."
                    : "البلاغ قيد المراجعة السرية — يمكنكِ متابعة حالته وتقييد الإعلان من مركز البلاغات."}
                </p>
              </div>
            </div>
            <Button
              size="sm"
              variant="outline"
              fullWidth
              onClick={() => pushScreen({ name: "moderation_center" })}
            >
              متابعة حالة البلاغ وقرار المراجعة
            </Button>
          </div>
        )}

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div className="flex items-center justify-between text-[13px]">
            <span className="text-[#6E6268]">نوع المقابل</span>
            <strong className="text-[#2B2028]">
              {casting.compensationType === "Paid"
                ? `مدفوع (${formatEgp(casting.cashAmountEgp || 0)} لكل موديل)`
                : "تبادل فني TFP"}
            </strong>
          </div>
          <div className="flex items-center justify-between text-[13px]">
            <span className="text-[#6E6268]">الموعد</span>
            <strong className="text-[#262124]">
              {casting.dateLabel} ({casting.timeWindow})
            </strong>
          </div>
          <div className="flex items-center justify-between text-[13px]">
            <span className="text-[#6E6268]">عدد المشاركات في الجلسة</span>
            <strong className="text-[#AA8065] tabular-nums">
              {casting.modelSlots} موديلز باتفاقات مستقلة
            </strong>
          </div>
          <div className="p-3 rounded-xl bg-[#E9F3EE] text-[#2C6650] text-[12px] flex items-start gap-2">
            <ShieldCheck className="w-4 h-4 shrink-0 mt-0.5" />
            <span>
              موقع مهني موثق: {casting.venueName} ({casting.venueType}) — لا مساكن خاصة.
            </span>
          </div>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5">
          <h3 className="text-[14.5px] font-semibold text-[#262124]">الفكرة الفنية والمخرجات</h3>
          <p className="text-[13px] text-[#6E6268] leading-relaxed">{casting.creativeBrief}</p>
          <p className="text-[12.5px] text-[#2B2028] font-medium pt-1">
            المخرجات المتفق عليها: {casting.tfpDeliverablesSummary}
          </p>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2">
          <h3 className="text-[14px] font-semibold text-[#262124]">المتطلبات</h3>
          <ul className="space-y-1.5 text-[12.5px] text-[#6E6268]">
            {casting.requirements.map((r, i) => (
              <li key={i}>• {r}</li>
            ))}
          </ul>
        </div>
      </div>

      <div className="sticky bottom-0 p-3.5 bg-white/95 backdrop-blur-md border-t border-[#DFD2CB]">
        {casting.moderationRestricted ? (
          <Button disabled fullWidth>
            التقديم موقوف — الإعلان مقيّد لمراجعة السلامة
          </Button>
        ) : existingApp ? (
          <Button variant="outline" fullWidth onClick={() => resetToTab("model_applications")}>
            لديكِ طلب مسجل على هذه الفرصة — عرض في طلباتي
          </Button>
        ) : (
          <Button fullWidth onClick={() => setApplySheetOpen(true)}>
            قدّمي على الفرصة (مجاناً)
          </Button>
        )}
      </div>

      <BottomSheet
        open={applySheetOpen}
        onClose={() => setApplySheetOpen(false)}
        title="التقديم السريع على الـ Casting"
        subtitle="لا يُطلب فحص الصورة الحية عند التقديم، بل عند تأكيد أول اتفاق فقط"
      >
        <div className="space-y-3.5">
          <textarea
            rows={3}
            value={note}
            onChange={(e) => setNote(e.target.value)}
            className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            onClick={() => {
              applyToCasting(casting.id, note);
              setApplySheetOpen(false);
              setJustSubmitted(true);
            }}
          >
            إرسال التقديم الآن
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// Subscreen: Manage Open to Collaborate (FR-CL04)
export const ModelOpenToCollabEditScreen: React.FC = () => {
  const { models, activeModelId, updateOpenToCollaborate, popScreen } = usePrototype();
  const model = models.find((m) => m.id === activeModelId) || models[0];

  const [active, setActive] = useState(model.openToCollaborate.active);
  const [headline, setHeadline] = useState(model.openToCollaborate.headline);
  const [availabilityNote, setAvailabilityNote] = useState(
    model.openToCollaborate.availabilityNote,
  );
  const [compType, setCompType] = useState<CompensationType>(
    model.openToCollaborate.compensationType,
  );

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-16">
      <AppBar
        title="إدارة إعلان «متاحة للتعاون»"
        subtitle="يظهر فقط للبراندات المصرح لها بدخول دليل الموديلز"
        onBack={popScreen}
      />
      <div className="p-4 space-y-4">
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-4">
          <label className="flex items-center justify-between p-3 rounded-xl bg-[#F7F3EF] cursor-pointer">
            <span className="text-[13.5px] font-semibold text-[#262124]">
              تفعيل حالة «متاحة للتعاون» الآن
            </span>
            <input
              type="checkbox"
              checked={active}
              onChange={(e) => setActive(e.target.checked)}
              className="w-4 h-4 accent-[#2B2028]"
            />
          </label>

          <div className="space-y-1">
            <label className="text-[12px] font-medium">نبذة التوافر ونوع المشاريع المفضلة</label>
            <textarea
              rows={3}
              value={headline}
              onChange={(e) => setHeadline(e.target.value)}
              className="w-full p-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            />
          </div>

          <div className="space-y-1">
            <label className="text-[12px] font-medium">الأوقات التقريبية المتاحة</label>
            <input
              type="text"
              value={availabilityNote}
              onChange={(e) => setAvailabilityNote(e.target.value)}
              className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
            />
          </div>

          <div className="space-y-1.5">
            <label className="text-[12px] font-medium">تفضيل المقابل</label>
            <div className="grid grid-cols-3 gap-2">
              {(["Paid", "TFP", "Negotiable"] as const).map((t) => (
                <FilterChip
                  key={t}
                  label={t === "Paid" ? "مدفوع" : t === "TFP" ? "TFP" : "تفاوضي"}
                  active={compType === t}
                  onClick={() => setCompType(t)}
                />
              ))}
            </div>
          </div>

          <Button
            fullWidth
            onClick={() => {
              updateOpenToCollaborate(model.id, {
                active,
                headline,
                preferredZones: model.openToCollaborate.preferredZones,
                availabilityNote,
                compensationType: compType,
              });
              popScreen();
            }}
          >
            حفظ ونشر الحالة
          </Button>
        </div>
      </div>
    </div>
  );
};

// 2. Model Tab 2: My Applications & Received Invitations (طلباتي)
export const ModelApplicationsScreen: React.FC = () => {
  const { applications, castings, activeModelId, pushScreen } = usePrototype();
  const [tab, setTab] = useState<"applied" | "invitations">("applied");

  const myApps = applications.filter((a) => a.modelId === activeModelId);
  const shown = myApps.filter((a) =>
    tab === "invitations" ? Boolean(a.isDirectInvitation) : !a.isDirectInvitation,
  );

  return (
    <div className="pb-24">
      <AppBar
        title="طلباتي والدعوات الواردة"
        subtitle="راجعي عروض الاتفاقات وأذونات النشر قبل التأكيد"
      />
      <div className="p-4 space-y-4">
        <SegmentedTabs
          value={tab}
          onChange={(v) => setTab(v as typeof tab)}
          options={[
            {
              id: "applied",
              label: "تقديماتي وعروضها",
              count: myApps.filter((a) => !a.isDirectInvitation).length,
            },
            {
              id: "invitations",
              label: "دعوات البراندات",
              count: myApps.filter((a) => a.isDirectInvitation).length,
            },
          ]}
        />

        {shown.length === 0 ? (
          <EmptyStateView
            title="لا توجد عناصر في هذا التبويب حالياً"
            description="تصفحي فرص الـ Casting المتاحة أو فعّلي حالة «متاحة للتعاون» لاستقبال دعوات مباشرة."
          />
        ) : (
          <div className="space-y-3">
            {shown.map((app) => {
              const cast = castings.find((c) => c.id === app.castingId);
              return (
                <div
                  key={app.id}
                  className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3"
                >
                  <div className="flex items-start justify-between gap-2">
                    <div>
                      <p className="text-[11.5px] text-[#AA8065] font-medium">{cast?.brandName}</p>
                      <h3 className="text-[14.5px] font-semibold text-[#262124]">{cast?.title}</h3>
                      <p className="text-[11.5px] text-[#6E6268] mt-0.5">{cast?.dateLabel}</p>
                    </div>
                    <span
                      className={`px-2.5 py-1 rounded-full text-[11px] font-medium ${
                        app.status === "OFFERED"
                          ? "bg-[#FAF1E4] text-[#94601E]"
                          : app.status === "ACCEPTED"
                            ? "bg-[#E9F3EE] text-[#2C6650]"
                            : "bg-[#EDE5E0] text-[#262124]"
                      }`}
                    >
                      {app.status === "OFFERED"
                        ? "وصل عرض اتفاق للموافقة!"
                        : app.status === "ACCEPTED"
                          ? "تم تأكيد الاتفاق"
                          : app.status === "SHORTLISTED"
                            ? "مرشحة مبدئياً"
                            : "قيد المراجعة"}
                    </span>
                  </div>

                  <p className="text-[12px] text-[#6E6268] p-2.5 rounded-xl bg-[#F7F3EF]">
                    {app.note}
                  </p>

                  {app.agreementId ? (
                    <Button
                      size="sm"
                      fullWidth
                      onClick={() =>
                        pushScreen({
                          name: "collab_agreement_detail",
                          agreementId: app.agreementId!,
                        })
                      }
                    >
                      {app.status === "ACCEPTED"
                        ? "فتح تفاصيل الاتفاق المؤكد"
                        : "مراجعة بنود الاتفاق والموافقة"}
                    </Button>
                  ) : (
                    cast && (
                      <Button
                        size="sm"
                        variant="outline"
                        fullWidth
                        onClick={() =>
                          pushScreen({ name: "model_casting_detail", castingId: cast.id })
                        }
                      >
                        عرض تفاصيل الفرصة
                      </Button>
                    )
                  )}
                </div>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
};

// 3. Model Tab 3: Collaborations, Pending Agreements, Deliverables, History & Mutual Reviews (تعاوناتي)
export const ModelScheduleScreen: React.FC = () => {
  const { agreements, collabReviews, activeModelId, pushScreen } = usePrototype();
  const [subTab, setSubTab] = useState<"active" | "history">("active");

  // Strictly isolated to activeModelId only! Never exposes other models in the same session!
  const myAgreements = agreements.filter((ag) => ag.modelId === activeModelId);
  const myReviews = collabReviews.filter(
    (r) => (r.toId === activeModelId || r.fromRole === "model") && r.visible,
  );

  return (
    <div className="pb-24">
      <AppBar
        title="تعاوناتي والمخرجات"
        subtitle="الاتفاقات المستقلة، استلام روابط الصور، وسجل التقييمات المهنية"
      />
      <div className="p-4 space-y-3.5">
        <SegmentedTabs
          value={subTab}
          onChange={(v) => setSubTab(v as "active" | "history")}
          options={[
            { id: "active", label: "الجلسات والمخرجات", count: myAgreements.length },
            { id: "history", label: "التقييمات والسجل", count: myReviews.length },
          ]}
        />

        {subTab === "active" ? (
          myAgreements.length === 0 ? (
            <EmptyStateView
              title="لا توجد جلسات في جدولكِ حالياً"
              description="فور تأكيد أول اتفاق تعاون سيظهر موعدكِ الفردي ومكان الاستوديو هنا."
            />
          ) : (
            myAgreements.map((ag) => (
              <div
                key={ag.id}
                onClick={() => pushScreen({ name: "collab_agreement_detail", agreementId: ag.id })}
                className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3 cursor-pointer hover:border-[#AA8065] transition"
              >
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <p className="text-[11.5px] font-semibold text-[#AA8065]">{ag.brandName}</p>
                    <h3 className="text-[14.5px] font-semibold text-[#262124]">
                      {ag.personalCallTime}
                    </h3>
                    <p className="text-[12px] text-[#6E6268] mt-0.5">{ag.dateLabel}</p>
                  </div>
                  <AgreementStatusBadge status={ag.status} />
                </div>

                <div className="flex flex-wrap gap-1.5">
                  <DeliverableStatusBadge status={ag.deliverableStatus} />
                  <PaymentTrackBadge status={ag.paymentStatus} />
                </div>

                <div className="pt-2 border-t border-[#DFD2CB]/60 flex items-center justify-between text-[12px]">
                  <span className="text-[#6E6268] truncate">{ag.venueName}</span>
                  <span className="font-semibold text-[#2B2028] shrink-0 flex items-center gap-0.5">
                    تفاصيل الاتفاق <ChevronLeft className="w-3.5 h-3.5" />
                  </span>
                </div>
              </div>
            ))
          )
        ) : (
          <div className="space-y-3">
            <div className="p-3.5 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 text-[12px] text-[#2B2028]">
              تقييمات التعاون المهنية متبادلة ومنفصلة تماماً عن تقييمات العميلات، ولا تُنشر إلا بعد إدخال
              الطرفين لتقييمهما أو انتهاء المهلة لمنع التقييم الانتقامي.
            </div>
            {myReviews.map((rev) => (
              <div
                key={rev.id}
                className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2"
              >
                <div className="flex items-center justify-between">
                  <span className="text-[13.5px] font-semibold text-[#262124]">{rev.fromName}</span>
                  <span className="inline-flex items-center gap-1 text-[12px] font-semibold text-[#AA8065]">
                    <Star className="w-3.5 h-3.5 fill-[#AA8065]" />
                    {rev.rating.toFixed(1)}
                  </span>
                </div>
                <p className="text-[12.5px] text-[#262124] leading-relaxed">
                  {rev.professionalismNote}
                </p>
                <p className="text-[11px] text-[#6E6268]">{rev.dateLabel}</p>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};

// 4. Model Tab 4: Portrait Portfolio & Profile Preview (أعمالي)
export const ModelPortfolioTabScreen: React.FC = () => {
  const {
    models,
    activeModelId,
    portfolio,
    addPortfolioItem,
    openLiveSelfie,
    setTrustExplainBadge,
    pushScreen,
  } = usePrototype();

  const model = models.find((m) => m.id === activeModelId) || models[0];
  const items = portfolio.filter((p) => p.ownerType === "model" && p.ownerId === model.id);

  const [addOpen, setAddOpen] = useState(false);
  const [newTitle, setNewTitle] = useState("");
  const [newCategory, setNewCategory] = useState("Editorial Portrait");
  const [lightboxItem, setLightboxItem] = useState<PortfolioItem | null>(null);

  return (
    <div className="pb-24">
      <AppBar
        title="معرض أعمالي (Portfolio)"
        subtitle={`${model.name} • بورتريه احترافي معزول عن العام`}
        trailing={
          <Button size="sm" icon={<Plus className="w-4 h-4" />} onClick={() => setAddOpen(true)}>
            إضافة صورة
          </Button>
        }
      />

      <div className="p-4 space-y-4">
        {/* Identity & Honest Verification Card */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div className="flex items-center gap-3.5">
            <img
              src={model.avatarUrl}
              alt={model.name}
              className="w-16 h-20 rounded-2xl object-cover"
            />
            <div className="flex-1 min-w-0">
              <h2 className="font-editorial text-[21px] font-bold text-[#262124]">{model.name}</h2>
              <p className="text-[12px] text-[#6E6268]">
                {model.city} • {model.district} • {model.hijabStyling}
              </p>
              <div className="flex flex-wrap gap-1.5 mt-2">
                <TrustBadge kind="phone" onClick={() => setTrustExplainBadge("phone")} />
                {model.photoVerified ? (
                  <TrustBadge kind="photo" onClick={() => setTrustExplainBadge("photo")} />
                ) : (
                  <TrustBadge kind="photo_pending" onClick={() => openLiveSelfie()} />
                )}
              </div>
            </div>
          </div>

          <div className="flex items-center gap-2 pt-1">
            <Button
              size="sm"
              variant="outline"
              fullWidth
              icon={<Eye className="w-4 h-4" />}
              onClick={() => pushScreen({ name: "collab_model_detail", modelId: model.id })}
            >
              معاينة ملفي كما يراه خبراء التجميل
            </Button>
          </div>
        </div>

        {/* Asymmetric Editorial Model Grid */}
        <div className="grid grid-cols-2 gap-2.5">
          {items.map((item, idx) => (
            <button
              key={item.id}
              type="button"
              onClick={() => setLightboxItem(item)}
              className={`relative rounded-2xl overflow-hidden text-right group ${
                idx === 0 ? "col-span-2 h-64" : "h-48"
              }`}
            >
              <img
                src={item.imageUrl}
                alt={item.title}
                className="w-full h-full object-cover group-hover:scale-105 transition duration-500"
              />
              <div className="absolute inset-x-0 bottom-0 p-3 bg-gradient-to-t from-[#2B2028]/85 to-transparent text-white">
                <p className="text-[13px] font-semibold">{item.title}</p>
                <p className="text-[11px] text-[#DFD2CB]">{item.category}</p>
              </div>
            </button>
          ))}
        </div>
      </div>

      <PortfolioLightbox item={lightboxItem} onClose={() => setLightboxItem(null)} />

      <BottomSheet
        open={addOpen}
        onClose={() => setAddOpen(false)}
        title="إضافة صور بورتريه جديدة للمعرض"
        subtitle="إضافة صور الأعمال العادية لا تتطلب إعادة فحص السيلفي في كل مرة"
      >
        <div className="space-y-3.5">
          <input
            type="text"
            value={newTitle}
            onChange={(e) => setNewTitle(e.target.value)}
            placeholder="عنوان جلسة البورتريه"
            className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <input
            type="text"
            value={newCategory}
            onChange={(e) => setNewCategory(e.target.value)}
            placeholder="التصنيف (مثال: Bridal / Editorial)"
            className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            disabled={newTitle.trim().length < 2}
            onClick={() => {
              addPortfolioItem({
                ownerId: model.id,
                ownerType: "model",
                title: newTitle.trim(),
                caption: "بورتريه احترافي مضاف إلى ملف أعمال الموديل.",
                category: newCategory,
              });
              setNewTitle("");
              setAddOpen(false);
            }}
          >
            رفع وإضافة إلى أعمالي
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// 5. Model Tab 5: Independent Model Professional Profile, Privacy, Liveness & 18–20 Legal Eligibility Gate
export const ModelProfileTabScreen: React.FC = () => {
  const {
    activeRole,
    models,
    activeModelId,
    promotionalGrants,
    setModelContractEligibility,
    openLiveSelfie,
    setTrustExplainBadge,
    setRoleSwitcherOpen,
    setDesignSystemOpen,
    pushScreen,
  } = usePrototype();

  const model = models.find((m) => m.id === activeModelId) || models[0];
  const eligState = model.contractEligibilityState || "ELIGIBLE_FOR_AGREEMENT";
  const modelPerkGrant = promotionalGrants.find(
    (g) => g.targetType === "MODEL" && g.targetId === model.id,
  );

  const eligOptions: { id: ModelContractEligibilityState; label: string }[] = [
    { id: "ELIGIBLE_FOR_AGREEMENT", label: "مؤهلة لإبرام الاتفاق" },
    { id: "PENDING_REVIEW", label: "قيد مراجعة السياسة (١٨–٢٠)" },
    { id: "ADDITIONAL_EVIDENCE_REQUIRED", label: "مطلوب إثبات أهلية إضافي" },
    { id: "MANUAL_REVIEW", label: "مراجعة يدوية" },
    { id: "NOT_ELIGIBLE", label: "غير مؤهلة للتعاقد" },
  ];

  return (
    <div className="pb-24">
      <AppBar
        title="ملفي المهني والخصوصية"
        subtitle="حساب موديل مستقل ومعزول عن تصفح العميلات"
        roleBadge={activeRole}
        onOpenRoleSwitcher={() => setRoleSwitcherOpen(true)}
      />

      <div className="p-4 space-y-4">
        {/* Model Identity & Work Preferences */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3.5">
          <div className="flex items-start gap-3.5">
            <img
              src={model.avatarUrl}
              alt={model.name}
              className="w-20 h-24 rounded-2xl object-cover shrink-0 border border-[#DFD2CB]"
            />
            <div className="space-y-1 min-w-0">
              <span className="font-wordmark text-[10.5px] tracking-[0.2em] text-[#AA8065]">
                {model.englishTag}
              </span>
              <h2 className="font-editorial text-[22px] font-bold text-[#262124]">{model.name}</h2>
              <p className="text-[12px] text-[#6E6268]">
                نطاق العمل العام: {model.city} • {model.district} (لا يُعرض عنوان خاص)
              </p>
              <p className="text-[11.5px] text-[#AA8065]">
                {model.completedCollabs} تعاون مهني مكتمل • ★ {model.collabRating.toFixed(1)}
              </p>
            </div>
          </div>

          <p className="text-[12.5px] text-[#262124] leading-relaxed">{model.bio}</p>

          {/* Honest Trust & Eligibility Chips */}
          <div className="flex flex-wrap gap-1.5 pt-2 border-t border-[#DFD2CB]/60">
            <TrustBadge kind="phone" onClick={() => setTrustExplainBadge("phone")} />
            {model.photoVerified ? (
              <TrustBadge kind="photo" onClick={() => setTrustExplainBadge("photo")} />
            ) : (
              <TrustBadge kind="photo_pending" onClick={() => openLiveSelfie()} />
            )}
            <ContractEligibilityBadge state={eligState} />
          </div>

          <div className="grid grid-cols-2 gap-2 text-[11.5px] p-3 rounded-xl bg-[#F7F3EF]">
            <div>
              <span className="text-[#6E6268]">تفضيل الإطلالة: </span>
              <strong className="text-[#262124]">{model.hijabStyling}</strong>
            </div>
            <div>
              <span className="text-[#6E6268]">تفضيل المقابل: </span>
              <strong className="text-[#262124]">{model.compensationPreference}</strong>
            </div>
            <div className="col-span-2">
              <span className="text-[#6E6268]">مناطق التصوير المفضلة: </span>
              <strong className="text-[#262124]">
                {model.openToCollaborate.preferredZones.join("، ")}
              </strong>
            </div>
          </div>

          <Button
            variant="outline"
            size="sm"
            fullWidth
            icon={<SwitchCamera className="w-4 h-4" />}
            onClick={() => setRoleSwitcherOpen(true)}
          >
            تبديل التجربة (حساب متعدد الأدوار)
          </Button>
        </div>

        {/* Model Role-Specific Benefits & Free Access Guarantee (Section 09 / Rule 10 / AT-62) */}
        <div className="p-4 rounded-2xl bg-[linear-gradient(135deg,#FBF8F5_0%,#F4ECE5_100%)] border border-[#AA8065]/40 space-y-2.5">
          <div className="flex items-start justify-between gap-2 flex-wrap">
            <div>
              <span className="text-[10.5px] font-semibold text-[#AA8065]">
                سياسة مزايا الموديل (ليست باقة Professional Pro)
              </span>
              <h3 className="text-[14.5px] font-semibold text-[#262124]">
                التقديم الأساسي وأدوات السلامة والحقوق مجانية دائماً
              </h3>
            </div>
            {modelPerkGrant && <PromotionalGrantStatusBadge status={modelPerkGrant.status} />}
          </div>
          <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
            لا يُعامل حساب الموديل كمشترك تجاري في خطة خبراء التجميل، ولا يُغلق التقديم على فرص الـ
            Casting خلف جدار دفع أبداً.
          </p>
          {modelPerkGrant && (
            <div className="p-3 rounded-xl bg-white/85 border border-[#DFD2CB] text-[11.5px] space-y-1">
              <p className="font-semibold text-[#2B2028]">{modelPerkGrant.benefitTitle}</p>
              <p className="text-[#6E6268]">
                منفعة ترويجية مخصصة لدور الموديل ({modelPerkGrant.daysRemaining} يوماً متبقية) — بدون
                أي رسوم أو التزام مالي.
              </p>
            </div>
          )}
        </div>

        {/* Configurable Legal Gate: Commercial Agreement Age Eligibility (18–20 in Egypt per PRD §10.1!) */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div className="space-y-1">
            <span className="text-[11px] font-semibold text-[#AA8065]">
              فصل مراحل التحقق والأهلية القانونية (PRD §10.1)
            </span>
            <h3 className="text-[14.5px] font-semibold text-[#262124]">
              أهلية إبرام اتفاق تجاري وحقوق محتوى
            </h3>
            <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
              يفصل النظام بوضوح بين: (١) إنشاء الحساب، (٢) إقرار السن ١٨+، (٣) مطابقة الصورة الحية،
              و(٤) الأهلية القانونية لتوقيع اتفاق تجاري (حيث تخضع الفئة ١٨–٢٠ في مصر لمراجعة قانونية
              مستقلة دون فرض حد ٢١+ بصمت ودون اعتبار السيلفي إثبات عمر).
            </p>
          </div>

          <div className="flex flex-wrap gap-1.5">
            {eligOptions.map((opt) => (
              <button
                key={opt.id}
                type="button"
                onClick={() => setModelContractEligibility(model.id, opt.id)}
                className={`px-2.5 py-1.5 rounded-xl text-[11px] font-medium border transition ${
                  eligState === opt.id
                    ? "bg-[#2B2028] text-white border-[#2B2028]"
                    : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>

          {eligState !== "ELIGIBLE_FOR_AGREEMENT" && (
            <div className="p-3 rounded-xl bg-[#FAF1E4] text-[#94601E] text-[11.5px] leading-relaxed">
              في هذه الحالة: تستطيع الموديل تصفح الفرص والتقديم بحرية، لكن يُمنع التثبيت النهائي
              لاتفاق التعاون التجاري حتى حسم متطلب الأهلية القانونية.
            </div>
          )}
        </div>

        {/* Optional Early Photo Verification */}
        {!model.photoVerified && (
          <div className="p-4 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 flex items-center justify-between gap-3">
            <div className="space-y-0.5">
              <p className="text-[13px] font-semibold text-[#2B2028]">
                التحقق من الصورة مسبقاً (اختياري الآن)
              </p>
              <p className="text-[11.5px] text-[#6E6268]">
                لا يُشترط للتقديم، ويُطلب فقط عند تأكيد أول اتفاق تعاون.
              </p>
            </div>
            <Button size="sm" variant="secondary" onClick={() => openLiveSelfie()}>
              تحققي الآن
            </Button>
          </div>
        )}

        {/* Settings, Safety, Moderation & Support Links */}
        <div className="rounded-2xl bg-white border border-[#DFD2CB] divide-y divide-[#DFD2CB]/60 overflow-hidden">
          <button
            type="button"
            onClick={() => pushScreen({ name: "notifications_inbox" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="flex items-center gap-3">
              <Bell className="w-4 h-4 text-[#2B2028]" />
              <span className="text-[13.5px] font-medium text-[#262124]">صندوق الإشعارات</span>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>
          <button
            type="button"
            onClick={() => pushScreen({ name: "moderation_center" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="flex items-center gap-3">
              <Flag className="w-4 h-4 text-[#AA8065]" />
              <span className="text-[13.5px] font-medium text-[#262124]">
                متابعة البلاغات وحالة الحساب والالتماسات
              </span>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>
          <button
            type="button"
            onClick={() => pushScreen({ name: "safety_center" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="flex items-center gap-3">
              <Shield className="w-4 h-4 text-[#2C6650]" />
              <span className="text-[13.5px] font-medium text-[#262124]">
                إرشادات السلامة لمواقع التصوير والخصوصية
              </span>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>
          <button
            type="button"
            onClick={() => pushScreen({ name: "privacy_consents" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="flex items-center gap-3">
              <Lock className="w-4 h-4 text-[#2B2028]" />
              <span className="text-[13.5px] font-medium text-[#262124]">
                إعدادات الخصوصية والموافقات
              </span>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>
          <button
            type="button"
            onClick={() => pushScreen({ name: "help_support" })}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="flex items-center gap-3">
              <HelpCircle className="w-4 h-4 text-[#6E6268]" />
              <span className="text-[13.5px] font-medium text-[#262124]">المساعدة والدعم</span>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>
          <button
            type="button"
            onClick={() => setDesignSystemOpen(true)}
            className="w-full p-4 flex items-center justify-between hover:bg-[#F7F3EF]/60"
          >
            <div className="flex items-center gap-3">
              <Layers className="w-4 h-4 text-[#AA8065]" />
              <span className="text-[13.5px] font-medium text-[#262124]">
                نظام التصميم وحالات UI
              </span>
            </div>
            <ChevronLeft className="w-4 h-4 text-[#6E6268]" />
          </button>
        </div>
      </div>
    </div>
  );
};
