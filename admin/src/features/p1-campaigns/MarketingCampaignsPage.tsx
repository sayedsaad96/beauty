import { useState } from "react";
import { StatusPill } from "../../design/components";
import "../audit-health/operations.css";

export function MarketingCampaignsPage({
  enabled = false,
}: {
  enabled?: boolean;
}) {
  const [role, setRole] = useState("CLIENT");
  const [city, setCity] = useState("القاهرة");
  const [engagement, setEngagement] = useState("ACTIVE_30D");
  const [weeklyCap, setWeeklyCap] = useState(1);
  const [quietStart, setQuietStart] = useState("22:00");
  const [quietEnd, setQuietEnd] = useState("08:00");
  const [dryRunResult, setDryRunResult] = useState<string | null>(null);

  if (!enabled) {
    return (
      <section className="operations-page">
        <h1>الحملات التسويقية والرسائل المجدولة (P1)</h1>
        <div className="callout-panel">
          <StatusPill enumCode="FLAG_OFF" label="ميزة معطّلة" tone="neutral" />
          <p>
            ميزة <code>marketing_campaigns</code> معطّلة افتراضيًا لحين التحقق
            في staging وتفعيل القرارات المطلوبة.
          </p>
        </div>
      </section>
    );
  }

  function runDryPreview() {
    setDryRunResult(
      `معاينة تجريبية: الشريحة (${role} / ${city} / ${engagement}) — مقيّدة بموافقة التسويق فقط، حد أسبوعي ${weeklyCap}، ساعات الهدوء ${quietStart}–${quietEnd}.`,
    );
  }

  return (
    <section className="operations-page">
      <h1>الحملات التسويقية والرسائل المجدولة (P1)</h1>
      <p>
        تشترط كل حملة موافقة صريحة (<code>marketing_opt_in = true</code>)،
        وتحترم ساعات الهدوء وخيار إلغاء الاشتراك.
      </p>
      <div className="operations-filters">
        <label>
          الدور
          <select value={role} onChange={(e) => setRole(e.target.value)}>
            <option value="CLIENT">عميلة</option>
            <option value="BRAND_MEMBER">براند</option>
            <option value="MODEL">موديل</option>
          </select>
        </label>
        <label>
          المدينة
          <input value={city} onChange={(e) => setCity(e.target.value)} />
        </label>
        <label>
          النشاط
          <select
            value={engagement}
            onChange={(e) => setEngagement(e.target.value)}
          >
            <option value="ACTIVE_30D">نشطة خلال 30 يومًا</option>
            <option value="RETURNING_60D">عائدة خلال 60 يومًا</option>
          </select>
        </label>
        <label>
          الحد الأسبوعي
          <input
            type="number"
            min={1}
            max={3}
            value={weeklyCap}
            onChange={(e) => setWeeklyCap(Number(e.target.value))}
          />
        </label>
        <label>
          بداية ساعات الهدوء
          <input
            type="time"
            value={quietStart}
            onChange={(e) => setQuietStart(e.target.value)}
          />
        </label>
        <label>
          نهاية ساعات الهدوء
          <input
            type="time"
            value={quietEnd}
            onChange={(e) => setQuietEnd(e.target.value)}
          />
        </label>
      </div>
      <label>
        <input type="checkbox" checked disabled readOnly /> حجب غير الموافقات
        تلقائيًا (<code>marketing_opt_in = true</code> — إلزامي)
      </label>
      <p>تقدير التكلفة: 0 ج.م (تشغيل تجريبي فقط).</p>
      <button type="button" onClick={runDryPreview}>
        تشغيل معاينة تجريبية (Dry Run)
      </button>
      {dryRunResult && (
        <div className="callout-panel" role="status">
          {dryRunResult}
        </div>
      )}
    </section>
  );
}
