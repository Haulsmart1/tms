export type AccountRecordKind = "statement" | "chase_letter" | "customer_purchase_order" | "supplier_purchase_order";

// Explicit business fields only; never render an entire database row.
const specs = {
  "statement": {
    "fallback": "Statement",
    "title": "statement_number",
    "fields": [
      [
        "Statement date",
        "statement_date",
        "date"
      ],
      [
        "Period start",
        "period_start",
        "date"
      ],
      [
        "Period end",
        "period_end",
        "date"
      ],
      [
        "Opening balance",
        "opening_balance",
        "amount"
      ],
      [
        "Invoice total",
        "invoice_total",
        "amount"
      ],
      [
        "Closing balance",
        "closing_balance",
        "amount"
      ],
      [
        "Current balance",
        "current_balance",
        "amount"
      ],
      [
        "1–30 days",
        "days_1_30",
        "amount"
      ],
      [
        "31–60 days",
        "days_31_60",
        "amount"
      ],
      [
        "61–90 days",
        "days_61_90",
        "amount"
      ],
      [
        "Over 90 days",
        "days_90_plus",
        "amount"
      ]
    ]
  },
  "chase_letter": {
    "fallback": "Outstanding account reminder",
    "title": "subject",
    "fields": [
      [
        "Reminder level",
        "chase_level",
        "status"
      ],
      [
        "Created",
        "created_at",
        "date"
      ],
      [
        "Oldest due date",
        "oldest_due_date",
        "date"
      ],
      [
        "Days overdue",
        "days_overdue",
        "text"
      ],
      [
        "Outstanding balance",
        "outstanding_balance",
        "amount"
      ],
      [
        "Message",
        "body",
        "text"
      ]
    ]
  },
  "customer_purchase_order": {
    "fallback": "Customer purchase order",
    "title": "po_number",
    "fields": [
      [
        "Issue date",
        "issue_date",
        "date"
      ],
      [
        "Expiry date",
        "expiry_date",
        "date"
      ],
      [
        "Authorised value",
        "authorised_value",
        "amount"
      ],
      [
        "Description",
        "description",
        "text"
      ]
    ]
  },
  "supplier_purchase_order": {
    "fallback": "Supplier purchase order",
    "title": "po_number",
    "fields": [
      [
        "Issue date",
        "issue_date",
        "date"
      ],
      [
        "Required date",
        "required_date",
        "date"
      ],
      [
        "Subtotal",
        "subtotal",
        "amount"
      ],
      [
        "VAT",
        "vat_total",
        "amount"
      ],
      [
        "Total",
        "total",
        "amount"
      ],
      [
        "Description",
        "description",
        "text"
      ],
      [
        "Notes",
        "notes",
        "text"
      ]
    ]
  }
};

export function describeAccountRecord(kind: AccountRecordKind, row: Record<string, unknown>, partyName: string | null) {
  const spec = specs[kind];
  const fields = [{label:kind==="supplier_purchase_order"?"Subcontractor":"Customer",value:partyName||"Not available"}];
  for (const [label,key,format] of [["Status","status","status"],...spec.fields]) {
    const raw=row[key];
    if (typeof raw!=="string"&&typeof raw!=="number") continue;
    if (typeof raw==="string"&&!raw.trim()) continue;
    let value=String(raw).trim();
    if (format==="amount") {
      const number=Number(raw);
      if (!Number.isFinite(number)) continue;
      const currency=typeof row.currency==="string"?row.currency.trim().toUpperCase():"";
      value=new Intl.NumberFormat("en-GB",/^[A-Z]{3}$/.test(currency)?{style:"currency",currency}:{minimumFractionDigits:2,maximumFractionDigits:2}).format(number);
    } else if (format==="date") {
      const date=/^(\d{4})-(\d{2})-(\d{2})(?:T.*)?$/.exec(value);
      if (!date) continue;
      value=`${date[3]}/${date[2]}/${date[1]}`;
    } else if (format==="status") {
      value=value.replaceAll("_"," ");
    }
    fields.push({label,value});
  }
  const title=row[spec.title];
  return {title:typeof title==="string"&&title.trim()?title.trim():spec.fallback,fields};
}
