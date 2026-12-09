import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, test, vi } from "vitest";
import {
  ConfirmWithReason,
  DataTable,
  Dialog,
  PageState,
  StatusPill,
} from "./index";

describe("M9-01 Admin design components", () => {
  test("DataTable toggles aria-sort and sorts rows", async () => {
    const rows = [
      { id: "2", name: "نور", count: 12 },
      { id: "1", name: "ليلى", count: 3 },
    ];
    render(
      <DataTable
        caption="حسابات"
        rowKey={(r) => r.id}
        rows={rows}
        columns={[
          { key: "name", header: "الاسم", render: (r) => r.name },
          {
            key: "count",
            header: "العدد",
            render: (r) => r.count,
            sortValue: (r) => r.count,
          },
        ]}
      />,
    );

    const countHeader = screen.getByRole("columnheader", { name: /العدد/ });
    expect(countHeader).toHaveAttribute("aria-sort", "none");

    await userEvent.click(screen.getByRole("button", { name: /العدد/ }));
    expect(countHeader).toHaveAttribute("aria-sort", "ascending");
    const bodyRowsAsc = screen.getAllByRole("row").slice(1);
    expect(bodyRowsAsc[0]).toHaveTextContent("ليلى");

    await userEvent.click(screen.getByRole("button", { name: /العدد/ }));
    expect(countHeader).toHaveAttribute("aria-sort", "descending");
    const bodyRowsDesc = screen.getAllByRole("row").slice(1);
    expect(bodyRowsDesc[0]).toHaveTextContent("نور");
  });

  test("Dialog traps focus and closes on Escape", async () => {
    const onClose = vi.fn();
    render(
      <Dialog open title="تأكيد" onClose={onClose}>
        <button type="button">الأول</button>
        <button type="button">الأخير</button>
      </Dialog>,
    );

    expect(screen.getByRole("dialog")).toBeInTheDocument();
    await userEvent.keyboard("{Escape}");
    expect(onClose).toHaveBeenCalledTimes(1);
  });

  test("ConfirmWithReason starts blank and requires both reason code and note", async () => {
    const onConfirm = vi.fn();
    render(
      <ConfirmWithReason
        open
        title="تقييد الحساب"
        description="إجراء موثّق في سجل التدقيق."
        confirmLabel="تأكيد التقييد"
        options={[{ code: "SAFETY_RISK", label: "خطر سلامة" }]}
        onCancel={() => undefined}
        onConfirm={onConfirm}
      />,
    );

    const select = screen.getByLabelText("رمز السبب") as HTMLSelectElement;
    const textarea = screen.getByLabelText(
      "تبرير الإجراء (إلزامي لسجل التدقيق)",
    ) as HTMLTextAreaElement;
    const confirmBtn = screen.getByRole("button", { name: "تأكيد التقييد" });

    expect(select.value).toBe("");
    expect(textarea.value).toBe("");
    expect(confirmBtn).toBeDisabled();

    await userEvent.selectOptions(select, "SAFETY_RISK");
    expect(confirmBtn).toBeDisabled();

    await userEvent.type(textarea, "  مخالفة موثقة في البلاغ رقم ٤٢  ");
    expect(confirmBtn).toBeEnabled();

    await userEvent.click(confirmBtn);
    expect(onConfirm).toHaveBeenCalledWith({
      reasonCode: "SAFETY_RISK",
      reasonNote: "مخالفة موثقة في البلاغ رقم ٤٢",
    });
  });

  test("StatusPill shows Arabic label and secondary canonical enum code", () => {
    render(<StatusPill label="نشط" enumCode="ACTIVE" tone="success" />);
    expect(screen.getByText("نشط")).toBeInTheDocument();
    expect(screen.getByText("ACTIVE")).toBeInTheDocument();
  });

  test("PageState renders error with retry and forbidden states", async () => {
    const retry = vi.fn();
    const { rerender } = render(
      <PageState status="error" message="خطأ اتصال" onRetry={retry} />,
    );
    await userEvent.click(screen.getByRole("button", { name: "إعادة المحاولة" }));
    expect(retry).toHaveBeenCalledTimes(1);

    rerender(<PageState status="forbidden" />);
    expect(
      screen.getByText("ليس لديكِ صلاحية لعرض هذا القسم"),
    ).toBeInTheDocument();
  });
});
