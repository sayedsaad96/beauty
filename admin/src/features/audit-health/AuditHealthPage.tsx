import { PageState } from "../../design/components";
import { useAdminAuth } from "../auth/useAdminAuth";
import { AuditPage } from "./AuditPage";
import { HealthPage } from "./HealthPage";
import "./operations.css";

export function AuditHealthPage({ kind }: { kind: "audit" | "health" }) {
  const { adminMe } = useAdminAuth();
  if (!adminMe?.permissions.includes("AUDIT_READ")) {
    return <PageState status="forbidden" />;
  }
  return kind === "audit" ? <AuditPage /> : <HealthPage />;
}
