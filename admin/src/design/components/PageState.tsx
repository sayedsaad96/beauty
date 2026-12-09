import type { ReactNode } from "react";

export type PageStatus = "loading" | "empty" | "error" | "forbidden" | "ready";

export interface PageStateProps {
  status: PageStatus;
  title?: string;
  message?: string;
  onRetry?: () => void;
  children?: ReactNode;
}

export function PageState({
  status,
  title,
  message,
  onRetry,
  children,
}: PageStateProps) {
  if (status === "ready") {
    return <>{children}</>;
  }

  if (status === "loading") {
    return (
      <section className="page-state" aria-busy="true" aria-live="polite">
        <p className="page-state-title">{title ?? "جاري تحميل البيانات..."}</p>
      </section>
    );
  }

  if (status === "empty") {
    return (
      <section className="page-state" role="status">
        <p className="page-state-title">{title ?? "لا توجد بيانات بعد"}</p>
        {message && <p className="intro">{message}</p>}
      </section>
    );
  }

  if (status === "forbidden") {
    return (
      <section className="page-state page-state-danger" role="alert">
        <p className="page-state-title">
          {title ?? "ليس لديكِ صلاحية لعرض هذا القسم"}
        </p>
        <p className="intro">
          {message ??
            "تم إخفاء البيانات لأن صلاحيات حسابكِ الحالية لا تشمل هذا الإجراء."}
        </p>
      </section>
    );
  }

  return (
    <section className="page-state page-state-danger" role="alert">
      <p className="page-state-title">{title ?? "تعذّر تحميل القسم"}</p>
      {message && <p className="intro">{message}</p>}
      {onRetry && (
        <button type="button" className="btn btn-primary btn-sm" onClick={onRetry}>
          إعادة المحاولة
        </button>
      )}
    </section>
  );
}
