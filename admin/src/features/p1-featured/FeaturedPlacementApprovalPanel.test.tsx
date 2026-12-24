import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, test, vi } from "vitest";
import { FeaturedPlacementApprovalPanel } from "./FeaturedPlacementApprovalPanel";

test("AT-47 shows disabled state when featured_placement flag is OFF", () => {
  render(<FeaturedPlacementApprovalPanel enabled={false} />);
  expect(screen.getByText("ميزة معطّلة")).toBeInTheDocument();
});

test("AT-47 preserves safety/review ranking disclaimer and approves slot", async () => {
  const onApprove = vi.fn();
  render(
    <FeaturedPlacementApprovalPanel
      enabled
      onApprove={onApprove}
      candidates={[
        { id: "fp-1", brandName: "استوديو نور", status: "PENDING" },
      ]}
    />,
  );
  expect(
    screen.getByText(/لا يغيّر ترتيب السلامة أو ترتيب التقييمات الموثّقة/),
  ).toBeInTheDocument();
  await userEvent.click(
    screen.getByRole("button", { name: "اعتماد كإعلان مُروَّج" }),
  );
  expect(onApprove).toHaveBeenCalledWith("fp-1");
});
