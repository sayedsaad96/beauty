import { useState } from "react";
import { StatusPill } from "../../design/components";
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
  enabled = false,
  currentAdminId = "owner-1",
  requests = [],
  costCapEgp = 10000,
  onApproveRequest,
}: {
  enabled?: boolean;
  currentAdminId?: string;
  requests?: readonly BulkGrantRequest[];
  costCapEgp?: number;
  onApproveRequest?: (id: string) => void;
}) {
  const [tab, setTab] = useState<"roles" | "bulk" | "sso">("roles");
  const [ssoIssuer, setSsoIssuer] = useState("");

  if (!enabled) {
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

  return (
    <section className="operations-page">
      <h1>حوكمة الإدارة المتقدمة (P1)</h1>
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
          {requests.map((req) => {
            const selfRequest = req.requestedBy === currentAdminId;
            const overCap = req.estimatedCostEgp > costCapEgp;
            const canApprove =
              req.status === "PENDING_DUAL_APPROVAL" && !selfRequest && !overCap;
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
                  onClick={() => onApproveRequest?.(req.id)}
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
          <p>تبقى المصادقة الثنائية TOTP إلزامية حتى بعد تفعيل SSO.</p>
        </div>
      )}
    </section>
  );
}
