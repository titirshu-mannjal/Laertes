alias Dash.Applications.AssignmentManager

application = info.application
loan_requirement = info.item || %{}

application_id =
  info.application_id ||
    Map.get(application, :id) ||
    Map.get(application, "id")

udfd =
  Map.get(loan_requirement, :udfd) ||
    Map.get(loan_requirement, "udfd") ||
    %{}

normalize = fn value ->
  case value do
    nil -> nil
    value when is_binary(value) -> String.trim(value)
    value -> value |> to_string() |> String.trim()
  end
end

product =
  (Map.get(udfd, "Product*") ||
     Map.get(udfd, "Product") ||
     Map.get(udfd, :Product) ||
     Map.get(loan_requirement, :product) ||
     Map.get(loan_requirement, "product"))
  |> normalize.()

# HL/LAP variant: stored as `end_use` on loan_requirement; UI labels "Sub Product*" / "Sub Product".
end_use =
  (Map.get(loan_requirement, :end_use) ||
     Map.get(loan_requirement, "end_use") ||
     Map.get(udfd, "end_use") ||
     Map.get(udfd, "Sub Product*") ||
     Map.get(udfd, "Sub Product") ||
     Map.get(udfd, :sub_product) ||
     Map.get(loan_requirement, :sub_product) ||
     Map.get(loan_requirement, "sub_product"))
  |> normalize.()

hl_sub_products = [
  "Builder Purchase property[HL]",
  "Resale Purchase property[HL]",
  "Home Loan Balance Transfer[HL]"
]

hl_set_b_sub_products = [
  "Self-construction property[HL]",
  "Purchase for Plot and Construction[HL]"
]

hl_set_c_sub_products = [
  "Home Improvement Loan[HL]",
  "Home Extension Loan[HL]"
]

lap_set_d_sub_products = [
  "Property Loan[LAP]"
]

lap_set_e_sub_products = [
  "Balance Transfer[LAP]",
  " Balance Transfer and Top-Up[LAP]",
  "Existing Top Up for Internal Customer - HL[LAP]",
  "Existing Top Up for Internal Customer[LAP]",
  "Top Up for Home Loan Balance Transfer Customer[LAP]"
]

section_a1_document_rows_by_sub_product = %{
  "Builder Purchase property[HL]" => [
    %{
      key: "agreement_for_sale",
      label: "Agreement for Sale / Sale Agreement",
      requirement: "Required",
      notes: "Core transaction proof"
    },
    %{
      key: "sale_deed_or_parent_title_copy",
      label: "Sale Deed / Parent Deed / Title Deed copy",
      requirement: "Conditional",
      notes: "Depends on transaction stage"
    },
    %{
      key: "seller_kyc_or_details",
      label: "Seller KYC / Seller details",
      requirement: "Conditional",
      notes: "More relevant in resale"
    },
    %{
      key: "property_tax_receipt",
      label: "Property tax receipt",
      requirement: "Conditional",
      notes: "Useful legitimacy support"
    },
    %{
      key: "utility_bill",
      label: "Utility bill",
      requirement: "Conditional",
      notes: "Supports occupancy/existence"
    },
    %{
      key: "property_card_or_revenue_extract",
      label: "Property card / revenue extract / municipal record",
      requirement: "Conditional",
      notes: "Based on geography"
    },
    %{
      key: "previous_chain_documents",
      label: "Previous chain documents",
      requirement: "Conditional",
      notes: "Especially for resale"
    }
  ],
  "Resale Purchase property[HL]" => [
    %{
      key: "agreement_for_sale",
      label: "Agreement for Sale / Sale Agreement",
      requirement: "Required",
      notes: "Core transaction proof"
    },
    %{
      key: "sale_deed_or_parent_title_copy",
      label: "Sale Deed / Parent Deed / Title Deed copy",
      requirement: "Required",
      notes: "Primary title flow"
    },
    %{
      key: "seller_kyc_or_details",
      label: "Seller KYC / Seller details",
      requirement: "Required",
      notes: "Mandatory for resale seller verification"
    },
    %{
      key: "property_tax_receipt",
      label: "Property tax receipt",
      requirement: "Conditional",
      notes: "Useful legitimacy support"
    },
    %{
      key: "utility_bill",
      label: "Utility bill",
      requirement: "Conditional",
      notes: "Supports occupancy/existence"
    },
    %{
      key: "property_card_or_revenue_extract",
      label: "Property card / revenue extract / municipal record",
      requirement: "Conditional",
      notes: "Based on geography"
    },
    %{
      key: "previous_chain_documents",
      label: "Previous chain documents",
      requirement: "Required",
      notes: "Important for resale title continuity"
    }
  ],
  "Home Loan Balance Transfer[HL]" => [
    %{
      key: "agreement_for_sale",
      label: "Agreement for Sale / Sale Agreement",
      requirement: "Conditional",
      notes: "Use when available"
    },
    %{
      key: "sale_deed_or_parent_title_copy",
      label: "Sale Deed / Parent Deed / Title Deed copy",
      requirement: "Required",
      notes: "Core ownership/title proof"
    },
    %{
      key: "seller_kyc_or_details",
      label: "Seller KYC / Seller details",
      requirement: "Conditional",
      notes: "Often not central in BT"
    },
    %{
      key: "property_tax_receipt",
      label: "Property tax receipt",
      requirement: "Conditional",
      notes: "Useful legitimacy support"
    },
    %{
      key: "utility_bill",
      label: "Utility bill",
      requirement: "Conditional",
      notes: "Supports occupancy/existence"
    },
    %{
      key: "property_card_or_revenue_extract",
      label: "Property card / revenue extract / municipal record",
      requirement: "Conditional",
      notes: "Based on geography"
    },
    %{
      key: "previous_chain_documents",
      label: "Previous chain documents",
      requirement: "Conditional",
      notes: "Collect when needed"
    }
  ]
}

section_a2_document_rows_by_sub_product = %{
  "Builder Purchase property[HL]" => [
    %{
      key: "builder_allotment_booking_demand_letter",
      label: "Builder allotment / booking / demand letter",
      requirement: "Conditional",
      notes: "More relevant in builder purchase"
    },
    %{
      key: "builder_noc_or_project_document",
      label: "Builder NOC / project document",
      requirement: "Conditional",
      notes: "If builder project route applies"
    },
    %{
      key: "seller_declaration_or_seller_account_details",
      label: "Seller declaration / seller account details",
      requirement: "Conditional",
      notes: "More relevant in resale"
    },
    %{
      key: "occupancy_or_possession_support",
      label: "Occupancy / possession support",
      requirement: "Conditional",
      notes: "If completed unit"
    }
  ],
  "Resale Purchase property[HL]" => [
    %{
      key: "builder_allotment_booking_demand_letter",
      label: "Builder allotment / booking / demand letter",
      requirement: "Conditional",
      notes: "More relevant in builder purchase"
    },
    %{
      key: "builder_noc_or_project_document",
      label: "Builder NOC / project document",
      requirement: "Conditional",
      notes: "If builder project route applies"
    },
    %{
      key: "seller_declaration_or_seller_account_details",
      label: "Seller declaration / seller account details",
      requirement: "Conditional",
      notes: "More relevant in resale"
    },
    %{
      key: "occupancy_or_possession_support",
      label: "Occupancy / possession support",
      requirement: "Conditional",
      notes: "If completed unit"
    }
  ],
  "Home Loan Balance Transfer[HL]" => [
    %{
      key: "builder_allotment_booking_demand_letter",
      label: "Builder allotment / booking / demand letter",
      requirement: "Conditional",
      notes: "More relevant in builder purchase"
    },
    %{
      key: "builder_noc_or_project_document",
      label: "Builder NOC / project document",
      requirement: "Conditional",
      notes: "If builder project route applies"
    },
    %{
      key: "seller_declaration_or_seller_account_details",
      label: "Seller declaration / seller account details",
      requirement: "Conditional",
      notes: "More relevant in resale"
    },
    %{
      key: "occupancy_or_possession_support",
      label: "Occupancy / possession support",
      requirement: "Conditional",
      notes: "If completed unit"
    }
  ]
}

section_a3_document_rows_by_sub_product = %{
  "Builder Purchase property[HL]" => [
    %{
      key: "approved_building_plan",
      label: "Approved building plan",
      requirement: "Conditional",
      notes:
        "Per MHFCL Technical Policy (2024) Section 4.1 — plans, approvals, construction stage"
    },
    %{
      key: "layout_plan_or_sanction_map",
      label: "Layout plan / sanction map",
      requirement: "Conditional",
      notes: "Depending on property type/location"
    },
    %{
      key: "commencement_certificate",
      label: "Commencement certificate",
      requirement: "Conditional",
      notes: "Mostly builder/project cases"
    },
    %{
      key: "completion_certificate",
      label: "Completion certificate",
      requirement: "Conditional",
      notes: "If available"
    },
    %{
      key: "occupancy_certificate",
      label: "Occupancy certificate",
      requirement: "Conditional",
      notes: "Important for completed property"
    },
    %{
      key: "architect_or_engineer_completion_certificate",
      label: "Architect / engineer completion certificate",
      requirement: "Conditional",
      notes: "Where OC/CC is unavailable"
    }
  ],
  "Resale Purchase property[HL]" => [
    %{
      key: "approved_building_plan",
      label: "Approved building plan",
      requirement: "Conditional",
      notes:
        "Per MHFCL Technical Policy (2024) Section 4.1 — plans, approvals, construction stage"
    },
    %{
      key: "layout_plan_or_sanction_map",
      label: "Layout plan / sanction map",
      requirement: "Conditional",
      notes: "Depending on property type/location"
    },
    %{
      key: "commencement_certificate",
      label: "Commencement certificate",
      requirement: "Conditional",
      notes: "Mostly builder/project cases"
    },
    %{
      key: "completion_certificate",
      label: "Completion certificate",
      requirement: "Conditional",
      notes: "If available"
    },
    %{
      key: "occupancy_certificate",
      label: "Occupancy certificate",
      requirement: "Conditional",
      notes: "Important for completed property"
    },
    %{
      key: "architect_or_engineer_completion_certificate",
      label: "Architect / engineer completion certificate",
      requirement: "Conditional",
      notes: "Where OC/CC is unavailable"
    }
  ],
  "Home Loan Balance Transfer[HL]" => [
    %{
      key: "approved_building_plan",
      label: "Approved building plan",
      requirement: "Conditional",
      notes:
        "Per MHFCL Technical Policy (2024) Section 4.1 — plans, approvals, construction stage"
    },
    %{
      key: "layout_plan_or_sanction_map",
      label: "Layout plan / sanction map",
      requirement: "Conditional",
      notes: "Depending on property type/location"
    },
    %{
      key: "commencement_certificate",
      label: "Commencement certificate",
      requirement: "Conditional",
      notes: "Mostly builder/project cases"
    },
    %{
      key: "completion_certificate",
      label: "Completion certificate",
      requirement: "Conditional",
      notes: "If available"
    },
    %{
      key: "occupancy_certificate",
      label: "Occupancy certificate",
      requirement: "Conditional",
      notes: "Important for completed property"
    },
    %{
      key: "architect_or_engineer_completion_certificate",
      label: "Architect / engineer completion certificate",
      requirement: "Conditional",
      notes: "Where OC/CC is unavailable"
    }
  ]
}

section_a4_document_rows_by_sub_product = %{
  "Builder Purchase property[HL]" => [
    %{
      key: "property_photos_or_site_photos",
      label: "Property photos / site photos",
      requirement: "Conditional",
      notes: "Can also come later from valuer"
    },
    %{
      key: "valuation_support_docs",
      label: "Valuation support docs",
      requirement: "Optional",
      notes: "If collected at sourcing stage"
    },
    %{
      key: "comparable_market_references",
      label: "Comparable market references",
      requirement: "Optional",
      notes: "More internal than customer-facing"
    }
  ],
  "Resale Purchase property[HL]" => [
    %{
      key: "property_photos_or_site_photos",
      label: "Property photos / site photos",
      requirement: "Conditional",
      notes: "Can also come later from valuer"
    },
    %{
      key: "valuation_support_docs",
      label: "Valuation support docs",
      requirement: "Optional",
      notes: "If collected at sourcing stage"
    },
    %{
      key: "comparable_market_references",
      label: "Comparable market references",
      requirement: "Optional",
      notes: "More internal than customer-facing"
    }
  ],
  "Home Loan Balance Transfer[HL]" => [
    %{
      key: "property_photos_or_site_photos",
      label: "Property photos / site photos",
      requirement: "Conditional",
      notes: "Can also come later from valuer"
    },
    %{
      key: "valuation_support_docs",
      label: "Valuation support docs",
      requirement: "Optional",
      notes: "If collected at sourcing stage"
    },
    %{
      key: "comparable_market_references",
      label: "Comparable market references",
      requirement: "Optional",
      notes: "More internal than customer-facing"
    }
  ]
}

matches_property_flow =
  (product == "HL" and
     (end_use in hl_sub_products or end_use in hl_set_b_sub_products or
        end_use in hl_set_c_sub_products)) or
    (product == "LAP" and (end_use in lap_set_d_sub_products or end_use in lap_set_e_sub_products))

stage_name = "Borrower Primary Information"

section_task_configs_for = fn p, sp ->
  if p == "HL" and sp in hl_sub_products do
    [
      %{
        stub: "set_a_a1_property_ownership_transaction_documents",
        title: "Set A • A1 Property Ownership / Transaction Documents",
        description: "Set A (HL Purchase/Resale): capture ownership and transaction documents.",
        section_title: "Section A1: Property Ownership / Transaction Documents",
        rows: Map.get(section_a1_document_rows_by_sub_product, sp, [])
      },
      %{
        stub: "set_a_a2_builder_seller_support_documents",
        title: "Set A • A2 Builder / Seller Support Documents",
        description:
          "Set A (HL Purchase/Resale): validate transaction counterparty and payee flow.",
        section_title: "Section A2: Builder / Seller Support Documents",
        rows: Map.get(section_a2_document_rows_by_sub_product, sp, [])
      },
      %{
        stub: "set_a_a3_plan_approval_completion_documents",
        title: "Set A • A3 Plan / Approval / Completion Documents",
        description:
          "Set A (HL Purchase/Resale): support technical/legal acceptability of financed unit.",
        section_title: "Section A3: Plan / Approval / Completion Documents",
        rows: Map.get(section_a3_document_rows_by_sub_product, sp, [])
      },
      %{
        stub: "set_a_a4_technical_valuation_support",
        title: "Set A • A4 Technical / Valuation Support",
        description:
          "Set A (HL Purchase/Resale): collect technical initiation and valuation support.",
        section_title: "Section A4: Technical / Valuation Support",
        rows: Map.get(section_a4_document_rows_by_sub_product, sp, [])
      }
    ]
  else
    if p == "HL" and sp in hl_set_b_sub_products do
      [
        %{
          stub: "set_b_b1_land_ownership_documents",
          title: "Set B • B1 Land Ownership Documents",
          description:
            "Set B (HL Self Construction / Plot + Construction): capture ownership baseline.",
          section_title: "Section B1: Land Ownership Documents",
          rows: [
            %{
              key: "sale_deed_land_title_deed",
              label: "Sale deed / land title deed",
              requirement: "Required",
              notes: "Core ownership proof"
            },
            %{
              key: "mother_deed_prior_title_chain",
              label: "Mother deed / prior title chain",
              requirement: "Conditional",
              notes: "Based on legal needs"
            },
            %{
              key: "property_card_patta_khata_revenue_record",
              label: "Property card / Patta / Khata / revenue record",
              requirement: "Conditional",
              notes: "Geography-based"
            },
            %{
              key: "na_order_land_use_conversion_proof",
              label: "NA order / land use conversion proof",
              requirement: "Conditional / Important",
              notes: "Especially where relevant"
            },
            %{
              key: "latest_tax_receipt_utility_support",
              label: "Latest tax receipt / utility support",
              requirement: "Conditional",
              notes: "Supporting legitimacy"
            }
          ]
        },
        %{
          stub: "set_b_b2_plan_approval_permission_documents",
          title: "Set B • B2 Plan / Approval / Permission Documents",
          description:
            "Set B (HL Self Construction / Plot + Construction): capture plan and permission readiness.",
          section_title: "Section B2: Plan / Approval / Permission Documents",
          rows: [
            %{
              key: "approved_building_plan",
              label: "Approved building plan",
              requirement: "Required",
              notes: ""
            },
            %{
              key: "layout_plan_sanction_map",
              label: "Layout plan / sanction map",
              requirement: "Conditional",
              notes: ""
            },
            %{
              key: "commencement_approval_local_authority_permission",
              label: "Commencement approval / local authority permission",
              requirement: "Conditional / Important",
              notes: ""
            },
            %{
              key: "architect_engineer_certificate",
              label: "Architect / engineer certificate",
              requirement: "Conditional",
              notes: ""
            },
            %{
              key: "site_layout_key_plan",
              label: "Site layout / key plan",
              requirement: "Conditional",
              notes: ""
            }
          ]
        },
        %{
          stub: "set_b_b3_construction_estimate_costing_documents",
          title: "Set B • B3 Construction Estimate and Costing Documents",
          description:
            "Set B (HL Self Construction / Plot + Construction): capture construction cost stack.",
          section_title: "Section B3: Construction Estimate and Costing Documents",
          rows: [
            %{
              key: "construction_estimate",
              label: "Construction estimate",
              requirement: "Required",
              notes: ""
            },
            %{
              key: "boq_cost_sheet",
              label: "BOQ / cost sheet",
              requirement: "Conditional",
              notes: ""
            },
            %{
              key: "architect_engineer_estimate",
              label: "Architect / engineer estimate",
              requirement: "Conditional / preferred",
              notes: ""
            },
            %{
              key: "material_labour_estimate_support",
              label: "Material / labour estimate support",
              requirement: "Conditional",
              notes: ""
            },
            %{
              key: "plot_purchase_construction_breakup",
              label: "Plot purchase + construction breakup",
              requirement: "Conditional for P+C",
              notes: ""
            }
          ]
        },
        %{
          stub: "set_b_b4_own_contribution_construction_support",
          title: "Set B • B4 Own Contribution / Construction Support",
          description:
            "Set B (HL Self Construction / Plot + Construction): assess borrower contribution and progress.",
          section_title: "Section B4: Own Contribution / Construction Support",
          rows: [
            %{
              key: "own_contribution_proof_ocr",
              label: "Own contribution proof / OCR",
              requirement: "Conditional / important",
              notes: ""
            },
            %{
              key: "material_receipts",
              label: "Material receipts",
              requirement: "Conditional",
              notes: ""
            },
            %{
              key: "labour_payment_proof",
              label: "Labour payment proof",
              requirement: "Conditional",
              notes: ""
            },
            %{
              key: "site_progress_photos",
              label: "Site progress photos",
              requirement: "Conditional",
              notes: ""
            },
            %{
              key: "existing_work_completion_proof",
              label: "Existing work completion proof",
              requirement: "Conditional",
              notes: ""
            }
          ]
        }
      ]
    else
      if p == "HL" and sp in hl_set_c_sub_products do
        [
          %{
            stub: "set_c_c1_existing_property_base",
            title: "Set C • C1 Existing Property Base",
            description:
              "Set C (HL Improvement / Extension): establish current property baseline before funding.",
            section_title: "Section C1: Existing Property Base",
            rows: [
              %{
                key: "existing_title_sale_deed",
                label: "Existing Title / Sale Deed",
                requirement: "Required",
                notes: "Core baseline ownership proof"
              },
              %{
                key: "existing_property_tax_receipt",
                label: "Existing Property Tax Receipt",
                requirement: "Conditional",
                notes: "Tax continuity support"
              },
              %{
                key: "utility_bill",
                label: "Utility Bill",
                requirement: "Conditional",
                notes: "Occupancy / usage support"
              },
              %{
                key: "existing_approved_plan",
                label: "Existing Approved Plan",
                requirement: "Conditional",
                notes: "Useful baseline plan context"
              },
              %{
                key: "existing_property_photos",
                label: "Existing Property Photos",
                requirement: "Conditional",
                notes: "Current condition evidence"
              },
              %{
                key: "structural_stability_certificate",
                label: "Structural Stability Certificate",
                requirement: "Conditional",
                notes: "If available from engineer"
              },
              %{
                key: "existing_completion_occupancy_proof",
                label: "Existing Completion / Occupancy Proof",
                requirement: "Conditional",
                notes: "When available"
              }
            ]
          },
          %{
            stub: "set_c_c2_scope_of_work",
            title: "Set C • C2 Scope of Work",
            description:
              "Set C (HL Improvement / Extension): capture exactly what work is being funded.",
            section_title: "Section C2: Scope of Work",
            rows: [
              %{
                key: "scope_of_work_note",
                label: "Scope of Work Note",
                requirement: "Required",
                notes: "Core narrative of funded scope"
              },
              %{
                key: "item_wise_estimate",
                label: "Item-wise Estimate",
                requirement: "Required",
                notes: "Main cost breakup"
              },
              %{
                key: "contractor_vendor_quote",
                label: "Contractor / Vendor Quote",
                requirement: "Conditional",
                notes: "If contractor-led work"
              },
              %{
                key: "proposed_extension_drawing",
                label: "Proposed Extension Drawing",
                requirement: "Conditional",
                notes: "Mandatory in extension scenarios"
              },
              %{
                key: "architect_engineer_estimate",
                label: "Architect / Engineer Estimate",
                requirement: "Conditional",
                notes: "Independent estimate support"
              },
              %{
                key: "work_photos_of_existing_area",
                label: "Work Photos of Existing Area",
                requirement: "Conditional",
                notes: "Pre-work evidence"
              },
              %{
                key: "borrower_contribution_support",
                label: "Borrower Contribution Support",
                requirement: "Conditional",
                notes: "If contribution planned"
              }
            ]
          },
          %{
            stub: "set_c_c3_feasibility_permission_support",
            title: "Set C • C3 Feasibility / Permission Support",
            description:
              "Set C (HL Improvement / Extension): assess feasibility and permissions for proposed work.",
            section_title: "Section C3: Feasibility / Permission Support",
            rows: [
              %{
                key: "approved_plan_for_extension_modification",
                label: "Approved Plan for Extension / Modification",
                requirement: "Conditional",
                notes: "Needed when approval applies"
              },
              %{
                key: "local_authority_approval_permission",
                label: "Local Authority Approval / Permission",
                requirement: "Conditional",
                notes: "Needed when approval applies"
              },
              %{
                key: "society_association_noc",
                label: "Society / Association NOC",
                requirement: "Conditional",
                notes: "Relevant for societies/apartments"
              },
              %{
                key: "structural_stability_certificate",
                label: "Structural Stability Certificate",
                requirement: "Conditional",
                notes: "Technical comfort"
              },
              %{
                key: "architect_engineer_feasibility_certificate",
                label: "Architect / Engineer Feasibility Certificate",
                requirement: "Conditional",
                notes: "Feasibility support"
              },
              %{
                key: "revised_layout_drawing",
                label: "Revised Layout / Drawing",
                requirement: "Conditional",
                notes: "When modifications alter plan"
              },
              %{
                key: "technical_site_photos",
                label: "Technical Site Photos",
                requirement: "Conditional",
                notes: "Ground reality support"
              }
            ]
          }
        ]
      else
        if p == "LAP" and sp in lap_set_d_sub_products do
          [
            %{
              stub: "set_d_d1_collateral_ownership",
              title: "Set D • D1 Collateral Ownership",
              description:
                "Set D (LAP Fresh): establish ownership and collateral eligibility baseline.",
              section_title: "Section D1: Collateral Ownership",
              rows: [
                %{
                  key: "title_deed_sale_deed",
                  label: "Title Deed / Sale Deed",
                  requirement: "Required",
                  notes: "Primary ownership proof"
                },
                %{
                  key: "parent_chain_documents",
                  label: "Parent / Chain Documents",
                  requirement: "Conditional",
                  notes: "When available"
                },
                %{
                  key: "property_tax_receipt",
                  label: "Property Tax Receipt",
                  requirement: "Conditional",
                  notes: "Tax continuity support"
                },
                %{
                  key: "utility_bill",
                  label: "Utility Bill",
                  requirement: "Conditional",
                  notes: "Occupancy / use support"
                },
                %{
                  key: "property_card_revenue_municipal_record",
                  label: "Property Card / Revenue / Municipal Record",
                  requirement: "Conditional",
                  notes: "Geography dependent support"
                },
                %{
                  key: "co_owner_share_proof",
                  label: "Co-owner / Share Proof",
                  requirement: "Conditional",
                  notes: "If collateral is jointly held"
                }
              ]
            },
            %{
              stub: "set_d_d2_collateral_technical_legal_support",
              title: "Set D • D2 Collateral Technical / Legal Support",
              description:
                "Set D (LAP Fresh): capture technical/legal support to assess collateral acceptability.",
              section_title: "Section D2: Collateral Technical / Legal Support",
              rows: [
                %{
                  key: "approved_plan",
                  label: "Approved Plan",
                  requirement: "Conditional",
                  notes: ""
                },
                %{
                  key: "layout_sanction_map",
                  label: "Layout / Sanction Map",
                  requirement: "Conditional",
                  notes: ""
                },
                %{
                  key: "occupancy_completion_proof",
                  label: "Occupancy / Completion Proof",
                  requirement: "Conditional",
                  notes: ""
                },
                %{
                  key: "existing_legal_report",
                  label: "Existing Legal Report",
                  requirement: "Conditional",
                  notes: ""
                },
                %{
                  key: "existing_valuation_report",
                  label: "Existing Valuation Report",
                  requirement: "Conditional",
                  notes: ""
                },
                %{
                  key: "property_photos",
                  label: "Property Photos",
                  requirement: "Conditional",
                  notes: ""
                },
                %{
                  key: "site_sketch_location_support",
                  label: "Site Sketch / Location Support",
                  requirement: "Conditional",
                  notes: ""
                }
              ]
            },
            %{
              stub: "set_d_d3_end_use_support",
              title: "Set D • D3 End Use Support",
              description:
                "Set D (LAP Fresh): capture declared end use and minimum supporting evidence.",
              section_title: "Section D3: End Use Support",
              rows: [
                %{
                  key: "end_use_declaration_note",
                  label: "End Use Declaration / Note",
                  requirement: "Conditional",
                  notes: "Narrative declaration support"
                },
                %{
                  key: "business_expansion_support",
                  label: "Business Expansion Support",
                  requirement: "Conditional",
                  notes: "When business purpose applies"
                },
                %{
                  key: "education_medical_estimate",
                  label: "Education / Medical Estimate",
                  requirement: "Conditional",
                  notes: "When applicable"
                },
                %{
                  key: "debt_closure_liability_support",
                  label: "Debt Closure / Liability Support",
                  requirement: "Conditional",
                  notes: "When consolidation/closure applies"
                },
                %{
                  key: "other_purpose_supporting_proof",
                  label: "Other Purpose Supporting Proof",
                  requirement: "Conditional",
                  notes: "As applicable"
                }
              ]
            }
          ]
        else
          if p == "LAP" and sp in lap_set_e_sub_products do
            [
              %{
                stub: "set_e_e1_existing_loan_current_lender_details",
                title: "Set E • E1 Existing Loan / Current Lender Details",
                description:
                  "Set E (LAP BT / Top-up): capture existing secured borrowing and lender details.",
                section_title: "Section E1: Existing Loan / Current Lender Details",
                rows: [
                  %{
                    key: "existing_loan_statement_soa",
                    label: "Existing Loan Statement / SOA",
                    requirement: "Required",
                    notes: "Core BT baseline"
                  },
                  %{
                    key: "foreclosure_letter_closure_statement",
                    label: "Foreclosure Letter / Closure Statement",
                    requirement: "Conditional",
                    notes: "Mandatory for BT takeover closure"
                  },
                  %{
                    key: "existing_sanction_letter",
                    label: "Existing Sanction Letter",
                    requirement: "Conditional",
                    notes: "Optional lender sanction context"
                  },
                  %{
                    key: "repayment_track_emi_proof",
                    label: "Repayment Track / EMI Proof",
                    requirement: "Conditional",
                    notes: "Repayment behavior evidence"
                  },
                  %{
                    key: "current_lender_noc_communication",
                    label: "Current Lender NOC / Communication",
                    requirement: "Conditional",
                    notes: "If available at intake"
                  }
                ]
              },
              %{
                stub: "set_e_e2_collateral_security_continuity",
                title: "Set E • E2 Collateral and Security Continuity",
                description:
                  "Set E (LAP BT / Top-up): confirm collateral continuity for re-mortgage and takeover.",
                section_title: "Section E2: Collateral and Security Continuity",
                rows: [
                  %{
                    key: "title_deed_sale_deed",
                    label: "Title Deed / Sale Deed",
                    requirement: "Required",
                    notes: "Core collateral ownership proof"
                  },
                  %{
                    key: "existing_mortgage_modt_equitable_mortgage_support",
                    label: "Existing Mortgage / MODT / Equitable Mortgage Support",
                    requirement: "Conditional",
                    notes: "If already mortgaged"
                  },
                  %{
                    key: "property_tax_receipt",
                    label: "Property Tax Receipt",
                    requirement: "Conditional",
                    notes: "Tax continuity support"
                  },
                  %{
                    key: "utility_bill",
                    label: "Utility Bill",
                    requirement: "Conditional",
                    notes: "Occupancy / use support"
                  },
                  %{
                    key: "existing_legal_report",
                    label: "Existing Legal Report",
                    requirement: "Conditional",
                    notes: "Existing legal comfort if available"
                  },
                  %{
                    key: "existing_valuation_report",
                    label: "Existing Valuation Report",
                    requirement: "Conditional",
                    notes: "Existing valuation context"
                  },
                  %{
                    key: "property_photos",
                    label: "Property Photos",
                    requirement: "Conditional",
                    notes: "Current condition support"
                  }
                ]
              },
              %{
                stub: "set_e_e3_top_up_additional_need_support",
                title: "Set E • E3 Top-up / Additional Need Support",
                description:
                  "Set E (LAP BT / Top-up): capture incremental funding purpose and support.",
                section_title: "Section E3: Top-up / Additional Need Support",
                rows: [
                  %{
                    key: "top_up_requirement_note",
                    label: "Top-up Requirement Note",
                    requirement: "Conditional",
                    notes: "Mandatory when top-up applies"
                  },
                  %{
                    key: "end_use_declaration_note",
                    label: "End Use Declaration / Note",
                    requirement: "Conditional",
                    notes: "Purpose declaration support"
                  },
                  %{
                    key: "business_expansion_support",
                    label: "Business Expansion Support",
                    requirement: "Conditional",
                    notes: "For business top-up"
                  },
                  %{
                    key: "debt_closure_liability_support",
                    label: "Debt Closure / Liability Support",
                    requirement: "Conditional",
                    notes: "For consolidation/closure"
                  },
                  %{
                    key: "other_supporting_estimate_need_proof",
                    label: "Other Supporting Estimate / Need Proof",
                    requirement: "Conditional",
                    notes: "As applicable"
                  }
                ]
              },
              %{
                stub: "set_e_e4_bt_closure_execution_support",
                title: "Set E • E4 BT / Closure Execution Support",
                description:
                  "Set E (LAP BT / Top-up): capture takeover closure readiness with existing lender.",
                section_title: "Section E4: BT / Closure Execution Support",
                rows: [
                  %{
                    key: "foreclosure_letter",
                    label: "Foreclosure Letter",
                    requirement: "Required",
                    notes: "Core BT execution control"
                  },
                  %{
                    key: "current_lender_payee_beneficiary_details",
                    label: "Current Lender Payee / Beneficiary Details",
                    requirement: "Conditional",
                    notes: "Required before payout routing"
                  },
                  %{
                    key: "closure_calculation_sheet",
                    label: "Closure Calculation Sheet",
                    requirement: "Conditional",
                    notes: "Optional but useful ops artifact"
                  },
                  %{
                    key: "existing_loan_account_closure_support",
                    label: "Existing Loan Account Closure Support",
                    requirement: "Conditional",
                    notes: "Closure completion evidence"
                  }
                ]
              }
            ]
          else
            []
          end
        end
      end
    end
  end
end

all_property_ownership_stubs =
  [
    {"HL", hl_sub_products},
    {"HL", hl_set_b_sub_products},
    {"HL", hl_set_c_sub_products},
    {"LAP", lap_set_d_sub_products},
    {"LAP", lap_set_e_sub_products}
  ]
  |> Enum.flat_map(fn {p, sub_products} ->
    Enum.flat_map(sub_products, fn sp -> section_task_configs_for.(p, sp) end)
  end)
  |> Enum.map(& &1.stub)
  |> Enum.uniq()

current_section_task_configs =
  if matches_property_flow do
    section_task_configs_for.(product, end_use)
  else
    []
  end

current_property_ownership_stubs =
  Enum.map(current_section_task_configs, & &1.stub)

stale_property_ownership_stubs =
  all_property_ownership_stubs -- current_property_ownership_stubs

cond do
  is_nil(application_id) ->
    :ok

  not matches_property_flow ->
    with {:ok, _deactivated_count} <-
           AssignmentManager.deactivate_event_tasks(
             application,
             stage_name,
             stale_property_ownership_stubs
           ) do
      :ok
    end

  true ->
    with {:ok, _deactivated_count} <-
           AssignmentManager.deactivate_event_tasks(
             application,
             stage_name,
             stale_property_ownership_stubs
           ) do
      end_use_esc = Macro.escape(end_use || "")

      property_info_default_layout = DashWeb.PropertyInfoLive.Utils.default_layout()
      loan_requirement_default_layout = DashWeb.LoanRequirementLive.Utils.default_layout()

      resolve_property_layout_row = fn field_name ->
        case field_name do
          "type_of_property" ->
            Enum.find(property_info_default_layout, fn [f | _] -> f == "type_of_property" end) ||
              Enum.find(property_info_default_layout, fn [f | _] -> f == "property_type" end)

          _ ->
            Enum.find(property_info_default_layout, fn [f | _] -> f == field_name end)
        end
      end

      resolve_loan_requirement_layout_row = fn field_name ->
        Enum.find(loan_requirement_default_layout, fn [f | _] -> f == field_name end)
      end

      section_a1_layout =
        [
          "property_seller_name",
          "date_of_purchase",
          "legal_ownership_title_document",
          "type_of_property",
          "occupancy_type"
        ]
        |> Enum.map(resolve_property_layout_row)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn
          ["property_seller_name" = f, _, t] ->
            [f, "Property seller name*", t]

          ["date_of_purchase" = f, _, t] ->
            [f, "Date of purchase*", t]

          ["legal_ownership_title_document" = f, _, t] ->
            [f, "Legal ownership title document*", t]

          ["type_of_property" = f, _, t] ->
            [f, "Type of Property*", t]

          ["property_type" = f, _, t] ->
            [f, "Type of Property*", t]

          ["occupancy_type" = f, _, t] ->
            [f, "Occupancy Type*", t]

          other ->
            other
        end)
        |> Kernel.++([["attachments", "Property Documents", "files"]])

      section_a2_udf_defs = [
        %{
          "name" => "Transaction counterparty type",
          "type" => "options",
          "prompt" => "Select counterparty type",
          "options" => ["Builder", "Seller"]
        },
        %{"name" => "Builder project name", "type" => "text"},
        %{
          "name" => "Builder demand letter available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Seller account details available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Possession / completion available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        }
      ]

      section_a2_layout = [
        ["udfd", "Section A2 Inputs", "udf"]
      ]

      section_b1_layout =
        [
          "cost_of_land",
          "date_of_purchase",
          "legal_ownership_title_document",
          "nature_of_property"
        ]
        |> Enum.map(resolve_property_layout_row)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn
          ["cost_of_land" = f, _, t] -> [f, "Cost of land", t]
          ["date_of_purchase" = f, _, t] -> [f, "Date of purchase", t]
          ["legal_ownership_title_document" = f, _, t] -> [f, "Legal title basis", t]
          ["nature_of_property" = f, _, t] -> [f, "Nature of property", t]
          other -> other
        end)
        |> Kernel.++([["attachments", "Property Documents", "files"]])

      section_b2_udf_defs = [
        %{"name" => "Proposed construction type", "type" => "text"},
        %{"name" => "Approval authority", "type" => "text"},
        %{
          "name" => "Plan available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Sanction available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Layout available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{"name" => "Permission status", "type" => "text"}
      ]

      section_b2_layout = [
        ["udfd", "Section B2 Inputs", "udf"]
      ]

      section_b3_layout =
        [
          "cost_of_construction",
          "cost_of_registry",
          "stamp_duty_and_fees",
          "cost_of_interiors_and_improvements"
        ]
        |> Enum.map(resolve_property_layout_row)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn
          ["cost_of_construction" = f, _, t] ->
            [f, "Cost of construction", t]

          ["cost_of_registry" = f, _, t] ->
            [f, "Cost of registry", t]

          ["stamp_duty_and_fees" = f, _, t] ->
            [f, "Stamp duty and fees", t]

          ["cost_of_interiors_and_improvements" = f, _, t] ->
            [f, "Cost of interiors/improvements", t]

          other ->
            other
        end)

      section_b4_layout =
        ["construction_progress", "is_first_property"]
        |> Enum.map(resolve_property_layout_row)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn
          ["construction_progress" = f, _, t] -> [f, "Construction progress", t]
          ["is_first_property" = f, _, t] -> [f, "Is first property", t]
          other -> other
        end)
        |> Kernel.++([["attachments", "Property Documents", "files"]])

      section_c1_udf_defs = [
        %{"name" => "Existing Built-up Area*", "type" => "number"},
        %{"name" => "Existing Number of Floors*", "type" => "number"},
        %{
          "name" => "Existing Sanctioned Structure Available*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Any Visible Structural Distress*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{"name" => "Existing Property Remarks", "type" => "text"},
        %{"name" => "Existing Carpet Area", "type" => "number"}
      ]

      section_c1_layout = [
        ["udfd", "Section C1 Inputs", "udf"],
        ["attachments", "Property Documents", "files"]
      ]

      section_c2_udf_defs = [
        %{
          "name" => "Scope Type*",
          "type" => "options",
          "prompt" => "Select scope type",
          "options" => ["Improvement", "Extension", "Both"]
        },
        %{"name" => "Scope Summary*", "type" => "text"},
        %{
          "name" => "Structural Change Involved*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{"name" => "Estimated Cost of Work*", "type" => "number"},
        %{
          "name" => "Work Start Status*",
          "type" => "options",
          "prompt" => "Select work status",
          "options" => ["Not Started", "Partly Started", "In Progress"]
        },
        %{"name" => "Additional Area Proposed", "type" => "number"},
        %{"name" => "Existing Area to be Improved", "type" => "number"},
        %{"name" => "Estimate Prepared By", "type" => "text"},
        %{"name" => "Contractor / Vendor Name", "type" => "text"},
        %{"name" => "Borrower Contribution Planned", "type" => "number"},
        %{"name" => "Purpose Justification", "type" => "text"}
      ]

      section_c2_layout =
        ["applied_loan_amount", "applied_loan_tenure", "end_use"]
        |> Enum.map(resolve_loan_requirement_layout_row)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn
          ["applied_loan_amount" = f, _, t] -> [f, "Applied loan amount", t]
          ["applied_loan_tenure" = f, _, t] -> [f, "Applied loan tenure", t]
          ["end_use" = f, _, t] -> [f, "Sub Product*", t]
          other -> other
        end)
        |> Kernel.++([
          ["udfd", "Section C2 Inputs", "udf"],
          ["attachments", "Loan Requirement Documents", "files"]
        ])

      section_c3_udf_defs = [
        %{
          "name" => "Approval Required for Proposed Work*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Structural Stability Available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{"name" => "Technical Feasibility Remarks", "type" => "text"},
        %{
          "name" => "Approval Type",
          "type" => "options",
          "prompt" => "Select approval type",
          "options" => ["Plan Approval", "Permission", "NOC", "Other"]
        },
        %{
          "name" => "Approved Plan for Proposed Work Available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Society / Association NOC Available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Risk of Unauthorized Construction",
          "type" => "options",
          "prompt" => "Select risk level",
          "options" => ["Low", "Medium", "High"]
        },
        %{
          "name" => "Extension Within Permissible Limits",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        }
      ]

      section_c3_layout = [
        ["udfd", "Section C3 Inputs", "udf"],
        ["attachments", "Property Documents", "files"]
      ]

      section_d1_udf_defs = [
        %{"name" => "Collateral Address Summary*", "type" => "text"},
        %{"name" => "Current Owner Name as per Title*", "type" => "text"},
        %{
          "name" => "Is Collateral in Applicant / Co-owner Name*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Ownership Type Summary",
          "type" => "options",
          "prompt" => "Select ownership type",
          "options" => ["Individual", "Joint", "Family", "Other"]
        },
        %{
          "name" => "Any Known Encumbrance Disclosed at Intake*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{"name" => "Encumbrance Remarks", "type" => "text"},
        %{
          "name" => "Property Use Summary*",
          "type" => "options",
          "prompt" => "Select property use",
          "options" => ["Residential", "Residential-cum-Commercial", "Other"]
        }
      ]

      section_d1_layout =
        ["property_access"]
        |> Enum.map(resolve_property_layout_row)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn
          ["property_access" = f, _, t] -> [f, "Property Access Available", t]
          other -> other
        end)
        |> Kernel.++([
          ["udfd", "Section D1 Inputs", "udf"],
          ["attachments", "Property Documents", "files"]
        ])

      section_d2_udf_defs = [
        %{
          "name" => "Approved Plan Available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Layout / Sanction Map Available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Completion / Occupancy Support Available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Property Marketability Concern",
          "type" => "options",
          "prompt" => "Select concern level",
          "options" => ["Low", "Medium", "High"]
        },
        %{
          "name" => "Access Concern",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Adverse Location Concern",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Physical Condition Summary",
          "type" => "options",
          "prompt" => "Select condition",
          "options" => ["Good", "Average", "Weak"]
        },
        %{"name" => "Technical / Legal Remarks", "type" => "text"}
      ]

      section_d2_layout = [
        ["udfd", "Section D2 Inputs", "udf"],
        ["attachments", "Property Documents", "files"]
      ]

      section_d3_udf_defs = [
        %{"name" => "End Use Explanation*", "type" => "text"},
        %{
          "name" => "End Use Category Confirmed*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Business Purpose Flag*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "End Use Support Available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Speculative / Illegal Use Concern*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Balance Transfer Need Involved",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Debt Consolidation Involved",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{"name" => "End Use Remarks", "type" => "text"}
      ]

      section_d3_layout =
        ["applied_loan_amount", "applied_loan_tenure", "end_use"]
        |> Enum.map(resolve_loan_requirement_layout_row)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn
          ["applied_loan_amount" = f, _, t] -> [f, "Applied loan amount", t]
          ["applied_loan_tenure" = f, _, t] -> [f, "Applied loan tenure", t]
          ["end_use" = f, _, t] -> [f, "Sub Product*", t]
          other -> other
        end)
        |> Kernel.++([
          ["udfd", "Section D3 Inputs", "udf"],
          ["attachments", "Loan Requirement Documents", "files"]
        ])

      section_e1_udf_defs = [
        %{"name" => "Existing Lender Name*", "type" => "text"},
        %{
          "name" => "Existing Loan Type*",
          "type" => "options",
          "prompt" => "Select loan type",
          "options" => ["LAP", "HL", "Other Secured"]
        },
        %{"name" => "Existing Loan Account Number", "type" => "text"},
        %{"name" => "Current Outstanding Amount*", "type" => "number"},
        %{"name" => "Foreclosure Amount", "type" => "number"},
        %{"name" => "Current EMI / Monthly Obligation*", "type" => "number"},
        %{"name" => "Current Interest Rate", "type" => "number"},
        %{"name" => "Existing Loan Start Date", "type" => "date"},
        %{
          "name" => "BT Case Flag*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Top-up Case Flag*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Internal Customer Flag",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Existing Lender Relationship Status",
          "type" => "options",
          "prompt" => "Select status",
          "options" => ["Standard", "Delayed", "Irregular", "Closed soon"]
        },
        %{"name" => "BT / Takeover Remarks", "type" => "text"}
      ]

      section_e1_layout = [
        ["udfd", "Section E1 Inputs", "udf"],
        ["attachments", "Loan Requirement Documents", "files"]
      ]

      section_e2_udf_defs = [
        %{
          "name" => "Same Collateral as Existing Loan*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Title Documents Available for Re-Mortgage*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Existing Mortgage Known*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Mortgage Release Required from Current Lender*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Collateral Ownership Changed Since Existing Loan",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Current Property Marketability Concern",
          "type" => "options",
          "prompt" => "Select concern level",
          "options" => ["Low", "Medium", "High"]
        },
        %{
          "name" => "Adverse Collateral Concern",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{"name" => "Security Continuity Remarks", "type" => "text"}
      ]

      section_e2_layout = [
        ["udfd", "Section E2 Inputs", "udf"],
        ["attachments", "Property Documents", "files"]
      ]

      section_e3_udf_defs = [
        %{"name" => "Additional Amount Requested", "type" => "number"},
        %{"name" => "Top-up Purpose Summary", "type" => "text"},
        %{"name" => "End Use Explanation", "type" => "text"},
        %{
          "name" => "Business Purpose Flag",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Debt Consolidation Involved",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Internal Repayment Track Acceptable",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{"name" => "Top-up Justification Remarks", "type" => "text"},
        %{
          "name" => "Speculative / Illegal Use Concern*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        }
      ]

      section_e3_layout =
        ["applied_loan_amount", "applied_loan_tenure", "end_use"]
        |> Enum.map(resolve_loan_requirement_layout_row)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn
          ["applied_loan_amount" = f, _, t] -> [f, "Applied loan amount", t]
          ["applied_loan_tenure" = f, _, t] -> [f, "Applied loan tenure", t]
          ["end_use" = f, _, t] -> [f, "Sub Product*", t]
          other -> other
        end)
        |> Kernel.++([
          ["udfd", "Section E3 Inputs", "udf"],
          ["attachments", "Loan Requirement Documents", "files"]
        ])

      section_e4_udf_defs = [
        %{
          "name" => "Foreclosure Letter Available*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Closure Amount Confirmed*",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Current Lender Payee Details Available",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{
          "name" => "Original Documents Release Expected",
          "type" => "options",
          "prompt" => "Select yes/no",
          "options" => ["Yes", "No"]
        },
        %{"name" => "BT Execution Remarks", "type" => "text"}
      ]

      section_e4_layout = [
        ["udfd", "Section E4 Inputs", "udf"],
        ["attachments", "Loan Requirement Documents", "files"]
      ]

      section_a3_layout =
        ["property_age", "residual_age", "legal_status", "technical_status"]
        |> Enum.map(resolve_property_layout_row)
        |> Enum.reject(&is_nil/1)
        |> Enum.map(fn
          ["property_age" = f, _, t] -> [f, "Property age", t]
          ["residual_age" = f, _, t] -> [f, "Residual age", t]
          ["legal_status" = f, _, t] -> [f, "Legal status", t]
          ["technical_status" = f, _, t] -> [f, "Technical status", t]
          other -> other
        end)

      section_a4_layout = [
        ["attachments", "Section A4 Documents", "files"]
      ]

      section_a1_layout_esc = Macro.escape(section_a1_layout)
      section_a2_layout_esc = Macro.escape(section_a2_layout)
      section_a2_udf_defs_esc = Macro.escape(section_a2_udf_defs)
      section_b1_layout_esc = Macro.escape(section_b1_layout)
      section_b2_layout_esc = Macro.escape(section_b2_layout)
      section_b2_udf_defs_esc = Macro.escape(section_b2_udf_defs)
      section_b3_layout_esc = Macro.escape(section_b3_layout)
      section_b4_layout_esc = Macro.escape(section_b4_layout)
      section_c1_layout_esc = Macro.escape(section_c1_layout)
      section_c1_udf_defs_esc = Macro.escape(section_c1_udf_defs)
      section_c2_layout_esc = Macro.escape(section_c2_layout)
      section_c2_udf_defs_esc = Macro.escape(section_c2_udf_defs)
      section_c3_layout_esc = Macro.escape(section_c3_layout)
      section_c3_udf_defs_esc = Macro.escape(section_c3_udf_defs)
      section_d1_layout_esc = Macro.escape(section_d1_layout)
      section_d1_udf_defs_esc = Macro.escape(section_d1_udf_defs)
      section_d2_layout_esc = Macro.escape(section_d2_layout)
      section_d2_udf_defs_esc = Macro.escape(section_d2_udf_defs)
      section_d3_layout_esc = Macro.escape(section_d3_layout)
      section_d3_udf_defs_esc = Macro.escape(section_d3_udf_defs)
      section_e1_layout_esc = Macro.escape(section_e1_layout)
      section_e1_udf_defs_esc = Macro.escape(section_e1_udf_defs)
      section_e2_layout_esc = Macro.escape(section_e2_layout)
      section_e2_udf_defs_esc = Macro.escape(section_e2_udf_defs)
      section_e3_layout_esc = Macro.escape(section_e3_layout)
      section_e3_udf_defs_esc = Macro.escape(section_e3_udf_defs)
      section_e4_layout_esc = Macro.escape(section_e4_layout)
      section_e4_udf_defs_esc = Macro.escape(section_e4_udf_defs)
      section_a3_layout_esc = Macro.escape(section_a3_layout)
      section_a4_layout_esc = Macro.escape(section_a4_layout)

      section_a1_required_atoms = [
        :property_seller_name,
        :date_of_purchase,
        :legal_ownership_title_document,
        :occupancy_type
      ]

      section_a1_required_atoms_esc = Macro.escape(section_a1_required_atoms)

      current_section_task_configs
      |> Enum.map(fn section_cfg ->
        section_rows_esc = Macro.escape(section_cfg.rows)
        section_title_esc = Macro.escape(section_cfg.section_title)
        section_stub_esc = Macro.escape(section_cfg.stub)

        section_ast =
          quote do
            fn application, _user ->
              alias Dash.Applications.Helpers.Tasks.AttachmentHelpers, as: AttachmentHelpers

              section_stub = unquote(section_stub_esc)

              property_info =
                case Map.get(application, :property_info) ||
                       Map.get(application, "property_info") || [] do
                  [first | _] -> first
                  _ -> %{}
                end

              loan_requirement =
                case Map.get(application, :loan_requirement) ||
                       Map.get(application, "loan_requirement") || [] do
                  [first | _] -> first
                  %{} = rec -> rec
                  _ -> %{}
                end

              records_from = fn source ->
                rec =
                  case source do
                    :loan_requirement -> loan_requirement
                    _ -> property_info
                  end

                case rec do
                  nil -> []
                  %{} = m when map_size(m) == 0 -> []
                  m -> [m]
                end
              end

              format_text = fn value ->
                case value do
                  nil -> "-"
                  "" -> "-"
                  v -> to_string(v)
                end
              end

              get_udfd_value = fn rec, key ->
                udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                Map.get(udfd, key) || Map.get(udfd, to_string(key))
              end

              {active_layout, active_layout_key, table_title, table_columns, active_udf_defs,
               active_udv, active_source,
               context_rows} =
                case section_stub do
                  "set_a_a2_builder_seller_support_documents" ->
                    get_b_value = fn rec, pretty_key, fallback_key ->
                      format_text.(
                        get_udfd_value.(rec, pretty_key) || get_udfd_value.(rec, fallback_key)
                      )
                    end

                    columns = [
                      %{
                        label: "Transaction counterparty type",
                        render: fn rec ->
                          get_b_value.(
                            rec,
                            "Transaction counterparty type",
                            "transaction_counterparty_type"
                          )
                        end
                      },
                      %{
                        label: "Builder project name",
                        render: fn rec ->
                          get_b_value.(rec, "Builder project name", "builder_project_name")
                        end
                      },
                      %{
                        label: "Builder demand letter available",
                        render: fn rec ->
                          get_b_value.(
                            rec,
                            "Builder demand letter available",
                            "builder_demand_letter_available"
                          )
                        end
                      },
                      %{
                        label: "Seller account details available",
                        render: fn rec ->
                          get_b_value.(
                            rec,
                            "Seller account details available",
                            "seller_account_details_available"
                          )
                        end
                      },
                      %{
                        label: "Possession / completion available",
                        render: fn rec ->
                          get_b_value.(
                            rec,
                            "Possession / completion available",
                            "possession_or_completion_available"
                          )
                        end
                      }
                    ]

                    {unquote(section_a2_layout_esc), "property_info_section_a2",
                     "Section A2 Inputs", columns, unquote(section_a2_udf_defs_esc),
                     fn cs -> cs end, :property_info, []}

                  "set_a_a3_plan_approval_completion_documents" ->
                    columns = [
                      %{
                        label: "Property age",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :property_age) || Map.get(rec, "property_age")
                          )
                        end
                      },
                      %{
                        label: "Residual age",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :residual_age) || Map.get(rec, "residual_age")
                          )
                        end
                      },
                      %{
                        label: "Legal status",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :legal_status) || Map.get(rec, "legal_status")
                          )
                        end
                      },
                      %{
                        label: "Technical status",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :technical_status) || Map.get(rec, "technical_status")
                          )
                        end
                      }
                    ]

                    {unquote(section_a3_layout_esc), "property_info_section_a3",
                     "Section A3 Inputs", columns, [], fn cs -> cs end, :property_info, []}

                  "set_a_a4_technical_valuation_support" ->
                    columns = [
                      AttachmentHelpers.column("property_info")
                    ]

                    {unquote(section_a4_layout_esc), "property_info_section_a4",
                     "Section A4 Inputs", columns, [], fn cs -> cs end, :property_info, []}

                  "set_b_b1_land_ownership_documents" ->
                    columns = [
                      %{
                        label: "Cost of land",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :cost_of_land) || Map.get(rec, "cost_of_land")
                          )
                        end
                      },
                      %{
                        label: "Date of purchase",
                        render: fn rec ->
                          case Map.get(rec, :date_of_purchase) ||
                                 Map.get(rec, "date_of_purchase") do
                            %Date{} = date -> Date.to_string(date)
                            value when is_binary(value) -> value
                            _ -> "-"
                          end
                        end
                      },
                      %{
                        label: "Legal title basis",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :legal_ownership_title_document) ||
                              Map.get(rec, "legal_ownership_title_document")
                          )
                        end
                      },
                      %{
                        label: "Nature of property",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :nature_of_property) ||
                              Map.get(rec, "nature_of_property")
                          )
                        end
                      },
                      AttachmentHelpers.column("property_info")
                    ]

                    {unquote(section_b1_layout_esc), "property_info_section_b1",
                     "Section B1 Inputs", columns, [], fn cs -> cs end, :property_info, []}

                  "set_b_b2_plan_approval_permission_documents" ->
                    get_b2_value = fn rec, pretty_key, fallback_key ->
                      format_text.(
                        get_udfd_value.(rec, pretty_key) || get_udfd_value.(rec, fallback_key)
                      )
                    end

                    columns = [
                      %{
                        label: "Proposed construction type",
                        render: fn rec ->
                          get_b2_value.(
                            rec,
                            "Proposed construction type",
                            "proposed_construction_type"
                          )
                        end
                      },
                      %{
                        label: "Approval authority",
                        render: fn rec ->
                          get_b2_value.(rec, "Approval authority", "approval_authority")
                        end
                      },
                      %{
                        label: "Plan available",
                        render: fn rec ->
                          get_b2_value.(rec, "Plan available", "plan_available")
                        end
                      },
                      %{
                        label: "Sanction available",
                        render: fn rec ->
                          get_b2_value.(rec, "Sanction available", "sanction_available")
                        end
                      },
                      %{
                        label: "Layout available",
                        render: fn rec ->
                          get_b2_value.(rec, "Layout available", "layout_available")
                        end
                      },
                      %{
                        label: "Permission status",
                        render: fn rec ->
                          get_b2_value.(rec, "Permission status", "permission_status")
                        end
                      }
                    ]

                    {unquote(section_b2_layout_esc), "property_info_section_b2",
                     "Section B2 Inputs", columns, unquote(section_b2_udf_defs_esc),
                     fn cs -> cs end, :property_info, []}

                  "set_b_b3_construction_estimate_costing_documents" ->
                    columns = [
                      %{
                        label: "Cost of construction",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :cost_of_construction) ||
                              Map.get(rec, "cost_of_construction")
                          )
                        end
                      },
                      %{
                        label: "Cost of registry",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :cost_of_registry) || Map.get(rec, "cost_of_registry")
                          )
                        end
                      },
                      %{
                        label: "Stamp duty and fees",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :stamp_duty_and_fees) ||
                              Map.get(rec, "stamp_duty_and_fees")
                          )
                        end
                      },
                      %{
                        label: "Cost of interiors/improvements",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :cost_of_interiors_and_improvements) ||
                              Map.get(rec, "cost_of_interiors_and_improvements")
                          )
                        end
                      }
                    ]

                    {unquote(section_b3_layout_esc), "property_info_section_b3",
                     "Section B3 Inputs", columns, [], fn cs -> cs end, :property_info, []}

                  "set_b_b4_own_contribution_construction_support" ->
                    columns = [
                      %{
                        label: "Construction progress",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :construction_progress) ||
                              Map.get(rec, "construction_progress")
                          )
                        end
                      },
                      %{
                        label: "Is first property",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :is_first_property) ||
                              Map.get(rec, "is_first_property")
                          )
                        end
                      },
                      AttachmentHelpers.column("property_info")
                    ]

                    {unquote(section_b4_layout_esc), "property_info_section_b4",
                     "Section B4 Inputs", columns, [], fn cs -> cs end, :property_info, []}

                  "set_c_c1_existing_property_base" ->
                    get_c1_value = fn rec, pretty_key, fallback_key ->
                      format_text.(
                        get_udfd_value.(rec, pretty_key) || get_udfd_value.(rec, fallback_key)
                      )
                    end

                    columns = [
                      %{
                        label: "Existing Built-up Area",
                        render: fn rec ->
                          get_c1_value.(
                            rec,
                            "Existing Built-up Area*",
                            "existing_built_up_area"
                          )
                        end
                      },
                      %{
                        label: "Existing Number of Floors",
                        render: fn rec ->
                          get_c1_value.(
                            rec,
                            "Existing Number of Floors*",
                            "existing_number_of_floors"
                          )
                        end
                      },
                      %{
                        label: "Existing Sanctioned Structure Available",
                        render: fn rec ->
                          get_c1_value.(
                            rec,
                            "Existing Sanctioned Structure Available*",
                            "existing_sanctioned_structure_available"
                          )
                        end
                      },
                      %{
                        label: "Any Visible Structural Distress",
                        render: fn rec ->
                          get_c1_value.(
                            rec,
                            "Any Visible Structural Distress*",
                            "any_visible_structural_distress"
                          )
                        end
                      },
                      %{
                        label: "Existing Property Remarks",
                        render: fn rec ->
                          get_c1_value.(
                            rec,
                            "Existing Property Remarks",
                            "existing_property_remarks"
                          )
                        end
                      },
                      %{
                        label: "Existing Carpet Area",
                        render: fn rec ->
                          get_c1_value.(rec, "Existing Carpet Area", "existing_carpet_area")
                        end
                      },
                      AttachmentHelpers.column("property_info")
                    ]

                    context = [
                      %{
                        label: "Type of property",
                        source: :property_info,
                        field: "property_type"
                      },
                      %{
                        label: "Occupancy type",
                        source: :property_info,
                        field: "occupancy_type"
                      },
                      %{
                        label: "Structure type",
                        source: :property_info,
                        field: "structure_type"
                      },
                      %{label: "Property age", source: :property_info, field: "property_age"},
                      %{label: "Residual age", source: :property_info, field: "residual_age"},
                      %{
                        label: "Legal ownership title document",
                        source: :property_info,
                        field: "legal_ownership_title_document"
                      }
                    ]

                    {unquote(section_c1_layout_esc), "property_info_section_c1",
                     "Section C1 Inputs", columns, unquote(section_c1_udf_defs_esc),
                     fn cs -> cs end, :property_info, context}

                  "set_c_c2_scope_of_work" ->
                    get_c2_value = fn rec, pretty_key, fallback_key ->
                      udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                      format_text.(Map.get(udfd, pretty_key) || Map.get(udfd, fallback_key))
                    end

                    columns = [
                      %{
                        label: "Scope Type",
                        render: fn rec -> get_c2_value.(rec, "Scope Type*", "scope_type") end
                      },
                      %{
                        label: "Scope Summary",
                        render: fn rec ->
                          get_c2_value.(rec, "Scope Summary*", "scope_summary")
                        end
                      },
                      %{
                        label: "Structural Change Involved",
                        render: fn rec ->
                          get_c2_value.(
                            rec,
                            "Structural Change Involved*",
                            "structural_change_involved"
                          )
                        end
                      },
                      %{
                        label: "Estimated Cost of Work",
                        render: fn rec ->
                          get_c2_value.(
                            rec,
                            "Estimated Cost of Work*",
                            "estimated_cost_of_work"
                          )
                        end
                      },
                      %{
                        label: "Work Start Status",
                        render: fn rec ->
                          get_c2_value.(rec, "Work Start Status*", "work_start_status")
                        end
                      },
                      %{
                        label: "Additional Area Proposed",
                        render: fn rec ->
                          get_c2_value.(
                            rec,
                            "Additional Area Proposed",
                            "additional_area_proposed"
                          )
                        end
                      },
                      %{
                        label: "Existing Area to be Improved",
                        render: fn rec ->
                          get_c2_value.(
                            rec,
                            "Existing Area to be Improved",
                            "existing_area_to_be_improved"
                          )
                        end
                      },
                      %{
                        label: "Estimate Prepared By",
                        render: fn rec ->
                          get_c2_value.(rec, "Estimate Prepared By", "estimate_prepared_by")
                        end
                      },
                      %{
                        label: "Contractor / Vendor Name",
                        render: fn rec ->
                          get_c2_value.(
                            rec,
                            "Contractor / Vendor Name",
                            "contractor_vendor_name"
                          )
                        end
                      },
                      %{
                        label: "Borrower Contribution Planned",
                        render: fn rec ->
                          get_c2_value.(
                            rec,
                            "Borrower Contribution Planned",
                            "borrower_contribution_planned"
                          )
                        end
                      },
                      %{
                        label: "Purpose Justification",
                        render: fn rec ->
                          get_c2_value.(rec, "Purpose Justification", "purpose_justification")
                        end
                      },
                      AttachmentHelpers.column("loan_requirement")
                    ]

                    context = [
                      %{
                        label: "Applied loan amount",
                        source: :loan_requirement,
                        field: "applied_loan_amount"
                      },
                      %{
                        label: "Applied loan tenure",
                        source: :loan_requirement,
                        field: "applied_loan_tenure"
                      },
                      %{label: "Sub Product*", source: :loan_requirement, field: "end_use"}
                    ]

                    {unquote(section_c2_layout_esc), "loan_requirement_section_c2",
                     "Section C2 Inputs", columns, unquote(section_c2_udf_defs_esc),
                     fn cs -> cs end, :loan_requirement, context}

                  "set_c_c3_feasibility_permission_support" ->
                    get_c3_value = fn rec, pretty_key, fallback_key ->
                      format_text.(
                        get_udfd_value.(rec, pretty_key) || get_udfd_value.(rec, fallback_key)
                      )
                    end

                    columns = [
                      %{
                        label: "Approval Required for Proposed Work",
                        render: fn rec ->
                          get_c3_value.(
                            rec,
                            "Approval Required for Proposed Work*",
                            "approval_required_for_proposed_work"
                          )
                        end
                      },
                      %{
                        label: "Structural Stability Available",
                        render: fn rec ->
                          get_c3_value.(
                            rec,
                            "Structural Stability Available",
                            "structural_stability_available"
                          )
                        end
                      },
                      %{
                        label: "Technical Feasibility Remarks",
                        render: fn rec ->
                          get_c3_value.(
                            rec,
                            "Technical Feasibility Remarks",
                            "technical_feasibility_remarks"
                          )
                        end
                      },
                      %{
                        label: "Approval Type",
                        render: fn rec ->
                          get_c3_value.(rec, "Approval Type", "approval_type")
                        end
                      },
                      %{
                        label: "Approved Plan for Proposed Work Available",
                        render: fn rec ->
                          get_c3_value.(
                            rec,
                            "Approved Plan for Proposed Work Available",
                            "approved_plan_for_proposed_work_available"
                          )
                        end
                      },
                      %{
                        label: "Society / Association NOC Available",
                        render: fn rec ->
                          get_c3_value.(
                            rec,
                            "Society / Association NOC Available",
                            "society_noc_available"
                          )
                        end
                      },
                      %{
                        label: "Risk of Unauthorized Construction",
                        render: fn rec ->
                          get_c3_value.(
                            rec,
                            "Risk of Unauthorized Construction",
                            "risk_of_unauthorized_construction"
                          )
                        end
                      },
                      %{
                        label: "Extension Within Permissible Limits",
                        render: fn rec ->
                          get_c3_value.(
                            rec,
                            "Extension Within Permissible Limits",
                            "extension_within_permissible_limits"
                          )
                        end
                      },
                      AttachmentHelpers.column("property_info")
                    ]

                    context = [
                      %{label: "Property age", source: :property_info, field: "property_age"},
                      %{label: "Residual age", source: :property_info, field: "residual_age"},
                      %{
                        label: "Technical status",
                        source: :property_info,
                        field: "technical_status"
                      },
                      %{label: "Legal status", source: :property_info, field: "legal_status"},
                      %{
                        label: "Construction progress",
                        source: :property_info,
                        field: "construction_progress"
                      }
                    ]

                    {unquote(section_c3_layout_esc), "property_info_section_c3",
                     "Section C3 Inputs", columns, unquote(section_c3_udf_defs_esc),
                     fn cs -> cs end, :property_info, context}

                  "set_d_d1_collateral_ownership" ->
                    get_d1_value = fn rec, pretty_key, fallback_key ->
                      format_text.(
                        get_udfd_value.(rec, pretty_key) || get_udfd_value.(rec, fallback_key)
                      )
                    end

                    columns = [
                      %{
                        label: "Collateral Address Summary",
                        render: fn rec ->
                          get_d1_value.(
                            rec,
                            "Collateral Address Summary*",
                            "collateral_address_summary"
                          )
                        end
                      },
                      %{
                        label: "Current Owner Name as per Title",
                        render: fn rec ->
                          get_d1_value.(
                            rec,
                            "Current Owner Name as per Title*",
                            "current_owner_name_as_per_title"
                          )
                        end
                      },
                      %{
                        label: "Is Collateral in Applicant / Co-owner Name",
                        render: fn rec ->
                          get_d1_value.(
                            rec,
                            "Is Collateral in Applicant / Co-owner Name*",
                            "is_collateral_in_applicant_or_coowner_name"
                          )
                        end
                      },
                      %{
                        label: "Ownership Type Summary",
                        render: fn rec ->
                          get_d1_value.(rec, "Ownership Type Summary", "ownership_type_summary")
                        end
                      },
                      %{
                        label: "Any Known Encumbrance Disclosed at Intake",
                        render: fn rec ->
                          get_d1_value.(
                            rec,
                            "Any Known Encumbrance Disclosed at Intake*",
                            "any_known_encumbrance_disclosed_at_intake"
                          )
                        end
                      },
                      %{
                        label: "Encumbrance Remarks",
                        render: fn rec ->
                          get_d1_value.(rec, "Encumbrance Remarks", "encumbrance_remarks")
                        end
                      },
                      %{
                        label: "Property Use Summary",
                        render: fn rec ->
                          get_d1_value.(rec, "Property Use Summary*", "property_use_summary")
                        end
                      },
                      %{
                        label: "Property Access Available",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :property_access) || Map.get(rec, "property_access")
                          )
                        end
                      },
                      AttachmentHelpers.column("property_info")
                    ]

                    {unquote(section_d1_layout_esc), "property_info_section_d1",
                     "Section D1 Inputs", columns, unquote(section_d1_udf_defs_esc),
                     fn cs -> cs end, :property_info, []}

                  "set_d_d2_collateral_technical_legal_support" ->
                    get_d2_value = fn rec, pretty_key, fallback_key ->
                      format_text.(
                        get_udfd_value.(rec, pretty_key) || get_udfd_value.(rec, fallback_key)
                      )
                    end

                    columns = [
                      %{
                        label: "Approved Plan Available",
                        render: fn rec ->
                          get_d2_value.(
                            rec,
                            "Approved Plan Available",
                            "approved_plan_available"
                          )
                        end
                      },
                      %{
                        label: "Layout / Sanction Map Available",
                        render: fn rec ->
                          get_d2_value.(
                            rec,
                            "Layout / Sanction Map Available",
                            "layout_or_sanction_map_available"
                          )
                        end
                      },
                      %{
                        label: "Completion / Occupancy Support Available",
                        render: fn rec ->
                          get_d2_value.(
                            rec,
                            "Completion / Occupancy Support Available",
                            "completion_or_occupancy_support_available"
                          )
                        end
                      },
                      %{
                        label: "Property Marketability Concern",
                        render: fn rec ->
                          get_d2_value.(
                            rec,
                            "Property Marketability Concern",
                            "property_marketability_concern"
                          )
                        end
                      },
                      %{
                        label: "Access Concern",
                        render: fn rec ->
                          get_d2_value.(rec, "Access Concern", "access_concern")
                        end
                      },
                      %{
                        label: "Adverse Location Concern",
                        render: fn rec ->
                          get_d2_value.(
                            rec,
                            "Adverse Location Concern",
                            "adverse_location_concern"
                          )
                        end
                      },
                      %{
                        label: "Physical Condition Summary",
                        render: fn rec ->
                          get_d2_value.(
                            rec,
                            "Physical Condition Summary",
                            "physical_condition_summary"
                          )
                        end
                      },
                      %{
                        label: "Technical / Legal Remarks",
                        render: fn rec ->
                          get_d2_value.(
                            rec,
                            "Technical / Legal Remarks",
                            "technical_legal_remarks"
                          )
                        end
                      },
                      AttachmentHelpers.column("property_info")
                    ]

                    {unquote(section_d2_layout_esc), "property_info_section_d2",
                     "Section D2 Inputs", columns, unquote(section_d2_udf_defs_esc),
                     fn cs -> cs end, :property_info, []}

                  "set_d_d3_end_use_support" ->
                    get_d3_value = fn rec, pretty_key, fallback_key ->
                      udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                      format_text.(Map.get(udfd, pretty_key) || Map.get(udfd, fallback_key))
                    end

                    columns = [
                      %{
                        label: "End Use Explanation",
                        render: fn rec ->
                          get_d3_value.(rec, "End Use Explanation*", "end_use_explanation")
                        end
                      },
                      %{
                        label: "End Use Category Confirmed",
                        render: fn rec ->
                          get_d3_value.(
                            rec,
                            "End Use Category Confirmed*",
                            "end_use_category_confirmed"
                          )
                        end
                      },
                      %{
                        label: "Business Purpose Flag",
                        render: fn rec ->
                          get_d3_value.(rec, "Business Purpose Flag*", "business_purpose_flag")
                        end
                      },
                      %{
                        label: "End Use Support Available",
                        render: fn rec ->
                          get_d3_value.(
                            rec,
                            "End Use Support Available",
                            "end_use_support_available"
                          )
                        end
                      },
                      %{
                        label: "Speculative / Illegal Use Concern",
                        render: fn rec ->
                          get_d3_value.(
                            rec,
                            "Speculative / Illegal Use Concern*",
                            "speculative_or_illegal_use_concern"
                          )
                        end
                      },
                      %{
                        label: "Balance Transfer Need Involved",
                        render: fn rec ->
                          get_d3_value.(
                            rec,
                            "Balance Transfer Need Involved",
                            "balance_transfer_need_involved"
                          )
                        end
                      },
                      %{
                        label: "Debt Consolidation Involved",
                        render: fn rec ->
                          get_d3_value.(
                            rec,
                            "Debt Consolidation Involved",
                            "debt_consolidation_involved"
                          )
                        end
                      },
                      %{
                        label: "End Use Remarks",
                        render: fn rec ->
                          get_d3_value.(rec, "End Use Remarks", "end_use_remarks")
                        end
                      },
                      AttachmentHelpers.column("loan_requirement")
                    ]

                    {unquote(section_d3_layout_esc), "loan_requirement_section_d3",
                     "Section D3 Inputs", columns, unquote(section_d3_udf_defs_esc),
                     fn cs -> cs end, :loan_requirement, []}

                  "set_e_e1_existing_loan_current_lender_details" ->
                    get_e1_value = fn rec, pretty_key, fallback_key ->
                      udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                      format_text.(Map.get(udfd, pretty_key) || Map.get(udfd, fallback_key))
                    end

                    columns = [
                      %{
                        label: "Existing Lender Name",
                        render: fn rec ->
                          get_e1_value.(rec, "Existing Lender Name*", "existing_lender_name")
                        end
                      },
                      %{
                        label: "Existing Loan Type",
                        render: fn rec ->
                          get_e1_value.(rec, "Existing Loan Type*", "existing_loan_type")
                        end
                      },
                      %{
                        label: "Existing Loan Account Number",
                        render: fn rec ->
                          get_e1_value.(
                            rec,
                            "Existing Loan Account Number",
                            "existing_loan_account_number"
                          )
                        end
                      },
                      %{
                        label: "Current Outstanding Amount",
                        render: fn rec ->
                          get_e1_value.(
                            rec,
                            "Current Outstanding Amount*",
                            "current_outstanding_amount"
                          )
                        end
                      },
                      %{
                        label: "Foreclosure Amount",
                        render: fn rec ->
                          get_e1_value.(rec, "Foreclosure Amount", "foreclosure_amount")
                        end
                      },
                      %{
                        label: "Current EMI / Monthly Obligation",
                        render: fn rec ->
                          get_e1_value.(
                            rec,
                            "Current EMI / Monthly Obligation*",
                            "current_emi_monthly_obligation"
                          )
                        end
                      },
                      %{
                        label: "Current Interest Rate",
                        render: fn rec ->
                          get_e1_value.(rec, "Current Interest Rate", "current_interest_rate")
                        end
                      },
                      %{
                        label: "Existing Loan Start Date",
                        render: fn rec ->
                          get_e1_value.(
                            rec,
                            "Existing Loan Start Date",
                            "existing_loan_start_date"
                          )
                        end
                      },
                      %{
                        label: "BT Case Flag",
                        render: fn rec ->
                          get_e1_value.(rec, "BT Case Flag*", "bt_case_flag")
                        end
                      },
                      %{
                        label: "Top-up Case Flag",
                        render: fn rec ->
                          get_e1_value.(rec, "Top-up Case Flag*", "top_up_case_flag")
                        end
                      },
                      %{
                        label: "Internal Customer Flag",
                        render: fn rec ->
                          get_e1_value.(rec, "Internal Customer Flag", "internal_customer_flag")
                        end
                      },
                      %{
                        label: "Existing Lender Relationship Status",
                        render: fn rec ->
                          get_e1_value.(
                            rec,
                            "Existing Lender Relationship Status",
                            "existing_lender_relationship_status"
                          )
                        end
                      },
                      %{
                        label: "BT / Takeover Remarks",
                        render: fn rec ->
                          get_e1_value.(rec, "BT / Takeover Remarks", "bt_takeover_remarks")
                        end
                      },
                      AttachmentHelpers.column("loan_requirement")
                    ]

                    {unquote(section_e1_layout_esc), "loan_requirement_section_e1",
                     "Section E1 Inputs", columns, unquote(section_e1_udf_defs_esc),
                     fn cs -> cs end, :loan_requirement, []}

                  "set_e_e2_collateral_security_continuity" ->
                    get_e2_value = fn rec, pretty_key, fallback_key ->
                      format_text.(
                        get_udfd_value.(rec, pretty_key) || get_udfd_value.(rec, fallback_key)
                      )
                    end

                    columns = [
                      %{
                        label: "Same Collateral as Existing Loan",
                        render: fn rec ->
                          get_e2_value.(
                            rec,
                            "Same Collateral as Existing Loan*",
                            "same_collateral_as_existing_loan"
                          )
                        end
                      },
                      %{
                        label: "Title Documents Available for Re-Mortgage",
                        render: fn rec ->
                          get_e2_value.(
                            rec,
                            "Title Documents Available for Re-Mortgage*",
                            "title_documents_available_for_remortgage"
                          )
                        end
                      },
                      %{
                        label: "Existing Mortgage Known",
                        render: fn rec ->
                          get_e2_value.(
                            rec,
                            "Existing Mortgage Known*",
                            "existing_mortgage_known"
                          )
                        end
                      },
                      %{
                        label: "Mortgage Release Required from Current Lender",
                        render: fn rec ->
                          get_e2_value.(
                            rec,
                            "Mortgage Release Required from Current Lender*",
                            "mortgage_release_required_from_current_lender"
                          )
                        end
                      },
                      %{
                        label: "Collateral Ownership Changed Since Existing Loan",
                        render: fn rec ->
                          get_e2_value.(
                            rec,
                            "Collateral Ownership Changed Since Existing Loan",
                            "collateral_ownership_changed_since_existing_loan"
                          )
                        end
                      },
                      %{
                        label: "Current Property Marketability Concern",
                        render: fn rec ->
                          get_e2_value.(
                            rec,
                            "Current Property Marketability Concern",
                            "current_property_marketability_concern"
                          )
                        end
                      },
                      %{
                        label: "Adverse Collateral Concern",
                        render: fn rec ->
                          get_e2_value.(
                            rec,
                            "Adverse Collateral Concern",
                            "adverse_collateral_concern"
                          )
                        end
                      },
                      %{
                        label: "Security Continuity Remarks",
                        render: fn rec ->
                          get_e2_value.(
                            rec,
                            "Security Continuity Remarks",
                            "security_continuity_remarks"
                          )
                        end
                      },
                      AttachmentHelpers.column("property_info")
                    ]

                    {unquote(section_e2_layout_esc), "property_info_section_e2",
                     "Section E2 Inputs", columns, unquote(section_e2_udf_defs_esc),
                     fn cs -> cs end, :property_info, []}

                  "set_e_e3_top_up_additional_need_support" ->
                    get_e3_value = fn rec, pretty_key, fallback_key ->
                      udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                      format_text.(Map.get(udfd, pretty_key) || Map.get(udfd, fallback_key))
                    end

                    columns = [
                      %{
                        label: "Additional Amount Requested",
                        render: fn rec ->
                          get_e3_value.(
                            rec,
                            "Additional Amount Requested",
                            "additional_amount_requested"
                          )
                        end
                      },
                      %{
                        label: "Top-up Purpose Summary",
                        render: fn rec ->
                          get_e3_value.(rec, "Top-up Purpose Summary", "top_up_purpose_summary")
                        end
                      },
                      %{
                        label: "End Use Explanation",
                        render: fn rec ->
                          get_e3_value.(rec, "End Use Explanation", "end_use_explanation")
                        end
                      },
                      %{
                        label: "Business Purpose Flag",
                        render: fn rec ->
                          get_e3_value.(rec, "Business Purpose Flag", "business_purpose_flag")
                        end
                      },
                      %{
                        label: "Debt Consolidation Involved",
                        render: fn rec ->
                          get_e3_value.(
                            rec,
                            "Debt Consolidation Involved",
                            "debt_consolidation_involved"
                          )
                        end
                      },
                      %{
                        label: "Internal Repayment Track Acceptable",
                        render: fn rec ->
                          get_e3_value.(
                            rec,
                            "Internal Repayment Track Acceptable",
                            "internal_repayment_track_acceptable"
                          )
                        end
                      },
                      %{
                        label: "Top-up Justification Remarks",
                        render: fn rec ->
                          get_e3_value.(
                            rec,
                            "Top-up Justification Remarks",
                            "top_up_justification_remarks"
                          )
                        end
                      },
                      %{
                        label: "Speculative / Illegal Use Concern",
                        render: fn rec ->
                          get_e3_value.(
                            rec,
                            "Speculative / Illegal Use Concern*",
                            "speculative_or_illegal_use_concern"
                          )
                        end
                      },
                      AttachmentHelpers.column("loan_requirement")
                    ]

                    {unquote(section_e3_layout_esc), "loan_requirement_section_e3",
                     "Section E3 Inputs", columns, unquote(section_e3_udf_defs_esc),
                     fn cs -> cs end, :loan_requirement, []}

                  "set_e_e4_bt_closure_execution_support" ->
                    get_e4_value = fn rec, pretty_key, fallback_key ->
                      udfd = Map.get(rec, :udfd) || Map.get(rec, "udfd") || %{}
                      format_text.(Map.get(udfd, pretty_key) || Map.get(udfd, fallback_key))
                    end

                    columns = [
                      %{
                        label: "Foreclosure Letter Available",
                        render: fn rec ->
                          get_e4_value.(
                            rec,
                            "Foreclosure Letter Available*",
                            "foreclosure_letter_available"
                          )
                        end
                      },
                      %{
                        label: "Closure Amount Confirmed",
                        render: fn rec ->
                          get_e4_value.(
                            rec,
                            "Closure Amount Confirmed*",
                            "closure_amount_confirmed"
                          )
                        end
                      },
                      %{
                        label: "Current Lender Payee Details Available",
                        render: fn rec ->
                          get_e4_value.(
                            rec,
                            "Current Lender Payee Details Available",
                            "current_lender_payee_details_available"
                          )
                        end
                      },
                      %{
                        label: "Original Documents Release Expected",
                        render: fn rec ->
                          get_e4_value.(
                            rec,
                            "Original Documents Release Expected",
                            "original_documents_release_expected"
                          )
                        end
                      },
                      %{
                        label: "BT Execution Remarks",
                        render: fn rec ->
                          get_e4_value.(rec, "BT Execution Remarks", "bt_execution_remarks")
                        end
                      },
                      AttachmentHelpers.column("loan_requirement")
                    ]

                    {unquote(section_e4_layout_esc), "loan_requirement_section_e4",
                     "Section E4 Inputs", columns, unquote(section_e4_udf_defs_esc),
                     fn cs -> cs end, :loan_requirement, []}

                  _ ->
                    udv_fn = fn changeset ->
                      changeset
                      |> Ecto.Changeset.validate_required(
                        unquote(section_a1_required_atoms_esc),
                        message: "This field is required!"
                      )
                      |> then(fn cs ->
                        type_of_property_value =
                          Ecto.Changeset.get_field(cs, :type_of_property) ||
                            Ecto.Changeset.get_field(cs, :property_type)

                        if type_of_property_value in [nil, ""] do
                          Ecto.Changeset.add_error(
                            cs,
                            :property_type,
                            "This field is required!"
                          )
                        else
                          cs
                        end
                      end)
                    end

                    columns = [
                      %{
                        label: "Property seller name",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :property_seller_name) ||
                              Map.get(rec, "property_seller_name")
                          )
                        end
                      },
                      %{
                        label: "Date of purchase",
                        render: fn rec ->
                          case Map.get(rec, :date_of_purchase) ||
                                 Map.get(rec, "date_of_purchase") do
                            %Date{} = date -> Date.to_string(date)
                            value when is_binary(value) -> value
                            _ -> "-"
                          end
                        end
                      },
                      %{
                        label: "Legal ownership title document",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :legal_ownership_title_document) ||
                              Map.get(rec, "legal_ownership_title_document")
                          )
                        end
                      },
                      %{
                        label: "Type of Property",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :type_of_property) || Map.get(rec, "type_of_property") ||
                              Map.get(rec, :property_type) || Map.get(rec, "property_type")
                          )
                        end
                      },
                      %{
                        label: "Occupancy Type",
                        render: fn rec ->
                          format_text.(
                            Map.get(rec, :occupancy_type) || Map.get(rec, "occupancy_type")
                          )
                        end
                      },
                      AttachmentHelpers.column("property_info")
                    ]

                    {unquote(section_a1_layout_esc), "property_info_section_a1",
                     "Section A1 Inputs", columns, [], udv_fn, :property_info, []}
                end

              records = records_from.(active_source)

              target_module =
                case active_source do
                  :loan_requirement -> DashWeb.LoanRequirementLive.FormComponent
                  _ -> DashWeb.PropertyInfoLive.FormComponent
                end

              inner_id_prefix =
                case active_source do
                  :loan_requirement -> "loan-requirement-"
                  _ -> "property-info-"
                end

              edited_record_key =
                case active_source do
                  :loan_requirement -> :loan_requirement
                  _ -> :property_info
                end

              table_form = [
                "table_form",
                %{
                  title: table_title,
                  records: records,
                  row_id: fn rec ->
                    case Map.get(rec, :id) || Map.get(rec, "id") do
                      nil ->
                        stable_seed =
                          :erlang.phash2({
                            Map.get(rec, :property_seller_name) ||
                              Map.get(rec, "property_seller_name"),
                            Map.get(rec, :date_of_purchase) || Map.get(rec, "date_of_purchase"),
                            Map.get(rec, :inserted_at) || Map.get(rec, "inserted_at"),
                            rec |> Map.keys() |> Enum.map(&to_string/1) |> Enum.sort()
                          })

                        "tmp-" <> Integer.to_string(stable_seed)

                      id ->
                        to_string(id)
                    end
                  end,
                  columns: table_columns,
                  form: %{
                    action_form: [
                      target_module: target_module,
                      inner_id:
                        inner_id_prefix <>
                          to_string(application.id || Map.get(application, "id") || :new) <>
                          "-" <> section_stub,
                      layout_key: active_layout_key,
                      layout: active_layout,
                      module_assigns: %{
                        application_id: application.id || Map.get(application, "id"),
                        udf: active_udf_defs,
                        udv: active_udv
                      }
                    ],
                    on_new: fn _ctx ->
                      %{
                        action: :new,
                        module_assigns: %{
                          application_id: application.id || Map.get(application, "id"),
                          udf: active_udf_defs,
                          udv: active_udv
                        }
                      }
                    end,
                    on_edit: fn rec, _ctx ->
                      %{
                        action: :edit,
                        module_assigns:
                          %{
                            application_id: application.id || Map.get(application, "id"),
                            udf: active_udf_defs,
                            udv: active_udv
                          }
                          |> Map.put(edited_record_key, rec)
                      }
                    end
                  }
                }
              ]

              section_rows = unquote(section_rows_esc)

              active_record =
                case active_source do
                  :loan_requirement -> loan_requirement
                  _ -> property_info
                end

              active_attachments =
                Map.get(active_record, :attachments) ||
                  Map.get(active_record, "attachments") ||
                  %{}

              normalize_text = fn value ->
                value
                |> to_string()
                |> String.downcase()
                |> String.replace(~r/[^a-z0-9]+/u, "_")
              end

              flatten_strings = fn root ->
                Stream.unfold([root], fn
                  [] ->
                    nil

                  [current | rest] ->
                    cond do
                      is_binary(current) ->
                        {[current], rest}

                      is_atom(current) ->
                        {[Atom.to_string(current)], rest}

                      is_struct(current) ->
                        struct_map = Map.from_struct(current)
                        {[], Enum.flat_map(struct_map, fn {k, v} -> [k, v] end) ++ rest}

                      is_list(current) ->
                        {[], current ++ rest}

                      is_map(current) ->
                        {[], Enum.flat_map(current, fn {k, v} -> [k, v] end) ++ rest}

                      true ->
                        {[], rest}
                    end
                end)
                |> Enum.flat_map(& &1)
              end

              attachments_index =
                flatten_strings.(active_attachments)
                |> Enum.map(normalize_text)

              uploaded_for_row? = fn row ->
                key = to_string(row.key)
                key_norm = normalize_text.(key)
                key_prefix = key_norm <> "__"

                attachments_for_key =
                  Map.get(active_attachments, key) ||
                    Map.get(active_attachments, row.key) ||
                    %{}

                direct_match? =
                  cond do
                    is_map(attachments_for_key) -> map_size(attachments_for_key) > 0
                    is_list(attachments_for_key) -> length(attachments_for_key) > 0
                    true -> attachments_for_key not in [nil, ""]
                  end

                key_parts =
                  key_norm
                  |> String.split("_or_")
                  |> Enum.map(&String.trim/1)
                  |> Enum.filter(&(String.length(&1) > 3))

                tagged_filename_match? =
                  Enum.any?(attachments_index, fn text ->
                    String.starts_with?(text, key_prefix)
                  end)

                inferred_match? =
                  Enum.any?(attachments_index, fn text ->
                    String.contains?(text, key_norm) or
                      Enum.any?(key_parts, fn part -> String.contains?(text, part) end)
                  end)

                direct_match? or tagged_filename_match? or inferred_match?
              end

              section_table =
                [
                  "table",
                  [
                    unquote(section_title_esc),
                    [
                      [
                        ["text", "Document Row"],
                        ["text", "Expected File Tag"],
                        ["text", "Requirement"],
                        ["text", "Uploaded / Not"],
                        ["text", "Notes"]
                      ]
                      | Enum.map(section_rows, fn row ->
                          {requirement_text, requirement_class} =
                            case row.requirement do
                              "Required" -> {"Required", "badge-success"}
                              "Conditional" -> {"Conditional", "badge-warning"}
                              "Optional" -> {"Optional", "badge-info"}
                              other -> {to_string(other), "badge-info"}
                            end

                          {uploaded_text, uploaded_class} =
                            if uploaded_for_row?.(row) do
                              {"Uploaded", "badge-success"}
                            else
                              {"Not Uploaded", "badge-error"}
                            end

                          [
                            ["text", row.label],
                            ["text", "#{row.key}__"],
                            ["text", requirement_text, [class: requirement_class]],
                            ["text", uploaded_text, [class: uploaded_class]],
                            ["text", row.notes]
                          ]
                        end)
                    ]
                  ]
                ]

              content_items =
                [
                  [
                    "text",
                    "Selected Sub Product: " <> unquote(end_use_esc),
                    [class: "text-xs text-gray-500 pb-2"]
                  ],
                  [
                    "text",
                    "Filename convention (recommended): <expected_tag><your_file_name>.pdf  e.g. agreement_for_sale__signed_copy.pdf",
                    [class: "text-xs text-gray-500 pb-2"]
                  ],
                  section_table,
                  table_form
                ]
                |> Enum.reject(&is_nil/1)

              [
                [
                  "property-info",
                  ["text", "Property Information"],
                  [
                    "multi",
                    content_items
                  ]
                ]
              ]
            end
          end

        section_encoded = section_ast |> Macro.to_string() |> Base.encode64()

        task_config = [
          9999,
          section_cfg.stub,
          "#{section_cfg.title} • #{end_use}",
          section_cfg.description,
          "data_capture",
          ["maker:role:hf_maker"],
          [["Property Information", section_encoded]],
          [],
          "1d",
          %{task_origin: :events, disable_user_actions: false}
        ]

        AssignmentManager.ensure_event_task_from_config(
          task_config,
          application,
          stage_name
        )
      end)
    end
end
