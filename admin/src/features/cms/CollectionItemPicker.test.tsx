import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, test, vi } from "vitest";
import { CollectionItemPicker } from "./CollectionItemPicker";

test("AT-04 CollectionItemPicker allows licensed published items and blocks unlicensed or UGC", async () => {
  const onToggle = vi.fn();
  render(
    <CollectionItemPicker
      selectedIds={[]}
      onToggleItem={onToggle}
      candidates={[
        {
          id: "i-1",
          title: "إطلالة خطوبة",
          brandName: "استوديو نور",
          licensed: true,
          published: true,
        },
        {
          id: "i-2",
          title: "عنصر غير مرخّص",
          brandName: "براند",
          licensed: false,
          published: true,
        },
        {
          id: "i-3",
          title: "محتوى عميلة",
          brandName: "براند",
          licensed: true,
          published: true,
          isClientUgc: true,
        },
      ]}
    />,
  );

  const buttons = screen.getAllByRole("button", { name: "إضافة للمجموعة" });
  expect(buttons[0]).toBeEnabled();
  expect(buttons[1]).toBeDisabled();
  expect(buttons[2]).toBeDisabled();

  await userEvent.selectOptions(screen.getByLabelText("المناسبة"), "ENGAGEMENT");
  await userEvent.click(buttons[0]);
  expect(onToggle).toHaveBeenCalledWith("i-1", "ENGAGEMENT");
});
