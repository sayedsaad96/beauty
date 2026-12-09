import { useMemo, useState, type ReactNode } from "react";

export type SortDirection = "ascending" | "descending";

export interface DataTableColumn<T> {
  key: string;
  header: string;
  render: (row: T) => ReactNode;
  sortValue?: (row: T) => string | number;
}

export interface DataTableProps<T> {
  caption: string;
  columns: readonly DataTableColumn<T>[];
  rows: readonly T[];
  rowKey: (row: T) => string;
  emptyMessage?: string;
}

export function DataTable<T>({
  caption,
  columns,
  rows,
  rowKey,
  emptyMessage = "لا توجد سجلات لعرضها.",
}: DataTableProps<T>) {
  const [sortKey, setSortKey] = useState<string | null>(null);
  const [sortDir, setSortDir] = useState<SortDirection>("ascending");

  const sortedRows = useMemo(() => {
    if (!sortKey) return rows;
    const column = columns.find((col) => col.key === sortKey);
    if (!column?.sortValue) return rows;
    const getter = column.sortValue;
    return [...rows].sort((a, b) => {
      const av = getter(a);
      const bv = getter(b);
      const cmp =
        typeof av === "number" && typeof bv === "number"
          ? av - bv
          : String(av).localeCompare(String(bv), "ar");
      return sortDir === "ascending" ? cmp : -cmp;
    });
  }, [columns, rows, sortDir, sortKey]);

  function toggleSort(columnKey: string) {
    if (sortKey === columnKey) {
      setSortDir((prev) =>
        prev === "ascending" ? "descending" : "ascending",
      );
    } else {
      setSortKey(columnKey);
      setSortDir("ascending");
    }
  }

  if (rows.length === 0) {
    return (
      <div className="page-state" role="status">
        <p>{emptyMessage}</p>
      </div>
    );
  }

  return (
    <div className="table-wrap">
      <table className="data-table">
        <caption className="sr-only">{caption}</caption>
        <thead>
          <tr>
            {columns.map((col) => {
              const sortable = typeof col.sortValue === "function";
              const ariaSort = sortable
                ? sortKey === col.key
                  ? sortDir
                  : "none"
                : undefined;
              return (
                <th key={col.key} scope="col" aria-sort={ariaSort}>
                  {sortable ? (
                    <button
                      type="button"
                      className="table-sort-btn"
                      onClick={() => toggleSort(col.key)}
                    >
                      <span>{col.header}</span>
                      <span aria-hidden="true" className="sort-indicator">
                        {sortKey === col.key
                          ? sortDir === "ascending"
                            ? "↑"
                            : "↓"
                          : "↕"}
                      </span>
                    </button>
                  ) : (
                    col.header
                  )}
                </th>
              );
            })}
          </tr>
        </thead>
        <tbody>
          {sortedRows.map((row) => (
            <tr key={rowKey(row)}>
              {columns.map((col) => (
                <td key={col.key}>{col.render(row)}</td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
