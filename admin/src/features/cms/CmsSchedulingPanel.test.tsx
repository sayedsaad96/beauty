import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, test, vi } from "vitest";
import { CmsSchedulingPanel } from "./CmsSchedulingPanel";

test("AT-58 CmsSchedulingPanel hides completely when flag is OFF", () => {
  const { container } = render(
    <CmsSchedulingPanel enabled={false} currentAdminId="a1" authorId="a1" />,
  );
  expect(container).toBeEmptyDOMElement();
});

test("AT-58 blocks self-approval and allows second editor to schedule", async () => {
  const onApprove = vi.fn();
  const { rerender } = render(
    <CmsSchedulingPanel
      enabled
      currentAdminId="author-1"
      authorId="author-1"
      initialStatus="IN_REVIEW"
    />,
  );
  expect(
    screen.getByRole("button", { name: "اعتماد المحرر الثاني وجدولة النشر" }),
  ).toBeDisabled();

  rerender(
    <CmsSchedulingPanel
      enabled
      currentAdminId="editor-2"
      authorId="author-1"
      initialStatus="IN_REVIEW"
      onApproveSchedule={onApprove}
      archivedPolicies={[
        { docType: "TERMS", version: 1, archivedAt: "2026-12-01" },
      ]}
    />,
  );

  await userEvent.type(
    screen.getByLabelText("موعد النشر المجدول"),
    "2027-01-15T10:00",
  );
  await userEvent.click(
    screen.getByRole("button", { name: "اعتماد المحرر الثاني وجدولة النشر" }),
  );
  expect(onApprove).toHaveBeenCalledWith("2027-01-15T10:00");
  expect(screen.getByText(/TERMS — v1/)).toBeInTheDocument();
});
