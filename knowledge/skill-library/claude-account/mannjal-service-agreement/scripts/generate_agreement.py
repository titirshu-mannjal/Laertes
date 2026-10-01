#!/usr/bin/env python3
"""
Mannjal Service Agreement generator.

Fills assets/master_template.docx with counterparty-specific fields.
Usage:
    python3 generate_agreement.py <config.json> <output.docx>

With no config, reproduces the canonical Capital Small Finance Bank agreement
(the approved reference document this skill was built from).

See references/config_schema.md for every field.
"""
import sys
import os
import json
from docx import Document

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE = os.path.join(HERE, "..", "assets", "master_template.docx")

DEFAULT = {
    "counterpartyNameUpper": "CAPITAL SMALL FINANCE BANK LIMITED",
    "counterpartyName": "Capital Small Finance Bank Limited",
    "entityDescription": "a banking company/small finance bank incorporated and existing under applicable laws",
    "registeredAddress": "Midas Corporate Park, 3rd Floor, 37 G.T. Road, Jalandhar, Punjab - 144001, India",
    "cin": "L65110PB1999PLC022634",
    "arbitrationSeat": "Bengaluru, Karnataka, India",
    "clientNoticeEmail": "cs@capitalbank.co.in, or such legal/compliance email as notified by the Client",
    "clientBusinessDescription": (
        "regulated lending and allied financial services and intends to use "
        "technology-enabled workflows for partnership-led lending, originator/partner "
        "coordination, lead/referral management, document collection, onboarding "
        "support and status tracking"
    ),
    # Governs whether the RBI-specific audit (8.1/8.3) and data-localisation (14.5/14.6)
    # clauses use RBI-explicit language or a generic-regulator fallback.
    # true  -> counterparty is itself RBI-regulated (bank/SFB/NBFC/UCB) or is acting
    #          as a co-lending NBFC originator / BC on behalf of an RBI-regulated entity.
    # false -> counterparty has no RBI nexus at all (rare — confirm before using).
    "rbiRegulated": True,
}


def load_config(path):
    cfg = dict(DEFAULT)
    if path:
        with open(path) as f:
            user_cfg = json.load(f)
        cfg.update(user_cfg)
    return cfg


def replace_in_paragraphs(paragraphs, mapping):
    for p in paragraphs:
        full = p.text
        new = full
        for token, value in mapping.items():
            if token in new:
                new = new.replace(token, value)
        if new != full:
            if p.runs:
                p.runs[0].text = new
                for r in p.runs[1:]:
                    r.text = ""
            else:
                p.add_run(new)


GENERIC_AUDIT_8_1 = (
    'The Client, its authorised representatives, statutory/internal auditors, and any '
    'regulator or supervisory authority having jurisdiction over the Client or the '
    'Services may audit, inspect or require information from the Service Provider in '
    'relation to the Services, Client Data, information security controls, business '
    'continuity arrangements, outsourcing/third-party service provider compliance and '
    'compliance with this Agreement.'
)
GENERIC_AUDIT_8_3 = (
    'The Service Provider shall provide reasonable cooperation, access, records, '
    'explanations and control evidence required for such audits or inspections, '
    'including any supervisory requirements applicable to the Client. The Service '
    'Provider shall promptly remediate material audit findings within timelines '
    'mutually agreed with the Client, subject to applicable law and technical '
    'feasibility.'
)
GENERIC_DATA_LOC_14_5 = (
    'Data location: To the extent Client Data includes regulated customer data, the '
    'Service Provider shall store and process such data in a manner consistent with '
    'applicable law and the Client\u2019s written instructions. The Service Provider shall '
    'ensure that any subcontractor or cloud service provider used for the Services '
    'complies with applicable data residency, confidentiality, access and audit '
    'requirements.'
)
GENERIC_DATA_LOC_14_6 = (
    'The Service Provider shall not materially change the data hosting location, cloud '
    'environment or subcontractor handling Client Data without prior written '
    'intimation to the Client and completion of any review or approval required by '
    'applicable law or the Client\u2019s internal governance process.'
)


def apply_rbi_toggle(doc, rbi_regulated):
    if rbi_regulated:
        return  # template ships with RBI-explicit language already; nothing to do
    anchors = {
        "the Reserve Bank of India (RBI), and any other": GENERIC_AUDIT_8_1,
        "The Service Provider shall provide reasonable cooperation, access, records,": GENERIC_AUDIT_8_3,
        "Data localisation: To the extent Client Data includes regulated": GENERIC_DATA_LOC_14_5,
        "The Service Provider shall not materially change the data hosting": GENERIC_DATA_LOC_14_6,
    }
    for p in doc.paragraphs:
        for anchor, replacement in anchors.items():
            if anchor in p.text:
                if p.runs:
                    p.runs[0].text = replacement
                    for r in p.runs[1:]:
                        r.text = ""
                break


def build(cfg, out_path):
    doc = Document(TEMPLATE)

    mapping = {
        "{{COUNTERPARTY_NAME_UPPER}}": cfg["counterpartyNameUpper"],
        "{{COUNTERPARTY_NAME}}": cfg["counterpartyName"],
        "{{ENTITY_DESCRIPTION}}": cfg["entityDescription"],
        "{{REGISTERED_ADDRESS}}": cfg["registeredAddress"],
        "{{CIN}}": cfg["cin"],
        "{{ARBITRATION_SEAT}}": cfg["arbitrationSeat"],
        "{{CLIENT_NOTICE_EMAIL}}": cfg["clientNoticeEmail"],
        "{{CLIENT_BUSINESS_DESCRIPTION}}": cfg["clientBusinessDescription"],
    }

    replace_in_paragraphs(doc.paragraphs, mapping)
    for t in doc.tables:
        for row in t.rows:
            for c in row.cells:
                replace_in_paragraphs(c.paragraphs, mapping)
    for section in doc.sections:
        for hf in [section.header, section.footer, section.first_page_header, section.first_page_footer]:
            replace_in_paragraphs(hf.paragraphs, mapping)
            for t in hf.tables:
                for row in t.rows:
                    for c in row.cells:
                        replace_in_paragraphs(c.paragraphs, mapping)

    apply_rbi_toggle(doc, cfg.get("rbiRegulated", True))

    doc.save(out_path)
    print("Saved:", out_path)


if __name__ == "__main__":
    cfg_path = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] else None
    out_path = sys.argv[2] if len(sys.argv) > 2 else "Mannjal_Service_Agreement.docx"
    cfg = load_config(cfg_path)
    build(cfg, out_path)
