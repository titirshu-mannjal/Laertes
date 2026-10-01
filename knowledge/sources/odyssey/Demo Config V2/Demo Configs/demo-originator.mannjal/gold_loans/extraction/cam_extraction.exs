info = %{ info | extract_file: "cam.xlsx" }

template = ~S"""
{
  "application": {
    "udfd": {
      "Repayment Capacity Observation": "<%= @cell.("cam:B83") %>",
      "Character & Conduct": "<%= @cell.("cam:B84") %>",
      "Collateral Adequacy": "<%= @cell.("cam:B85") %>",
      "Key Risks Identified": "<%= @cell.("cam:B86") %>",
      "Risk Mitigants": "<%= @cell.("cam:B87") %>",
      "Recommendation (Approved/Rejected)": "<%= @cell.("cam:B89") %>",
      "Approved Loan Amount": "<%= @cell.("cam:B90") %>",
      "Conditions (if any)": "<%= @cell.("cam:B91") %>",
      "Credit Officer Name/Signature": "<%= @cell.("cam:B93") %>",
      "Branch Manager Name/Signature": "<%= @cell.("cam:B94") %>",
      "Risk Approver Name/Signature": "<%= @cell.("cam:B95") %>"
    }
  },
  "loan_requirement": {
    "udfd": {
      "Product": "<%= @cell.("cam:B63") %>",
      "Scheme Type": "<%= @cell.("cam:B64") %>",
      "Tenor (Days)": "<%= @cell.("cam:B67") %>",
      "Repayment Type": "<%= @cell.("cam:B69") %>",
      "Recommended Loan Amount": "<%= @cell.("cam:B66") %>",
      "Type of Gold": "<%= @cell.("cam:B73") %>",
      "Gross Weight (grams)": "<%= @cell.("cam:B74") %>",
      "Net Weight (grams)": "<%= @cell.("cam:B75") %>",
      "Purity (Karats)": "<%= @cell.("cam:B76") %>",
      "Assessed Gold Rate (₹/gram)": "<%= @cell.("cam:B77") %>",
      "Total Assessed Value": "<%= @cell.("cam:B78") %>",
      "Eligible Loan Amount (₹)": "<%= @cell.("cam:B79") %>",
      "Max Permissible LTV (%)": "<%= @cell.("cam:B80") %>",
      "Actual LTV (%)": "<%= @cell.("cam:B81") %>"
    },
    "applied_loan_amount": "<%= @cell.("cam:B65") %>",
    "applied_loan_tenure": "<%= @cell.("cam:B67") %>",
    "applied_loan_interest": "<%= @cell.("cam:B68") %>",
    "affordable_emi": "<%= @cell.("cam:B70") %>",
    "end_use": "<%= @cell.("cam:B71") %>"
  },
  "sole_proprietorships": [
    {
      "udfd": {
        "Existing Customer": "<%= @cell.("cam:B13") %>",
        "Total Active Gold Loans": "<%= @cell.("cam:B14") %>",
        "Annual Income": "<%= @cell.("cam:B15") %>",
        "Occupation Type": "<%= @cell.("cam:B16") %>",
        "Occupation/Business Details": "<%= @cell.("cam:B17") %>"
      },
      "applicant_type": "<%= @cell.("cam:B4") %>",
      "name": "<%= @cell.("cam:B5") %>",
      "gender": "<%= @cell.("cam:B6") %>",
      "dob": "<%= @cell_date.("cam:B7") %>",
      "mobile_number": "<%= @cell.("cam:B8") %>",
      "email": "<%= @cell.("cam:B9") %>",
      "pan": "<%= @cell.("cam:B10") %>",
      "aadhaar_number": "<%= @cell.("cam:B11") %>",
      "sole_proprietorship_dependent_info": [
        {
          "udfd": {
            "Nominee Contact No.": "<%= @cell.("cam:B41") %>",
            "Nominee Annual Income": "<%= @cell.("cam:B40") %>"
          },
          "name": "<%= @cell.("cam:B34") %>",
          "age_in_years": "<%= @cell.("cam:B35") %>",
          "gender": "<%= @cell.("cam:B36") %>",
          "martial_status": "<%= @cell.("cam:B37") %>",
          "relationship_with_borrower": "<%= @cell.("cam:B38") %>",
          "occupation": "<%= @cell.("cam:B39") %>"
        }
      ],
      "sole_proprietorship_kyc_info": [
        {
          "udfd": {
            "Self Attested": "<%= @cell.("cam:B48") %>",
            "Document Uploaded": "<%= @cell.("cam:B49") %>",
            "CKYC ID": "<%= @cell.("cam:B12") %>",
            "AML Screening": "<%= @cell.("cam:B50") %>",
            "PEP Check": "<%= @cell.("cam:B51") %>"
          },
          "document_type": "<%= @cell.("cam:B43") %>",
          "document_uid": "<%= @cell.("cam:B44") %>",
          "issuing_date": "<%= @cell_date.("cam:B45") %>",
          "verification_status": "<%= @cell.("cam:B47") %>",
          "valid_till": "<%= @cell_date.("cam:B46") %>"
        }
      ]
    },
    {
      "udfd": {
        "Existing Customer": "<%= @cell.("cam:B28") %>",
        "Total Active Gold Loans": "<%= @cell.("cam:B29") %>",
        "Annual Income": "<%= @cell.("cam:B30") %>",
        "Occupation Type": "<%= @cell.("cam:B31") %>",
        "Occupation/Business Details": "<%= @cell.("cam:B32") %>"
      },
      "applicant_type": "<%= @cell.("cam:B19") %>",
      "name": "<%= @cell.("cam:B20") %>",
      "gender": "<%= @cell.("cam:B21") %>",
      "dob": "<%= @cell_date.("cam:B22") %>",
      "mobile_number": "<%= @cell.("cam:B23") %>",
      "email": "<%= @cell.("cam:B24") %>",
      "pan": "<%= @cell.("cam:B25") %>",
      "aadhaar_number": "<%= @cell.("cam:B26") %>",
      "sole_proprietorship_kyc_info": [
        {
          "udfd": {
            "Self Attested": "<%= @cell.("cam:B58") %>",
            "Document Uploaded": "<%= @cell.("cam:B59") %>",
            "CKYC ID": "<%= @cell.("cam:B27") %>",
            "AML Screening": "<%= @cell.("cam:B60") %>",
            "PEP Check": "<%= @cell.("cam:B61") %>"
          },
          "document_type": "<%= @cell.("cam:B53") %>",
          "document_uid": "<%= @cell.("cam:B54") %>",
          "issuing_date": "<%= @cell_date.("cam:B55") %>",
          "verification_status": "<%= @cell.("cam:B57") %>",
          "valid_till": "<%= @cell_date.("cam:B56") %>"
        }
      ]
    }
  ],
  "disbursal_details": {
    "disbursal_account_number": "<%= @cell.("cam:B97") %>",
    "ifsc_code": "<%= @cell.("cam:B98") %>"
  }
}
"""

info = %{ info | extraction_config: template }

extraction_status =
  if info.application.gpt_extract do
    ["badge-success", "Completed"]
  else
    ["badge-error", "Failed"]
  end

summary_title = ["CAM Extraction", "Status", "Notes"]
summary_rows = [
  ["CAM Upload", extraction_status, "Upload cam.xlsx and refresh the application"]
]

info = summary(info, "CAM Extraction", :table, [summary_title | summary_rows])

info =
  if info.application.gpt_extract do
    check info, "CAM Extraction", :passed, required: true
  else
    check info, "CAM Extraction", :failed, required: true
  end
