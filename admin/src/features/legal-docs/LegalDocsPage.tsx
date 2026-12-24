import { useCallback, useEffect, useState, type FormEvent } from "react";
import { DataTable, PageState, StatusPill } from "../../design/components";
import { makeAdminCommand, useAdminCommand } from "../../lib/opsCommand";
import { useAdminAuth } from "../auth/useAdminAuth";
import "../audit-health/operations.css";
import {
  loadEligibilityPolicies,
  loadLegalDocuments,
  type AdminEligibilityPolicy,
  type AdminLegalDoc,
  type LegalDocType,
} from "./api";

const DOC_TYPES: LegalDocType[] = [
  "TERMS",
  "PRIVACY",
  "CONTENT_POLICY",
  "COLLABORATION_TERMS",
  "HOME_VISIT_SAFETY",
  "RIGHTS_DECLARATION",
];

const AGE_RULE_LABELS: Record<string, string> = {
  UNRESOLVED_18_20_BLOCKED: "18–20: بانتظار القرار القانوني (محظور افتراضيًا)",
  LEGAL_DECISION_ALLOW_18_20: "السماح 18–20 بموجب قرار قانوني موثّق",
  REQUIRE_21_PLUS: "21 عامًا فأكثر فقط",
};

export function LegalDocsPage() {
  const { adminMe } = useAdminAuth();
  const allowed =
    adminMe?.role === "OWNER_SUPERADMIN" ||
    (adminMe?.permissions.includes("CMS_PUBLISH") ?? false);
  const isOwner = adminMe?.role === "OWNER_SUPERADMIN";

  const [tab, setTab] = useState<"docs" | "policy">("docs");
  const [docs, setDocs] = useState<AdminLegalDoc[]>([]);
  const [policies, setPolicies] = useState<AdminEligibilityPolicy[]>([]);
  const [loadState, setLoadState] = useState<"loading" | "ready" | "error">(
    "loading",
  );

  const [docType, setDocType] = useState<LegalDocType>("TERMS");
  const [bodyMd, setBodyMd] = useState("");
  const [docReason, setDocReason] = useState("");

  const [minAge, setMinAge] = useState(18);
  const [ageRule, setAgeRule] = useState("UNRESOLVED_18_20_BLOCKED");
  const [legalRef, setLegalRef] = useState("");
  const [policyReason, setPolicyReason] = useState("");
  const [notice, setNotice] = useState("");

  const cmd = useAdminCommand();

  const reload = useCallback(async () => {
    setLoadState("loading");
    try {
      const [d, p] = await Promise.all([
        loadLegalDocuments(),
        loadEligibilityPolicies(),
      ]);
      setDocs(d);
      setPolicies(p);
      setLoadState("ready");
    } catch {
      setLoadState("error");
    }
  }, []);

  useEffect(() => {
    if (!allowed) return;
    let active = true;
    Promise.all([loadLegalDocuments(), loadEligibilityPolicies()])
      .then(([d, p]) => {
        if (!active) return;
        setDocs(d);
        setPolicies(p);
        setLoadState("ready");
      })
      .catch(() => {
        if (active) setLoadState("error");
      });
    return () => {
      active = false;
    };
  }, [allowed]);

  if (!allowed) return <PageState status="forbidden" />;
  if (loadState === "loading") return <PageState status="loading" />;
  if (loadState === "error") {
    return <PageState status="error" onRetry={() => void reload()} />;
  }

  const activePolicy = policies.find((p) => p.status === "APPROVED") ?? null;
  const currentRule =
    activePolicy?.rules?.contract_age_rule ?? "UNRESOLVED_18_20_BLOCKED";

  async function onPublishDoc(event: FormEvent) {
    event.preventDefault();
    if (!bodyMd.trim() || !docReason.trim()) return;
    setNotice("");
    const result = await cmd.execute(
      makeAdminCommand({
        command: "admin.publishLegalDoc",
        aggregate_id: null,
        expected_version: null,
        payload: {
          doc_type: docType,
          locale: "ar",
          body_md: bodyMd.trim(),
          reason_text: docReason.trim(),
        },
      }),
    );
    if (result) {
      setNotice("تم نشر إصدار جديد من الوثيقة القانونية.");
      setBodyMd("");
      setDocReason("");
      await reload();
    }
  }

  async function onRecordPolicy(event: FormEvent) {
    event.preventDefault();
    if (!legalRef.trim() || !policyReason.trim()) return;
    setNotice("");
    const result = await cmd.execute(
      makeAdminCommand({
        command: "admin.recordEligibilityPolicy",
        aggregate_id: null,
        expected_version: null,
        payload: {
          min_registration_age: minAge,
          contract_age_rule: ageRule,
          legal_ref: legalRef.trim(),
          reason_text: policyReason.trim(),
        },
      }),
    );
    if (result) {
      setNotice("تم تسجيل إصدار سياسة الأهلية وإعادة احتساب حالات الموديلز.");
      setLegalRef("");
      setPolicyReason("");
      await reload();
    }
  }

  return (
    <section className="operations-page">
      <h1>الوثائق القانونية وسياسة الأهلية</h1>
      <div className="tabs-bar" role="tablist">
        <button
          type="button"
          role="tab"
          className="tab-btn"
          aria-selected={tab === "docs"}
          onClick={() => setTab("docs")}
        >
          الوثائق القانونية
        </button>
        <button
          type="button"
          role="tab"
          className="tab-btn"
          aria-selected={tab === "policy"}
          onClick={() => setTab("policy")}
        >
          سياسة أهلية الموديلز (OD-01)
        </button>
      </div>

      {notice && <p role="status">{notice}</p>}
      {cmd.error && <p role="alert">{cmd.error}</p>}

      {tab === "docs" ? (
        <>
          <form onSubmit={(e) => void onPublishDoc(e)}>
            <div className="operations-filters">
              <label>
                نوع الوثيقة
                <select
                  value={docType}
                  onChange={(e) => setDocType(e.target.value as LegalDocType)}
                >
                  {DOC_TYPES.map((t) => (
                    <option key={t} value={t}>
                      {t}
                    </option>
                  ))}
                </select>
              </label>
              <label>
                سبب الإصدار (مطلوب للتدقيق)
                <input
                  value={docReason}
                  onChange={(e) => setDocReason(e.target.value)}
                  required
                />
              </label>
            </div>
            <label>
              نص الوثيقة (Markdown)
              <textarea
                dir="rtl"
                rows={6}
                value={bodyMd}
                onChange={(e) => setBodyMd(e.target.value)}
                required
              />
            </label>
            <div className="preview-box" dir="rtl" aria-label="معاينة RTL">
              <strong>معاينة RTL</strong>
              <p style={{ whiteSpace: "pre-wrap" }}>{bodyMd || "—"}</p>
            </div>
            <button
              type="submit"
              disabled={cmd.busy || !bodyMd.trim() || !docReason.trim()}
            >
              نشر إصدار جديد
            </button>
          </form>

          <DataTable
            caption="سجل إصدارات الوثائق القانونية"
            rows={docs}
            rowKey={(row) => row.id}
            columns={[
              { key: "type", header: "النوع", render: (r) => r.doc_type },
              { key: "ver", header: "الإصدار", render: (r) => `v${r.version}` },
              {
                key: "status",
                header: "الحالة",
                render: (r) => (
                  <StatusPill
                    enumCode={r.status}
                    label={
                      r.status === "PUBLISHED" ? "منشورة" : "مؤرشفة"
                    }
                    tone={r.status === "PUBLISHED" ? "success" : "neutral"}
                  />
                ),
              },
            ]}
          />
        </>
      ) : (
        <>
          <div className="callout-panel">
            <strong>القاعدة النشطة الحالية:</strong>{" "}
            <span>{AGE_RULE_LABELS[currentRule] ?? currentRule}</span>
            {activePolicy?.legal_ref && (
              <p>المرجع القانوني: {activePolicy.legal_ref}</p>
            )}
          </div>

          {isOwner && (
            <form onSubmit={(e) => void onRecordPolicy(e)}>
              <div className="operations-filters">
                <label>
                  الحد الأدنى لسن التسجيل
                  <input
                    type="number"
                    min={18}
                    max={25}
                    value={minAge}
                    onChange={(e) => setMinAge(Number(e.target.value))}
                  />
                </label>
                <label>
                  قاعدة الفئة العمرية (18–20)
                  <select
                    value={ageRule}
                    onChange={(e) => setAgeRule(e.target.value)}
                  >
                    {Object.entries(AGE_RULE_LABELS).map(([k, v]) => (
                      <option key={k} value={k}>
                        {v}
                      </option>
                    ))}
                  </select>
                </label>
                <label>
                  مرجع القرار القانوني (إلزامي)
                  <input
                    value={legalRef}
                    onChange={(e) => setLegalRef(e.target.value)}
                    placeholder="مثال: OD-01-LEGAL-2026-01"
                    required
                  />
                </label>
                <label>
                  سبب التحديث (إلزامي للتدقيق)
                  <input
                    value={policyReason}
                    onChange={(e) => setPolicyReason(e.target.value)}
                    required
                  />
                </label>
              </div>
              <button
                type="submit"
                disabled={
                  cmd.busy || !legalRef.trim() || !policyReason.trim()
                }
              >
                تسجيل إصدار السياسة (مع MFA)
              </button>
            </form>
          )}

          <DataTable
            caption="سجل سياسات الأهلية"
            rows={policies}
            rowKey={(row) => String(row.version)}
            columns={[
              { key: "ver", header: "الإصدار", render: (r) => `v${r.version}` },
              {
                key: "rule",
                header: "القاعدة",
                render: (r) =>
                  AGE_RULE_LABELS[r.rules?.contract_age_rule ?? ""] ??
                  r.rules?.contract_age_rule ??
                  "—",
              },
              { key: "ref", header: "المرجع", render: (r) => r.legal_ref ?? "—" },
              {
                key: "status",
                header: "الحالة",
                render: (r) => (
                  <StatusPill
                    enumCode={r.status}
                    label={r.status === "APPROVED" ? "معتمدة" : "مؤرشفة"}
                    tone={r.status === "APPROVED" ? "success" : "neutral"}
                  />
                ),
              },
            ]}
          />
        </>
      )}
    </section>
  );
}
