/** DataTable: plain HTML table with typed columns (text on the left, numbers on the right). */
import { esc } from "../lib/html";

export interface Column<T> {
  header: string;
  numeric?: boolean;
  cell: (row: T) => string;           // text already formatted
  tone?: (row: T) => string | null;   // optional extra class
}

export function dataTable<T>(columns: Column<T>[], rows: T[], empty = "No rows"): string {
  if (!rows.length) return `<p class="muted">${esc(empty)}</p>`;
  return `<div class="table-wrap"><table class="table mono">
    <thead><tr>${columns.map((c) => `<th scope="col" class="${c.numeric ? "num" : ""}">${esc(c.header)}</th>`).join("")}</tr></thead>
    <tbody>${rows
      .map((r) => `<tr>${columns
        .map((c) => `<td class="${c.numeric ? "num" : ""} ${c.tone?.(r) ?? ""}">${esc(c.cell(r))}</td>`)
        .join("")}</tr>`)
      .join("")}</tbody></table></div>`;
}
