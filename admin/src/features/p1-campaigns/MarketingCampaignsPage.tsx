import { useContext, useEffect, useState } from "react";
import { StatusPill } from "../../design/components";
import {
  AdminCommandError,
  makeAdminCommand,
  mapAdminCommandError,
  sendOpsCommand,
} from "../../lib/opsCommand";
import { useAdminFeatureFlag } from "../../lib/p1Flags";
import {
  loadMarketingCampaigns,
  type MarketingCampaignRow,
} from "../../lib/p1Reads";
import { AdminAuthContext } from "../auth/useAdminAuth";
import "../audit-health/operations.css";

export function MarketingCampaignsPage({
  enabled,
  envName,
}: {
  enabled?: boolean;
  envName?: string;
}) {
  const auth = useContext(AdminAuthContext);
  const flag = useAdminFeatureFlag("marketing_campaigns", enabled, envName);
  const [role, setRole] = useState("CLIENT");
  const [city, setCity] = useState("القاهرة");
  const [engagement, setEngagement] = useState("ACTIVE_30D");
  const [weeklyCap, setWeeklyCap] = useState(1);
  const [quietStart, setQuietStart] = useState("22:00");
  const [quietEnd, setQuietEnd] = useState("08:00");
  const [campaignId, setCampaignId] = useState("");
  const [busy, setBusy] = useState(false);
  const [dryRunResult, setDryRunResult] = useState<string | null>(null);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [campaigns, setCampaigns] = useState<MarketingCampaignRow[]>([]);

  useEffect(() => {
    if (!flag.enabled) return;
    let active = true;
    loadMarketingCampaigns()
      .then((rows) => {
        if (active) setCampaigns(rows);
      })
      .catch(() => {
        if (active) setCampaigns([]);
      });
    return () => {
      active = false;
    };
  }, [flag.enabled]);

  if (!flag.enabled) {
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

  async function runDryPreview() {
    const trimmedId = campaignId.trim();
    setErrorMsg(null);
    if (!trimmedId) {
      setDryRunResult(
        `معاينة تجريبية: الشريحة (${role} / ${city} / ${engagement}) — مقيّدة بموافقة التسويق فقط، حد أسبوعي ${weeklyCap}، ساعات الهدوء ${quietStart}–${quietEnd}.`,
      );
      return;
    }
    setBusy(true);
    try {
      if (auth && !(await auth.requireRecentMfa())) return;
      const result = await sendOpsCommand(
        makeAdminCommand({
          command: "admin.dryRunCampaign",
          aggregate_id: trimmedId,
          expected_version: null,
          payload: {},
        }),
      );
      setDryRunResult(
        `تم تشغيل المعاينة من الخادم للحملة ${trimmedId} (${result.state ?? "DRY_RUN"})${result.next_action ? ` — ${result.next_action}` : ""}.`,
      );
    } catch (err) {
      setErrorMsg(
        err instanceof AdminCommandError
          ? mapAdminCommandError(err.code)
          : "تعذّر تشغيل المعاينة التجريبية من الخادم.",
      );
    } finally {
      setBusy(false);
    }
  }

  async function approveCampaign() {
    const trimmedId = campaignId.trim();
    if (!trimmedId || busy) return;
    setErrorMsg(null);
    setBusy(true);
    try {
      if (auth && !(await auth.requireRecentMfa())) return;
      const result = await sendOpsCommand(
        makeAdminCommand({
          command: "admin.approveMarketingCampaign",
          aggregate_id: trimmedId,
          expected_version: null,
          payload: {},
        }),
      );
      setDryRunResult(
        `تم اعتماد الحملة ${trimmedId} من مراجع ثانٍ (${result.state ?? "APPROVED"}).`,
      );
    } catch (err) {
      setErrorMsg(
        err instanceof AdminCommandError
          ? mapAdminCommandError(err.code)
          : "تعذّر اعتماد الحملة.",
      );
    } finally {
      setBusy(false);
    }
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
          معرّف الحملة (اختياري للتنفيذ عبر الخادم)
          <input
            dir="ltr"
            value={campaignId}
            placeholder="UUID"
            onChange={(e) => setCampaignId(e.target.value)}
          />
        </label>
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
      <div className="operations-filters">
        <button
          type="button"
          disabled={busy}
          onClick={() => void runDryPreview()}
        >
          تشغيل معاينة تجريبية (Dry Run)
        </button>
        {campaignId.trim() && (
          <button
            type="button"
            disabled={busy}
            onClick={() => void approveCampaign()}
          >
            اعتماد الحملة (موافقة ثانية)
          </button>
        )}
      </div>
      {errorMsg && (
        <div className="alert alert-danger" role="alert">
          {errorMsg}
        </div>
      )}
      {dryRunResult && (
        <div className="callout-panel" role="status">
          {dryRunResult}
        </div>
      )}
      {campaigns.length > 0 && (
        <div className="callout-panel">
          <h2>الحملات المسجلة</h2>
          <ul>
            {campaigns.map((c) => (
              <li key={c.id}>
                <button
                  type="button"
                  onClick={() => setCampaignId(c.id)}
                >
                  {c.title} — {c.campaign_status}
                </button>
              </li>
            ))}
          </ul>
        </div>
      )}
    </section>
  );
}
