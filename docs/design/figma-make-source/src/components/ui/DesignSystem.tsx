import React from "react";
import {
  AlertCircle,
  AlertTriangle,
  ArrowRight,
  Bell,
  CheckCircle2,
  ChevronLeft,
  Clock,
  KeyRound,
  Lock,
  RefreshCw,
  Search,
  ShieldCheck,
  SlidersHorizontal,
  Sparkles,
  Star,
  WifiOff,
  X,
} from "lucide-react";
import {
  AgreementStatus,
  BookingOriginSource,
  BookingStatus,
  DeliverableStatus,
  DepositStatus,
  EntitlementOriginKind,
  ModelContractEligibilityState,
  PaymentTrackStatus,
  PortfolioItem,
  PromotionalGrantStatus,
  ServiceItem,
  SubscriptionState,
  UserRole,
} from "../../types/prototype";

export const TEMPORARY_WORDMARK = "BEAUTY STUDIO";

export function formatEgp(amount: number): string {
  return `${amount.toLocaleString("ar-EG")} ج.م`;
}

export function getRoleLabelAr(role: UserRole): string {
  switch (role) {
    case "guest":
      return "زائرة (تصفح حر)";
    case "client":
      return "عميلة";
    case "makeup_artist":
      return "خبيرة مكياج";
    case "beauty_center":
      return "بيوتي سنتر";
    case "model":
      return "موديل";
  }
}

export const Wordmark: React.FC<{
  size?: "sm" | "md" | "lg";
  light?: boolean;
  subtitle?: string;
  foil?: boolean;
}> = ({ size = "md", light = false, subtitle, foil = false }) => {
  const sizeClasses =
    size === "lg"
      ? "text-[28px] tracking-[0.24em]"
      : size === "sm"
        ? "text-[15px] tracking-[0.22em]"
        : "text-[20px] tracking-[0.22em]";

  return (
    <div className="inline-flex flex-col items-start select-none" dir="ltr">
      <span className="inline-flex items-center gap-1.5">
        <Sparkle className={size === "lg" ? "w-3 h-3" : "w-2 h-2"} />
        <span
          className={`font-wordmark font-semibold uppercase leading-none ${sizeClasses} ${
            foil ? "text-foil" : light ? "text-[#F7F3EF]" : "text-[#2B2028]"
          }`}
        >
          {TEMPORARY_WORDMARK}
        </span>
      </span>
      {subtitle && (
        <span
          dir="rtl"
          className={`mt-1 text-[11px] font-normal tracking-normal font-sans ${
            light ? "text-[#DFD2CB]" : "text-[#AA8065]"
          }`}
        >
          {subtitle}
        </span>
      )}
    </div>
  );
};

// Four-point sparkle — a quiet "glow" accent used sparingly
export const Sparkle: React.FC<{ className?: string; animated?: boolean }> = ({
  className = "w-2.5 h-2.5",
  animated = false,
}) => (
  <svg
    viewBox="0 0 24 24"
    aria-hidden="true"
    className={`${className} shrink-0 ${animated ? "animate-sparkle" : ""}`}
  >
    <path
      d="M12 0C12.6 6.6 17.4 11.4 24 12C17.4 12.6 12.6 17.4 12 24C11.4 17.4 6.6 12.6 0 12C6.6 11.4 11.4 6.6 12 0Z"
      fill="#AA8065"
    />
  </svg>
);

// Jewelry-like divider: hairline + centered sparkle
export const Ornament: React.FC<{ className?: string }> = ({ className = "" }) => (
  <div className={`flex items-center gap-2 ${className}`} aria-hidden="true">
    <span className="hairline-gold flex-1" />
    <Sparkle className="w-2.5 h-2.5" />
    <span className="hairline-gold flex-1" />
  </div>
);

// Editorial section heading: Latin italic eyebrow + Arabic display title
export const SectionHeading: React.FC<{
  eyebrow: string;
  title: string;
  actionLabel?: string;
  onAction?: () => void;
  className?: string;
}> = ({ eyebrow, title, actionLabel, onAction, className = "px-4" }) => (
  <div className={`flex items-end justify-between gap-3 ${className}`}>
    <div className="min-w-0">
      <span className="font-wordmark italic text-[13px] tracking-[0.08em] text-[#AA8065] flex items-center gap-1.5">
        <span className="w-5 h-px bg-[#AA8065]/60" />
        {eyebrow}
      </span>
      <h3 className="font-editorial text-[21px] leading-tight font-bold text-[#262124] mt-0.5">
        {title}
      </h3>
    </div>
    {actionLabel && onAction && (
      <button
        type="button"
        onClick={onAction}
        className="shrink-0 min-h-[32px] px-3 rounded-full border border-[#AA8065]/40 text-[11.5px] font-medium text-[#2B2028] hover:bg-[#F4ECE5] transition"
      >
        {actionLabel}
      </button>
    )}
  </div>
);

interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: "primary" | "secondary" | "outline" | "nude" | "destructive" | "ghost";
  fullWidth?: boolean;
  size?: "md" | "sm";
  icon?: React.ReactNode;
}

export const Button: React.FC<ButtonProps> = ({
  variant = "primary",
  fullWidth = false,
  size = "md",
  icon,
  children,
  className = "",
  disabled,
  ...rest
}) => {
  const heightCls =
    size === "sm" ? "min-h-[40px] px-3.5 text-[13px]" : "min-h-[48px] px-5 text-[14px]";
  const variants: Record<NonNullable<ButtonProps["variant"]>, string> = {
    primary:
      "bg-[linear-gradient(135deg,#3D2E39_0%,#2B2028_55%,#221A20_100%)] text-[#F7F3EF] hover:brightness-110 active:scale-[0.98] shadow-[0_8px_20px_rgba(43,32,40,0.22),inset_0_1px_0_rgba(232,205,184,0.25)]",
    secondary:
      "bg-[linear-gradient(135deg,#C49A7E_0%,#AA8065_55%,#946B52_100%)] text-white hover:brightness-105 active:scale-[0.98] shadow-[0_8px_18px_rgba(170,128,101,0.32),inset_0_1px_0_rgba(255,255,255,0.3)]",
    outline:
      "bg-transparent border border-[#2B2028]/25 text-[#2B2028] hover:bg-[#2B2028]/5 hover:border-[#AA8065] active:scale-[0.98]",
    nude: "bg-[#DFD2CB]/70 text-[#262124] hover:bg-[#DFD2CB] active:scale-[0.98]",
    destructive:
      "bg-[#FAEDED] border border-[#9B3737]/25 text-[#9B3737] hover:bg-[#F5DCDC] active:scale-[0.98]",
    ghost: "bg-transparent text-[#2B2028] hover:bg-[#DFD2CB]/40",
  };

  return (
    <button
      disabled={disabled}
      className={`inline-flex items-center justify-center gap-2 rounded-2xl font-medium transition-all duration-200 ${heightCls} ${
        fullWidth ? "w-full" : ""
      } ${
        disabled
          ? "bg-[#DFD2CB]/60 text-[#6E6268]/60 cursor-not-allowed shadow-none border-transparent"
          : variants[variant]
      } ${className}`}
      {...rest}
    >
      {icon && <span className="shrink-0">{icon}</span>}
      <span>{children}</span>
    </button>
  );
};

export const AppBar: React.FC<{
  title?: string;
  subtitle?: string;
  showWordmark?: boolean;
  onBack?: () => void;
  roleBadge?: UserRole;
  onOpenRoleSwitcher?: () => void;
  unreadNotifications?: number;
  onOpenNotifications?: () => void;
  trailing?: React.ReactNode;
  transparent?: boolean;
}> = ({
  title,
  subtitle,
  showWordmark,
  onBack,
  roleBadge,
  onOpenRoleSwitcher,
  unreadNotifications,
  onOpenNotifications,
  trailing,
  transparent = false,
}) => {
  return (
    <header
      className={`sticky top-0 z-30 px-4 py-2.5 flex items-center justify-between gap-2 transition-colors ${
        transparent
          ? "bg-[#F7F3EF]/85 backdrop-blur-md border-b border-[#DFD2CB]/60"
          : "bg-[#F7F3EF] border-b border-[#DFD2CB]/80"
      }`}
    >
      <div className="flex items-center gap-2.5 min-w-0">
        {onBack && (
          <button
            type="button"
            onClick={onBack}
            aria-label="رجوع"
            className="w-10 h-10 rounded-full flex items-center justify-center bg-white/80 border border-[#DFD2CB] text-[#2B2028] hover:bg-white shrink-0"
          >
            <ArrowRight className="w-4 h-4" strokeWidth={1.8} />
          </button>
        )}
        {showWordmark ? (
          <Wordmark size="sm" foil />
        ) : (
          <div className="min-w-0">
            {title && (
              <h1 className="text-[16px] font-semibold text-[#262124] truncate leading-snug">
                {title}
              </h1>
            )}
            {subtitle && <p className="text-[11px] text-[#6E6268] truncate">{subtitle}</p>}
          </div>
        )}
      </div>

      <div className="flex items-center gap-1.5 shrink-0">
        {roleBadge && onOpenRoleSwitcher && (
          <button
            type="button"
            onClick={onOpenRoleSwitcher}
            className="min-h-[34px] px-2.5 rounded-full bg-white border border-[#DFD2CB] text-[11px] font-medium text-[#2B2028] flex items-center gap-1 hover:border-[#AA8065] transition"
          >
            <span className="w-1.5 h-1.5 rounded-full bg-[#AA8065]" />
            <span>{getRoleLabelAr(roleBadge)}</span>
            <ChevronLeft className="w-3 h-3 text-[#6E6268]" />
          </button>
        )}
        {onOpenNotifications && (
          <button
            type="button"
            onClick={onOpenNotifications}
            aria-label="الإشعارات"
            className="relative w-10 h-10 rounded-full bg-white border border-[#DFD2CB] flex items-center justify-center text-[#2B2028] hover:border-[#AA8065]"
          >
            <Bell className="w-4 h-4" strokeWidth={1.7} />
            {!!unreadNotifications && unreadNotifications > 0 && (
              <span className="absolute top-1.5 right-1.5 min-w-[16px] h-4 px-1 rounded-full bg-[#B88489] text-white text-[10px] font-semibold flex items-center justify-center tabular-nums">
                {unreadNotifications}
              </span>
            )}
          </button>
        )}
        {trailing}
      </div>
    </header>
  );
};

export const SearchField: React.FC<{
  value: string;
  onChange: (val: string) => void;
  placeholder?: string;
  onOpenFilters?: () => void;
  activeFilterCount?: number;
}> = ({
  value,
  onChange,
  placeholder = "ابحثي عن خبيرة مكياج، خدمة، أو منطقة...",
  onOpenFilters,
  activeFilterCount,
}) => {
  return (
    <div className="flex items-center gap-2">
      <div className="relative flex-1">
        <Search
          className="w-4 h-4 text-[#6E6268] absolute right-3.5 top-1/2 -translate-y-1/2 pointer-events-none"
          strokeWidth={1.7}
        />
        <input
          type="text"
          value={value}
          onChange={(e) => onChange(e.target.value)}
          placeholder={placeholder}
          className="w-full min-h-[48px] pr-10 pl-9 rounded-xl bg-white border border-[#DFD2CB] text-[13.5px] text-[#262124] placeholder:text-[#6E6268]/75 focus:outline-none focus:border-[#2B2028] transition"
        />
        {value && (
          <button
            type="button"
            onClick={() => onChange("")}
            className="w-6 h-6 rounded-full bg-[#F7F3EF] flex items-center justify-center text-[#6E6268] absolute left-2.5 top-1/2 -translate-y-1/2"
          >
            <X className="w-3.5 h-3.5" />
          </button>
        )}
      </div>
      {onOpenFilters && (
        <button
          type="button"
          onClick={onOpenFilters}
          className="relative min-w-[48px] min-h-[48px] rounded-xl bg-white border border-[#DFD2CB] flex items-center justify-center text-[#2B2028] hover:border-[#2B2028]"
          aria-label="تصفية النتائج"
        >
          <SlidersHorizontal className="w-4 h-4" strokeWidth={1.7} />
          {!!activeFilterCount && activeFilterCount > 0 && (
            <span className="absolute -top-1 -left-1 w-5 h-5 rounded-full bg-[#2B2028] text-white text-[10px] font-semibold flex items-center justify-center">
              {activeFilterCount}
            </span>
          )}
        </button>
      )}
    </div>
  );
};

export const FilterChip: React.FC<{
  label: string;
  active?: boolean;
  onClick: () => void;
}> = ({ label, active = false, onClick }) => (
  <button
    type="button"
    onClick={onClick}
    className={`shrink-0 min-h-[36px] px-3.5 rounded-full text-[12.5px] font-medium transition-all ${
      active
        ? "bg-[#2B2028] text-[#F7F3EF] border border-[#2B2028]"
        : "bg-white text-[#262124] border border-[#DFD2CB] hover:border-[#AA8065]"
    }`}
  >
    {label}
  </button>
);

export const SegmentedTabs: React.FC<{
  options: { id: string; label: string; count?: number }[];
  value: string;
  onChange: (id: string) => void;
}> = ({ options, value, onChange }) => (
  <div className="p-1 rounded-xl bg-[#EDE5E0] flex items-center gap-1">
    {options.map((opt) => {
      const active = opt.id === value;
      return (
        <button
          key={opt.id}
          type="button"
          onClick={() => onChange(opt.id)}
          className={`flex-1 min-h-[38px] px-2.5 rounded-lg text-[12.5px] font-medium transition-all flex items-center justify-center gap-1.5 ${
            active ? "bg-white text-[#2B2028] shadow-xs" : "text-[#6E6268] hover:text-[#262124]"
          }`}
        >
          <span>{opt.label}</span>
          {opt.count !== undefined && (
            <span
              className={`px-1.5 py-0.5 rounded-full text-[10px] tabular-nums ${
                active ? "bg-[#2B2028] text-white" : "bg-[#DFD2CB] text-[#262124]"
              }`}
            >
              {opt.count}
            </span>
          )}
        </button>
      );
    })}
  </div>
);

// Status Badges
export const BookingStatusBadge: React.FC<{ status: BookingStatus }> = ({ status }) => {
  const map: Record<BookingStatus, { label: string; cls: string }> = {
    REQUESTED: {
      label: "بانتظار موافقة البراند",
      cls: "bg-[#FAF1E4] text-[#94601E] border-[#94601E]/20",
    },
    AWAITING_DEPOSIT: {
      label: "بانتظار تأكيد العربون",
      cls: "bg-[#F4ECE5] text-[#AA8065] border-[#AA8065]/30",
    },
    CONFIRMED: { label: "حجز مؤكد", cls: "bg-[#E9F3EE] text-[#2C6650] border-[#2C6650]/20" },
    COMPLETED: { label: "موعد مكتمل", cls: "bg-[#2B2028]/10 text-[#2B2028] border-[#2B2028]/20" },
    REJECTED: { label: "تم الاعتذار", cls: "bg-[#FAEDED] text-[#9B3737] border-[#9B3737]/20" },
    EXPIRED: { label: "انتهت المهلة", cls: "bg-[#EDE5E0] text-[#6E6268] border-[#DFD2CB]" },
    CANCELLED_BY_CLIENT: {
      label: "ملغى من العميلة",
      cls: "bg-[#FAEDED] text-[#9B3737] border-[#9B3737]/20",
    },
    CANCELLED_BY_BUSINESS: {
      label: "ملغى من البراند",
      cls: "bg-[#FAEDED] text-[#9B3737] border-[#9B3737]/20",
    },
    NO_SHOW: { label: "عدم حضور", cls: "bg-[#FAEDED] text-[#9B3737] border-[#9B3737]/20" },
  };
  const item = map[status];
  return (
    <span
      className={`inline-flex items-center px-2.5 py-1 rounded-full text-[11px] font-medium border ${item.cls}`}
    >
      {item.label}
    </span>
  );
};

export const DepositStatusBadge: React.FC<{ status: DepositStatus }> = ({ status }) => {
  const map: Record<DepositStatus, { label: string; cls: string }> = {
    NOT_REQUIRED: { label: "بدون عربون مسبق", cls: "bg-[#EDE5E0] text-[#6E6268]" },
    REQUIRED: { label: "عربون مطلوب خارجياً", cls: "bg-[#FAF1E4] text-[#94601E]" },
    MARKED_SENT: {
      label: "أشارت العميلة للإرسال (بانتظار الفحص)",
      cls: "bg-[#F3E7E8] text-[#8D545A]",
    },
    VERIFIED_MANUALLY: { label: "تم تأكيد استلام العربون", cls: "bg-[#E9F3EE] text-[#2C6650]" },
    REFUND_PENDING: { label: "استرداد قيد التسوية", cls: "bg-[#FAF1E4] text-[#94601E]" },
  };
  const item = map[status];
  return (
    <span
      className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-medium ${item.cls}`}
    >
      {item.label}
    </span>
  );
};

export const AgreementStatusBadge: React.FC<{ status: AgreementStatus }> = ({ status }) => {
  const map: Record<AgreementStatus, { label: string; cls: string }> = {
    DRAFT: { label: "مسودة اتفاق", cls: "bg-[#EDE5E0] text-[#6E6268]" },
    AWAITING_APPROVALS: { label: "بانتظار موافقة الطرفين", cls: "bg-[#FAF1E4] text-[#94601E]" },
    AWAITING_VERIFICATION: {
      label: "بانتظار مطابقة الصورة الحية",
      cls: "bg-[#F3E7E8] text-[#8D545A]",
    },
    CONFIRMED: { label: "اتفاق مؤكد", cls: "bg-[#E9F3EE] text-[#2C6650]" },
    CANCELLED: { label: "اتفاق ملغى (مستقل)", cls: "bg-[#FAEDED] text-[#9B3737]" },
    DISPUTED: { label: "قيد المراجعة", cls: "bg-[#FAEDED] text-[#9B3737]" },
  };
  const item = map[status];
  return (
    <span
      className={`inline-flex items-center px-2.5 py-1 rounded-full text-[11px] font-medium ${item.cls}`}
    >
      {item.label}
    </span>
  );
};

export const DeliverableStatusBadge: React.FC<{ status: DeliverableStatus }> = ({ status }) => {
  const map: Record<DeliverableStatus, { label: string; cls: string }> = {
    AWAITING_DELIVERY: { label: "بانتظار رفع المخرجات", cls: "bg-[#EDE5E0] text-[#6E6268]" },
    LINK_SUBMITTED: { label: "تم إرسال الرابط للاستلام", cls: "bg-[#FAF1E4] text-[#94601E]" },
    RECEIVED: { label: "تم تأكيد استلام الصور", cls: "bg-[#E9F3EE] text-[#2C6650]" },
    REVISION_REQUESTED: { label: "مطلوب تعديل مخرجات", cls: "bg-[#F3E7E8] text-[#8D545A]" },
  };
  const item = map[status];
  return (
    <span
      className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-medium ${item.cls}`}
    >
      {item.label}
    </span>
  );
};

export const PaymentTrackBadge: React.FC<{ status: PaymentTrackStatus }> = ({ status }) => {
  const map: Record<PaymentTrackStatus, { label: string; cls: string }> = {
    TFP_EXCHANGE: { label: "تبادل فني TFP (مقابل صور)", cls: "bg-[#F4ECE5] text-[#AA8065]" },
    PENDING: { label: "المقابل المالي لم يُرسل بعد", cls: "bg-[#EDE5E0] text-[#6E6268]" },
    MARKED_SENT: {
      label: "أشار الدافع للإرسال (بانتظار المستلم)",
      cls: "bg-[#FAF1E4] text-[#94601E]",
    },
    CONFIRMED_RECEIVED: { label: "تم إقرار استلام المستحقات", cls: "bg-[#E9F3EE] text-[#2C6650]" },
  };
  const item = map[status];
  return (
    <span
      className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-medium ${item.cls}`}
    >
      {item.label}
    </span>
  );
};

// Honest Trust Badges (Tap to explain per PRD 10.3!)
export const TrustBadge: React.FC<{
  kind: "phone" | "photo" | "photo_pending" | "pro_access";
  onClick?: () => void;
}> = ({ kind, onClick }) => {
  if (kind === "photo_pending") {
    return (
      <button
        type="button"
        onClick={onClick}
        className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-[#FAF1E4] border border-[#94601E]/20 text-[#94601E] text-[11px] font-medium"
      >
        <Clock className="w-3 h-3" />
        <span>مطابقة الصورة عند أول اتفاق</span>
      </button>
    );
  }
  const config = {
    phone: {
      label: "هاتف موثّق",
      cls: "bg-[#EDE5E0] text-[#262124] border-[#DFD2CB]",
      icon: <CheckCircle2 className="w-3 h-3 text-[#2C6650]" />,
    },
    photo: {
      label: "تم التحقق من الصورة",
      cls: "bg-[#E9F3EE] text-[#2C6650] border-[#2C6650]/20",
      icon: <ShieldCheck className="w-3.5 h-3.5 text-[#2C6650]" />,
    },
    pro_access: {
      label: "تعاونات مهنية مفعّلة",
      cls: "bg-[#F4ECE5] text-[#AA8065] border-[#AA8065]/30",
      icon: <Sparkles className="w-3 h-3 text-[#AA8065]" />,
    },
  }[kind];

  return (
    <button
      type="button"
      onClick={onClick}
      className={`inline-flex items-center gap-1 px-2.5 py-1 rounded-full border text-[11px] font-medium hover:opacity-90 transition ${config.cls}`}
    >
      {config.icon}
      <span>{config.label}</span>
    </button>
  );
};

export const BookingOriginBadge: React.FC<{ origin?: BookingOriginSource }> = ({
  origin = "MARKETPLACE_DISCOVERY",
}) => {
  const map: Record<BookingOriginSource, { label: string; cls: string }> = {
    MARKETPLACE_DISCOVERY: {
      label: "اكتشاف المنصة",
      cls: "bg-[#F3E7E8] text-[#8D545A] border-[#B88489]/30",
    },
    BRAND_SHARE_LINK: {
      label: "رابط مشاركة البراند • ٠٪ عمولة",
      cls: "bg-[#F4ECE5] text-[#AA8065] border-[#AA8065]/30",
    },
    RETURNING_CLIENT: {
      label: "عميلة عائدة • ٠٪ عمولة اكتساب",
      cls: "bg-[#E9F3EE] text-[#2C6650] border-[#2C6650]/20",
    },
    MANUAL_EXTERNAL: {
      label: "حجز خارجي (واتساب/هاتف) • بدون عمولة",
      cls: "bg-[#EDE5E0] text-[#262124] border-[#DFD2CB]",
    },
  };
  const item = map[origin];
  return (
    <span
      className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-[10.5px] font-medium border ${item.cls}`}
    >
      {item.label}
    </span>
  );
};

export const ContractEligibilityBadge: React.FC<{
  state?: ModelContractEligibilityState;
}> = ({ state = "ELIGIBLE_FOR_AGREEMENT" }) => {
  const map: Record<ModelContractEligibilityState, { label: string; cls: string }> = {
    ELIGIBLE_FOR_AGREEMENT: {
      label: "مؤهلة لإبرام الاتفاق",
      cls: "bg-[#E9F3EE] text-[#2C6650] border-[#2C6650]/20",
    },
    PENDING_REVIEW: {
      label: "قيد مراجعة السياسة القانونية (١٨–٢٠)",
      cls: "bg-[#FAF1E4] text-[#94601E] border-[#94601E]/25",
    },
    ADDITIONAL_EVIDENCE_REQUIRED: {
      label: "مطلوب مستند أهلية إضافي",
      cls: "bg-[#F3E7E8] text-[#8D545A] border-[#B88489]/30",
    },
    MANUAL_REVIEW: {
      label: "قيد المراجعة اليدوية للأهلية",
      cls: "bg-[#F4ECE5] text-[#AA8065] border-[#AA8065]/30",
    },
    NOT_ELIGIBLE: {
      label: "غير مستوفية لشروط التعاقد",
      cls: "bg-[#FAEDED] text-[#9B3737] border-[#9B3737]/25",
    },
  };
  const item = map[state];
  return (
    <span
      className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-[10.5px] font-medium border ${item.cls}`}
    >
      {item.label}
    </span>
  );
};

export const SubscriptionStateBadge: React.FC<{ state: SubscriptionState }> = ({ state }) => {
  const map: Record<SubscriptionState, { label: string; cls: string }> = {
    FREE: { label: "الباقة الأساسية المجانية", cls: "bg-[#EDE5E0] text-[#262124]" },
    TRIAL_ACTIVE: {
      label: "فترة تجريبية مجانية نشطة",
      cls: "bg-[#F4ECE5] text-[#AA8065] border border-[#AA8065]/35",
    },
    PRO_ACTIVE: { label: "باقة Pro نشطة (تجريبي)", cls: "bg-[#E9F3EE] text-[#2C6650]" },
    BILLING_PENDING: {
      label: "الفوترة معلّقة / تعذّر التحقق",
      cls: "bg-[#FAF1E4] text-[#94601E] border border-[#94601E]/25",
    },
    CANCEL_SCHEDULED: { label: "إلغاء التجديد مجدول", cls: "bg-[#F3E7E8] text-[#8D545A]" },
    TRIAL_EXPIRED: {
      label: "انتهت التجربة • السجلات محفوظة",
      cls: "bg-[#FAEDED] text-[#9B3737] border border-[#9B3737]/20",
    },
  };
  const item = map[state];
  return (
    <span
      className={`inline-flex items-center px-2.5 py-1 rounded-full text-[11px] font-medium ${item.cls}`}
    >
      {item.label}
    </span>
  );
};

export const EntitlementOriginBadge: React.FC<{ kind: EntitlementOriginKind }> = ({ kind }) => {
  const map: Record<EntitlementOriginKind, { label: string; cls: string }> = {
    PAID_VERIFIED: {
      label: "اشتراك تجاري مدفوع وموثق",
      cls: "bg-[#2C6650] text-white",
    },
    PROMOTIONAL_GRANT: {
      label: "منحة ترويجية مجانية (٠ ج.م • ليست إيراداً)",
      cls: "bg-[#F4ECE5] text-[#AA8065] border border-[#AA8065]/40",
    },
    TRIAL: {
      label: "فترة تجريبية مؤقتة (Trial)",
      cls: "bg-[#F3E7E8] text-[#8D545A] border border-[#B88489]/35",
    },
    FREE_BASE: {
      label: "الباقة الأساسية المجانية",
      cls: "bg-[#EDE5E0] text-[#262124]",
    },
  };
  const item = map[kind];
  return (
    <span
      className={`inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-[11px] font-medium ${item.cls}`}
    >
      <Sparkles className="w-3 h-3 shrink-0" />
      <span>{item.label}</span>
    </span>
  );
};

export const PromotionalGrantStatusBadge: React.FC<{ status: PromotionalGrantStatus }> = ({
  status,
}) => {
  const map: Record<PromotionalGrantStatus, { label: string; cls: string }> = {
    ACTIVE: {
      label: "منحة مجانية نشطة",
      cls: "bg-[#E9F3EE] text-[#2C6650] border border-[#2C6650]/20",
    },
    EXPIRING_SOON: {
      label: "تنتهي قريباً (بدون سحب تلقائي)",
      cls: "bg-[#FAF1E4] text-[#94601E] border border-[#94601E]/25",
    },
    EXPIRED: {
      label: "منتهية • السجلات محفوظة بالكامل",
      cls: "bg-[#EDE5E0] text-[#6E6268] border border-[#DFD2CB]",
    },
    REVOKED: {
      label: "مسحوبة بقرار إداري موثق",
      cls: "bg-[#FAEDED] text-[#9B3737] border border-[#9B3737]/25",
    },
  };
  const item = map[status];
  return (
    <span
      className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-medium ${item.cls}`}
    >
      {item.label}
    </span>
  );
};

export const RatingStars: React.FC<{ rating: number; count?: number }> = ({ rating, count }) => (
  <div className="inline-flex items-center gap-1 text-[12px] font-medium text-[#262124] tabular-nums">
    <Star className="w-3.5 h-3.5 fill-[#AA8065] text-[#AA8065]" />
    <span>{rating.toFixed(1)}</span>
    {count !== undefined && <span className="text-[#6E6268] font-normal">({count})</span>}
  </div>
);

// Bottom Sheet inside the Android frame
export const BottomSheet: React.FC<{
  open: boolean;
  onClose: () => void;
  title: string;
  subtitle?: string;
  children: React.ReactNode;
}> = ({ open, onClose, title, subtitle, children }) => {
  if (!open) return null;
  return (
    <div className="fixed md:absolute inset-0 z-50 flex flex-col justify-end bg-[#262124]/50 backdrop-blur-[2px] animate-fade">
      <button
        type="button"
        aria-label="إغلاق"
        onClick={onClose}
        className="absolute inset-0 cursor-default"
        tabIndex={-1}
      />
      <div
        className="relative w-full max-h-[86%] bg-[#F7F3EF] rounded-t-[30px] border-t border-[#DFD2CB] shadow-2xl flex flex-col overflow-hidden animate-sheet"
        dir="rtl"
      >
        <div className="pt-2.5 pb-3 px-5 bg-white border-b border-[#DFD2CB]/70 shrink-0">
          <div className="w-10 h-1 rounded-full bg-[#DFD2CB] mx-auto mb-3" />
          <div className="flex items-start justify-between gap-3">
            <div>
              <h3 className="font-editorial text-[19px] font-bold text-[#262124] leading-snug">
                {title}
              </h3>
              {subtitle && <p className="text-[12px] text-[#6E6268] mt-0.5">{subtitle}</p>}
            </div>
            <button
              type="button"
              onClick={onClose}
              aria-label="إغلاق"
              className="w-8 h-8 rounded-full bg-[#F7F3EF] flex items-center justify-center text-[#262124]"
            >
              <X className="w-4 h-4" />
            </button>
          </div>
        </div>
        <div className="p-5 overflow-y-auto thin-scrollbar">{children}</div>
      </div>
    </div>
  );
};

// Full-screen Portfolio Lightbox linked to Bookable Service (PRD FR-D08)
export const PortfolioLightbox: React.FC<{
  item: PortfolioItem | null;
  linkedService?: ServiceItem;
  onClose: () => void;
  onBookService?: (serviceId: string) => void;
  onViewAllServices?: () => void;
  onReport?: () => void;
}> = ({ item, linkedService, onClose, onBookService, onViewAllServices, onReport }) => {
  if (!item) return null;
  return (
    <div
      className="fixed md:absolute inset-0 z-50 bg-[#1B1419]/95 text-[#F7F3EF] flex flex-col justify-between"
      dir="rtl"
    >
      <div className="p-4 flex items-center justify-between">
        <span className="px-3 py-1 rounded-full bg-white/10 text-[11px] text-[#DFD2CB]">
          {item.category}
        </span>
        <div className="flex items-center gap-2">
          {onReport && (
            <button
              type="button"
              onClick={onReport}
              className="px-3 py-1.5 rounded-full bg-white/10 text-[11px] text-[#DFD2CB] hover:bg-white/20"
            >
              إبلاغ
            </button>
          )}
          <button
            type="button"
            onClick={onClose}
            className="w-10 h-10 rounded-full bg-white/15 flex items-center justify-center text-white"
          >
            <X className="w-5 h-5" />
          </button>
        </div>
      </div>

      <div className="flex-1 flex items-center justify-center px-3 overflow-hidden">
        <img
          src={item.imageUrl}
          alt={item.title}
          className="max-h-full max-w-full object-contain rounded-2xl"
        />
      </div>

      <div className="p-5 bg-gradient-to-t from-[#1B1419] via-[#1B1419]/95 to-transparent space-y-3">
        <div className="flex items-center justify-between gap-2">
          <h3 className="font-editorial text-[21px] text-white">{item.title}</h3>
          {item.collaborationTag && (
            <span className="px-2.5 py-0.5 rounded-full bg-[#AA8065]/25 border border-[#AA8065]/40 text-[10.5px] text-[#DFD2CB]">
              {item.collaborationTag}
            </span>
          )}
        </div>
        <p className="text-[13px] text-[#DFD2CB] leading-relaxed">{item.caption}</p>

        {linkedService && linkedService.active && onBookService && (
          <div className="pt-2 border-t border-white/15 flex items-center justify-between gap-3">
            <div>
              <p className="text-[11px] text-[#B88489]">الخدمة المرتبطة بهذه الإطلالة</p>
              <p className="text-[13.5px] font-medium text-white">{linkedService.title}</p>
              <p className="text-[12px] text-[#DFD2CB] tabular-nums">
                تبدأ من {formatEgp(linkedService.basePriceEgp)}
              </p>
            </div>
            <Button
              variant="secondary"
              size="sm"
              onClick={() => {
                onClose();
                onBookService(linkedService.id);
              }}
            >
              احجزي الخدمة
            </Button>
          </div>
        )}
        {(!linkedService || !linkedService.active) && onViewAllServices && (
          <div className="pt-2 border-t border-white/15 flex items-center justify-between gap-3">
            <p className="text-[12px] text-[#DFD2CB]">
              هذا العمل للعرض الفني وغير مرتبط بخدمة منفردة مباشرة.
            </p>
            <Button
              variant="outline"
              size="sm"
              className="!border-white/30 !text-white shrink-0"
              onClick={() => {
                onClose();
                onViewAllServices();
              }}
            >
              عرض الخدمات
            </Button>
          </div>
        )}
      </div>
    </div>
  );
};

export const ConfirmationDialog: React.FC<{
  open: boolean;
  onClose: () => void;
  title: string;
  description: string;
  confirmLabel: string;
  cancelLabel?: string;
  destructive?: boolean;
  onConfirm: () => void;
}> = ({
  open,
  onClose,
  title,
  description,
  confirmLabel,
  cancelLabel = "تراجع",
  destructive = true,
  onConfirm,
}) => {
  if (!open) return null;
  return (
    <BottomSheet open={open} onClose={onClose} title={title}>
      <div className="space-y-4">
        <div className="p-3.5 rounded-xl bg-[#FAF1E4] border border-[#94601E]/25 flex items-start gap-2.5 text-[12.5px] text-[#262124] leading-relaxed">
          <AlertTriangle className="w-4 h-4 text-[#94601E] shrink-0 mt-0.5" />
          <span>{description}</span>
        </div>
        <div className="grid grid-cols-2 gap-2.5">
          <Button variant="outline" onClick={onClose}>
            {cancelLabel}
          </Button>
          <Button
            variant={destructive ? "destructive" : "primary"}
            onClick={() => {
              onConfirm();
              onClose();
            }}
          >
            {confirmLabel}
          </Button>
        </div>
      </div>
    </BottomSheet>
  );
};

export const OfflineNetworkBanner: React.FC<{ onReconnect: () => void }> = ({ onReconnect }) => (
  <div className="mx-4 my-3 p-3.5 rounded-2xl bg-[#FAF1E4] border border-[#94601E]/30 flex items-center justify-between gap-3">
    <div className="flex items-start gap-2.5">
      <WifiOff className="w-4 h-4 text-[#94601E] shrink-0 mt-0.5" />
      <div>
        <p className="text-[12.5px] font-semibold text-[#262124]">
          اتصال بطيء أو غير متصل بالإنترنت
        </p>
        <p className="text-[11px] text-[#6E6268] leading-relaxed">
          نعرض النسخة المخزنة مؤقتاً بصور مضغوطة. تتوقف عمليات تأكيد الحجز الذرية حتى عودة الشبكة.
        </p>
      </div>
    </div>
    <button
      type="button"
      onClick={onReconnect}
      className="px-2.5 py-1.5 rounded-lg bg-[#2B2028] text-white text-[11px] font-medium shrink-0"
    >
      استعادة
    </button>
  </div>
);

export const AuthExpiredStateView: React.FC<{
  onReauthenticate: () => void;
  onDismiss: () => void;
}> = ({ onReauthenticate, onDismiss }) => (
  <div className="my-8 mx-4 p-6 rounded-2xl bg-white border border-[#DFD2CB] text-center space-y-3.5">
    <div className="w-12 h-12 rounded-full bg-[#F4ECE5] mx-auto flex items-center justify-center text-[#AA8065]">
      <KeyRound className="w-5 h-5" />
    </div>
    <h3 className="text-[16px] font-semibold text-[#262124]">انتهت صلاحية الجلسة الأمنية</h3>
    <p className="text-[12.5px] text-[#6E6268] leading-relaxed">
      لحماية بيانات حسابكِ وحجوزاتك، يلزم إعادة تأكيد رقم الهاتف برمز تحقق سريع دون فقد أي مسودة حجز
      حالية.
    </p>
    <div className="space-y-2 pt-1">
      <Button fullWidth size="sm" onClick={onReauthenticate}>
        إعادة توثيق الجلسة عبر OTP
      </Button>
      <Button variant="ghost" fullWidth size="sm" onClick={onDismiss}>
        العودة للوضع الطبيعي (محاكاة)
      </Button>
    </div>
  </div>
);

// UI State Views (Empty, Loading, Error, Restricted)
export const EmptyStateView: React.FC<{
  title: string;
  description: string;
  actionLabel?: string;
  onAction?: () => void;
}> = ({ title, description, actionLabel, onAction }) => (
  <div className="my-8 mx-4 p-7 rounded-3xl bg-white border border-[#DFD2CB]/80 text-center space-y-3 animate-rise">
    <div className="w-16 h-20 arch bg-[linear-gradient(180deg,#F4ECE5,#F7F3EF)] border border-[#AA8065]/40 mx-auto flex items-center justify-center">
      <Sparkle className="w-5 h-5" animated />
    </div>
    <h3 className="font-editorial text-[19px] font-bold text-[#262124]">{title}</h3>
    <p className="text-[13px] text-[#6E6268] leading-relaxed">{description}</p>
    {actionLabel && onAction && (
      <div className="pt-2">
        <Button variant="outline" size="sm" onClick={onAction}>
          {actionLabel}
        </Button>
      </div>
    )}
  </div>
);

export const LoadingSkeletonView: React.FC<{ label?: string }> = ({
  label = "جاري تحميل المحتوى...",
}) => (
  <div className="p-4 space-y-4">
    <p className="text-[12px] text-[#6E6268] text-center">{label}</p>
    <div className="h-48 rounded-3xl shimmer" />
    <div className="space-y-2">
      <div className="h-4 w-2/3 rounded-full shimmer" />
      <div className="h-3 w-1/2 rounded-full shimmer" />
    </div>
    <div className="grid grid-cols-2 gap-3">
      <div className="h-40 arch shimmer" />
      <div className="h-40 arch shimmer" />
    </div>
  </div>
);

export const ErrorStateView: React.FC<{ onRetry: () => void }> = ({ onRetry }) => (
  <div className="my-8 mx-4 p-7 rounded-2xl bg-white border border-[#9B3737]/25 text-center space-y-3">
    <div className="w-12 h-12 rounded-full bg-[#FAEDED] mx-auto flex items-center justify-center text-[#9B3737]">
      <AlertCircle className="w-5 h-5" />
    </div>
    <h3 className="text-[15.5px] font-semibold text-[#262124]">تعذّر الاتصال مؤقتاً</h3>
    <p className="text-[13px] text-[#6E6268] leading-relaxed">
      تحققي من اتصال الإنترنت ثم أعيدي المحاولة. لم يتم خصم أو تكرار أي طلب حجز بفضل حماية عدم
      التكرار.
    </p>
    <div className="pt-2">
      <Button
        variant="primary"
        size="sm"
        icon={<RefreshCw className="w-4 h-4" />}
        onClick={onRetry}
      >
        إعادة المحاولة
      </Button>
    </div>
  </div>
);

export const RestrictedAccessView: React.FC<{
  title: string;
  description: string;
  checklist?: string[];
  primaryActionLabel?: string;
  onPrimaryAction?: () => void;
  secondaryActionLabel?: string;
  onSecondaryAction?: () => void;
}> = ({
  title,
  description,
  checklist,
  primaryActionLabel,
  onPrimaryAction,
  secondaryActionLabel,
  onSecondaryAction,
}) => (
  <div className="p-5 space-y-4">
    <div className="p-6 rounded-2xl bg-white border border-[#DFD2CB] space-y-4">
      <div className="w-12 h-12 rounded-2xl bg-[#2B2028] text-[#F7F3EF] flex items-center justify-center">
        <Lock className="w-5 h-5" strokeWidth={1.7} />
      </div>
      <div className="space-y-1.5">
        <span className="text-[11px] font-medium text-[#AA8065]">حماية الخصوصية والصلاحيات</span>
        <h2 className="text-[18px] font-semibold text-[#262124]">{title}</h2>
        <p className="text-[13.5px] text-[#6E6268] leading-relaxed">{description}</p>
      </div>

      {checklist && checklist.length > 0 && (
        <div className="p-4 rounded-xl bg-[#F7F3EF] border border-[#DFD2CB]/70 space-y-2.5">
          <p className="text-[12px] font-semibold text-[#2B2028]">متطلبات تفعيل الصلاحية المهنية:</p>
          {checklist.map((item, idx) => (
            <div key={idx} className="flex items-start gap-2 text-[12.5px] text-[#262124]">
              <span className="w-5 h-5 rounded-full bg-white border border-[#DFD2CB] text-[11px] flex items-center justify-center shrink-0 mt-0.5 tabular-nums">
                {idx + 1}
              </span>
              <span>{item}</span>
            </div>
          ))}
        </div>
      )}

      <div className="space-y-2 pt-2">
        {primaryActionLabel && onPrimaryAction && (
          <Button fullWidth onClick={onPrimaryAction}>
            {primaryActionLabel}
          </Button>
        )}
        {secondaryActionLabel && onSecondaryAction && (
          <Button variant="outline" fullWidth onClick={onSecondaryAction}>
            {secondaryActionLabel}
          </Button>
        )}
      </div>
    </div>
  </div>
);
