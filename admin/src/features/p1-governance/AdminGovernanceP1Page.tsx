import { useContext, useEffect, useState } from "react";
import { StatusPill } from "../../design/components";
import {
  AdminCommandError,
  makeAdminCommand,
  mapAdminCommandError,
  sendOpsCommand,
} from "../../lib/opsCommand";
import { useAdminFeatureFlag } from "../../lib/p1Flags";
import { loadAdminActionRequests } from "../../lib/p1Reads";
import { AdminAuthContext } from "../auth/useAdminAuth";
import { useCurrentAdminUserId } from "../auth/useCurrentAdminUserId";
import "../audit-health/operations.css";

interface BulkGrantRequest {
  id: string;
  requestedBy: string;
  targetCount: number;
  estimatedCostEgp: number;
  status: "PENDING_DUAL_APPROVAL" | "APPROVED";
}

const EXTENDED_ROLES = [
  "CONTENT_MANAGER",
  "GROWTH_MARKETER",
  "SUPPORT",
  "FINANCE_READ",
] as const;

export function AdminGovernanceP1Page({
  enabled,
  envName,
  currentAdminId,
  requests = [],
  costCapEgp = 10000,
  onApproveRequest,
}: {
  enabled?: boolean;
  envName?: string;
  currentAdminId?: string;
  requests?: readonly BulkGrantRequest[];
  costCapEgp?: number;
  onApproveRequest?: (id: string) => void;
}) {
  const auth = useContext(AdminAuthContext);
  const flag = useAdminFeatureFlag("p1_admin_roles_sso", enabled, envName);
  const resolvedAdminId = useCurrentAdminUserId(currentAdminId);
  const [tab, setTab] = useState<"roles" | "bulk" | "sso">("roles");
  const [ssoIssuer, setSsoIssuer] = useState("");
  const [ssoReason, setSsoReason] = useState("");
  const [grantCost, setGrantCost] = useState(0);
  const [grantTargets, setGrantTargets] = useState(1);
  const [grantReason, setGrantReason] = useState("");
  const [localRequests, setLocalRequests] = useState<BulkGrantRequest[]>([]);
  const [loadedRequests, setLoadedRequests] = useState<BulkGrantRequest[]>([]);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<string | null>(null);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  useEffect(() => {
    if (!flag.enabled || requests.length > 0) return;
    let active = true;
    loadAdminActionRequests()
      .then((rows) => {
        if (!active) return;
        setLoadedRequests(
          rows.map((r) => ({
            id: r.id,
            requestedBy: r.requested_by,
            targetCount: 1,
            estimatedCostEgp: Number(r.estimated_cost_egp ?? 0),
            status:
              r.request_status === "APPROVED"
                ? "APPROVED"
                : "PENDING_DUAL_APPROVAL",
          })),
        );
      })
      .catch(() => {
        if (active) setLoadedRequests([]);
      });
    return () => {
      active = false;
    };
  }, [flag.enabled, requests.length]);

  if (!flag.enabled) {
    return (
      <section className="operations-page">
        <h1>حوكمة الإدارة المتقدمة (P1)</h1>
        <div className="callout-panel">
          <StatusPill enumCode="FLAG_OFF" label="ميزة معطّلة" tone="neutral" />
          <p>
            ميزة <code>p1_admin_roles_sso</code> معطّلة افتراضيًا؛ الأدوار
            الفعّالة حاليًا تقتصر على <code>OWNER_SUPERADMIN</code> و
            <code>TRUST_SAFETY</code>.
          </p>
        </div>
      </section>
    );
  }

  const allRequests = [...requests, ...loadedRequests, ...localRequests];

  async function requestBulkGrant() {
    if (busy || !grantReason.trim() || grantCost > costCapEgp) return;
    setBusy(true);
    setNotice(null);
    setErrorMsg(null);
    try {
      if (auth && !(await auth.requireRecentMfa())) return;
      const result = await sendOpsCommand(
        makeAdminCommand({
          command: "admin.requestDualAction",
          aggregate_id: null,
          expected_version: null,
          payload: {
            action_type: "BULK_PROMO_GRANT",
            estimated_cost_egp: grantCost,
            cost_cap_egp: costCapEgp,
            reason_text: grantReason.trim(),
            action_payload: { target_count: grantTargets },
          },
        }),
      );
      const id = result.entity_id ?? `req-${localRequests.length + 1}`;
      setLocalRequests((prev) => [
        ...prev,
        {
          id,
          requestedBy: resolvedAdminId,
          targetCount: grantTargets,
          estimatedCostEgp: grantCost,
          status: "PENDING_DUAL_APPROVAL",
        },
      ]);
      setGrantReason("");
      setNotice(`تم إنشاء طلب المنحة الجماعية (${id}) بانتظار اعتماد ثانٍ.`);
    } catch (err) {
      setErrorMsg(
        err instanceof AdminCommandError
          ? mapAdminCommandError(err.code)
          : "تعذّر إرسال طلب المنحة الجماعية.",
      );
    } finally {
      setBusy(false);
    }
  }

  async function approveRequest(reqId: string) {
    if (onApproveRequest) {
      onApproveRequest(reqId);
      return;
    }
    if (busy) return;
    setBusy(true);
    setNotice(null);
    setErrorMsg(null);
    try {
      if (auth && !(await auth.requireRecentMfa())) return;
      await sendOpsCommand(
        makeAdminCommand({
          command: "admin.approveDualAction",
          aggregate_id: reqId,
          expected_version: null,
          payload: {},
        }),
      );
      setLocalRequests((prev) =>
        prev.map((r) => (r.id === reqId ? { ...r, status: "APPROVED" } : r)),
      );
      setNotice(`تم اعتماد الطلب (${reqId}) بموافقة مزدوجة.`);
    } catch (err) {
      setErrorMsg(
        err instanceof AdminCommandError
          ? mapAdminCommandError(err.code)
          : "تعذّر اعتماد الطلب.",
      );
    } finally {
      setBusy(false);
    }
  }

  async function requestSsoUpdate() {
    if (busy || !ssoIssuer.trim() || !ssoReason.trim()) return;
    setBusy(true);
    setNotice(null);
    setErrorMsg(null);
    try {
      if (auth && !(await auth.requireRecentMfa())) return;
      const result = await sendOpsCommand(
        makeAdminCommand({
          command: "admin.requestDualAction",
          aggregate_id: null,
          expected_version: null,
          payload: {
            action_type: "SSO_CONFIG_UPDATE",
            estimated_cost_egp: 0,
            cost_cap_egp: costCapEgp,
            reason_text: ssoReason.trim(),
            action_payload: {
              issuer_url: ssoIssuer.trim(),
              totp_required: true,
            },
          },
        }),
      );
      setSsoReason("");
      setNotice(
        `تم إرسال طلب تحديث SSO (${result.entity_id ?? "PENDING"}) مع بقاء TOTP إلزاميًا.`,
      );
    } catch (err) {
      setErrorMsg(
        err instanceof AdminCommandError
          ? mapAdminCommandError(err.code)
          : "تعذّر إرسال طلب تحديث SSO.",
      );
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="operations-page">
      <h1>حوكمة الإدارة المتقدمة (P1)</h1>
      {notice && (
        <div className="alert alert-info" role="status">
          {notice}
        </div>
      )}
      {errorMsg && (
        <div className="alert alert-danger" role="alert">
          {errorMsg}
        </div>
      )}
      <div className="tabs-bar" role="tablist">
        <button
          type="button"
          role="tab"
          className="tab-btn"
          aria-selected={tab === "roles"}
          onClick={() => setTab("roles")}
        >
          الأدوار الإضافية
        </button>
        <button
          type="button"
          role="tab"
          className="tab-btn"
          aria-selected={tab === "bulk"}
          onClick={() => setTab("bulk")}
        >
          المنح الجماعية (موافقة مزدوجة)
        </button>
        <button
          type="button"
          role="tab"
          className="tab-btn"
          aria-selected={tab === "sso"}
          onClick={() => setTab("sso")}
        >
          تسجيل الدخول الموحّد (SSO)
        </button>
      </div>

      {tab === "roles" && (
        <ul>
          {EXTENDED_ROLES.map((role) => (
            <li key={role}>
              <StatusPill enumCode={role} label="دور P1" tone="neutral" />
            </li>
          ))}
        </ul>
      )}

      {tab === "bulk" && (
        <div>
          <p>سقف التكلفة المسموح به: {costCapEgp} ج.م</p>
          <div className="callout-panel">
            <div className="operations-filters">
              <label>
                عدد الأهداف
                <input
                  type="number"
                  min={1}
                  value={grantTargets}
                  onChange={(e) => setGrantTargets(Number(e.target.value) || 1)}
                />
              </label>
              <label>
                التكلفة التقديرية (ج.م)
                <input
                  type="number"
                  min={0}
                  value={grantCost}
                  onChange={(e) => setGrantCost(Number(e.target.value) || 0)}
                />
              </label>
              <label>
                سبب الطلب
                <input
                  value={grantReason}
                  onChange={(e) => setGrantReason(e.target.value)}
                />
              </label>
            </div>
            <button
              type="button"
              disabled={busy || !grantReason.trim() || grantCost > costCapEgp}
              onClick={() => void requestBulkGrant()}
            >
              تقديم طلب منحة جماعية
            </button>
          </div>
          {allRequests.map((req) => {
            const selfRequest =
              resolvedAdminId !== "" && req.requestedBy === resolvedAdminId;
            const overCap = req.estimatedCostEgp > costCapEgp;
            const canApprove =
              req.status === "PENDING_DUAL_APPROVAL" &&
              !selfRequest &&
              !overCap &&
              !busy;
            return (
              <div key={req.id} className="callout-panel">
                <p>
                  الطلب {req.id} — {req.targetCount} هدف —{" "}
                  {req.estimatedCostEgp} ج.م
                </p>
                {selfRequest && (
                  <p>لا يمكن لمنشئ الطلب اعتماد المنح الجماعية لنفسه.</p>
                )}
                {overCap && <p>تجاوز سقف التكلفة المسموح به.</p>}
                <button
                  type="button"
                  disabled={!canApprove}
                  onClick={() => void approveRequest(req.id)}
                >
                  اعتماد ثاني (موافقة مزدوجة)
                </button>
              </div>
            );
          })}
        </div>
      )}

      {tab === "sso" && (
        <div className="callout-panel">
          <label>
            عنوان مزوّد الهوية (OIDC / SAML Issuer)
            <input
              value={ssoIssuer}
              onChange={(e) => setSsoIssuer(e.target.value)}
              placeholder="https://idp.example.com"
            />
          </label>
          <label>
            سبب التحديث
            <input
              value={ssoReason}
              onChange={(e) => setSsoReason(e.target.value)}
            />
          </label>
          <p>تبقى المصادقة الثنائية TOTP إلزامية حتى بعد تفعيل SSO.</p>
          <button
            type="button"
            disabled={busy || !ssoIssuer.trim() || !ssoReason.trim()}
            onClick={() => void requestSsoUpdate()}
          >
            إرسال طلب تحديث SSO
          </button>
        </div>
      )}
    </section>
  );
}
