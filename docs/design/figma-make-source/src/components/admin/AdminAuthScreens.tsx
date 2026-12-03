import React, { useState } from "react";
import {
  AlertTriangle,
  CheckCircle2,
  KeyRound,
  Lock,
  RefreshCw,
  ShieldAlert,
  ShieldCheck,
} from "lucide-react";
import { ADMIN_ROLE_META } from "../../data/adminAndRetentionData";
import { usePrototype } from "../../store/PrototypeContext";
import { AdminStaffRole } from "../../types/prototype";
import { Button, Wordmark } from "../ui/DesignSystem";

export const AdminAuthGateScreens: React.FC = () => {
  const { adminAuthStage, setAdminAuthStage, adminRole, setAdminRole, adminStaff } = usePrototype();

  const [email, setEmail] = useState("karim@beautystudio.internal");
  const [password, setPassword] = useState("••••••••••••");
  const [mfaCode, setMfaCode] = useState("492810");

  const activeStaff = adminStaff.find((s) => s.role === adminRole) || adminStaff[0];

  if (adminAuthStage === "unauthorized") {
    return (
      <div
        dir="rtl"
        className="min-h-[calc(100dvh-56px)] bg-[#F7F3EF] flex items-center justify-center p-6"
      >
        <div className="max-w-lg w-full p-8 rounded-3xl bg-white border border-[#9B3737]/30 shadow-xl space-y-5">
          <div className="w-14 h-14 rounded-2xl bg-[#FAEDED] text-[#9B3737] flex items-center justify-center">
            <ShieldAlert className="w-7 h-7" />
          </div>
          <div className="space-y-2">
            <span className="text-[11px] font-semibold tracking-wider text-[#9B3737]">
              HTTP 403 • UNAUTHORIZED_ADMIN_ACCESS
            </span>
            <h1 className="font-editorial text-[26px] font-bold text-[#262124]">
              وصول غير مصرح به للوحة الإدارة الداخلية
            </h1>
            <p className="text-[13.5px] text-[#6E6268] leading-relaxed">
              لوحة الإدارة والنمو مفصولة تماماً عن مستخدمي تطبيق أندرويد العام. هذا الحساب ليس ضمن
              جدول العضويات الإدارية النشطة (
              <code className="text-[12px]">admin_staff_memberships</code>) على خادم Supabase.
            </p>
          </div>
          <div className="p-3.5 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] text-[12px] text-[#6E6268]">
            تم تسجيل محاولة الوصول تلقائياً في سجل التدقيق الأمني (
            <code className="text-[11px]">admin_audit_events</code>) مع عنوان الجلسة ومعرف الطلب.
          </div>
          <div className="flex items-center gap-3">
            <Button fullWidth onClick={() => setAdminAuthStage("login")}>
              العودة لتسجيل دخول فريق الإدارة
            </Button>
          </div>
        </div>
      </div>
    );
  }

  if (adminAuthStage === "session_expired") {
    return (
      <div
        dir="rtl"
        className="min-h-[calc(100dvh-56px)] bg-[#F7F3EF] flex items-center justify-center p-6"
      >
        <div className="max-w-lg w-full p-8 rounded-3xl bg-white border border-[#DFD2CB] shadow-xl space-y-5">
          <div className="w-14 h-14 rounded-2xl bg-[#FAF1E4] text-[#94601E] flex items-center justify-center">
            <RefreshCw className="w-6 h-6" />
          </div>
          <div className="space-y-2">
            <span className="text-[11px] font-semibold text-[#94601E]">
              SESSION_EXPIRED • RE-AUTH_MFA_REQUIRED
            </span>
            <h1 className="font-editorial text-[26px] font-bold text-[#262124]">
              انتهت صلاحية الجلسة الإدارية المحمية
            </h1>
            <p className="text-[13.5px] text-[#6E6268] leading-relaxed">
              وفق سياسة أمان لوحة التحكم (System Design §39.1)، تنتهي جلسات الإدارة تلقائياً عند
              الخمول أو تغير الصلاحيات، ويلزم إعادة التحقق الثنائي (MFA) قبل تنفيذ أي أمر عبر{" "}
              <code className="text-[12px]">ops-command</code>.
            </p>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <Button variant="outline" onClick={() => setAdminAuthStage("login")}>
              تبديل حساب الموظف
            </Button>
            <Button onClick={() => setAdminAuthStage("mfa")}>إعادة تأكيد رمز MFA</Button>
          </div>
        </div>
      </div>
    );
  }

  if (adminAuthStage === "mfa") {
    return (
      <div
        dir="rtl"
        className="min-h-[calc(100dvh-56px)] bg-[#221A20] text-[#F7F3EF] flex items-center justify-center p-6 grain relative overflow-hidden"
      >
        <div className="absolute inset-0 light-bloom pointer-events-none opacity-60" />
        <div className="relative max-w-md w-full p-8 rounded-3xl bg-[#F7F3EF] text-[#262124] border border-[#DFD2CB] shadow-2xl space-y-5">
          <div className="flex items-center justify-between">
            <Wordmark size="sm" />
            <span className="px-2.5 py-1 rounded-full bg-[#E9F3EE] text-[#2C6650] text-[11px] font-semibold flex items-center gap-1">
              <ShieldCheck className="w-3.5 h-3.5" />
              AAL2 • MFA إلزامي
            </span>
          </div>

          <div className="space-y-1.5">
            <h1 className="font-editorial text-[25px] font-bold text-[#2B2028]">
              التحقق الثنائي (MFA Challenge)
            </h1>
            <p className="text-[12.5px] text-[#6E6268] leading-relaxed">
              أدخل الرمز السداسي من تطبيق المصادقة المربوط بحساب{" "}
              <strong className="text-[#262124]">{activeStaff.name}</strong> (
              {ADMIN_ROLE_META[adminRole].labelAr}).
            </p>
          </div>

          <div className="space-y-2">
            <label className="text-[12px] font-semibold text-[#2B2028]">
              رمز المصادقة الموقوت (TOTP — 6 أرقام)
            </label>
            <input
              type="text"
              dir="ltr"
              maxLength={6}
              value={mfaCode}
              onChange={(e) => setMfaCode(e.target.value)}
              className="w-full min-h-[52px] px-4 rounded-2xl bg-white border-2 border-[#2B2028] text-center text-[22px] tracking-[0.45em] font-bold tabular-nums text-[#2B2028]"
            />
          </div>

          <div className="p-3 rounded-2xl bg-[#F4ECE5] border border-[#AA8065]/35 text-[11.5px] text-[#262124] leading-relaxed">
            لا يتم تخزين مفاتيح <code className="text-[11px]">service_role</code> في المتصفح مطلقاً؛
            يصدر هذا التحقق رمز جلسة قصير العمر بمستوى ضمان{" "}
            <code className="text-[11px]">aal2</code> يُفحص على الخادم مع كل أمر إداري.
          </div>

          <div className="space-y-2.5">
            <Button
              fullWidth
              disabled={mfaCode.trim().length < 6}
              onClick={() => setAdminAuthStage("authenticated")}
            >
              تأكيد الرمز والدخول للوحة الإدارة
            </Button>
            <Button variant="ghost" fullWidth size="sm" onClick={() => setAdminAuthStage("login")}>
              رجوع لتسجيل الدخول
            </Button>
          </div>
        </div>
      </div>
    );
  }

  // Default: Admin Sign-In Screen
  return (
    <div
      dir="rtl"
      className="min-h-[calc(100dvh-56px)] bg-[#221A20] text-[#F7F3EF] flex items-center justify-center p-6 grain relative overflow-hidden"
    >
      <div className="absolute inset-0 light-bloom pointer-events-none opacity-65" />
      <div className="relative max-w-4xl w-full grid md:grid-cols-5 rounded-[32px] overflow-hidden border border-white/15 shadow-2xl bg-[#F7F3EF] text-[#262124]">
        {/* Right Editorial Security Column */}
        <div className="md:col-span-2 p-8 bg-[#2B2028] text-[#F7F3EF] flex flex-col justify-between space-y-6">
          <div className="space-y-4">
            <Wordmark size="md" foil subtitle="لوحة الإدارة والنمو الداخلية • V1" />
            <h2 className="font-editorial text-[26px] leading-snug font-bold">
              مركز التحكم التشغيلي والحوكمة الآمنة
            </h2>
            <p className="text-[12.5px] text-[#DFD2CB] leading-relaxed">
              واجهة ويب داخلية محمية لفريق المنصة فقط — منفصلة كلياً عن تطبيق أندرويد العام ولا تمثل
              متجر ويب للعميلات.
            </p>
          </div>

          <div className="space-y-2.5 text-[11.5px] text-[#DFD2CB]">
            <div className="flex items-center gap-2">
              <CheckCircle2 className="w-4 h-4 text-[#E8CDB8] shrink-0" />
              <span>Supabase Auth + MFA إلزامي لكل عضو إدارة</span>
            </div>
            <div className="flex items-center gap-2">
              <CheckCircle2 className="w-4 h-4 text-[#E8CDB8] shrink-0" />
              <span>صلاحيات أدوار دقيقة (RBAC) وموافقة ثنائية للعمليات الحساسة</span>
            </div>
            <div className="flex items-center gap-2">
              <CheckCircle2 className="w-4 h-4 text-[#E8CDB8] shrink-0" />
              <span>سجل تدقيق غير قابل للتعديل أو الحذف (Append-only Audit)</span>
            </div>
          </div>
        </div>

        {/* Left Login Form */}
        <div className="md:col-span-3 p-8 space-y-5">
          <div className="flex items-center justify-between">
            <div>
              <span className="text-[11px] font-semibold text-[#AA8065]">
                INTERNAL STAFF SIGN-IN
              </span>
              <h1 className="text-[20px] font-bold text-[#262124]">تسجيل دخول فريق الإدارة</h1>
            </div>
            <Lock className="w-5 h-5 text-[#2B2028]" />
          </div>

          <div className="space-y-3">
            <div className="space-y-1">
              <label className="text-[12px] font-medium text-[#262124]">
                اختر دور الموظف للمحاكاة قبل الدخول:
              </label>
              <select
                value={adminRole}
                onChange={(e) => {
                  const nextRole = e.target.value as AdminStaffRole;
                  setAdminRole(nextRole);
                  const member = adminStaff.find((m) => m.role === nextRole);
                  if (member) setEmail(member.email);
                }}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13px] font-medium text-[#2B2028]"
              >
                {(Object.keys(ADMIN_ROLE_META) as AdminStaffRole[]).map((r) => (
                  <option key={r} value={r}>
                    {ADMIN_ROLE_META[r].labelAr}
                  </option>
                ))}
              </select>
            </div>

            <div className="space-y-1">
              <label className="text-[12px] font-medium text-[#262124]">البريد المؤسسي</label>
              <input
                type="email"
                dir="ltr"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13.5px]"
              />
            </div>

            <div className="space-y-1">
              <label className="text-[12px] font-medium text-[#262124]">كلمة المرور</label>
              <input
                type="password"
                dir="ltr"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                className="w-full min-h-[44px] px-3.5 rounded-xl bg-white border border-[#DFD2CB] text-[13.5px]"
              />
            </div>
          </div>

          <Button
            fullWidth
            icon={<KeyRound className="w-4 h-4" />}
            onClick={() => setAdminAuthStage("mfa")}
          >
            متابعة إلى التحقق الثنائي (MFA)
          </Button>

          <div className="pt-3 border-t border-[#DFD2CB] flex flex-wrap items-center justify-between gap-2 text-[11.5px]">
            <span className="text-[#6E6268]">معاينة حالات الحماية الأمنية:</span>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => setAdminAuthStage("unauthorized")}
                className="px-2.5 py-1 rounded-lg bg-[#FAEDED] text-[#9B3737] font-medium"
              >
                دخول غير مصرح (403)
              </button>
              <button
                type="button"
                onClick={() => setAdminAuthStage("session_expired")}
                className="px-2.5 py-1 rounded-lg bg-[#FAF1E4] text-[#94601E] font-medium"
              >
                انتهاء الجلسة
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};

export const SensitiveActionConfirmModal: React.FC<{
  open: boolean;
  title: string;
  description: string;
  requiresSecondApprover?: boolean;
  confirmLabel: string;
  onClose: () => void;
  onConfirm: (reason: string) => void;
}> = ({
  open,
  title,
  description,
  requiresSecondApprover = false,
  confirmLabel,
  onClose,
  onConfirm,
}) => {
  const [reason, setReason] = useState("إجراء إداري مبرر ومطابق لسياسة التشغيل المعتمدة في V1.");
  if (!open) return null;

  return (
    <div
      dir="rtl"
      className="fixed inset-0 z-50 bg-[#221A20]/55 backdrop-blur-[2px] flex items-center justify-center p-4"
    >
      <div className="max-w-lg w-full rounded-3xl bg-[#F7F3EF] border border-[#DFD2CB] shadow-2xl overflow-hidden">
        <div className="p-5 bg-white border-b border-[#DFD2CB] flex items-center gap-2.5">
          <AlertTriangle className="w-5 h-5 text-[#94601E] shrink-0" />
          <h3 className="font-editorial text-[20px] font-bold text-[#262124]">{title}</h3>
        </div>
        <div className="p-5 space-y-4">
          <p className="text-[13px] text-[#262124] leading-relaxed">{description}</p>

          {requiresSecondApprover && (
            <div className="p-3 rounded-2xl bg-[#FAF1E4] border border-[#94601E]/30 text-[11.5px] text-[#94601E]">
              <strong>مطلوب اعتماد ثانوي (Two-Person Approval):</strong> لا يُسمح بالموافقة الذاتية
              على العمليات الجماعية أو الحساسة؛ يُسجل معرف المعتمد في سجل التدقيق غير القابل للتعديل.
            </div>
          )}

          <div className="space-y-1.5">
            <label className="text-[12px] font-semibold text-[#2B2028]">
              سبب الإجراء الإلزامي (يُسجل في Audit Log):
            </label>
            <textarea
              rows={2}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
              className="w-full p-3 rounded-xl bg-white border border-[#DFD2CB] text-[12.5px]"
            />
          </div>

          <div className="grid grid-cols-2 gap-3 pt-1">
            <Button variant="outline" onClick={onClose}>
              إلغاء وتراجع
            </Button>
            <Button
              disabled={reason.trim().length < 5}
              onClick={() => {
                onConfirm(reason.trim());
                onClose();
              }}
            >
              {confirmLabel}
            </Button>
          </div>
        </div>
      </div>
    </div>
  );
};
