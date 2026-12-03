import React from "react";
import {
  AlertTriangle,
  ArrowLeft,
  Box,
  Building2,
  CheckCircle2,
  Layers,
  Lock,
  ShieldCheck,
  Sparkles,
  Tag,
} from "lucide-react";
import { EXTRA_EDITORIAL_PHOTOS } from "../../data/adminAndRetentionData";
import { PHOTOS } from "../../data/mockData";
import { usePrototype } from "../../store/PrototypeContext";
import { Button, Ornament, Sparkle, Wordmark } from "../ui/DesignSystem";

export const FutureCommerceRoadmap: React.FC = () => {
  const { setWorkspaceMode } = usePrototype();

  return (
    <div dir="rtl" className="min-h-[calc(100dvh-56px)] bg-[#F7F3EF] py-8 px-4 md:px-8">
      <div className="max-w-6xl mx-auto space-y-6">
        {/* Non-Negotiable Scope Banner */}
        <div className="p-4 rounded-2xl bg-[#2B2028] text-[#F7F3EF] border-2 border-[#AA8065] flex flex-wrap items-center justify-between gap-3 shadow-lg">
          <div className="flex items-center gap-3">
            <span className="px-3 py-1 rounded-full bg-[#9B3737] text-white text-[11.5px] font-bold tracking-wider">
              FUTURE RELEASE — NOT INCLUDED IN V1
            </span>
            <span className="text-[13px] font-medium text-[#DFD2CB]">
              القسم ٢٠ — خارطة طريق التجارة الإلكترونية المستقبلية (خارج نطاق الإصدار الأول بالكامل)
            </span>
          </div>
          <Button
            size="sm"
            variant="outline"
            className="!border-white/30 !text-white"
            onClick={() => setWorkspaceMode("overview")}
          >
            العودة لنظرة المشروع الموحّد (00–20)
          </Button>
        </div>

        {/* Hero Concept Overview */}
        <div className="rounded-[32px] bg-white border border-[#DFD2CB] overflow-hidden grid lg:grid-cols-12 shadow-sm">
          <div className="lg:col-span-7 p-7 md:p-9 space-y-4">
            <div className="flex items-center gap-2">
              <Wordmark size="sm" />
              <span className="px-2.5 py-0.5 rounded-full bg-[#FAF1E4] border border-[#94601E]/30 text-[#94601E] text-[11px] font-semibold">
                P2 Concept Only • PRD §32 & System Design §40
              </span>
            </div>
            <h1 className="font-editorial text-[32px] leading-tight font-bold text-[#262124]">
              تصور التوسع المستقبلي: Beauty Shop &amp; Pro Supply
            </h1>
            <p className="text-[13.5px] text-[#6E6268] leading-relaxed">
              يوضح هذا القسم المعزول الرؤية المستقبلية لمرحلة ما بعد V1 دون إضافة أي سلة تسوق أو دفع
              منتجات أو تسجيل تجار داخل تطبيق أندرويد الحالي أو لوحة الإدارة التشغيلية في الإصدار
              الأول.
            </p>
            <Ornament className="max-w-xs" />
            <div className="p-4 rounded-2xl bg-[#F7F3EF] border border-[#DFD2CB] space-y-1.5 text-[12px]">
              <p className="font-bold text-[#2B2028]">
                ضمانات عزل الإصدار الأول (No-Shop Guarantee in V1 — AT-63):
              </p>
              <p className="text-[#6E6268]">
                • لا يوجد تبويب متجر (Shop) في شريط التنقل السفلي لتطبيق أندرويد في V1.
              </p>
              <p className="text-[#6E6268]">
                • لا توجد بطاقات منتجات أو سلة أو شحن أو استرجاع في استكشاف العميلة الحالي.
              </p>
              <p className="text-[#6E6268]">
                • لا خلط بين حجوزات الخدمات (<code className="text-[11px]">service_bookings</code>)
                وطلبات السلع المستقبلية.
              </p>
            </div>
          </div>

          <div className="lg:col-span-5 relative min-h-[280px] bg-[#221A20]">
            <img
              src={EXTRA_EDITORIAL_PHOTOS.proStudioBrushAction}
              alt="تصور مستلزمات التجميل الاحترافية المستقبلي"
              className="w-full h-full object-cover opacity-80"
            />
            <div className="absolute inset-0 bg-gradient-to-t from-[#221A20] via-[#221A20]/30 to-transparent" />
            <div className="absolute top-4 left-4 px-3 py-1 rounded-full bg-[#9B3737] text-white text-[10.5px] font-bold">
              FUTURE RELEASE — NOT INCLUDED IN V1
            </div>
            <div className="absolute bottom-5 right-5 left-5 text-[#F7F3EF] space-y-1">
              <span className="text-[11px] text-[#E8CDB8] font-semibold">
                CONCEPTUAL PREVIEW ONLY
              </span>
              <p className="font-editorial text-[21px] font-bold">
                من الإطلالة الملهمة إلى الأدوات المرخصة — في مرحلة مستقلة لاحقة
              </p>
            </div>
          </div>
        </div>

        {/* Four Conceptual Pillars (Read-Only Architectural Cards) */}
        <div className="grid md:grid-cols-2 gap-4">
          {[
            {
              badge: "FUTURE RELEASE — NOT INCLUDED IN V1",
              title: "١. متجر الجمال العام (Future Beauty Shop — FR-EC01)",
              desc: "تجربة تصفح مستقلة للمنتجات ومستحضرات التجميل المرخصة قانونياً للأدوار الأربعة، بمخزون مستقل وسياسات استرجاع وحماية مستهلك منفصلة عن مواعيد الخدمات.",
              img: PHOTOS.makeupTexture,
            },
            {
              badge: "FUTURE RELEASE — NOT INCLUDED IN V1",
              title: "٢. إمدادات المحترفين (Future Pro Supply — FR-EC06)",
              desc: "مستلزمات العمل الاحترافية والكميات المخصصة لخبيرات المكياج والبيوتي سنترز بعد التحقق من الأهلية المهنية — كقدرة شرائية مضافة وليس كدور دخول خامس.",
              img: PHOTOS.artistApplyingBrush,
            },
            {
              badge: "FUTURE RELEASE — NOT INCLUDED IN V1",
              title: "٣. قدرة البائع الموثق (Seller Capability & KYB — FR-EC02)",
              desc: "إضافة اختيارية تتطلب فحص مستندات النشاط التجاري والضريبي وتراخيص تداول مستحضرات التجميل في مصر (هيئة الدواء المصرية)؛ لا تُفتح أبداً بمجرد توثيق الهاتف OTP.",
              img: PHOTOS.studioMinimalWarm,
            },
            {
              badge: "FUTURE RELEASE — NOT INCLUDED IN V1",
              title: "٤. ربط الإطلالة بالمنتجات المستخدمة (Look → Products Concept — FR-EC07)",
              desc: "إشارة تحريرية/تجارية موسومة بشفافية للمنتجات المستخدمة في الإطلالة بإذن ناشر العمل، دون المساس بحقوق صور الموديل في التعاونات أو تحويلها لإعلان ممول تلقائي.",
              img: PHOTOS.closeupGlow,
            },
          ].map((card) => (
            <div
              key={card.title}
              className="p-5 rounded-3xl bg-white border border-[#DFD2CB] space-y-3 relative overflow-hidden"
            >
              <div className="flex items-center justify-between gap-2">
                <span className="px-2.5 py-0.5 rounded-full bg-[#FAEDED] text-[#9B3737] text-[10px] font-bold">
                  {card.badge}
                </span>
                <Lock className="w-4 h-4 text-[#AA8065]" />
              </div>
              <div className="flex items-start gap-3.5">
                <img
                  src={card.img}
                  alt={card.title}
                  className="w-20 h-20 rounded-2xl object-cover shrink-0 border border-[#DFD2CB]"
                />
                <div className="space-y-1">
                  <h3 className="text-[15.5px] font-bold text-[#262124]">{card.title}</h3>
                  <p className="text-[12px] text-[#6E6268] leading-relaxed">{card.desc}</p>
                </div>
              </div>
            </div>
          ))}
        </div>

        {/* Domain Isolation & Release Gates (System Design §40 / AT-64) */}
        <div className="grid lg:grid-cols-2 gap-5">
          <div className="p-6 rounded-3xl bg-white border border-[#DFD2CB] space-y-3">
            <h3 className="text-[16px] font-bold text-[#2B2028] flex items-center gap-2">
              <Layers className="w-4 h-4 text-[#AA8065]" />
              الفصل المعماري للنطاقات (Clean Domain Split)
            </h3>
            <div
              className="p-4 rounded-2xl bg-[#221A20] text-[#E8CDB8] font-mono text-[11.5px] leading-relaxed"
              dir="ltr"
            >
              <p className="text-[#9AE6B4]">// LIVE IN V1 (Active Supabase Schema):</p>
              <p>beauty_services.* + bookings.* + collaborations.* + identity.*</p>
              <p className="mt-3 text-[#FEB2B2]">
                // RESERVED FOR FUTURE RELEASE (Not Deployed in V1):
              </p>
              <p>commerce.catalog.* + commerce.sellers.* + commerce.inventory.*</p>
              <p>+ commerce.orders.* + commerce.payments.* + commerce.fulfillment.*</p>
            </div>
          </div>

          <div className="p-6 rounded-3xl bg-white border border-[#DFD2CB] space-y-3">
            <h3 className="text-[16px] font-bold text-[#2B2028] flex items-center gap-2">
              <ShieldCheck className="w-4 h-4 text-[#2C6650]" />
              بوابات Go / No-Go الإلزامية قبل التفكير في إطلاق Commerce (AT-64)
            </h3>
            <ul className="space-y-2 text-[12px] text-[#262124]">
              {[
                "التحقق من تراخيص الموردين وتسجيل مستحضرات التجميل (KYB & Regulatory).",
                "بناء دفتر أستاذ مستقل للطلبات والمدفوعات والمرتجعات منفصل عن عربون الخدمات الخارجي.",
                "التعاقد مع شركات شحن وتحصيل وضبط سياسات حماية المستهلك المصري.",
                "التحقق من هامش المساهمة ومعدلات المرتجعات قبل بناء أي شاشات شراء.",
              ].map((gate, i) => (
                <li key={i} className="flex items-start gap-2">
                  <AlertTriangle className="w-4 h-4 text-[#94601E] shrink-0 mt-0.5" />
                  <span>{gate}</span>
                </li>
              ))}
            </ul>
          </div>
        </div>
      </div>
    </div>
  );
};
