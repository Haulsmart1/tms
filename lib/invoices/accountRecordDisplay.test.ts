import { it, expect } from "vitest";
import { describeAccountRecord, type AccountRecordKind } from "./accountRecordDisplay";
const cases: Array<[AccountRecordKind, Record<string, unknown>, string | null, string, string, string]> = [
  [
    "statement",
    {
      "statement_number": "STM-1",
      "closing_balance": 0,
      "tenant_id": "private",
      "created_by": "internal"
    },
    "Example Ltd",
    "STM-1",
    "Closing balance",
    "0.00"
  ],
  [
    "chase_letter",
    {
      "subject": "Reminder",
      "outstanding_balance": "12.5",
      "currency": "GBP"
    },
    "Example Ltd",
    "Reminder",
    "Outstanding balance",
    "£12.50"
  ],
  [
    "customer_purchase_order",
    {
      "po_number": "PO-1",
      "issue_date": "2026-12-02"
    },
    "Example Ltd",
    "PO-1",
    "Issue date",
    "02/12/2026"
  ],
  [
    "supplier_purchase_order",
    {
      "po_number": "SUP-1",
      "total": 25,
      "currency": "EUR"
    },
    "Example Haulage",
    "SUP-1",
    "Total",
    "€25.00"
  ],
  [
    "statement",
    {
      "closing_balance": null
    },
    null,
    "Statement",
    "Customer",
    "Not available"
  ]
];
it.each(cases)("formats %s using explicit business fields", (kind,row,name,title,label,value) => {
  const result = describeAccountRecord(kind,row,name);
  expect(result.title).toBe(title);
  expect(result.fields).toContainEqual({label,value});
  expect(JSON.stringify(result)).not.toMatch(/private|internal|tenant_id|created_by/);
});
it("does not display an absent amount as zero", () => {
  expect(describeAccountRecord("statement",{closing_balance:null},null).fields.some(x=>x.label==="Closing balance")).toBe(false);
});
