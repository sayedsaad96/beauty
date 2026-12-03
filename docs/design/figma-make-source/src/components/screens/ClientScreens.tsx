import React, { useMemo, useState } from "react";
import {
  Bookmark,
  Calendar,
  Check,
  CheckCircle2,
  ChevronLeft,
  Clock,
  Copy,
  Flag,
  Heart,
  Home,
  Info,
  MapPin,
  MessageCircle,
  Minus,
  Plus,
  RefreshCw,
  Share2,
  ShieldCheck,
  Sparkles,
  Star,
} from "lucide-react";
import { PHOTOS } from "../../data/mockData";
import { normalizeArabic, usePrototype } from "../../store/PrototypeContext";
import {
  BookingLineItem,
  EditorialCollection,
  ExecutionLocationType,
  PortfolioItem,
  ServiceCategory,
} from "../../types/prototype";
import {
  AppBar,
  AuthExpiredStateView,
  BookingOriginBadge,
  BookingStatusBadge,
  BottomSheet,
  Button,
  DepositStatusBadge,
  EmptyStateView,
  ErrorStateView,
  FilterChip,
  formatEgp,
  LoadingSkeletonView,
  OfflineNetworkBanner,
  PortfolioLightbox,
  RatingStars,
  SearchField,
  SectionHeading,
  SegmentedTabs,
  Sparkle,
  TrustBadge,
} from "../ui/DesignSystem";

const CATEGORIES: ServiceCategory[] = [
  "زفاف وعرائس",
  "سواريه وخطوبة",
  "تصوير تحريري",
  "شعر وتصفيف",
  "عناية بالبشرة",
];

const CATEGORY_VISUALS: { cat: ServiceCategory; label: string; image: string }[] = [
  { cat: "زفاف وعرائس", label: "ليلة العمر", image: PHOTOS.bridalRoyal },
  { cat: "سواريه وخطوبة", label: "سهرة وخطوبة", image: PHOTOS.eveningBlackDress },
  { cat: "تصوير تحريري", label: "جلسة تصوير", image: PHOTOS.heroEditorial },
  { cat: "شعر وتصفيف", label: "تسريحة وشعر", image: PHOTOS.mirrorHairBrush },
  { cat: "عناية بالبشرة", label: "بشرة مضيئة", image: PHOTOS.makeupTexture },
];

const CAIRO_AREA_CHIPS = [
  { id: "all", label: "كل المناطق", match: [] as string[] },
  { id: "east_cairo", label: "التجمع والقاهرة الجديدة", match: ["التجمع", "القاهرة الجديدة"] },
  {
    id: "heliopolis_nasr",
    label: "مصر الجديدة ومدينة نصر",
    match: ["مصر الجديدة", "مدينة نصر", "الكوربة"],
  },
  { id: "west_cairo", label: "الشيخ زايد وأكتوبر", match: ["الشيخ زايد", "أكتوبر", "الجيزة"] },
  { id: "central_cairo", label: "الزمالك والمعادي", match: ["الزمالك", "المعادي"] },
  { id: "alex", label: "الإسكندرية", match: ["الإسكندرية", "كفر عبده"] },
];

const AVAILABLE_DATES = [
  { iso: "2026-11-18", label: "الأربعاء ١٨ نوفمبر ٢٠٢٦", shortDay: "الأربعاء", dayNum: "١٨" },
  { iso: "2026-11-19", label: "الخميس ١٩ نوفمبر ٢٠٢٦", shortDay: "الخميس", dayNum: "١٩" },
  { iso: "2026-11-20", label: "الجمعة ٢٠ نوفمبر ٢٠٢٦", shortDay: "الجمعة", dayNum: "٢٠" },
  { iso: "2026-11-21", label: "السبت ٢١ نوفمبر ٢٠٢٦", shortDay: "السبت", dayNum: "٢١" },
  { iso: "2026-11-23", label: "الاثنين ٢٣ نوفمبر ٢٠٢٦", shortDay: "الاثنين", dayNum: "٢٣" },
];

const TIME_SLOTS = [
  { time: "١١:٠٠ ص", busy: false },
  { time: "٠١:٠٠ م", busy: true, reason: "محجوز في التقويم" },
  { time: "٠٢:٣٠ م", busy: false },
  { time: "٠٤:٣٠ م", busy: false },
  { time: "٠٦:٣٠ م", busy: false },
];

// 1. Portfolio-Led Client Discovery Homepage
export const ClientHomeScreen: React.FC<{
  onJumpToExploreCategory: (cat?: ServiceCategory) => void;
}> = ({ onJumpToExploreCategory }) => {
  const {
    activeRole,
    collections,
    cmsItems,
    brands,
    portfolio,
    services,
    bookings,
    favoriteBrandIds,
    savedPortfolioIds,
    toggleFavoriteBrand,
    toggleSavePortfolioItem,
    getServicePriceForBranch,
    startClientRebookFromBooking,
    pushScreen,
    setRoleSwitcherOpen,
    setOnboardingStage,
    notifications,
    uiMode,
    setUiMode,
    setTrustExplainBadge,
  } = usePrototype();

  const [selectedAreaId, setSelectedAreaId] = useState<string>("all");
  const [activeCollection, setActiveCollection] = useState<EditorialCollection | null>(null);

  const unreadCount = notifications.filter((n) => n.targetRole === "client" && !n.read).length;

  if (uiMode === "loading") return <LoadingSkeletonView label="جاري تحضير الإطلالات المختارة..." />;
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

  const areaObj = CAIRO_AREA_CHIPS.find((a) => a.id === selectedAreaId) || CAIRO_AREA_CHIPS[0];

  const matchesArea = (brandId: string, branchId?: string) => {
    if (areaObj.id === "all") return true;
    const brand = brands.find((b) => b.id === brandId);
    if (!brand) return false;
    const branch = branchId ? brand.branches.find((br) => br.id === branchId) : undefined;
    const hay = `${brand.city} ${brand.primaryDistrict} ${
      branch
        ? `${branch.district} ${branch.city}`
        : brand.branches.map((br) => br.district).join(" ")
    }`;
    return areaObj.match.some((kw) => hay.includes(kw));
  };

  // Strictly Brand portfolio items only — NEVER expose Model-only profiles in public Client discovery!
  const brandLookbook = portfolio.filter(
    (p) => p.ownerType === "brand" && p.rightsApproved && matchesArea(p.ownerId, p.branchId),
  );
  const bridalLooks = brandLookbook.filter((p) => p.category === "زفاف وعرائس");
  const eveningLooks = brandLookbook.filter((p) => p.category === "سواريه وخطوبة");
  const visibleBrands = brands.filter((b) => matchesArea(b.id));
  const artists = visibleBrands.filter((b) => b.type === "makeup_artist");
  const centers = visibleBrands.filter((b) => b.type === "beauty_center");

  const publishedHeroCms = cmsItems.find(
    (c) => c.placement === "HOMEPAGE_HERO" && c.status === "PUBLISHED" && c.rightsVerified,
  );
  const publishedCampaignBanners = cmsItems.filter(
    (c) => c.placement === "CAMPAIGN_BANNER" && c.status === "PUBLISHED" && c.rightsVerified,
  );
  const lastCompletedBooking = bookings.find(
    (b) => b.source === "in_app" && b.status === "COMPLETED",
  );

  return (
    <div className="pb-24">
      <AppBar
        showWordmark
        roleBadge={activeRole}
        onOpenRoleSwitcher={() => setRoleSwitcherOpen(true)}
        unreadNotifications={unreadCount}
        onOpenNotifications={() => pushScreen({ name: "notifications_inbox" })}
      />

      {uiMode === "offline" && <OfflineNetworkBanner onReconnect={() => setUiMode("normal")} />}

      {uiMode === "empty" ? (
        <EmptyStateView
          title="لا توجد براندات في هذه المنطقة حالياً"
          description="جرّبي توسيع نطاق البحث ليشمل القاهرة الكبرى والإسكندرية."
          actionLabel="إعادة ضبط العرض"
          onAction={() => setUiMode("normal")}
        />
      ) : (
        <div className="space-y-6 pt-3">
          {/* Guest Gentle Banner */}
          {activeRole === "guest" && (
            <div className="mx-4 px-3.5 py-2.5 rounded-xl bg-[#F4ECE5] border border-[#AA8065]/30 flex items-center justify-between gap-2">
              <p className="text-[11.5px] text-[#2B2028]">
                تصفحي الإطلالات والأسعار بحرية — نطلب توثيق الرقم عند تأكيد الحجز فقط.
              </p>
              <span className="text-[11px] font-semibold text-[#AA8065] shrink-0">تصفح حر</span>
            </div>
          )}

          {/* Cairo & Alexandria Area Quick Filter */}
          <section className="px-4 space-y-2">
            <div className="flex items-center justify-between text-[11.5px]">
              <span className="text-[#6E6268] flex items-center gap-1">
                <MapPin className="w-3.5 h-3.5 text-[#AA8065]" />
                نطاق الاكتشاف في مصر:
              </span>
              <button
                type="button"
                onClick={() => onJumpToExploreCategory()}
                className="text-[#2B2028] font-semibold"
              >
                بحث وفلاتر متقدمة
              </button>
            </div>
            <div className="flex items-center gap-1.5 overflow-x-auto no-scrollbar">
              {CAIRO_AREA_CHIPS.map((area) => (
                <FilterChip
                  key={area.id}
                  label={area.label}
                  active={selectedAreaId === area.id}
                  onClick={() => setSelectedAreaId(area.id)}
                />
              ))}
            </div>
          </section>

          {/* Magazine-Cover Hero: the look of the season */}
          <section className="px-4 animate-rise">
            <div className="relative h-[400px] rounded-[32px] overflow-hidden bg-[#221A20] shadow-[0_20px_44px_rgba(43,32,40,0.22)] grain">
              <img
                src={publishedHeroCms?.imageUrl || PHOTOS.veilEditorial}
                alt="إطلالة الغلاف — عروس كلاسيكية"
                className="absolute inset-0 w-full h-full object-cover opacity-90 animate-ken-burns"
              />
              <div className="absolute inset-0 bg-gradient-to-t from-[#221A20] via-[#221A20]/35 to-[#221A20]/10" />

              {/* Cover masthead */}
              <div className="absolute top-4 right-5 left-5 flex items-start justify-between text-[#F7F3EF]">
                <div>
                  <span className="font-wordmark italic text-[13px] tracking-[0.18em] text-[#E8CDB8]">
                    The Look of the Season
                  </span>
                  <p className="text-[11px] text-[#DFD2CB]/90 mt-0.5">
                    {publishedHeroCms?.badge || "عدد نوفمبر • إطلالات حقيقية"}
                  </p>
                </div>
                <span className="px-2.5 py-1 rounded-full bg-white/15 backdrop-blur-md text-[10.5px] border border-white/20">
                  أعمال مرخّصة الحقوق
                </span>
              </div>

              {/* Small arch "mirror" detail */}
              <button
                type="button"
                onClick={() => pushScreen({ name: "portfolio_detail", portfolioId: "pf-5" })}
                aria-label="افتحي إطلالة جناح العروس"
                className="absolute top-20 left-5 w-[78px] h-[104px] arch overflow-hidden border-2 border-[#E8CDB8]/80 shadow-xl animate-rise delay-2"
              >
                <img src={PHOTOS.bridalRoyal} alt="" className="w-full h-full object-cover" />
              </button>
              <span className="absolute top-[70px] left-[94px]">
                <Sparkle className="w-3 h-3" animated />
              </span>

              <div className="absolute bottom-5 right-5 left-5 text-[#F7F3EF] space-y-2.5">
                <h2 className="font-editorial text-[34px] leading-[1.12] font-bold">
                  اكتشفي إطلالتكِ
                  <br />
                  <span className="text-foil">واحجزي بثقة</span>
                </h2>
                <p className="text-[12.5px] text-[#DFD2CB] leading-relaxed max-w-[290px]">
                  {publishedHeroCms?.subtitle ||
                    "من الصورة إلى الخدمة والموعد مباشرة — مع أمهر خبيرات ومراكز القاهرة والإسكندرية."}
                </p>
                <div className="pt-1 flex items-center gap-2.5">
                  <Button
                    variant="secondary"
                    size="sm"
                    onClick={() => pushScreen({ name: "portfolio_detail", portfolioId: "pf-1" })}
                  >
                    شوفي إطلالة الغلاف
                  </Button>
                  <button
                    type="button"
                    onClick={() => onJumpToExploreCategory()}
                    className="min-h-[40px] px-4 rounded-2xl bg-white/15 backdrop-blur-md border border-white/20 text-[12.5px] text-white font-medium hover:bg-white/25 transition"
                  >
                    كل الإطلالات
                  </button>
                </div>
              </div>
            </div>
          </section>

          {/* CMS Published Campaign Banners (Cross-referenced with Admin CMS!) */}
          {publishedCampaignBanners.map((bn) => (
            <section key={bn.id} className="px-4">
              <div className="relative rounded-3xl overflow-hidden bg-[#2B2028] text-[#F7F3EF] border border-[#AA8065]/40 p-4 flex items-center gap-3.5 shadow-sm">
                <img
                  src={bn.imageUrl}
                  alt={bn.title}
                  className="w-20 h-24 arch-sm object-cover shrink-0 border border-[#E8CDB8]/50"
                />
                <div className="space-y-1.5 min-w-0 flex-1">
                  <span className="inline-block px-2 py-0.5 rounded-full bg-[#AA8065]/30 text-[#E8CDB8] text-[10px] font-medium">
                    {bn.badge} • محتوى CMS منشور
                  </span>
                  <h3 className="font-editorial text-[17px] font-bold leading-snug">{bn.title}</h3>
                  <p className="text-[11px] text-[#DFD2CB] line-clamp-2">{bn.subtitle}</p>
                  <button
                    type="button"
                    onClick={() => onJumpToExploreCategory(bn.linkedCategory)}
                    className="text-[11.5px] font-semibold text-[#E8CDB8] underline underline-offset-4"
                  >
                    استعرضي الإطلالات والخدمات ←
                  </button>
                </div>
              </div>
            </section>
          ))}

          {/* Returning Client Respectful Rebook Card (FR-RT01) */}
          {activeRole === "client" && lastCompletedBooking && (
            <section className="px-4">
              <div className="p-4 rounded-3xl bg-white border border-[#DFD2CB] shadow-xs space-y-2.5">
                <div className="flex items-center justify-between gap-2">
                  <span className="inline-flex items-center gap-1.5 text-[11px] font-semibold text-[#AA8065]">
                    <RefreshCw className="w-3.5 h-3.5" />
                    إعادة الحجز السريع (بدون نسخ العربون السابق)
                  </span>
                  <span className="text-[10.5px] text-[#6E6268]">
                    {lastCompletedBooking.dateLabel}
                  </span>
                </div>
                <div className="flex items-center justify-between gap-3">
                  <div className="min-w-0">
                    <h4 className="text-[14px] font-semibold text-[#262124] truncate">
                      {lastCompletedBooking.brandName}
                    </h4>
                    <p className="text-[11.5px] text-[#6E6268] truncate">
                      {lastCompletedBooking.items[0]?.title} • {lastCompletedBooking.branchName}
                    </p>
                  </div>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => startClientRebookFromBooking(lastCompletedBooking.id)}
                  >
                    احجزي مرة تانية
                  </Button>
                </div>
              </div>
            </section>
          )}

          {/* Beauty Rituals — arch-framed categories */}
          <section className="space-y-3 animate-rise delay-1">
            <SectionHeading
              eyebrow="Beauty Rituals"
              title="بأي مناسبة نحتفل؟"
              actionLabel="عرض الكل"
              onAction={() => onJumpToExploreCategory()}
            />
            <div className="px-4 flex gap-3 overflow-x-auto no-scrollbar pb-1">
              {CATEGORY_VISUALS.map((cv) => (
                <button
                  key={cv.cat}
                  type="button"
                  onClick={() => onJumpToExploreCategory(cv.cat)}
                  className="shrink-0 w-[86px] text-center group"
                >
                  <div className="relative w-[86px] h-[112px] arch overflow-hidden border border-[#DFD2CB] p-[3px] bg-white group-hover:border-[#AA8065] transition">
                    <div className="w-full h-full arch overflow-hidden">
                      <img
                        src={cv.image}
                        alt={cv.cat}
                        className="w-full h-full object-cover group-hover:scale-110 transition duration-700"
                      />
                    </div>
                  </div>
                  <p className="mt-1.5 text-[11.5px] font-semibold text-[#262124] leading-tight">
                    {cv.label}
                  </p>
                </button>
              ))}
            </div>
          </section>

          {/* Editorial Curated Collections */}
          <section className="space-y-3 animate-rise delay-2">
            <SectionHeading eyebrow="Editorial Collections" title="مجموعات مختارة للموسم" />
            <div className="px-4 flex gap-3 overflow-x-auto no-scrollbar pb-1">
              {collections.map((col) => (
                <button
                  key={col.id}
                  type="button"
                  onClick={() => setActiveCollection(col)}
                  className="w-[240px] h-[180px] shrink-0 relative rounded-[26px] overflow-hidden text-right group shadow-[0_10px_24px_rgba(43,32,40,0.12)] card-lift"
                >
                  <img
                    src={col.coverUrl}
                    alt={col.title}
                    className="w-full h-full object-cover group-hover:scale-105 transition duration-700"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028]/90 via-[#2B2028]/35 to-transparent" />
                  <span className="absolute top-3 right-3 px-2.5 py-0.5 rounded-full bg-white/20 backdrop-blur-md border border-white/25 text-[10px] text-white font-medium">
                    {col.badge}
                  </span>
                  <div className="absolute bottom-3.5 right-3.5 left-3.5 text-white space-y-1">
                    <span className="block w-6 hairline-gold" />
                    <h4 className="font-editorial text-[19px] font-bold leading-snug">
                      {col.title}
                    </h4>
                    <p className="text-[11px] text-[#DFD2CB] line-clamp-1">{col.subtitle}</p>
                  </div>
                </button>
              ))}
            </div>
          </section>

          {/* Trending Beauty Looks (Asymmetric Editorial Grid -> Opens PortfolioDetailScreen!) */}
          <section className="px-4 space-y-3 animate-rise delay-3">
            <SectionHeading className="" eyebrow="Trending Looks" title="إطلالات رائجة هذا الأسبوع" />

            {brandLookbook.length === 0 ? (
              <EmptyStateView
                title="لا توجد إطلالات مطابقة لهذه المنطقة"
                description="جرّبي اختيار «كل المناطق» لمشاهدة أعمال القاهرة الكبرى والإسكندرية."
                actionLabel="عرض كل المناطق"
                onAction={() => setSelectedAreaId("all")}
              />
            ) : (
              <div className="grid grid-cols-12 gap-2.5">
                {brandLookbook.slice(0, 5).map((item, idx) => {
                  const spanCls =
                    idx === 0
                      ? "col-span-7 row-span-2 h-[278px]"
                      : idx === 1
                        ? "col-span-5 h-[134px]"
                        : idx === 2
                          ? "col-span-5 h-[134px]"
                          : "col-span-6 h-[188px]";
                  const ownerBrand = brands.find((b) => b.id === item.ownerId);
                  const linkedSrv = item.linkedServiceId
                    ? services.find((s) => s.id === item.linkedServiceId && s.active)
                    : undefined;
                  const startPrice =
                    linkedSrv && ownerBrand
                      ? getServicePriceForBranch(
                          linkedSrv,
                          item.branchId || ownerBrand.branches[0].id,
                        )
                      : undefined;
                  const isSaved = savedPortfolioIds.includes(item.id);

                  return (
                    <div
                      key={item.id}
                      onClick={() => pushScreen({ name: "portfolio_detail", portfolioId: item.id })}
                      className={`relative rounded-2xl overflow-hidden group text-right cursor-pointer border border-[#DFD2CB]/60 ${spanCls}`}
                    >
                      <img
                        src={item.imageUrl}
                        alt={item.title}
                        className="w-full h-full object-cover transition-transform duration-500 group-hover:scale-105"
                      />
                      <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028]/90 via-[#2B2028]/15 to-transparent" />
                      <button
                        type="button"
                        aria-label="حفظ الإطلالة"
                        onClick={(e) => {
                          e.stopPropagation();
                          toggleSavePortfolioItem(item.id);
                        }}
                        className="absolute top-2.5 left-2.5 w-8 h-8 rounded-full bg-white/85 backdrop-blur-xs flex items-center justify-center text-[#2B2028]"
                      >
                        <Bookmark
                          className={`w-3.5 h-3.5 ${
                            isSaved ? "fill-[#2B2028] text-[#2B2028]" : ""
                          }`}
                        />
                      </button>
                      {startPrice ? (
                        <span className="absolute top-2.5 right-2.5 px-2 py-0.5 rounded-full bg-[#2B2028]/80 backdrop-blur-xs text-[10px] text-[#F7F3EF] tabular-nums">
                          من {formatEgp(startPrice)}
                        </span>
                      ) : (
                        <span className="absolute top-2.5 right-2.5 px-2 py-0.5 rounded-full bg-white/85 text-[10px] text-[#262124]">
                          عرض فني
                        </span>
                      )}
                      <div className="absolute bottom-2.5 right-3 left-3 text-white space-y-0.5">
                        <p className="text-[12px] font-semibold truncate">{item.title}</p>
                        {ownerBrand && (
                          <p className="text-[10.5px] text-[#DFD2CB] truncate">
                            {ownerBrand.name} • {ownerBrand.primaryDistrict}
                          </p>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </section>

          {/* Bridal Inspiration Strip */}
          {bridalLooks.length > 0 && (
            <section className="space-y-3">
              <SectionHeading
                eyebrow="Bridal Edit"
                title="إطلالات عرائس وحجاب حريري"
                actionLabel="المزيد"
                onAction={() => onJumpToExploreCategory("زفاف وعرائس")}
              />
              <div className="px-4 flex gap-3 overflow-x-auto no-scrollbar pb-1">
                {bridalLooks.map((look) => {
                  const brand = brands.find((b) => b.id === look.ownerId);
                  const srv = look.linkedServiceId
                    ? services.find((s) => s.id === look.linkedServiceId)
                    : undefined;
                  return (
                    <div
                      key={look.id}
                      onClick={() => pushScreen({ name: "portfolio_detail", portfolioId: look.id })}
                      className="w-[190px] shrink-0 cursor-pointer card-lift"
                    >
                      <div className="relative h-56 arch overflow-hidden border border-[#DFD2CB]">
                        <img
                          src={look.imageUrl}
                          alt={look.title}
                          className="w-full h-full object-cover hover:scale-105 transition duration-700"
                        />
                        {look.collaborationTag && (
                          <span className="absolute bottom-2 right-2 px-2 py-0.5 rounded-full bg-[#2B2028]/80 text-[10px] text-[#F7F3EF]">
                            {look.collaborationTag}
                          </span>
                        )}
                      </div>
                      <div className="p-3 space-y-1">
                        <h4 className="text-[13px] font-semibold text-[#262124] truncate">
                          {look.title}
                        </h4>
                        <p className="text-[11px] text-[#6E6268] truncate">{brand?.name}</p>
                        <div className="pt-1.5 flex items-center justify-between text-[11.5px]">
                          <span className="font-semibold text-[#AA8065] tabular-nums">
                            {srv ? formatEgp(srv.basePriceEgp) : "عرض الخدمات"}
                          </span>
                          <span className="text-[#2B2028] font-medium">احجزي ←</span>
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            </section>
          )}

          {/* Occasion & Evening Makeup Strip */}
          {eveningLooks.length > 0 && (
            <section className="space-y-3">
              <SectionHeading
                eyebrow="Evening Glam"
                title="سواريه وخطوبة وكتب كتاب"
                actionLabel="المزيد"
                onAction={() => onJumpToExploreCategory("سواريه وخطوبة")}
              />
              <div className="px-4 flex gap-3 overflow-x-auto no-scrollbar pb-1">
                {eveningLooks.map((look) => {
                  const brand = brands.find((b) => b.id === look.ownerId);
                  const srv = look.linkedServiceId
                    ? services.find((s) => s.id === look.linkedServiceId)
                    : undefined;
                  return (
                    <div
                      key={look.id}
                      onClick={() => pushScreen({ name: "portfolio_detail", portfolioId: look.id })}
                      className="w-[200px] shrink-0 rounded-2xl bg-white border border-[#DFD2CB] overflow-hidden cursor-pointer hover:border-[#AA8065] transition"
                    >
                      <img
                        src={look.imageUrl}
                        alt={look.title}
                        className="w-full h-36 object-cover"
                      />
                      <div className="p-3 space-y-1">
                        <h4 className="text-[12.5px] font-semibold text-[#262124] truncate">
                          {look.title}
                        </h4>
                        <p className="text-[11px] text-[#6E6268] truncate">
                          {brand?.name} • {brand?.primaryDistrict}
                        </p>
                        <p className="text-[11.5px] font-semibold text-[#2B2028] tabular-nums">
                          {srv ? `يبدأ من ${formatEgp(srv.basePriceEgp)}` : "استعراض الخدمات"}
                        </p>
                      </div>
                    </div>
                  );
                })}
              </div>
            </section>
          )}

          {/* Featured Makeup Artists */}
          <section className="space-y-3">
            <SectionHeading eyebrow="Meet the Artists" title="خبيرات المكياج في منطقتكِ" />

            <div className="px-4 flex gap-3.5 overflow-x-auto no-scrollbar pb-1">
              {artists.map((brand) => {
                const isFav = favoriteBrandIds.includes(brand.id);
                return (
                  <div
                    key={brand.id}
                    className="w-[272px] shrink-0 rounded-2xl bg-white border border-[#DFD2CB]/90 overflow-hidden shadow-[0_4px_14px_rgba(43,32,40,0.05)]"
                  >
                    <div className="relative h-40">
                      <img
                        src={brand.coverUrl}
                        alt={brand.name}
                        className="w-full h-full object-cover cursor-pointer"
                        onClick={() => pushScreen({ name: "brand_profile", brandId: brand.id })}
                      />
                      <button
                        type="button"
                        aria-label="المفضلة"
                        onClick={() => toggleFavoriteBrand(brand.id)}
                        className="absolute top-3 left-3 w-9 h-9 rounded-full bg-white/85 backdrop-blur-sm flex items-center justify-center text-[#2B2028]"
                      >
                        <Heart
                          className={`w-4 h-4 ${isFav ? "fill-[#B88489] text-[#B88489]" : ""}`}
                        />
                      </button>
                      {brand.featuredPromoted && (
                        <span className="absolute top-3 right-3 px-2.5 py-0.5 rounded-full bg-[#AA8065] text-white text-[10px] font-medium">
                          مُروَّج
                        </span>
                      )}
                      <span className="absolute bottom-2.5 right-2.5 px-2.5 py-0.5 rounded-full bg-[#2B2028]/80 backdrop-blur-xs text-[10.5px] text-[#F7F3EF]">
                        خبيرة مكياج
                      </span>
                    </div>
                    <div
                      className="p-3.5 space-y-2 cursor-pointer"
                      onClick={() => pushScreen({ name: "brand_profile", brandId: brand.id })}
                    >
                      <div className="flex items-start justify-between gap-2">
                        <div>
                          <h4 className="text-[14.5px] font-semibold text-[#262124]">
                            {brand.name}
                          </h4>
                          <p className="text-[11.5px] text-[#6E6268] flex items-center gap-1 mt-0.5">
                            <MapPin className="w-3 h-3 text-[#AA8065]" />
                            <span>
                              {brand.primaryDistrict} • {brand.city}
                            </span>
                          </p>
                        </div>
                        <RatingStars rating={brand.rating} count={brand.reviewCount} />
                      </div>
                      {brand.phoneVerified && (
                        <div onClick={(e) => e.stopPropagation()}>
                          <TrustBadge kind="phone" onClick={() => setTrustExplainBadge("phone")} />
                        </div>
                      )}
                      <div className="pt-2 border-t border-[#DFD2CB]/60 flex items-center justify-between text-[12px]">
                        <span className="text-[#6E6268] tabular-nums">{brand.priceRangeLabel}</span>
                        <span className="font-semibold text-[#2B2028] flex items-center gap-0.5">
                          شوفي أعمالها <ChevronLeft className="w-3.5 h-3.5" />
                        </span>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          </section>

          {/* Multi-Branch Beauty Centers */}
          <section className="px-4 space-y-3">
            <SectionHeading
              className=""
              eyebrow="Beauty Houses"
              title="بيوتي سنتر وأجنحة العرائس"
            />

            <div className="space-y-3">
              {centers.map((center) => (
                <div
                  key={center.id}
                  onClick={() => pushScreen({ name: "brand_profile", brandId: center.id })}
                  className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] flex items-center gap-3.5 cursor-pointer hover:border-[#AA8065] transition"
                >
                  <img
                    src={center.coverUrl}
                    alt={center.name}
                    className="w-22 h-22 rounded-xl object-cover shrink-0"
                  />
                  <div className="flex-1 min-w-0 space-y-1">
                    <div className="flex items-center justify-between gap-1">
                      <span className="px-2 py-0.5 rounded-full bg-[#F4ECE5] text-[#AA8065] text-[10px] font-medium">
                        {center.branches.length > 1
                          ? `${center.branches.length} فروع متاحة`
                          : "فرع واحد"}
                      </span>
                      <RatingStars rating={center.rating} count={center.reviewCount} />
                    </div>
                    <h4 className="text-[14.5px] font-semibold text-[#262124] truncate">
                      {center.name}
                    </h4>
                    <p className="text-[11.5px] text-[#6E6268] truncate">
                      {center.primaryDistrict}
                    </p>
                    <p className="text-[12px] font-medium text-[#2B2028] tabular-nums">
                      {center.priceRangeLabel}
                    </p>
                  </div>
                </div>
              ))}
            </div>
          </section>
        </div>
      )}

      {/* Curated Editorial Collection Sheet */}
      <BottomSheet
        open={activeCollection !== null}
        onClose={() => setActiveCollection(null)}
        title={activeCollection?.title || ""}
        subtitle={activeCollection?.subtitle}
      >
        {activeCollection && (
          <div className="space-y-3">
            <div className="grid grid-cols-2 gap-2.5">
              {portfolio
                .filter((p) => activeCollection.portfolioIds.includes(p.id))
                .map((look) => {
                  const brand = brands.find((b) => b.id === look.ownerId);
                  const srv = look.linkedServiceId
                    ? services.find((s) => s.id === look.linkedServiceId && s.active)
                    : undefined;
                  return (
                    <button
                      key={look.id}
                      type="button"
                      onClick={() => {
                        setActiveCollection(null);
                        pushScreen({ name: "portfolio_detail", portfolioId: look.id });
                      }}
                      className="rounded-2xl bg-white border border-[#DFD2CB] overflow-hidden text-right"
                    >
                      <img
                        src={look.imageUrl}
                        alt={look.title}
                        className="w-full h-36 object-cover"
                      />
                      <div className="p-2.5 space-y-1">
                        <p className="text-[12px] font-semibold text-[#262124] truncate">
                          {look.title}
                        </p>
                        <p className="text-[10.5px] text-[#6E6268] truncate">{brand?.name}</p>
                        <p className="text-[11px] font-semibold text-[#AA8065] tabular-nums">
                          {srv ? `تبدأ من ${formatEgp(srv.basePriceEgp)}` : "عرض الخدمات"}
                        </p>
                      </div>
                    </button>
                  );
                })}
            </div>
            {activeCollection.category && (
              <Button
                variant="outline"
                fullWidth
                size="sm"
                onClick={() => {
                  const cat = activeCollection.category;
                  setActiveCollection(null);
                  onJumpToExploreCategory(cat);
                }}
              >
                استكشفي كل متخصصات «{activeCollection.category}»
              </Button>
            )}
          </div>
        )}
      </BottomSheet>
    </div>
  );
};

// 1B. Dedicated Portfolio Look Detail Screen (Discover Look -> Portfolio Detail -> Professional / Service -> Branch -> Booking!)
export const PortfolioDetailScreen: React.FC<{ portfolioId: string }> = ({ portfolioId }) => {
  const {
    portfolio,
    brands,
    services,
    savedPortfolioIds,
    toggleSavePortfolioItem,
    getServicePriceForBranch,
    getServiceDurationForBranch,
    popScreen,
    pushScreen,
    setTrustExplainBadge,
    setReportSheetTarget,
    showToast,
  } = usePrototype();

  const item =
    portfolio.find((p) => p.id === portfolioId && p.ownerType === "brand") ||
    portfolio.find((p) => p.ownerType === "brand")!;
  const brand = brands.find((b) => b.id === item.ownerId) || brands[0];

  const [selectedBranchId, setSelectedBranchId] = useState<string>(
    item.branchId || brand.branches[0].id,
  );
  const activeBranch = brand.branches.find((br) => br.id === selectedBranchId) || brand.branches[0];

  const linkedService = item.linkedServiceId
    ? services.find((s) => s.id === item.linkedServiceId && s.active)
    : undefined;

  const moreFromBrand = portfolio.filter(
    (p) =>
      p.ownerType === "brand" && p.ownerId === brand.id && p.id !== item.id && p.rightsApproved,
  );
  const isSaved = savedPortfolioIds.includes(item.id);

  const branchPrice = linkedService
    ? getServicePriceForBranch(linkedService, activeBranch.id)
    : undefined;
  const branchDuration = linkedService
    ? getServiceDurationForBranch(linkedService, activeBranch.id)
    : undefined;

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      {/* Large Immersive Beauty Photograph */}
      <div className="relative h-[440px] w-full bg-[#1B1419] overflow-hidden rounded-b-[36px] grain">
        <img
          src={item.imageUrl}
          alt={item.title}
          className="w-full h-full object-cover animate-ken-burns"
        />
        <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028] via-transparent to-black/35" />

        <div className="absolute top-3.5 right-4 left-4 flex items-center justify-between">
          <button
            type="button"
            onClick={popScreen}
            className="px-3.5 py-2 rounded-full bg-white/90 backdrop-blur-md text-[12px] font-semibold text-[#2B2028]"
          >
            رجوع
          </button>
          <div className="flex items-center gap-2">
            <button
              type="button"
              aria-label="حفظ الإطلالة"
              onClick={() => toggleSavePortfolioItem(item.id)}
              className="w-9 h-9 rounded-full bg-white/90 backdrop-blur-md flex items-center justify-center text-[#2B2028]"
            >
              <Bookmark className={`w-4 h-4 ${isSaved ? "fill-[#2B2028] text-[#2B2028]" : ""}`} />
            </button>
            <button
              type="button"
              aria-label="مشاركة"
              onClick={() =>
                showToast(
                  `تم نسخ رابط الإطلالة داخل تطبيق Android: app://beautystudio.eg/look/${item.id}`,
                  "success",
                )
              }
              className="w-9 h-9 rounded-full bg-white/90 backdrop-blur-md flex items-center justify-center text-[#2B2028]"
            >
              <Share2 className="w-4 h-4" />
            </button>
            <button
              type="button"
              aria-label="إبلاغ"
              onClick={() =>
                setReportSheetTarget({
                  id: item.id,
                  label: `إطلالة: ${item.title}`,
                  type: "portfolio_rights",
                })
              }
              className="w-9 h-9 rounded-full bg-white/90 backdrop-blur-md flex items-center justify-center text-[#6E6268]"
            >
              <Flag className="w-4 h-4" />
            </button>
          </div>
        </div>

        <div className="absolute bottom-4 right-4 left-4 text-white space-y-2">
          <div className="flex flex-wrap items-center gap-1.5">
            <span className="px-2.5 py-0.5 rounded-full bg-[#AA8065] text-[11px] font-medium">
              {item.category}
            </span>
            {item.collaborationTag && (
              <span className="px-2.5 py-0.5 rounded-full bg-white/20 backdrop-blur-md text-[10.5px] text-[#F7F3EF]">
                {item.collaborationTag}
              </span>
            )}
          </div>
          <span className="block w-10 hairline-gold" />
          <h1 className="font-editorial text-[29px] font-bold leading-snug">{item.title}</h1>
        </div>
      </div>

      <div className="p-4 space-y-4">
        {/* Caption & Professional Attribution Card */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3.5">
          <p className="text-[13px] text-[#262124] leading-relaxed">{item.caption}</p>

          <div className="pt-3 border-t border-[#DFD2CB]/70 flex items-center justify-between gap-3">
            <div
              onClick={() =>
                pushScreen({
                  name: "brand_profile",
                  brandId: brand.id,
                  initialBranchId: activeBranch.id,
                })
              }
              className="flex items-center gap-3 cursor-pointer min-w-0"
            >
              <img
                src={brand.avatarUrl}
                alt={brand.name}
                className="w-12 h-12 rounded-xl object-cover border border-[#DFD2CB] shrink-0"
              />
              <div className="min-w-0">
                <div className="flex items-center gap-1.5">
                  <h2 className="text-[14px] font-semibold text-[#262124] truncate">
                    {brand.name}
                  </h2>
                </div>
                <p className="text-[11.5px] text-[#6E6268] truncate">
                  {brand.type === "makeup_artist"
                    ? "خبيرة مكياج مستقلة"
                    : `بيوتي سنتر (${brand.branches.length} فروع)`}{" "}
                  • {activeBranch.district}
                </p>
                <RatingStars rating={brand.rating} count={brand.reviewCount} />
              </div>
            </div>
            <Button
              size="sm"
              variant="outline"
              onClick={() =>
                pushScreen({
                  name: "brand_profile",
                  brandId: brand.id,
                  initialBranchId: activeBranch.id,
                })
              }
            >
              شوفي ملفها
            </Button>
          </div>

          {brand.phoneVerified && (
            <div className="flex items-center gap-2">
              <TrustBadge kind="phone" onClick={() => setTrustExplainBadge("phone")} />
            </div>
          )}
        </div>

        {/* Multi-Branch Selector when Associated Beauty Center has Multiple Branches */}
        {brand.branches.length > 1 && (
          <div className="p-3.5 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 space-y-2">
            <span className="text-[12px] font-semibold text-[#2B2028]">
              الفرع المرتبط بالسعر والتوافر:
            </span>
            <div className="flex gap-2 overflow-x-auto no-scrollbar">
              {brand.branches.map((br) => (
                <FilterChip
                  key={br.id}
                  label={br.district}
                  active={br.id === activeBranch.id}
                  onClick={() => setSelectedBranchId(br.id)}
                />
              ))}
            </div>
          </div>
        )}

        {/* Associated Bookable Service Card OR Neutral Fallback CTA (PRD FR-D08 & FR-D10) */}
        {linkedService && branchPrice !== undefined ? (
          <div className="relative p-4 rounded-[26px] bg-white border border-[#AA8065]/50 space-y-3 shadow-[0_14px_32px_rgba(170,128,101,0.16)] animate-rise">
            <div className="flex items-start justify-between gap-3">
              <div className="space-y-1">
                <span className="inline-flex items-center gap-1 text-[11px] font-semibold text-[#AA8065]">
                  <Sparkles className="w-3.5 h-3.5" />
                  الخدمة القابلة للحجز المرتبطة بهذه الإطلالة
                </span>
                <h3 className="text-[15px] font-semibold text-[#262124]">{linkedService.title}</h3>
                <p className="text-[12px] text-[#6E6268] leading-relaxed">
                  {linkedService.description}
                </p>
              </div>
              <div className="text-left shrink-0">
                <p className="text-[11px] text-[#6E6268]">تبدأ من</p>
                <p className="text-[17px] font-bold text-[#2B2028] tabular-nums">
                  {formatEgp(branchPrice)}
                </p>
                <p className="text-[11px] text-[#6E6268] tabular-nums">{branchDuration} دقيقة</p>
              </div>
            </div>

            <div className="flex flex-wrap gap-1.5 text-[11px] text-[#6E6268]">
              <span className="px-2.5 py-0.5 rounded-md bg-[#F7F3EF]">
                الفرع: {activeBranch.name}
              </span>
              {linkedService.allowsHomeService && activeBranch.supportsHomeService && (
                <span className="px-2.5 py-0.5 rounded-md bg-[#E9F3EE] text-[#2C6650]">
                  متاح بالفرع أو الانتقال لموقعكِ
                </span>
              )}
            </div>

            <Button
              fullWidth
              onClick={() =>
                pushScreen({
                  name: "booking_wizard",
                  brandId: brand.id,
                  preselectedServiceId: linkedService.id,
                  branchId: activeBranch.id,
                  sourcePortfolioId: item.id,
                })
              }
            >
              احجزي موعدك لهذه الخدمة
            </Button>
          </div>
        ) : (
          <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
            <div className="space-y-1">
              <span className="text-[11px] font-semibold text-[#AA8065]">
                عمل تحريري غير مرتبط بخدمة منفردة
              </span>
              <h3 className="text-[14.5px] font-semibold text-[#262124]">
                استعرضي خدمات «{brand.name}» المتاحة للحجز
              </h3>
              <p className="text-[12px] text-[#6E6268] leading-relaxed">
                هذه الإطلالة معروضة للإلهام الفني ولا ترتبط بباقة محددة تلقائياً. يمكنكِ استعراض جميع
                الخدمات والأسعار الفعلية في ملف الخبيرة.
              </p>
            </div>
            <Button
              variant="outline"
              fullWidth
              onClick={() =>
                pushScreen({
                  name: "brand_profile",
                  brandId: brand.id,
                  initialBranchId: activeBranch.id,
                })
              }
            >
              عرض الخدمات
            </Button>
          </div>
        )}

        {/* More Work from the Same Professional */}
        {moreFromBrand.length > 0 && (
          <section className="space-y-2.5 pt-2">
            <div className="flex items-center justify-between">
              <h3 className="text-[15px] font-semibold text-[#262124]">
                أعمال أخرى من {brand.name}
              </h3>
              <button
                type="button"
                onClick={() => pushScreen({ name: "brand_profile", brandId: brand.id })}
                className="text-[12px] font-medium text-[#AA8065]"
              >
                كل الأعمال ({moreFromBrand.length + 1})
              </button>
            </div>
            <div className="grid grid-cols-2 gap-2.5">
              {moreFromBrand.slice(0, 4).map((other) => (
                <button
                  key={other.id}
                  type="button"
                  onClick={() => pushScreen({ name: "portfolio_detail", portfolioId: other.id })}
                  className="relative h-40 rounded-2xl overflow-hidden text-right group"
                >
                  <img
                    src={other.imageUrl}
                    alt={other.title}
                    className="w-full h-full object-cover group-hover:scale-105 transition duration-500"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028]/85 via-transparent to-transparent" />
                  <div className="absolute bottom-2.5 right-2.5 left-2.5 text-white">
                    <p className="text-[12px] font-semibold truncate">{other.title}</p>
                    <p className="text-[10px] text-[#DFD2CB]">{other.category}</p>
                  </div>
                </button>
              ))}
            </div>
          </section>
        )}
      </div>

      {/* Sticky Bottom Action Bar */}
      <div className="sticky bottom-0 z-20 p-3.5 bg-white/95 backdrop-blur-md border-t border-[#DFD2CB] flex items-center justify-between gap-3">
        <div className="min-w-0">
          <p className="text-[11px] text-[#6E6268] truncate">{brand.name}</p>
          <p className="text-[13.5px] font-bold text-[#2B2028] tabular-nums">
            {linkedService && branchPrice !== undefined
              ? `تبدأ من ${formatEgp(branchPrice)}`
              : brand.priceRangeLabel}
          </p>
        </div>
        {linkedService ? (
          <Button
            onClick={() =>
              pushScreen({
                name: "booking_wizard",
                brandId: brand.id,
                preselectedServiceId: linkedService.id,
                branchId: activeBranch.id,
                sourcePortfolioId: item.id,
              })
            }
          >
            احجزي موعدك
          </Button>
        ) : (
          <Button
            variant="outline"
            onClick={() =>
              pushScreen({
                name: "brand_profile",
                brandId: brand.id,
                initialBranchId: activeBranch.id,
              })
            }
          >
            عرض الخدمات
          </Button>
        )}
      </div>
    </div>
  );
};

// 2. Search & Discovery Screen (Arabic Normalized + Filters)
export const ClientExploreScreen: React.FC<{
  initialCategory?: ServiceCategory;
}> = ({ initialCategory }) => {
  const {
    brands,
    services,
    portfolio,
    pushScreen,
    favoriteBrandIds,
    savedPortfolioIds,
    toggleFavoriteBrand,
    toggleSavePortfolioItem,
    uiMode,
    setUiMode,
  } = usePrototype();
  const [query, setQuery] = useState("");
  const [surfaceMode, setSurfaceMode] = useState<"looks" | "brands">("looks");
  const [typeTab, setTypeTab] = useState<"all" | "makeup_artist" | "beauty_center">("all");
  const [selectedCategory, setSelectedCategory] = useState<ServiceCategory | "all">(
    initialCategory || "all",
  );
  const [cityFilter, setCityFilter] = useState<string>("all");
  const [homeServiceOnly, setHomeServiceOnly] = useState(false);
  const [maxBudget, setMaxBudget] = useState<number>(20000);
  const [filterSheetOpen, setFilterSheetOpen] = useState(false);

  const filteredBrands = useMemo(() => {
    const normQ = normalizeArabic(query);
    return brands.filter((brand) => {
      if (typeTab !== "all" && brand.type !== typeTab) return false;
      if (
        cityFilter !== "all" &&
        !brand.city.includes(cityFilter) &&
        !brand.primaryDistrict.includes(cityFilter)
      ) {
        return false;
      }
      const brandServices = services.filter((s) => s.brandId === brand.id && s.active);
      if (
        selectedCategory !== "all" &&
        !brandServices.some((s) => s.category === selectedCategory)
      ) {
        return false;
      }
      if (homeServiceOnly && !brand.branches.some((br) => br.supportsHomeService)) {
        return false;
      }
      if (brandServices.length > 0 && !brandServices.some((s) => s.basePriceEgp <= maxBudget)) {
        return false;
      }
      if (!normQ) return true;
      const haystack = normalizeArabic(
        `${brand.name} ${brand.city} ${brand.primaryDistrict} ${brandServices
          .map((s) => `${s.title} ${s.category}`)
          .join(" ")}`,
      );
      return haystack.includes(normQ);
    });
  }, [brands, cityFilter, homeServiceOnly, maxBudget, query, selectedCategory, services, typeTab]);

  const activeFilterCount =
    (cityFilter !== "all" ? 1 : 0) + (homeServiceOnly ? 1 : 0) + (maxBudget < 20000 ? 1 : 0);

  const filteredLooks = useMemo(() => {
    const normQ = normalizeArabic(query);
    const brandIdsAllowed = new Set(filteredBrands.map((b) => b.id));
    return portfolio.filter((item) => {
      if (item.ownerType !== "brand" || !item.rightsApproved) return false;
      if (!brandIdsAllowed.has(item.ownerId)) return false;
      if (selectedCategory !== "all" && item.category !== selectedCategory) return false;
      if (!normQ) return true;
      const owner = brands.find((b) => b.id === item.ownerId);
      const hay = normalizeArabic(
        `${item.title} ${item.caption} ${item.category} ${owner?.name || ""} ${owner?.primaryDistrict || ""}`,
      );
      return hay.includes(normQ);
    });
  }, [brands, filteredBrands, portfolio, query, selectedCategory]);

  if (uiMode === "loading") return <LoadingSkeletonView label="جاري البحث في الإطلالات والخبراء..." />;
  if (uiMode === "error") return <ErrorStateView onRetry={() => setUiMode("normal")} />;

  return (
    <div className="pb-24">
      <AppBar title="البحث والاستكشاف البصري" subtitle="ابحثي بالإطلالة، الخبيرة، الخدمة، أو الحي" />
      {uiMode === "offline" && <OfflineNetworkBanner onReconnect={() => setUiMode("normal")} />}
      <div className="p-4 space-y-4">
        <SearchField
          value={query}
          onChange={setQuery}
          onOpenFilters={() => setFilterSheetOpen(true)}
          activeFilterCount={activeFilterCount}
        />

        <SegmentedTabs
          value={surfaceMode}
          onChange={(v) => setSurfaceMode(v as "looks" | "brands")}
          options={[
            { id: "looks", label: "الإطلالات والأعمال", count: filteredLooks.length },
            { id: "brands", label: "الخبيرات والمراكز", count: filteredBrands.length },
          ]}
        />

        {surfaceMode === "brands" && (
          <SegmentedTabs
            value={typeTab}
            onChange={(v) => setTypeTab(v as typeof typeTab)}
            options={[
              { id: "all", label: "الكل", count: brands.length },
              { id: "makeup_artist", label: "خبيرات مكياج" },
              { id: "beauty_center", label: "بيوتي سنتر" },
            ]}
          />
        )}

        <div className="flex items-center gap-2 overflow-x-auto no-scrollbar">
          <FilterChip
            label="كل التخصصات"
            active={selectedCategory === "all"}
            onClick={() => setSelectedCategory("all")}
          />
          {CATEGORIES.map((cat) => (
            <FilterChip
              key={cat}
              label={cat}
              active={selectedCategory === cat}
              onClick={() => setSelectedCategory(cat)}
            />
          ))}
        </div>

        {surfaceMode === "looks" ? (
          filteredLooks.length === 0 ? (
            <EmptyStateView
              title="لا توجد إطلالات مطابقة للبحث"
              description="جرّبي تعديل المنطقة أو التخصص لاستعراض أعمال أخرى."
              actionLabel="إعادة ضبط الفلاتر"
              onAction={() => {
                setQuery("");
                setSelectedCategory("all");
                setCityFilter("all");
                setHomeServiceOnly(false);
                setMaxBudget(20000);
              }}
            />
          ) : (
            <div className="grid grid-cols-2 gap-3">
              {filteredLooks.map((look) => {
                const owner = brands.find((b) => b.id === look.ownerId);
                const linkedSrv = look.linkedServiceId
                  ? services.find((s) => s.id === look.linkedServiceId && s.active)
                  : undefined;
                const saved = savedPortfolioIds.includes(look.id);
                return (
                  <div
                    key={look.id}
                    onClick={() => pushScreen({ name: "portfolio_detail", portfolioId: look.id })}
                    className="rounded-2xl bg-white border border-[#DFD2CB] overflow-hidden cursor-pointer hover:border-[#AA8065] transition"
                  >
                    <div className="relative h-44">
                      <img
                        src={look.imageUrl}
                        alt={look.title}
                        className="w-full h-full object-cover"
                      />
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          toggleSavePortfolioItem(look.id);
                        }}
                        className="absolute top-2.5 left-2.5 w-8 h-8 rounded-full bg-white/85 flex items-center justify-center text-[#2B2028]"
                      >
                        <Bookmark
                          className={`w-3.5 h-3.5 ${saved ? "fill-[#2B2028] text-[#2B2028]" : ""}`}
                        />
                      </button>
                      <span className="absolute bottom-2 right-2 px-2 py-0.5 rounded-full bg-[#2B2028]/80 text-white text-[10px]">
                        {look.category}
                      </span>
                    </div>
                    <div className="p-3 space-y-1">
                      <h4 className="text-[12.5px] font-semibold text-[#262124] truncate">
                        {look.title}
                      </h4>
                      <p className="text-[11px] text-[#6E6268] truncate">
                        {owner?.name} • {owner?.primaryDistrict}
                      </p>
                      <div className="pt-1 flex items-center justify-between text-[11px]">
                        <span className="font-semibold text-[#AA8065] tabular-nums">
                          {linkedSrv ? formatEgp(linkedSrv.basePriceEgp) : "عرض الخدمات"}
                        </span>
                        <span className="text-[#2B2028] font-medium">التفاصيل</span>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          )
        ) : filteredBrands.length === 0 ? (
          <EmptyStateView
            title="لا توجد نتائج مطابقة لفلاتر البحث"
            description="جرّبي تعديل المنطقة أو إلغاء فلتر الخدمة المنزلية لاستعراض خيارات أوسع."
            actionLabel="إعادة ضبط الفلاتر"
            onAction={() => {
              setQuery("");
              setTypeTab("all");
              setSelectedCategory("all");
              setCityFilter("all");
              setHomeServiceOnly(false);
              setMaxBudget(20000);
            }}
          />
        ) : (
          <div className="space-y-3.5">
            {filteredBrands.map((brand) => {
              const isFav = favoriteBrandIds.includes(brand.id);
              const brandServices = services.filter((s) => s.brandId === brand.id && s.active);
              return (
                <div
                  key={brand.id}
                  className="rounded-2xl bg-white border border-[#DFD2CB] overflow-hidden"
                >
                  <div className="relative h-44">
                    <img
                      src={brand.coverUrl}
                      alt={brand.name}
                      onClick={() => pushScreen({ name: "brand_profile", brandId: brand.id })}
                      className="w-full h-full object-cover cursor-pointer"
                    />
                    <button
                      type="button"
                      onClick={() => toggleFavoriteBrand(brand.id)}
                      className="absolute top-3 left-3 w-9 h-9 rounded-full bg-white/90 flex items-center justify-center"
                    >
                      <Heart
                        className={`w-4 h-4 ${isFav ? "fill-[#B88489] text-[#B88489]" : "text-[#2B2028]"}`}
                      />
                    </button>
                    {brand.featuredPromoted && (
                      <span className="absolute top-3 right-3 px-2.5 py-0.5 rounded-full bg-[#AA8065] text-white text-[10.5px] font-medium">
                        مُروَّج
                      </span>
                    )}
                    <div className="absolute bottom-3 right-3 flex items-center gap-1.5">
                      <span className="px-2.5 py-1 rounded-full bg-[#2B2028]/85 text-white text-[11px]">
                        {brand.type === "makeup_artist"
                          ? "خبيرة مكياج"
                          : `${brand.branches.length} فروع`}
                      </span>
                      {brand.branches.some((br) => br.supportsHomeService) && (
                        <span className="px-2.5 py-1 rounded-full bg-white/90 text-[#262124] text-[11px]">
                          متاح بالمنزل/الفندق
                        </span>
                      )}
                    </div>
                  </div>
                  <div className="p-4 space-y-3">
                    <div className="flex items-start justify-between gap-2">
                      <div>
                        <h3 className="text-[15.5px] font-semibold text-[#262124]">{brand.name}</h3>
                        <p className="text-[12px] text-[#6E6268] mt-0.5">
                          {brand.primaryDistrict} • {brand.city}
                        </p>
                      </div>
                      <RatingStars rating={brand.rating} count={brand.reviewCount} />
                    </div>

                    <div className="flex flex-wrap gap-1.5">
                      {brandServices.slice(0, 2).map((srv) => (
                        <span
                          key={srv.id}
                          className="px-2.5 py-1 rounded-lg bg-[#F7F3EF] text-[11.5px] text-[#262124] tabular-nums"
                        >
                          {srv.title} • {formatEgp(srv.basePriceEgp)}
                        </span>
                      ))}
                    </div>

                    <div className="pt-2 border-t border-[#DFD2CB]/60 flex items-center justify-between">
                      <span className="text-[12px] text-[#6E6268] tabular-nums">
                        النطاق: {brand.priceRangeLabel}
                      </span>
                      <Button
                        size="sm"
                        onClick={() => pushScreen({ name: "brand_profile", brandId: brand.id })}
                      >
                        عرض الأعمال والحجز
                      </Button>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      <BottomSheet
        open={filterSheetOpen}
        onClose={() => setFilterSheetOpen(false)}
        title="تصفية نتائج البحث"
        subtitle="التوافر الزمني الدقيق يُفحص لحظياً داخل خطوة الحجز"
      >
        <div className="space-y-4">
          <div className="space-y-2">
            <p className="text-[12.5px] font-semibold text-[#262124]">المدينة / المنطقة</p>
            <div className="flex flex-wrap gap-2">
              {[
                "all",
                "التجمع الخامس",
                "مدينة نصر",
                "مصر الجديدة",
                "الشيخ زايد",
                "الزمالك",
                "المعادي",
                "الإسكندرية",
              ].map((c) => (
                <FilterChip
                  key={c}
                  label={c === "all" ? "كل المناطق" : c}
                  active={cityFilter === c}
                  onClick={() => setCityFilter(c)}
                />
              ))}
            </div>
          </div>

          <label className="flex items-center justify-between p-3.5 rounded-xl bg-white border border-[#DFD2CB] cursor-pointer">
            <div>
              <p className="text-[13px] font-medium text-[#262124]">
                خدمة في عنوان العميلة / الفندق
              </p>
              <p className="text-[11px] text-[#6E6268]">
                إظهار البراندات التي توفر انتقالاً خارجياً فقط
              </p>
            </div>
            <input
              type="checkbox"
              checked={homeServiceOnly}
              onChange={(e) => setHomeServiceOnly(e.target.checked)}
              className="w-4 h-4 accent-[#2B2028]"
            />
          </label>

          <div className="space-y-2">
            <div className="flex items-center justify-between text-[12.5px]">
              <span className="font-semibold text-[#262124]">الحد الأقصى لبداية الخدمة</span>
              <span className="font-semibold text-[#AA8065] tabular-nums">
                {formatEgp(maxBudget)}
              </span>
            </div>
            <input
              type="range"
              min={2000}
              max={20000}
              step={1000}
              value={maxBudget}
              onChange={(e) => setMaxBudget(Number(e.target.value))}
              className="w-full accent-[#2B2028]"
            />
          </div>

          <Button fullWidth onClick={() => setFilterSheetOpen(false)}>
            تطبيق الفلاتر ({filteredBrands.length} براند)
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};

// 3. Branded Business Profile Mini-Destination (No Competitor Ads! Dynamic Branch Selector!)
export const BrandProfileScreen: React.FC<{
  brandId: string;
  initialBranchId?: string;
}> = ({ brandId, initialBranchId }) => {
  const {
    brands,
    services,
    portfolio,
    serviceReviews,
    favoriteBrandIds,
    toggleFavoriteBrand,
    getServicePriceForBranch,
    getServiceDurationForBranch,
    popScreen,
    pushScreen,
    setReportSheetTarget,
    setTrustExplainBadge,
    showToast,
  } = usePrototype();

  const brand = brands.find((b) => b.id === brandId) || brands[0];
  const [selectedBranchId, setSelectedBranchId] = useState(initialBranchId || brand.branches[0].id);
  const [tab, setTab] = useState<"services" | "portfolio" | "reviews" | "branches">("services");
  const [lightboxItem, setLightboxItem] = useState<PortfolioItem | null>(null);
  const [shareSheetOpen, setShareSheetOpen] = useState(false);

  const activeBranch = brand.branches.find((br) => br.id === selectedBranchId) || brand.branches[0];
  const brandServices = services.filter((s) => s.brandId === brand.id && s.active);
  const brandPortfolio = portfolio.filter(
    (p) => p.ownerType === "brand" && p.ownerId === brand.id && p.rightsApproved,
  );
  const reviews = serviceReviews.filter((r) => r.brandId === brand.id);
  const isFav = favoriteBrandIds.includes(brand.id);

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      {/* Editorial Cover & Brand Emblem */}
      <div className="relative h-64 w-full">
        <img src={brand.coverUrl} alt={brand.name} className="w-full h-full object-cover" />
        <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028] via-[#2B2028]/35 to-black/25" />

        <div className="absolute top-3 right-4 left-4 flex items-center justify-between">
          <button
            type="button"
            onClick={popScreen}
            className="px-3.5 py-2 rounded-full bg-white/85 backdrop-blur-md text-[12px] font-medium text-[#2B2028]"
          >
            رجوع
          </button>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => setShareSheetOpen(true)}
              aria-label="مشاركة البراند"
              className="w-9 h-9 rounded-full bg-white/85 backdrop-blur-md flex items-center justify-center text-[#2B2028]"
            >
              <Share2 className="w-4 h-4" />
            </button>
            <button
              type="button"
              onClick={() => toggleFavoriteBrand(brand.id)}
              aria-label="المفضلة"
              className="w-9 h-9 rounded-full bg-white/85 backdrop-blur-md flex items-center justify-center text-[#2B2028]"
            >
              <Heart className={`w-4 h-4 ${isFav ? "fill-[#B88489] text-[#B88489]" : ""}`} />
            </button>
          </div>
        </div>

        <div className="absolute bottom-4 right-4 left-4 flex items-end gap-3.5 text-white">
          <img
            src={brand.avatarUrl}
            alt={brand.name}
            className="w-16 h-16 rounded-2xl object-cover border-2 border-[#F7F3EF] shrink-0 shadow-lg"
          />
          <div className="min-w-0 flex-1">
            <p className="font-wordmark text-[11px] tracking-[0.2em] text-[#DFD2CB] uppercase">
              {brand.englishSubtitle}
            </p>
            <h1 className="font-editorial text-[24px] font-bold leading-tight truncate">
              {brand.name}
            </h1>
            <div className="flex items-center gap-2 text-[11.5px] text-[#DFD2CB] mt-0.5">
              <span>{activeBranch.district}</span>
              <span>•</span>
              <span className="inline-flex items-center gap-1 text-white">
                <Star className="w-3.5 h-3.5 fill-[#AA8065] text-[#AA8065]" />
                {brand.rating.toFixed(1)} ({brand.reviewCount} تقييم خدمة موثق)
              </span>
            </div>
          </div>
        </div>
      </div>

      <div className="p-4 space-y-4">
        {/* Bio & Trust */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <p className="text-[13px] text-[#262124] leading-relaxed">{brand.bio}</p>
          <div className="flex flex-wrap items-center gap-2">
            {brand.phoneVerified && (
              <TrustBadge kind="phone" onClick={() => setTrustExplainBadge("phone")} />
            )}
            <span className="px-2.5 py-1 rounded-full bg-[#F7F3EF] text-[11px] text-[#6E6268]">
              مساحة البراند المستقلة — بدون إعلانات منافسين
            </span>
          </div>
        </div>

        {/* Branch Selector (Critical for Multi-branch Beauty Center pricing!) */}
        {brand.branches.length > 1 && (
          <div className="p-3.5 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 space-y-2">
            <div className="flex items-center justify-between">
              <span className="text-[12px] font-semibold text-[#2B2028]">
                اختاري الفرع لعرض أسعاره وساعات عمله بدقة:
              </span>
              <span className="text-[11px] text-[#AA8065]">{brand.branches.length} فروع</span>
            </div>
            <div className="flex gap-2 overflow-x-auto no-scrollbar">
              {brand.branches.map((br) => (
                <FilterChip
                  key={br.id}
                  label={br.district}
                  active={br.id === activeBranch.id}
                  onClick={() => {
                    setSelectedBranchId(br.id);
                    showToast(`تم تحديث الأسعار والتوافر لـ ${br.name}`, "plum");
                  }}
                />
              ))}
            </div>
            <p className="text-[11.5px] text-[#6E6268]">
              {activeBranch.address} • {activeBranch.workingHours}
            </p>
          </div>
        )}

        {/* Brand Destination Sections */}
        <SegmentedTabs
          value={tab}
          onChange={(v) => setTab(v as typeof tab)}
          options={[
            { id: "services", label: "الخدمات", count: brandServices.length },
            { id: "portfolio", label: "الأعمال", count: brandPortfolio.length },
            { id: "reviews", label: "التقييمات", count: reviews.length },
            { id: "branches", label: "الفروع" },
          ]}
        />

        {tab === "services" && (
          <div className="space-y-3">
            {brandServices.map((srv) => {
              const branchPrice = getServicePriceForBranch(srv, activeBranch.id);
              const branchDuration = getServiceDurationForBranch(srv, activeBranch.id);
              return (
                <div
                  key={srv.id}
                  className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3"
                >
                  <div className="flex items-start justify-between gap-3">
                    <div className="space-y-1">
                      <span className="text-[11px] font-medium text-[#AA8065]">{srv.category}</span>
                      <h3 className="text-[15px] font-semibold text-[#262124]">{srv.title}</h3>
                    </div>
                    <div className="text-left shrink-0">
                      <p className="text-[16px] font-bold text-[#2B2028] tabular-nums">
                        {formatEgp(branchPrice)}
                      </p>
                      <p className="text-[11px] text-[#6E6268] tabular-nums">
                        {branchDuration} دقيقة
                      </p>
                    </div>
                  </div>
                  <p className="text-[12.5px] text-[#6E6268] leading-relaxed">{srv.description}</p>
                  <div className="pt-2 border-t border-[#DFD2CB]/60 flex items-center justify-between gap-2">
                    <div className="flex flex-wrap gap-1.5 text-[11px] text-[#6E6268]">
                      <span className="px-2 py-0.5 rounded-md bg-[#F7F3EF]">
                        {srv.depositRequiredEgp > 0
                          ? `عربون ${formatEgp(srv.depositRequiredEgp)}`
                          : "بدون عربون"}
                      </span>
                      {srv.allowsHomeService && activeBranch.supportsHomeService && (
                        <span className="px-2 py-0.5 rounded-md bg-[#F7F3EF]">
                          متاح بالفرع أو عنوانك
                        </span>
                      )}
                    </div>
                    <Button
                      size="sm"
                      onClick={() =>
                        pushScreen({
                          name: "booking_wizard",
                          brandId: brand.id,
                          preselectedServiceId: srv.id,
                          branchId: activeBranch.id,
                        })
                      }
                    >
                      احجزي موعدك
                    </Button>
                  </div>
                </div>
              );
            })}
          </div>
        )}

        {tab === "portfolio" && (
          <div className="grid grid-cols-2 gap-2.5">
            {brandPortfolio.map((item, idx) => (
              <button
                key={item.id}
                type="button"
                onClick={() => pushScreen({ name: "portfolio_detail", portfolioId: item.id })}
                className={`relative rounded-2xl overflow-hidden text-right group ${
                  idx === 0 ? "col-span-2 h-60" : "h-48"
                }`}
              >
                <img
                  src={item.imageUrl}
                  alt={item.title}
                  className="w-full h-full object-cover group-hover:scale-105 transition duration-500"
                />
                <div className="absolute inset-0 bg-gradient-to-t from-[#2B2028]/85 via-transparent to-transparent" />
                <div className="absolute bottom-3 right-3 left-3 text-white">
                  <p className="text-[13px] font-semibold">{item.title}</p>
                  <p className="text-[11px] text-[#DFD2CB]">
                    {item.category} • افتحي تفاصيل الإطلالة والخدمة
                  </p>
                </div>
              </button>
            ))}
          </div>
        )}

        {tab === "reviews" && (
          <div className="space-y-3">
            <div className="p-3.5 rounded-xl bg-[#E9F3EE] text-[#2C6650] text-[12px] flex items-center gap-2">
              <ShieldCheck className="w-4 h-4 shrink-0" />
              <span>
                تُقبل التقييمات فقط من الحجوزات المكتملة فعلياً عبر التطبيق (منفصلة عن تقييمات
                التعاونات).
              </span>
            </div>
            {reviews.map((rev) => (
              <div
                key={rev.id}
                className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5"
              >
                <div className="flex items-start justify-between">
                  <div>
                    <div className="flex items-center gap-2">
                      <p className="text-[13.5px] font-semibold text-[#262124]">{rev.clientName}</p>
                      {rev.verifiedInApp && (
                        <span className="px-2 py-0.5 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[10px] font-medium">
                          حجز موثق
                        </span>
                      )}
                    </div>
                    <p className="text-[11px] text-[#6E6268]">
                      {rev.serviceTitle} • {rev.branchName}
                    </p>
                  </div>
                  <div className="flex items-center gap-2">
                    <RatingStars rating={rev.rating} />
                    <button
                      type="button"
                      aria-label="إبلاغ عن تقييم"
                      onClick={() =>
                        setReportSheetTarget({ label: `تقييم ${rev.clientName}`, type: "review" })
                      }
                      className="text-[#6E6268] hover:text-[#9B3737]"
                    >
                      <Flag className="w-3.5 h-3.5" />
                    </button>
                  </div>
                </div>
                <p className="text-[13px] text-[#262124] leading-relaxed">{rev.comment}</p>
                {rev.brandReply && (
                  <div className="p-3 rounded-xl bg-[#F7F3EF] border-r-2 border-[#AA8065] text-[12px] text-[#6E6268]">
                    <strong className="text-[#2B2028]">رد البراند: </strong>
                    {rev.brandReply}
                  </div>
                )}
              </div>
            ))}
          </div>
        )}

        {tab === "branches" && (
          <div className="space-y-3">
            {brand.branches.map((br) => (
              <div
                key={br.id}
                className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2"
              >
                <h4 className="text-[14.5px] font-semibold text-[#262124]">{br.name}</h4>
                <p className="text-[12.5px] text-[#6E6268]">{br.address}</p>
                <p className="text-[12px] text-[#AA8065]">{br.workingHours}</p>
                {br.supportsHomeService && (
                  <p className="text-[11.5px] text-[#2C6650]">
                    يدعم الانتقال لعنوان العميلة في: {br.homeZones.map((z) => z.zone).join("، ")}
                  </p>
                )}
              </div>
            ))}

            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <h4 className="text-[14px] font-semibold text-[#262124]">استفسار يدوي عبر واتساب</h4>
              <p className="text-[12px] text-[#6E6268]">
                يفتح تطبيق واتساب على هاتفكِ برسالة جاهزة دون إرسال آلي. لحماية حقوقكِ وموعدك، أكملي
                الحجز دائماً داخل التطبيق.
              </p>
              <Button
                variant="outline"
                fullWidth
                icon={<MessageCircle className="w-4 h-4" />}
                onClick={() =>
                  showToast(
                    `تم تحضير رسالة واتساب يدوية إلى ${brand.name} (${brand.whatsappNumber})`,
                    "plum",
                  )
                }
              >
                فتح واتساب للاستفسار
              </Button>
            </div>
          </div>
        )}
      </div>

      {/* Sticky Primary Booking Bar */}
      <div className="sticky bottom-0 z-20 p-3.5 bg-white/95 backdrop-blur-md border-t border-[#DFD2CB] flex items-center justify-between gap-3">
        <div>
          <p className="text-[11px] text-[#6E6268]">الفرع المحدد: {activeBranch.district}</p>
          <p className="text-[13.5px] font-semibold text-[#2B2028] tabular-nums">
            {brand.priceRangeLabel}
          </p>
        </div>
        <Button
          onClick={() =>
            pushScreen({
              name: "booking_wizard",
              brandId: brand.id,
              branchId: activeBranch.id,
            })
          }
        >
          احجزي موعدك الآن
        </Button>
      </div>

      <PortfolioLightbox
        item={lightboxItem}
        linkedService={
          lightboxItem?.linkedServiceId
            ? services.find((s) => s.id === lightboxItem.linkedServiceId)
            : undefined
        }
        onClose={() => setLightboxItem(null)}
        onBookService={(srvId) =>
          pushScreen({
            name: "booking_wizard",
            brandId: brand.id,
            preselectedServiceId: srvId,
            branchId: activeBranch.id,
          })
        }
      />

      <BottomSheet
        open={shareSheetOpen}
        onClose={() => setShareSheetOpen(false)}
        title="مشاركة ملف البراند داخل Android"
        subtitle="Android App Link — يفتح داخل التطبيق مباشرة دون صفحة ويب عامة"
      >
        <div className="space-y-3.5">
          <div
            className="p-3.5 rounded-xl bg-white border border-[#DFD2CB] flex items-center justify-between gap-2"
            dir="ltr"
          >
            <span className="text-[12px] text-[#262124] truncate">
              app://beautystudio.eg/brand/{brand.slug}
            </span>
            <button
              type="button"
              onClick={() => {
                setShareSheetOpen(false);
                showToast("تم نسخ رابط التطبيق الذكي لمشاركته مع صديقاتك", "success");
              }}
              className="px-2.5 py-1.5 rounded-lg bg-[#2B2028] text-white text-[11px] flex items-center gap-1 shrink-0"
            >
              <Copy className="w-3.5 h-3.5" /> نسخ
            </button>
          </div>
          <p className="text-[12px] text-[#6E6268] leading-relaxed">
            إذا كان التطبيق مثبتاً يفتح ملف «{brand.name}» فوراً؛ وإلا يوجه المستلمة لتثبيت تطبيق
            Android دون كشف بيانات على الويب.
          </p>
        </div>
      </BottomSheet>
    </div>
  );
};

// 4. Complete Client Multi-Service Booking Journey (Steps 1..4 + Guest Return!)
export const ClientBookingWizardScreen: React.FC<{
  brandId: string;
  preselectedServiceId?: string;
  branchId?: string;
  sourcePortfolioId?: string;
  rebookFromBookingId?: string;
}> = ({ brandId, preselectedServiceId, branchId, sourcePortfolioId, rebookFromBookingId }) => {
  const {
    activeRole,
    brands,
    services,
    bookings,
    getServicePriceForBranch,
    getServiceDurationForBranch,
    pendingBookingDraft,
    setPendingBookingDraft,
    requireAuthOrContinue,
    createClientBooking,
    popScreen,
    pushScreen,
  } = usePrototype();

  const brand = brands.find((b) => b.id === brandId) || brands[0];
  const rebookSourceBooking = rebookFromBookingId
    ? bookings.find((b) => b.id === rebookFromBookingId)
    : undefined;
  const [selectedBranchId, setSelectedBranchId] = useState(
    pendingBookingDraft?.branchId || branchId || brand.branches[0].id,
  );
  const activeBranch = brand.branches.find((br) => br.id === selectedBranchId) || brand.branches[0];
  const brandServices = services.filter((s) => s.brandId === brand.id && s.active);

  const [step, setStep] = useState<1 | 2 | 3>(pendingBookingDraft ? 3 : 1);
  const [quantities, setQuantities] = useState<Record<string, number>>(() => {
    if (pendingBookingDraft) {
      const map: Record<string, number> = {};
      pendingBookingDraft.items.forEach((it) => {
        map[it.serviceId] = it.units;
      });
      return map;
    }
    const initialId = preselectedServiceId || brandServices[0]?.id;
    return initialId ? { [initialId]: 1 } : {};
  });

  const [locationType, setLocationType] = useState<ExecutionLocationType>(
    pendingBookingDraft?.locationType || "in_branch",
  );
  const [selectedZone, setSelectedZone] = useState(
    pendingBookingDraft?.clientZone || activeBranch.homeZones[0]?.zone || "",
  );
  const [clientAddress, setClientAddress] = useState(pendingBookingDraft?.clientAddress || "");
  const [selectedDate, setSelectedDate] = useState(
    AVAILABLE_DATES.find((d) => d.iso === pendingBookingDraft?.dateIso) || AVAILABLE_DATES[2],
  );
  const [selectedTime, setSelectedTime] = useState(pendingBookingDraft?.timeSlot || "٠٢:٣٠ م");
  const [notes, setNotes] = useState("");
  const [reverifiedNotice] = useState<boolean>(Boolean(pendingBookingDraft));

  const selectedItems: BookingLineItem[] = brandServices
    .filter((s) => (quantities[s.id] || 0) > 0)
    .map((s) => ({
      serviceId: s.id,
      title: s.title,
      unitPriceEgp: getServicePriceForBranch(s, activeBranch.id),
      units: quantities[s.id],
      durationMin: getServiceDurationForBranch(s, activeBranch.id),
    }));

  const allAllowHome =
    activeBranch.supportsHomeService &&
    selectedItems.every((it) => {
      const srv = brandServices.find((s) => s.id === it.serviceId);
      return srv?.allowsHomeService;
    });

  const effectiveLocationType = allAllowHome ? locationType : "in_branch";
  const zoneFee =
    effectiveLocationType === "client_home"
      ? activeBranch.homeZones.find((z) => z.zone === selectedZone)?.feeEgp || 600
      : 0;
  const subtotal = selectedItems.reduce((sum, it) => sum + it.unitPriceEgp * it.units, 0);
  const total = subtotal + zoneFee;
  const totalDeposit = selectedItems.reduce((sum, it) => {
    const srv = brandServices.find((s) => s.id === it.serviceId);
    return sum + (srv?.depositRequiredEgp || 0) * it.units;
  }, 0);
  const totalDuration = selectedItems.reduce((sum, it) => sum + it.durationMin * it.units, 0);

  const updateQty = (srvId: string, delta: number, maxUnits: number) => {
    setQuantities((prev) => {
      const curr = prev[srvId] || 0;
      const next = Math.max(0, Math.min(maxUnits, curr + delta));
      return { ...prev, [srvId]: next };
    });
  };

  const buildDraft = () => ({
    brandId: brand.id,
    branchId: activeBranch.id,
    items: selectedItems,
    locationType: effectiveLocationType,
    clientZone: selectedZone,
    clientAddress,
    dateIso: selectedDate.iso,
    dateLabel: selectedDate.label,
    timeSlot: selectedTime,
    originSource: rebookSourceBooking
      ? ("RETURNING_CLIENT" as const)
      : ("MARKETPLACE_DISCOVERY" as const),
    sourcePortfolioId: pendingBookingDraft?.sourcePortfolioId || sourcePortfolioId,
  });

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-24">
      <AppBar
        title={rebookSourceBooking ? `إعادة حجز — ${brand.name}` : `حجز موعد — ${brand.name}`}
        subtitle={`الخطوة ${step} من ٣`}
        onBack={() => {
          if (step > 1) setStep((step - 1) as 1 | 2);
          else popScreen();
        }}
      />

      {/* Rebooking Live Recalculation Safeguard Banner (FR-RT01 / AT-51) */}
      {rebookSourceBooking && (
        <div className="mx-4 mt-3 p-3.5 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/40 space-y-1.5">
          <div className="flex items-center justify-between gap-2">
            <span className="inline-flex items-center gap-1.5 text-[11.5px] font-semibold text-[#2B2028]">
              <RefreshCw className="w-3.5 h-3.5 text-[#AA8065]" />
              إعادة حجز من الموعد السابق ({rebookSourceBooking.code})
            </span>
            <span className="px-2 py-0.5 rounded-full bg-white text-[10px] font-medium text-[#2C6650]">
              عميلة عائدة • ٠٪ عمولة
            </span>
          </div>
          <p className="text-[11px] text-[#262124] leading-relaxed">
            تم إعادة فحص كتالوج الفرع الحالي ({activeBranch.district}) لجلب{" "}
            <strong>الأسعار والمدة وسياسة الإلغاء المحدّثة</strong>. لا نفترض بقاء موعدكِ السابق متاحاً ولا
            ننسخ حالة العربون السابقة تلقائياً.
          </p>
        </div>
      )}

      {/* Progress Stepper */}
      <div className="px-4 pt-3 flex items-center gap-2">
        {[
          { n: 1, label: "الخدمات والأفراد" },
          { n: 2, label: "المكان والموعد" },
          { n: 3, label: "المراجعة والسياسة" },
        ].map((s) => (
          <div key={s.n} className="flex-1 space-y-1">
            <div
              className={`h-1.5 rounded-full transition-colors ${
                step >= s.n ? "bg-[#2B2028]" : "bg-[#DFD2CB]"
              }`}
            />
            <p
              className={`text-[11px] ${step === s.n ? "font-semibold text-[#2B2028]" : "text-[#6E6268]"}`}
            >
              {s.n}. {s.label}
            </p>
          </div>
        ))}
      </div>

      <div className="p-4 space-y-4">
        {step === 1 && (
          <>
            {brand.branches.length > 1 && (
              <div className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-2">
                <label className="text-[12px] font-semibold text-[#262124]">الفرع المختار</label>
                <div className="flex gap-2 overflow-x-auto no-scrollbar">
                  {brand.branches.map((br) => (
                    <FilterChip
                      key={br.id}
                      label={br.district}
                      active={br.id === activeBranch.id}
                      onClick={() => setSelectedBranchId(br.id)}
                    />
                  ))}
                </div>
              </div>
            )}

            <div className="space-y-2.5">
              <p className="text-[13px] font-semibold text-[#262124]">
                اختاري خدمة أو أكثر وحددي عدد الأفراد (مثلاً عروس + وصيفات):
              </p>
              {brandServices.map((srv) => {
                const qty = quantities[srv.id] || 0;
                const price = getServicePriceForBranch(srv, activeBranch.id);
                return (
                  <div
                    key={srv.id}
                    className={`p-4 rounded-2xl border transition space-y-2.5 ${
                      qty > 0 ? "bg-white border-[#2B2028] shadow-xs" : "bg-white border-[#DFD2CB]"
                    }`}
                  >
                    <div className="flex items-start justify-between gap-2">
                      <div>
                        <h4 className="text-[14px] font-semibold text-[#262124]">{srv.title}</h4>
                        <p className="text-[11.5px] text-[#6E6268] mt-0.5">{srv.description}</p>
                      </div>
                      <p className="text-[14.5px] font-bold text-[#2B2028] tabular-nums shrink-0">
                        {formatEgp(price)}
                      </p>
                    </div>

                    <div className="flex items-center justify-between pt-2 border-t border-[#DFD2CB]/60">
                      <span className="text-[11.5px] text-[#6E6268] tabular-nums">
                        المدة للفرد: {getServiceDurationForBranch(srv, activeBranch.id)} دقيقة (حد
                        أقصى {srv.maxUnitsPerSlot})
                      </span>
                      <div className="flex items-center gap-2.5">
                        <button
                          type="button"
                          onClick={() => updateQty(srv.id, -1, srv.maxUnitsPerSlot)}
                          className="w-8 h-8 rounded-full bg-[#F7F3EF] border border-[#DFD2CB] flex items-center justify-center text-[#2B2028]"
                        >
                          <Minus className="w-3.5 h-3.5" />
                        </button>
                        <span className="w-6 text-center text-[14px] font-semibold tabular-nums">
                          {qty}
                        </span>
                        <button
                          type="button"
                          onClick={() => updateQty(srv.id, 1, srv.maxUnitsPerSlot)}
                          className="w-8 h-8 rounded-full bg-[#2B2028] text-white flex items-center justify-center"
                        >
                          <Plus className="w-3.5 h-3.5" />
                        </button>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>

            <Button fullWidth disabled={selectedItems.length === 0} onClick={() => setStep(2)}>
              متابعة لاختيار المكان والموعد ({formatEgp(subtotal)})
            </Button>
          </>
        )}

        {step === 2 && (
          <>
            {/* Location Choice */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <h3 className="text-[14.5px] font-semibold text-[#262124]">مكان تنفيذ الخدمة</h3>
              <div className="grid grid-cols-2 gap-2.5">
                <button
                  type="button"
                  onClick={() => setLocationType("in_branch")}
                  className={`p-3 rounded-xl border text-right space-y-1 ${
                    effectiveLocationType === "in_branch"
                      ? "bg-[#2B2028] text-white border-[#2B2028]"
                      : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                  }`}
                >
                  <MapPin className="w-4 h-4" />
                  <p className="text-[13px] font-semibold">داخل الفرع / الأتيليه</p>
                  <p className="text-[11px] opacity-80">{activeBranch.district}</p>
                </button>

                <button
                  type="button"
                  disabled={!allAllowHome}
                  onClick={() => setLocationType("client_home")}
                  className={`p-3 rounded-xl border text-right space-y-1 ${
                    !allAllowHome
                      ? "opacity-45 cursor-not-allowed bg-[#EDE5E0] border-[#DFD2CB]"
                      : effectiveLocationType === "client_home"
                        ? "bg-[#2B2028] text-white border-[#2B2028]"
                        : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                  }`}
                >
                  <Home className="w-4 h-4" />
                  <p className="text-[13px] font-semibold">في عنوانكِ / الفندق</p>
                  <p className="text-[11px] opacity-80">
                    {allAllowHome ? "تُضاف رسوم انتقال المنطقة" : "غير متاح لهذه الخدمة"}
                  </p>
                </button>
              </div>

              {effectiveLocationType === "client_home" && (
                <div className="space-y-3 pt-2 border-t border-[#DFD2CB]/60">
                  <div className="space-y-1">
                    <label className="text-[12px] font-medium text-[#262124]">
                      منطقة التغطية ورسوم الانتقال
                    </label>
                    <select
                      value={selectedZone}
                      onChange={(e) => setSelectedZone(e.target.value)}
                      className="w-full min-h-[44px] px-3 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
                    >
                      {activeBranch.homeZones.map((z) => (
                        <option key={z.zone} value={z.zone}>
                          {z.zone} (+{formatEgp(z.feeEgp)})
                        </option>
                      ))}
                    </select>
                  </div>
                  <div className="space-y-1">
                    <label className="text-[12px] font-medium text-[#262124]">
                      العنوان التفصيلي أو اسم الفندق ورقم الغرفة
                    </label>
                    <input
                      type="text"
                      value={clientAddress}
                      onChange={(e) => setClientAddress(e.target.value)}
                      placeholder="مثال: فندق ماريوت الزمالك، جناح ٢٠٢"
                      className="w-full min-h-[44px] px-3.5 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB] text-[13px]"
                    />
                  </div>
                </div>
              )}
            </div>

            {/* Date & Time Slot Selector */}
            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <h3 className="text-[14.5px] font-semibold text-[#262124]">اختاري اليوم المتاح</h3>
              <div className="flex gap-2 overflow-x-auto no-scrollbar">
                {AVAILABLE_DATES.map((d) => {
                  const active = d.iso === selectedDate.iso;
                  return (
                    <button
                      key={d.iso}
                      type="button"
                      onClick={() => setSelectedDate(d)}
                      className={`min-w-[74px] p-2.5 rounded-xl border text-center transition ${
                        active
                          ? "bg-[#2B2028] text-white border-[#2B2028]"
                          : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                      }`}
                    >
                      <p className="text-[11px] opacity-80">{d.shortDay}</p>
                      <p className="text-[17px] font-bold tabular-nums">{d.dayNum}</p>
                      <p className="text-[10px] opacity-75">نوفمبر</p>
                    </button>
                  );
                })}
              </div>

              <h4 className="text-[13px] font-semibold text-[#262124] pt-2">
                المواعيد المتاحة حسب سعة الموارد ({totalDuration} دقيقة إجمالية)
              </h4>
              <div className="grid grid-cols-3 gap-2">
                {TIME_SLOTS.map((slot) => (
                  <button
                    key={slot.time}
                    type="button"
                    disabled={slot.busy}
                    onClick={() => setSelectedTime(slot.time)}
                    className={`min-h-[44px] px-2 rounded-xl border text-[12.5px] font-medium tabular-nums transition ${
                      slot.busy
                        ? "bg-[#EDE5E0] text-[#6E6268]/60 border-transparent line-through cursor-not-allowed"
                        : selectedTime === slot.time
                          ? "bg-[#AA8065] text-white border-[#AA8065]"
                          : "bg-[#F7F3EF] text-[#262124] border-[#DFD2CB]"
                    }`}
                  >
                    {slot.time}
                  </button>
                ))}
              </div>
            </div>

            <Button
              fullWidth
              disabled={effectiveLocationType === "client_home" && clientAddress.trim().length < 5}
              onClick={() => setStep(3)}
            >
              مراجعة تفاصيل الحجز والسياسة
            </Button>
          </>
        )}

        {step === 3 && (
          <>
            {reverifiedNotice && activeRole !== "guest" && (
              <div className="p-3.5 rounded-2xl bg-[#E9F3EE] border border-[#2C6650]/25 text-[#2C6650] text-[12.5px] flex items-start gap-2.5">
                <CheckCircle2 className="w-4 h-4 shrink-0 mt-0.5" />
                <span>
                  تم توثيق حسابكِ وإعادة التحقق الذري من إتاحة الموعد والسعر بنجاح. يمكنكِ إرسال الحجز
                  الآن.
                </span>
              </div>
            )}

            <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
              <h3 className="text-[15px] font-semibold text-[#262124]">
                ملخص الخدمة والسعر النهائي
              </h3>
              <div className="space-y-2 text-[13px]">
                {selectedItems.map((it) => (
                  <div key={it.serviceId} className="flex items-center justify-between">
                    <span>
                      {it.title} <strong className="text-[#AA8065]">× {it.units}</strong>
                    </span>
                    <span className="font-semibold tabular-nums">
                      {formatEgp(it.unitPriceEgp * it.units)}
                    </span>
                  </div>
                ))}
                {effectiveLocationType === "client_home" && (
                  <div className="flex items-center justify-between text-[#6E6268]">
                    <span>رسوم الانتقال ({selectedZone})</span>
                    <span className="tabular-nums">{formatEgp(zoneFee)}</span>
                  </div>
                )}
                <div className="pt-2.5 border-t border-[#DFD2CB] flex items-center justify-between text-[15px] font-bold text-[#2B2028]">
                  <span>الإجمالي المستحق</span>
                  <span className="tabular-nums">{formatEgp(total)}</span>
                </div>
              </div>

              <div className="p-3 rounded-xl bg-[#F7F3EF] text-[12px] text-[#262124] space-y-1">
                <p>
                  <strong>الموعد:</strong> {selectedDate.label} • الساعة {selectedTime}
                </p>
                <p>
                  <strong>المكان:</strong>{" "}
                  {effectiveLocationType === "in_branch"
                    ? activeBranch.name
                    : `${selectedZone} — ${clientAddress}`}
                </p>
              </div>
            </div>

            {/* Deposit & External Payment Policy */}
            <div className="p-4 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 space-y-2">
              <div className="flex items-center justify-between">
                <span className="text-[13px] font-semibold text-[#2B2028]">
                  متطلبات العربون وسياسة الإلغاء
                </span>
                <span className="text-[13px] font-bold text-[#AA8065] tabular-nums">
                  {totalDeposit > 0 ? formatEgp(totalDeposit) : "بدون عربون"}
                </span>
              </div>
              <p className="text-[12px] text-[#262124] leading-relaxed">
                لا يعالج التطبيق مدفوعات إلكترونية في الإصدار الأول. يتم تحويل العربون خارج التطبيق بعد
                موافقة البراند، ويُثبت الحجز بعد تأكيد البراند لاستلامه يدوياً.
              </p>
              <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
                <strong>نسخة السياسة المحفوظة:</strong> {brand.cancellationPolicy}
              </p>
            </div>

            <div className="space-y-1">
              <label className="text-[12px] font-medium text-[#262124]">
                ملاحظات لخبيرة التجميل (اختياري)
              </label>
              <textarea
                rows={2}
                value={notes}
                onChange={(e) => setNotes(e.target.value)}
                placeholder="مثال: لون الفستان، نوع البشرة، أو تفضيل درجات مكياج معينة..."
                className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
              />
            </div>

            {activeRole === "guest" ? (
              <Button
                fullWidth
                onClick={() => {
                  const draft = buildDraft();
                  setPendingBookingDraft(draft);
                  requireAuthOrContinue("client", () => {});
                }}
              >
                سجّلي برقم هاتفكِ لتأكيد هذا الحجز
              </Button>
            ) : (
              <Button
                fullWidth
                onClick={() => {
                  const created = createClientBooking(buildDraft(), notes);
                  pushScreen({ name: "booking_success", bookingId: created.id });
                }}
              >
                تأكيد وإرسال طلب الحجز
              </Button>
            )}
          </>
        )}
      </div>
    </div>
  );
};

// 5. Booking Success Screen
export const BookingSuccessScreen: React.FC<{ bookingId: string }> = ({ bookingId }) => {
  const { bookings, pushScreen, resetToTab } = usePrototype();
  const bk = bookings.find((b) => b.id === bookingId) || bookings[0];

  return (
    <div className="min-h-full bg-[#F7F3EF] p-6 flex flex-col justify-between">
      <div className="my-auto space-y-5 text-center">
        <div className="w-16 h-16 rounded-full bg-[#2B2028] text-[#F7F3EF] mx-auto flex items-center justify-center shadow-lg">
          <Check className="w-8 h-8" />
        </div>
        <div className="space-y-2">
          <span className="text-[12px] font-semibold text-[#AA8065] tabular-nums">
            رقم الحجز {bk.code}
          </span>
          <h2 className="font-editorial text-[28px] font-bold text-[#262124]">
            تم تسجيل طلب حجزكِ بنجاح
          </h2>
          <p className="text-[13px] text-[#6E6268] leading-relaxed">
            تم حجز السعة الزمنية مبدئياً لدى «{bk.brandName}» ليوم {bk.dateLabel} الساعة{" "}
            {bk.timeSlot}.
          </p>
        </div>

        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] text-right space-y-2.5">
          <div className="flex items-center justify-between">
            <span className="text-[12px] text-[#6E6268]">الحالة الحالية</span>
            <BookingStatusBadge status={bk.status} />
          </div>
          <div className="flex items-center justify-between">
            <span className="text-[12px] text-[#6E6268]">حالة العربون</span>
            <DepositStatusBadge status={bk.depositStatus} />
          </div>
          <div className="flex items-center justify-between pt-2 border-t border-[#DFD2CB]/60">
            <span className="text-[13px] font-semibold text-[#262124]">الإجمالي</span>
            <span className="text-[15px] font-bold text-[#2B2028] tabular-nums">
              {formatEgp(bk.totalEgp)}
            </span>
          </div>
        </div>
      </div>

      <div className="space-y-2.5">
        <Button fullWidth onClick={() => pushScreen({ name: "booking_detail", bookingId: bk.id })}>
          عرض تفاصيل الحجز وتعليمات العربون
        </Button>
        <Button variant="outline" fullWidth onClick={() => resetToTab("bookings")}>
          الذهاب إلى «حجوزاتي»
        </Button>
      </div>
    </div>
  );
};

// 6. Favorites Tab Screen
export const ClientFavoritesScreen: React.FC = () => {
  const {
    activeRole,
    brands,
    portfolio,
    services,
    favoriteBrandIds,
    savedPortfolioIds,
    recentlyViewedLookIds,
    recentlyViewedBrandIds,
    pushScreen,
    toggleFavoriteBrand,
    toggleSavePortfolioItem,
    setOnboardingStage,
  } = usePrototype();

  const [savedTab, setSavedTab] = useState<"looks" | "artists" | "centers" | "recent">("looks");

  if (activeRole === "guest") {
    return (
      <div className="pb-24">
        <AppBar title="المحفوظات" />
        <EmptyStateView
          title="سجّلي الدخول لحفظ إطلالاتكِ وبرانداتكِ المفضلة"
          description="يمكنكِ تصفح جميع الإطلالات بحرية كزائرة، وحفظ ما يلهمكِ فور توثيق رقم هاتفك."
          actionLabel="تسجيل الدخول برقم الهاتف"
          onAction={() => setOnboardingStage("phone_otp")}
        />
      </div>
    );
  }

  const favBrands = brands.filter((b) => favoriteBrandIds.includes(b.id));
  const favArtists = favBrands.filter((b) => b.type === "makeup_artist");
  const favCenters = favBrands.filter((b) => b.type === "beauty_center");
  const savedLooks = portfolio.filter(
    (p) => p.ownerType === "brand" && savedPortfolioIds.includes(p.id),
  );
  const recentLooks = recentlyViewedLookIds
    .map((id) => portfolio.find((p) => p.id === id && p.ownerType === "brand"))
    .filter((p): p is PortfolioItem => Boolean(p));
  const recentBrands = recentlyViewedBrandIds
    .map((id) => brands.find((b) => b.id === id))
    .filter((b): b is NonNullable<typeof b> => Boolean(b));

  return (
    <div className="pb-24">
      <AppBar
        title="المحفوظات والعودة السريعة"
        subtitle={`${savedLooks.length} إطلالة • ${favArtists.length} خبيرة • ${favCenters.length} بيوتي سنتر`}
      />
      <div className="p-4 space-y-4">
        <div className="flex items-center gap-1.5 overflow-x-auto no-scrollbar">
          {(
            [
              { id: "looks", label: `الإطلالات (${savedLooks.length})` },
              { id: "artists", label: `خبيرات المكياج (${favArtists.length})` },
              { id: "centers", label: `البيوتي سنترز (${favCenters.length})` },
              {
                id: "recent",
                label: `شاهدتِ مؤخراً (${recentLooks.length + recentBrands.length})`,
              },
            ] as const
          ).map((chip) => (
            <FilterChip
              key={chip.id}
              label={chip.label}
              active={savedTab === chip.id}
              onClick={() => setSavedTab(chip.id)}
            />
          ))}
        </div>

        {savedTab === "looks" ? (
          savedLooks.length === 0 ? (
            <EmptyStateView
              title="لم تحفظي أي إطلالة بعد"
              description="اضغطي على علامة الحفظ أعلى أي إطلالة للرجوع إليها ومقارنة خدماتها."
            />
          ) : (
            <div className="grid grid-cols-2 gap-3">
              {savedLooks.map((look) => {
                const owner = brands.find((b) => b.id === look.ownerId);
                const srv = look.linkedServiceId
                  ? services.find((s) => s.id === look.linkedServiceId && s.active)
                  : undefined;
                return (
                  <div
                    key={look.id}
                    onClick={() => pushScreen({ name: "portfolio_detail", portfolioId: look.id })}
                    className="rounded-2xl bg-white border border-[#DFD2CB] overflow-hidden cursor-pointer"
                  >
                    <div className="relative h-40">
                      <img
                        src={look.imageUrl}
                        alt={look.title}
                        className="w-full h-full object-cover"
                      />
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          toggleSavePortfolioItem(look.id);
                        }}
                        className="absolute top-2 left-2 w-8 h-8 rounded-full bg-white/90 flex items-center justify-center"
                      >
                        <Bookmark className="w-3.5 h-3.5 fill-[#2B2028] text-[#2B2028]" />
                      </button>
                    </div>
                    <div className="p-2.5 space-y-1">
                      <h4 className="text-[12.5px] font-semibold text-[#262124] truncate">
                        {look.title}
                      </h4>
                      <p className="text-[11px] text-[#6E6268] truncate">{owner?.name}</p>
                      <p className="text-[11px] font-semibold text-[#AA8065] tabular-nums">
                        {srv ? formatEgp(srv.basePriceEgp) : "عرض الخدمات"}
                      </p>
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          if (srv && owner) {
                            pushScreen({
                              name: "booking_wizard",
                              brandId: owner.id,
                              preselectedServiceId: srv.id,
                              branchId: look.branchId,
                              sourcePortfolioId: look.id,
                            });
                          } else if (owner) {
                            pushScreen({ name: "brand_profile", brandId: owner.id });
                          }
                        }}
                        className="mt-1.5 w-full py-1.5 rounded-xl bg-[#F4ECE5] text-[#2B2028] text-[11px] font-semibold hover:bg-[#DFD2CB] transition"
                      >
                        {srv ? "احجزي الخدمة" : "عرض الخدمات"}
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          )
        ) : savedTab === "artists" || savedTab === "centers" ? (
          (savedTab === "artists" ? favArtists : favCenters).length === 0 ? (
            <EmptyStateView
              title={
                savedTab === "artists"
                  ? "لا توجد خبيرات مكياج محفوظات بعد"
                  : "لا توجد مراكز تجميل محفوظة بعد"
              }
              description="اضغطي على أيقونة القلب في صفحة أي خبيرة أو بيوتي سنتر للرجوع إليها وحجز موعدكِ بسهولة."
            />
          ) : (
            <div className="space-y-3">
              {(savedTab === "artists" ? favArtists : favCenters).map((brand) => (
                <div
                  key={brand.id}
                  className="p-3.5 rounded-2xl bg-white border border-[#DFD2CB] space-y-3 card-lift"
                >
                  <div className="flex items-center gap-3.5">
                    <img
                      src={brand.coverUrl}
                      alt={brand.name}
                      onClick={() => pushScreen({ name: "brand_profile", brandId: brand.id })}
                      className="w-20 h-20 rounded-xl object-cover cursor-pointer shrink-0"
                    />
                    <div
                      className="flex-1 min-w-0 cursor-pointer"
                      onClick={() => pushScreen({ name: "brand_profile", brandId: brand.id })}
                    >
                      <h3 className="text-[14.5px] font-semibold text-[#262124] truncate">
                        {brand.name}
                      </h3>
                      <p className="text-[12px] text-[#6E6268] truncate">{brand.primaryDistrict}</p>
                      <p className="text-[12px] font-medium text-[#AA8065] mt-1 tabular-nums">
                        {brand.priceRangeLabel}
                      </p>
                    </div>
                    <button
                      type="button"
                      onClick={() => toggleFavoriteBrand(brand.id)}
                      className="w-9 h-9 rounded-full bg-[#F7F3EF] flex items-center justify-center"
                    >
                      <Heart className="w-4 h-4 fill-[#B88489] text-[#B88489]" />
                    </button>
                  </div>
                  <div className="pt-2 border-t border-[#DFD2CB]/60 flex items-center justify-between gap-2">
                    <span className="text-[11px] text-[#6E6268]">
                      {brand.branches.length > 1
                        ? `${brand.branches.length} فروع متاحة للحجز`
                        : brand.branches[0]?.name}
                    </span>
                    <Button
                      size="sm"
                      variant="secondary"
                      onClick={() => pushScreen({ name: "booking_wizard", brandId: brand.id })}
                    >
                      احجزي موعداً
                    </Button>
                  </div>
                </div>
              ))}
            </div>
          )
        ) : (
          <div className="space-y-4">
            {recentLooks.length === 0 && recentBrands.length === 0 ? (
              <EmptyStateView
                title="لم تستعرضي عناصر مؤخراً"
                description="كل إطلالة أو براند تفتحينه يظهر هنا لسهولة العودة إليه دون عناء البحث مجدداً."
              />
            ) : (
              <>
                {recentLooks.length > 0 && (
                  <div className="space-y-2">
                    <h4 className="text-[13px] font-semibold text-[#2B2028]">
                      إطلالات شاهدتِها مؤخراً
                    </h4>
                    <div className="grid grid-cols-2 gap-2.5">
                      {recentLooks.map((lk) => (
                        <div
                          key={lk.id}
                          onClick={() =>
                            pushScreen({ name: "portfolio_detail", portfolioId: lk.id })
                          }
                          className="rounded-2xl bg-white border border-[#DFD2CB] overflow-hidden cursor-pointer"
                        >
                          <img
                            src={lk.imageUrl}
                            alt={lk.title}
                            className="w-full h-32 object-cover"
                          />
                          <div className="p-2.5">
                            <p className="text-[12px] font-semibold text-[#262124] truncate">
                              {lk.title}
                            </p>
                            <p className="text-[10.5px] text-[#AA8065]">{lk.category}</p>
                          </div>
                        </div>
                      ))}
                    </div>
                  </div>
                )}
                {recentBrands.length > 0 && (
                  <div className="space-y-2">
                    <h4 className="text-[13px] font-semibold text-[#2B2028]">
                      براندات زرتِها مؤخراً
                    </h4>
                    {recentBrands.map((b) => (
                      <div
                        key={b.id}
                        onClick={() => pushScreen({ name: "brand_profile", brandId: b.id })}
                        className="p-3 rounded-2xl bg-white border border-[#DFD2CB] flex items-center justify-between gap-3 cursor-pointer"
                      >
                        <div className="flex items-center gap-3 min-w-0">
                          <img
                            src={b.avatarUrl}
                            alt={b.name}
                            className="w-12 h-12 rounded-full object-cover shrink-0"
                          />
                          <div className="min-w-0">
                            <p className="text-[13px] font-semibold text-[#262124] truncate">
                              {b.name}
                            </p>
                            <p className="text-[11px] text-[#6E6268] truncate">
                              {b.primaryDistrict}
                            </p>
                          </div>
                        </div>
                        <ChevronLeft className="w-4 h-4 text-[#AA8065] shrink-0" />
                      </div>
                    ))}
                  </div>
                )}
              </>
            )}
          </div>
        )}
      </div>
    </div>
  );
};

// 7. Client My Bookings Screen
export const ClientBookingsListScreen: React.FC = () => {
  const { activeRole, bookings, pushScreen, setOnboardingStage, startClientRebookFromBooking } =
    usePrototype();
  const [filterTab, setFilterTab] = useState<"upcoming" | "completed">("upcoming");

  if (activeRole === "guest") {
    return (
      <div className="pb-24">
        <AppBar title="حجوزاتي" />
        <EmptyStateView
          title="لا توجد حجوزات للزائرة بعد"
          description="سجّلي الدخول برقم هاتفكِ لمتابعة حجوزاتك، إشعارات العربون، وتقييم الخدمات المكتملة."
          actionLabel="تسجيل الدخول"
          onAction={() => setOnboardingStage("phone_otp")}
        />
      </div>
    );
  }

  const clientBookings = bookings.filter((b) => b.source === "in_app");
  const shown = clientBookings.filter((b) =>
    filterTab === "upcoming"
      ? ["REQUESTED", "AWAITING_DEPOSIT", "CONFIRMED"].includes(b.status)
      : ["COMPLETED", "CANCELLED_BY_CLIENT", "CANCELLED_BY_BUSINESS", "REJECTED"].includes(
          b.status,
        ),
  );

  return (
    <div className="pb-24">
      <AppBar title="حجوزاتي" subtitle="متابعة دقيقة لحالة كل موعد والعربون" />
      <div className="p-4 space-y-4">
        <SegmentedTabs
          value={filterTab}
          onChange={(v) => setFilterTab(v as typeof filterTab)}
          options={[
            { id: "upcoming", label: "القادمة والنشطة" },
            { id: "completed", label: "المكتملة والسابقة" },
          ]}
        />

        {shown.length === 0 ? (
          <EmptyStateView
            title="لا توجد حجوزات في هذا القسم"
            description="استكشفي خبراء التجميل واحجزي موعدك القادم في خطوات بسيطة."
          />
        ) : (
          <div className="space-y-3">
            {shown.map((bk) => (
              <div
                key={bk.id}
                onClick={() => pushScreen({ name: "booking_detail", bookingId: bk.id })}
                className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3 cursor-pointer hover:border-[#AA8065] transition"
              >
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <span className="text-[11px] text-[#AA8065] font-medium tabular-nums">
                      {bk.code}
                    </span>
                    <h3 className="text-[15px] font-semibold text-[#262124]">{bk.brandName}</h3>
                    <p className="text-[12px] text-[#6E6268]">{bk.branchName}</p>
                  </div>
                  <BookingStatusBadge status={bk.status} />
                </div>

                <div className="text-[12.5px] text-[#262124] space-y-1">
                  {bk.items.map((it) => (
                    <p key={it.serviceId}>
                      • {it.title} × {it.units}
                    </p>
                  ))}
                </div>

                <div className="pt-2.5 border-t border-[#DFD2CB]/60 flex items-center justify-between text-[12px]">
                  <span className="text-[#6E6268] flex items-center gap-1">
                    <Calendar className="w-3.5 h-3.5 text-[#AA8065]" />
                    {bk.dateLabel} • {bk.timeSlot}
                  </span>
                  <span className="font-bold text-[#2B2028] tabular-nums">
                    {formatEgp(bk.totalEgp)}
                  </span>
                </div>
                {filterTab === "completed" && (
                  <div className="pt-1 flex items-center justify-between gap-2">
                    <span className="text-[10.5px] text-[#6E6268]">
                      يُعاد فحص السعر والتوافر الحالي عند الحجز الجديد
                    </span>
                    <button
                      type="button"
                      onClick={(e) => {
                        e.stopPropagation();
                        startClientRebookFromBooking(bk.id);
                      }}
                      className="px-3 py-1.5 rounded-xl bg-[#2B2028] text-[#F7F3EF] text-[11.5px] font-medium flex items-center gap-1.5"
                    >
                      <RefreshCw className="w-3 h-3 text-[#E8CDB8]" />
                      احجزي مرة تانية
                    </button>
                  </div>
                )}
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};

// 8. Rich Booking Detail Screen (Supports BOTH Client Actions & Business Management Actions!)
export const BookingDetailScreen: React.FC<{ bookingId: string }> = ({ bookingId }) => {
  const {
    activeRole,
    bookings,
    brands,
    popScreen,
    startClientRebookFromBooking,
    markDepositSentByClient,
    approveBookingByBusiness,
    declineBookingByBusiness,
    confirmDepositByBusiness,
    completeBookingByBusiness,
    rescheduleBooking,
    cancelBooking,
    submitVerifiedServiceReview,
    showToast,
  } = usePrototype();

  const bk = bookings.find((b) => b.id === bookingId) || bookings[0];
  const brand = brands.find((b) => b.id === bk.brandId) || brands[0];
  const isBusinessViewer = activeRole === "makeup_artist" || activeRole === "beauty_center";

  const [rescheduleOpen, setRescheduleOpen] = useState(false);
  const [cancelOpen, setCancelOpen] = useState(false);
  const [reviewOpen, setReviewOpen] = useState(false);
  const [newDateLabel, setNewDateLabel] = useState(AVAILABLE_DATES[3].label);
  const [newTimeSlot, setNewTimeSlot] = useState("٠٤:٣٠ م");
  const [rating, setRating] = useState(5);
  const [reviewText, setReviewText] = useState(
    "تجربة راقية جداً والتزام دقيق بالموعد وجودة المنتجات.",
  );

  return (
    <div className="min-h-full bg-[#F7F3EF] pb-20">
      <AppBar
        title={`تفاصيل الحجز ${bk.code}`}
        subtitle={isBusinessViewer ? `إدارة حجز العميلة: ${bk.clientName}` : bk.brandName}
        onBack={popScreen}
      />

      <div className="p-4 space-y-4">
        {/* Status Header Card */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-3">
          <div className="flex items-center justify-between gap-2 flex-wrap">
            <BookingStatusBadge status={bk.status} />
            <DepositStatusBadge status={bk.depositStatus} />
            {isBusinessViewer && <BookingOriginBadge origin={bk.originSource} />}
          </div>

          {bk.source === "external_manual" && (
            <div className="p-2.5 rounded-xl bg-[#EDE5E0] text-[#262124] text-[11.5px]">
              حجز خارجي مسجل يدوياً من الهاتف/واتساب لحجز المورد الزمني — معفى تماماً من أي عمولة منصة
              ولا يمنح أهلية تقييم موثق.
            </div>
          )}

          <div className="pt-2 border-t border-[#DFD2CB]/60 space-y-1.5 text-[13px]">
            <p>
              <strong>العميلة:</strong> {bk.clientName}
            </p>
            <p>
              <strong>البراند والفرع:</strong> {bk.brandName} — {bk.branchName}
            </p>
            <p>
              <strong>الموعد:</strong> {bk.dateLabel} • الساعة {bk.timeSlot}
            </p>
            <p>
              <strong>مكان التنفيذ:</strong>{" "}
              {bk.locationType === "in_branch"
                ? "داخل مقر الفرع / الأتيليه"
                : `في عنوان العميلة (${bk.clientZone}) — ${bk.clientAddress}`}
            </p>
          </div>
        </div>

        {/* External Deposit Card (Crucial V1 rule: marking sent != proof of receipt!) */}
        {bk.depositAmountEgp > 0 && (
          <div className="p-4 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/40 space-y-3">
            <div className="flex items-center justify-between">
              <h3 className="text-[14px] font-semibold text-[#2B2028]">
                تعليمات العربون الخارجي ({formatEgp(bk.depositAmountEgp)})
              </h3>
              <Info className="w-4 h-4 text-[#AA8065]" />
            </div>
            <p className="text-[12px] text-[#262124] leading-relaxed">
              {brand.depositInstructions}
            </p>
            <div className="p-2.5 rounded-xl bg-white/80 text-[11.5px] text-[#6E6268]">
              تنبيه هام: التطبيق لا يعالج الدفع إلكترونياً. ضغط العميلة على «تم إرسال العربون» يُرسل
              إشعاراً للمراجعة فقط ولا يثبت استلام المبلغ تلقائياً حتى يؤكده البراند يدوياً.
            </div>

            {!isBusinessViewer &&
              (bk.status === "AWAITING_DEPOSIT" || bk.status === "REQUESTED") &&
              bk.depositStatus === "REQUIRED" && (
                <Button
                  variant="secondary"
                  fullWidth
                  onClick={() => markDepositSentByClient(bk.id)}
                >
                  تم إرسال العربون خارجياً
                </Button>
              )}

            {isBusinessViewer &&
              bk.depositStatus !== "VERIFIED_MANUALLY" &&
              bk.status !== "REJECTED" && (
                <Button variant="primary" fullWidth onClick={() => confirmDepositByBusiness(bk.id)}>
                  تأكيد استلام العربون يدوياً وتثبيت الحجز
                </Button>
              )}
          </div>
        )}

        {/* Price & Line Items Snapshot */}
        <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5">
          <h3 className="text-[14px] font-semibold text-[#262124]">البنود المحفوظة (Snapshot)</h3>
          {bk.items.map((it) => (
            <div key={it.serviceId} className="flex items-center justify-between text-[13px]">
              <span>
                {it.title} × {it.units}
              </span>
              <span className="font-medium tabular-nums">
                {formatEgp(it.unitPriceEgp * it.units)}
              </span>
            </div>
          ))}
          {bk.travelFeeEgp > 0 && (
            <div className="flex items-center justify-between text-[12.5px] text-[#6E6268]">
              <span>رسوم انتقال خارجية</span>
              <span className="tabular-nums">{formatEgp(bk.travelFeeEgp)}</span>
            </div>
          )}
          <div className="pt-2 border-t border-[#DFD2CB] flex items-center justify-between text-[15px] font-bold text-[#2B2028]">
            <span>الإجمالي الكلي</span>
            <span className="tabular-nums">{formatEgp(bk.totalEgp)}</span>
          </div>
          <p className="text-[11.5px] text-[#6E6268] pt-1">{bk.policySnapshot}</p>
        </div>

        {/* Role-Contextual Actions */}
        {isBusinessViewer ? (
          <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5">
            <h4 className="text-[13.5px] font-semibold text-[#262124]">
              إجراءات إدارة الحجز للبراند
            </h4>
            {bk.status === "REQUESTED" && (
              <div className="grid grid-cols-2 gap-2.5">
                <Button onClick={() => approveBookingByBusiness(bk.id)}>الموافقة على الطلب</Button>
                <Button variant="destructive" onClick={() => declineBookingByBusiness(bk.id)}>
                  الاعتذار عن الموعد
                </Button>
              </div>
            )}
            {bk.status === "CONFIRMED" && (
              <div className="space-y-2">
                <Button fullWidth onClick={() => completeBookingByBusiness(bk.id)}>
                  تسجيل إتمام الخدمة بنجاح
                </Button>
                <div className="grid grid-cols-2 gap-2">
                  <Button size="sm" variant="outline" onClick={() => setRescheduleOpen(true)}>
                    إعادة جدولة
                  </Button>
                  <Button size="sm" variant="destructive" onClick={() => setCancelOpen(true)}>
                    إلغاء الحجز
                  </Button>
                </div>
              </div>
            )}
            <Button
              variant="outline"
              fullWidth
              icon={<MessageCircle className="w-4 h-4" />}
              onClick={() =>
                showToast(
                  `تم فتح واتساب برسالة تذكير جاهزة للعميلة ${bk.clientName} (لا تُسجل كمرسلة آلياً)`,
                  "plum",
                )
              }
            >
              تذكير يدوي عبر واتساب برسالة جاهزة
            </Button>
          </div>
        ) : (
          <div className="space-y-2.5">
            {["REQUESTED", "AWAITING_DEPOSIT", "CONFIRMED"].includes(bk.status) && (
              <div className="grid grid-cols-2 gap-2.5">
                <Button variant="outline" onClick={() => setRescheduleOpen(true)}>
                  إعادة جدولة الموعد
                </Button>
                <Button variant="destructive" onClick={() => setCancelOpen(true)}>
                  إلغاء الحجز
                </Button>
              </div>
            )}

            {bk.status === "COMPLETED" && bk.source === "in_app" && !bk.reviewSubmitted && (
              <Button
                fullWidth
                icon={<Star className="w-4 h-4" />}
                onClick={() => setReviewOpen(true)}
              >
                إضافة تقييم خدمة موثق
              </Button>
            )}
            {bk.reviewSubmitted && (
              <div className="p-3.5 rounded-xl bg-[#E9F3EE] text-[#2C6650] text-[12.5px] text-center">
                تم إرسال تقييمكِ الموثق لهذا الحجز بنجاح.
              </div>
            )}

            {["COMPLETED", "CANCELLED_BY_CLIENT", "CANCELLED_BY_BUSINESS", "REJECTED"].includes(
              bk.status,
            ) && (
              <div className="p-4 rounded-2xl bg-white border border-[#DFD2CB] space-y-2.5">
                <div className="flex items-center justify-between">
                  <span className="text-[12px] font-semibold text-[#2B2028]">
                    ترغبين في تكرار هذه التجربة؟
                  </span>
                  <span className="text-[10.5px] text-[#AA8065]">إعادة فحص حية للسعر والتوافر</span>
                </div>
                <p className="text-[11.5px] text-[#6E6268] leading-relaxed">
                  سيتم نقلكِ لاختيار موعد جديد متاح بالسعر والمدة وسياسة الإلغاء المعتمدة حالياً للفرع،
                  دون نسخ العربون السابق.
                </p>
                <Button
                  variant="secondary"
                  fullWidth
                  icon={<RefreshCw className="w-4 h-4" />}
                  onClick={() => startClientRebookFromBooking(bk.id)}
                >
                  احجزي مرة تانية بالسعر والتوافر الحالي
                </Button>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Reschedule Sheet */}
      <BottomSheet
        open={rescheduleOpen}
        onClose={() => setRescheduleOpen(false)}
        title="إعادة جدولة الموعد بأمان"
        subtitle="يبقى موعدك الأصلي محفوظاً حتى يتم تأكيد توفر الموعد الجديد"
      >
        <div className="space-y-4">
          <div className="space-y-1.5">
            <label className="text-[12px] font-medium">اليوم الجديد</label>
            <select
              value={newDateLabel}
              onChange={(e) => setNewDateLabel(e.target.value)}
              className="w-full min-h-[46px] px-3 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
            >
              {AVAILABLE_DATES.map((d) => (
                <option key={d.iso} value={d.label}>
                  {d.label}
                </option>
              ))}
            </select>
          </div>
          <div className="space-y-1.5">
            <label className="text-[12px] font-medium">الوقت المتاح</label>
            <div className="grid grid-cols-3 gap-2">
              {["١١:٠٠ ص", "٠٢:٣٠ م", "٠٤:٣٠ م"].map((t) => (
                <FilterChip
                  key={t}
                  label={t}
                  active={newTimeSlot === t}
                  onClick={() => setNewTimeSlot(t)}
                />
              ))}
            </div>
          </div>
          <Button
            fullWidth
            onClick={() => {
              rescheduleBooking(bk.id, newDateLabel, newTimeSlot);
              setRescheduleOpen(false);
            }}
          >
            تأكيد الموعد الجديد
          </Button>
        </div>
      </BottomSheet>

      {/* Cancel Booking Policy Sheet */}
      <BottomSheet
        open={cancelOpen}
        onClose={() => setCancelOpen(false)}
        title="تأكيد إلغاء الحجز"
        subtitle="راجعي سياسة الإلغاء المحفوظة لحجزك قبل المتابعة"
      >
        <div className="space-y-4">
          <div className="p-3.5 rounded-xl bg-[#FAF1E4] text-[#94601E] text-[12.5px] leading-relaxed">
            {bk.policySnapshot}
          </div>
          <div className="grid grid-cols-2 gap-2.5">
            <Button variant="outline" onClick={() => setCancelOpen(false)}>
              الاحتفاظ بالموعد
            </Button>
            <Button
              variant="destructive"
              onClick={() => {
                cancelBooking(bk.id, isBusinessViewer ? "business" : "client");
                setCancelOpen(false);
              }}
            >
              تأكيد الإلغاء
            </Button>
          </div>
        </div>
      </BottomSheet>

      {/* Verified Service Review Sheet */}
      <BottomSheet
        open={reviewOpen}
        onClose={() => setReviewOpen(false)}
        title="تقييم الخدمة المكتملة"
        subtitle={`حجز موثق ${bk.code} لدى ${bk.brandName}`}
      >
        <div className="space-y-4">
          <div className="flex items-center justify-center gap-2 py-2">
            {[1, 2, 3, 4, 5].map((n) => (
              <button key={n} type="button" onClick={() => setRating(n)} className="p-1.5">
                <Star
                  className={`w-8 h-8 ${
                    n <= rating ? "fill-[#AA8065] text-[#AA8065]" : "text-[#DFD2CB]"
                  }`}
                />
              </button>
            ))}
          </div>
          <textarea
            rows={3}
            value={reviewText}
            onChange={(e) => setReviewText(e.target.value)}
            className="w-full p-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px]"
          />
          <Button
            fullWidth
            onClick={() => {
              submitVerifiedServiceReview(bk.id, rating, reviewText);
              setReviewOpen(false);
            }}
          >
            نشر التقييم الموثق
          </Button>
        </div>
      </BottomSheet>
    </div>
  );
};
