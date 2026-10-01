info = %{ info | extract_file: "glcam.xlsx" }

# Empty-value policy: fixed applicant/KYC/item rows are emitted as mapped;
# blank optional cells remain blank strings for Dash-side validation.

template = ~S"""
{
  "loan_requirement": {
    "udfd": {
      "Gold Ownership Basis*": "<%= @cell.("cam:B38") %>",
      "Family Owner Name": "<%= @cell.("cam:D38") %>",
      "Family Owner Relationship": "<%= @cell.("cam:F38") %>",
      "Family-owner Consent Collected": "<%= @cell.("cam:H38") %>",
      "Gold Already Pledged Elsewhere*": "<%= @cell.("cam:B39") %>",
      "Prohibited End-use Declaration Confirmed*": "<%= @cell.("cam:D39") %>",
      "Preferred Communication Language": "<%= @cell.("cam:F39") %>",
      "Repayment Option*": "<%= @cell.("cam:B43") %>",
      "Existing Gold-loan Exposure (₹)*": "<%= @cell.("cam:D43") %>",
      "Proposed Aggregate Gold-loan Exposure (₹)": "<%= @cell.("cam:F43") %>",
      "Income Assessment Applicability": "<%= @cell.("cam:H43") %>",
      "Income Assessment Evidence*": "<%= @cell.("cam:B53") %>",
      "Income Assessment Reference": "<%= @cell.("cam:D53") %>",
      "Income Assessment Outcome*": "<%= @cell.("cam:F53") %>",
      "Income Assessment Notes": "<%= @cell.("cam:B54") %>",
      "Eligibility Decision*": "<%= @cell.("cam:B59") %>",
      "Eligibility Decision Notes": "<%= @cell.("cam:D59") %>",
      "Aggregate Ornament Weight (g)": "<%= @cell.("Valuation & LTV:E10") %>",
      "Aggregate Coin Weight (g)": "<%= @cell.("Valuation & LTV:E11") %>",
      "Aggregate Standard 22K Weight (g)": "<%= @cell.("Valuation & LTV:B14") %>",
      "Gold Rate Source*": "<%= @cell.("Valuation & LTV:B5") %>",
      "Gold Rate Date*": "<%= @cell_date.("Valuation & LTV:E5") %>",
      "Previous-day Closing Gold Rate (₹/g)*": "<%= @cell.("Valuation & LTV:B6") %>",
      "30-day Average Gold Rate (₹/g)*": "<%= @cell.("Valuation & LTV:E6") %>",
      "Applicable Lower Gold Rate (₹/g)": "<%= @cell.("Valuation & LTV:B7") %>",
      "Assessed Collateral Value (₹)": "<%= @cell.("Valuation & LTV:B16") %>",
      "Regulatory LTV Cap (%)": "<%= @cell.("Valuation & LTV:B21") %>",
      "Lender LTV Cap (%)": "<%= @cell.("Valuation & LTV:E21") %>",
      "Applied LTV Cap (%)": "<%= @cell.("Valuation & LTV:B22") %>",
      "Maximum Eligible Loan (₹)": "<%= @cell.("Valuation & LTV:B23") %>",
      "Requested Amount Within Eligibility": "<%= @cell.("Valuation & LTV:B24") %>",
      "Valuation Review Decision*": "<%= @cell.("Valuation & LTV:B34") %>",
      "Valuation Review Notes": "<%= @cell.("Valuation & LTV:B35") %>"
    },
    "applied_loan_amount": "<%= @cell.("cam:B42") %>",
    "applied_loan_tenure": "<%= @cell.("cam:D42") %>",
    "applied_loan_interest": "<%= @cell.("cam:F42") %>",
    "affordable_emi": "<%= @cell.("cam:H42") %>",
    "end_use": ""
  },
  "sole_proprietorships": [
    {
      "udfd": {
        "Borrower Role*": "<%= @cell.("cam:H14") %>",
        "Resident Indian Declaration*": "<%= @cell.("cam:A16") %>",
        "Gold Owner*": "<%= @cell.("cam:B16") %>",
        "Gold Owner Consent Route": "<%= @cell.("cam:C16") %>"
      },
      "applicant_type": "<%= @cell.("cam:A11") %>",
      "name": "<%= @cell.("cam:B11") %>",
      "relationship_with_applicant": "<%= @cell.("cam:C11") %>",
      "dob": "<%= @cell_date.("cam:D11") %>",
      "gender": "<%= @cell.("cam:G11") %>",
      "marital_status": "<%= @cell.("cam:H11") %>",
      "mobile_number": "<%= @cell.("cam:D14") %>",
      "alternate_mobile_number": "<%= @cell.("cam:E14") %>",
      "email": "<%= @cell.("cam:F14") %>",
      "nationality": "<%= @cell.("cam:G14") %>",
      "current_address_is_permanent_address": "<%= @cell.("cam:B21") %>",
      "differently_abled": "",
      "educational_qualification": "",
      "profile_segment": "",
      "registration_date": "",
      "current_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B20") %>",
        "landmark": "",
        "district": "",
        "city": "",
        "state": "",
        "pincode": "",
        "lat_long": ""
      },
      "permanent_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:B22") %>",
        "landmark": "",
        "district": "",
        "city": "",
        "state": "",
        "pincode": "",
        "lat_long": ""
      },
      "sole_proprietorship_kyc_info": [
        {
          "udfd": {
            "Proof Category*": "<%= @cell.("cam:E26") %>",
            "Document Verified*": "<%= @cell.("cam:F26") %>",
            "Verification Method*": "<%= @cell.("cam:G26") %>",
            "Verification Reference*": "<%= @cell.("cam:H26") %>",
            "Document Legible*": "<%= @cell.("cam:B30") %>",
            "Verification Notes": "<%= @cell.("cam:F30") %>"
          },
          "document_type": "<%= @cell.("cam:A26") %>",
          "document_uid": "<%= @cell.("cam:B26") %>",
          "issued_by": "<%= @cell.("cam:C26") %>",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        },
        {
          "udfd": {
            "Proof Category*": "<%= @cell.("cam:E27") %>",
            "Document Verified*": "<%= @cell.("cam:F27") %>",
            "Verification Method*": "<%= @cell.("cam:G27") %>",
            "Verification Reference*": "<%= @cell.("cam:H27") %>",
            "Document Legible*": "<%= @cell.("cam:B30") %>",
            "Verification Notes": ""
          },
          "document_type": "<%= @cell.("cam:A27") %>",
          "document_uid": "<%= @cell.("cam:B27") %>",
          "issued_by": "<%= @cell.("cam:C27") %>",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        },
        {
          "udfd": {
            "Proof Category*": "<%= @cell.("cam:E28") %>",
            "Document Verified*": "<%= @cell.("cam:F28") %>",
            "Verification Method*": "<%= @cell.("cam:G28") %>",
            "Verification Reference*": "<%= @cell.("cam:H28") %>",
            "Document Legible*": "<%= @cell.("cam:B30") %>",
            "Verification Notes": ""
          },
          "document_type": "<%= @cell.("cam:A28") %>",
          "document_uid": "<%= @cell.("cam:B28") %>",
          "issued_by": "<%= @cell.("cam:C28") %>",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        },
        {
          "udfd": {
            "Proof Category*": "<%= @cell.("cam:E29") %>",
            "Document Verified*": "<%= @cell.("cam:F29") %>",
            "Verification Method*": "<%= @cell.("cam:G29") %>",
            "Verification Reference*": "<%= @cell.("cam:H29") %>",
            "Document Legible*": "<%= @cell.("cam:B30") %>",
            "Verification Notes": ""
          },
          "document_type": "<%= @cell.("cam:A29") %>",
          "document_uid": "<%= @cell.("cam:B29") %>",
          "issued_by": "<%= @cell.("cam:C29") %>",
          "issuing_date": "",
          "last_renewal_date": "",
          "valid_till": ""
        }
      ],
      "sole_proprietorship_credit_info": [
        {
          "udfd": {
            "Consent to Share Credit Information*": "<%= @cell.("cam:F116") %>",
            "Bureau Report Reference*": "<%= @cell.("cam:E116") %>",
            "Bureau Review Status*": "<%= @cell.("cam:G116") %>"
          },
          "credit_bureau": "<%= @cell.("cam:B116") %>",
          "credit_score": "<%= @cell.("cam:C116") %>",
          "scored_score_date": "<%= @cell_date.("cam:D116") %>"
        }
      ],
      "sole_proprietorship_financial_info": {
        "udfd": {},
        "sole_proprietorship_bank_accounts": [
          {
            "udfd": {
              "Account-holder Name Match*": "<%= @cell.("cam:H34") %>",
              "Account Verification Method*": "<%= @cell.("cam:B35") %>",
              "Account Verification Reference*": "<%= @cell.("cam:D35") %>",
              "Account Verified On*": "<%= @cell_date.("cam:F35") %>"
            },
            "account_holder_name": "<%= @cell.("cam:A34") %>",
            "account_number": "<%= @cell.("cam:B34") %>",
            "account_type": "<%= @cell.("cam:C34") %>",
            "bank_name": "<%= @cell.("cam:D34") %>",
            "repayment_account": "<%= @cell.("cam:G34") %>",
            "account_age": "",
            "cc_od_limit": "",
            "comments_on_banking": ""
          }
        ]
      }
    },
    {
      "udfd": {
        "Borrower Role*": "<%= @cell.("cam:H104") %>",
        "Resident Indian Declaration*": "<%= @cell.("cam:A105") %>",
        "Gold Owner*": "<%= @cell.("cam:B105") %>",
        "Gold Owner Consent Route": "<%= @cell.("cam:C105") %>"
      },
      "applicant_type": "<%= @cell.("cam:A12") %>",
      "name": "<%= @cell.("cam:B12") %>",
      "relationship_with_applicant": "<%= @cell.("cam:C12") %>",
      "dob": "<%= @cell_date.("cam:D12") %>",
      "gender": "<%= @cell.("cam:G12") %>",
      "marital_status": "<%= @cell.("cam:H12") %>",
      "father_name": "<%= @cell.("cam:A104") %>",
      "mother_name": "<%= @cell.("cam:B104") %>",
      "spouse_name": "<%= @cell.("cam:C104") %>",
      "mobile_number": "<%= @cell.("cam:D104") %>",
      "alternate_mobile_number": "<%= @cell.("cam:E104") %>",
      "email": "<%= @cell.("cam:F104") %>",
      "nationality": "<%= @cell.("cam:G104") %>",
      "current_address_is_permanent_address": "<%= @cell.("cam:E105") %>",
      "current_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:D105") %>"
      },
      "permanent_address": {
        "udfd": {},
        "address": "<%= @cell.("cam:F105") %>"
      },
      "sole_proprietorship_kyc_info": [
        {
          "udfd": {"Proof Category*": "<%= @cell.("cam:E109") %>", "Document Verified*": "<%= @cell.("cam:F109") %>", "Verification Method*": "<%= @cell.("cam:G109") %>", "Verification Reference*": "<%= @cell.("cam:H109") %>"},
          "document_type": "<%= @cell.("cam:A109") %>", "document_uid": "<%= @cell.("cam:B109") %>", "issued_by": "<%= @cell.("cam:C109") %>"
        },
        {
          "udfd": {"Proof Category*": "<%= @cell.("cam:E110") %>", "Document Verified*": "<%= @cell.("cam:F110") %>", "Verification Method*": "<%= @cell.("cam:G110") %>", "Verification Reference*": "<%= @cell.("cam:H110") %>"},
          "document_type": "<%= @cell.("cam:A110") %>", "document_uid": "<%= @cell.("cam:B110") %>", "issued_by": "<%= @cell.("cam:C110") %>"
        },
        {
          "udfd": {"Proof Category*": "<%= @cell.("cam:E111") %>", "Document Verified*": "<%= @cell.("cam:F111") %>", "Verification Method*": "<%= @cell.("cam:G111") %>", "Verification Reference*": "<%= @cell.("cam:H111") %>"},
          "document_type": "<%= @cell.("cam:A111") %>", "document_uid": "<%= @cell.("cam:B111") %>", "issued_by": "<%= @cell.("cam:C111") %>"
        },
        {
          "udfd": {"Proof Category*": "<%= @cell.("cam:E112") %>", "Document Verified*": "<%= @cell.("cam:F112") %>", "Verification Method*": "<%= @cell.("cam:G112") %>", "Verification Reference*": "<%= @cell.("cam:H112") %>"},
          "document_type": "<%= @cell.("cam:A112") %>", "document_uid": "<%= @cell.("cam:B112") %>", "issued_by": "<%= @cell.("cam:C112") %>"
        }
      ],
      "sole_proprietorship_credit_info": [
        {
          "udfd": {
            "Consent to Share Credit Information*": "<%= @cell.("cam:F117") %>",
            "Bureau Report Reference*": "<%= @cell.("cam:E117") %>",
            "Bureau Review Status*": "<%= @cell.("cam:G117") %>"
          },
          "credit_bureau": "<%= @cell.("cam:B117") %>",
          "credit_score": "<%= @cell.("cam:C117") %>",
          "scored_score_date": "<%= @cell_date.("cam:D117") %>"
        }
      ]
    }
  ],
  "property_info": [
    {
    "udfd": {
      "Gold Item Reference*": "<%= @cell.("Gold Items:A5") %>",
      "Gold Form*": "<%= @cell.("Gold Items:B5") %>",
      "Item Description*": "<%= @cell.("Gold Items:C5") %>",
      "Hallmark Status": "<%= @cell.("Gold Items:D5") %>",
      "Quantity*": "<%= @cell.("Gold Items:E5") %>",
      "Gross Weight (g)*": "<%= @cell.("Gold Items:F5") %>",
      "Stone / Gem Weight (g)": "<%= @cell.("Gold Items:G5") %>",
      "Lac / Wax Weight (g)": "<%= @cell.("Gold Items:H5") %>",
      "Thread / Clasps Weight (g)": "<%= @cell.("Gold Items:I5") %>",
      "Enamel / Other Weight (g)": "<%= @cell.("Gold Items:J5") %>",
      "Non-gold Deductions (g)": "<%= @cell.("Gold Items:K5") %>",
      "Net Gold Weight (g)": "<%= @cell.("Gold Items:L5") %>",
      "First Appraiser ID*": "<%= @cell.("Gold Items:M5") %>",
      "First Appraiser Purity (Carat)*": "<%= @cell.("Gold Items:N5") %>",
      "First Appraiser Net Weight (g)*": "<%= @cell.("Gold Items:O5") %>",
      "First Appraiser Method*": "<%= @cell.("Gold Items:P5") %>",
      "Second Appraiser ID*": "<%= @cell.("Gold Items:Q5") %>",
      "Second Appraiser Purity (Carat)*": "<%= @cell.("Gold Items:R5") %>",
      "Second Appraiser Net Weight (g)*": "<%= @cell.("Gold Items:S5") %>",
      "Second Appraiser Method*": "<%= @cell.("Gold Items:T5") %>",
      "Dual Appraisal Outcome*": "<%= @cell.("Gold Items:U5") %>",
      "Reconciliation Notes": "<%= @cell.("Gold Items:V5") %>",
      "Final Purity (Carat)*": "<%= @cell.("Gold Items:W5") %>",
      "Standard 22K Weight (g)": "<%= @cell.("Gold Items:X5") %>",
      "Damage / Defect Notes*": "<%= @cell.("Gold Items:Z5") %>",
      "Borrower Deduction Explanation Confirmed*": "<%= @cell.("Gold Items:D16") %>",
      "Borrower Present During Assay*": "<%= @cell.("Gold Items:B16") %>",
      "Item Photograph Confirmed*": "<%= @cell.("Gold Items:F16") %>"
    }
    },
    {
    "udfd": {
      "Gold Item Reference*": "<%= @cell.("Gold Items:A6") %>",
      "Gold Form*": "<%= @cell.("Gold Items:B6") %>",
      "Item Description*": "<%= @cell.("Gold Items:C6") %>",
      "Hallmark Status": "<%= @cell.("Gold Items:D6") %>",
      "Quantity*": "<%= @cell.("Gold Items:E6") %>",
      "Gross Weight (g)*": "<%= @cell.("Gold Items:F6") %>",
      "Stone / Gem Weight (g)": "<%= @cell.("Gold Items:G6") %>",
      "Lac / Wax Weight (g)": "<%= @cell.("Gold Items:H6") %>",
      "Thread / Clasps Weight (g)": "<%= @cell.("Gold Items:I6") %>",
      "Enamel / Other Weight (g)": "<%= @cell.("Gold Items:J6") %>",
      "Non-gold Deductions (g)": "<%= @cell.("Gold Items:K6") %>",
      "Net Gold Weight (g)": "<%= @cell.("Gold Items:L6") %>",
      "First Appraiser ID*": "<%= @cell.("Gold Items:M6") %>",
      "First Appraiser Purity (Carat)*": "<%= @cell.("Gold Items:N6") %>",
      "First Appraiser Net Weight (g)*": "<%= @cell.("Gold Items:O6") %>",
      "First Appraiser Method*": "<%= @cell.("Gold Items:P6") %>",
      "Second Appraiser ID*": "<%= @cell.("Gold Items:Q6") %>",
      "Second Appraiser Purity (Carat)*": "<%= @cell.("Gold Items:R6") %>",
      "Second Appraiser Net Weight (g)*": "<%= @cell.("Gold Items:S6") %>",
      "Second Appraiser Method*": "<%= @cell.("Gold Items:T6") %>",
      "Dual Appraisal Outcome*": "<%= @cell.("Gold Items:U6") %>",
      "Reconciliation Notes": "<%= @cell.("Gold Items:V6") %>",
      "Final Purity (Carat)*": "<%= @cell.("Gold Items:W6") %>",
      "Standard 22K Weight (g)": "<%= @cell.("Gold Items:X6") %>",
      "Damage / Defect Notes*": "<%= @cell.("Gold Items:Z6") %>",
      "Borrower Deduction Explanation Confirmed*": "<%= @cell.("Gold Items:D16") %>",
      "Borrower Present During Assay*": "<%= @cell.("Gold Items:B16") %>",
      "Item Photograph Confirmed*": "<%= @cell.("Gold Items:F16") %>"
    }
    },
    {
    "udfd": {
      "Gold Item Reference*": "<%= @cell.("Gold Items:A7") %>",
      "Gold Form*": "<%= @cell.("Gold Items:B7") %>",
      "Item Description*": "<%= @cell.("Gold Items:C7") %>",
      "Hallmark Status": "<%= @cell.("Gold Items:D7") %>",
      "Quantity*": "<%= @cell.("Gold Items:E7") %>",
      "Gross Weight (g)*": "<%= @cell.("Gold Items:F7") %>",
      "Stone / Gem Weight (g)": "<%= @cell.("Gold Items:G7") %>",
      "Lac / Wax Weight (g)": "<%= @cell.("Gold Items:H7") %>",
      "Thread / Clasps Weight (g)": "<%= @cell.("Gold Items:I7") %>",
      "Enamel / Other Weight (g)": "<%= @cell.("Gold Items:J7") %>",
      "Non-gold Deductions (g)": "<%= @cell.("Gold Items:K7") %>",
      "Net Gold Weight (g)": "<%= @cell.("Gold Items:L7") %>",
      "First Appraiser ID*": "<%= @cell.("Gold Items:M7") %>",
      "First Appraiser Purity (Carat)*": "<%= @cell.("Gold Items:N7") %>",
      "First Appraiser Net Weight (g)*": "<%= @cell.("Gold Items:O7") %>",
      "First Appraiser Method*": "<%= @cell.("Gold Items:P7") %>",
      "Second Appraiser ID*": "<%= @cell.("Gold Items:Q7") %>",
      "Second Appraiser Purity (Carat)*": "<%= @cell.("Gold Items:R7") %>",
      "Second Appraiser Net Weight (g)*": "<%= @cell.("Gold Items:S7") %>",
      "Second Appraiser Method*": "<%= @cell.("Gold Items:T7") %>",
      "Dual Appraisal Outcome*": "<%= @cell.("Gold Items:U7") %>",
      "Reconciliation Notes": "<%= @cell.("Gold Items:V7") %>",
      "Final Purity (Carat)*": "<%= @cell.("Gold Items:W7") %>",
      "Standard 22K Weight (g)": "<%= @cell.("Gold Items:X7") %>",
      "Damage / Defect Notes*": "<%= @cell.("Gold Items:Z7") %>",
      "Borrower Deduction Explanation Confirmed*": "<%= @cell.("Gold Items:D16") %>",
      "Borrower Present During Assay*": "<%= @cell.("Gold Items:B16") %>",
      "Item Photograph Confirmed*": "<%= @cell.("Gold Items:F16") %>"
    }
    }
  ],
  "sanction_details": {
    "udfd": {
      "Sanction Repayment Option*": "<%= @cell.("cam:D84") %>",
      "Approved Eligible Amount (₹)": "<%= @cell.("cam:F87") %>",
      "Policy ROI Minimum (%)": "<%= @cell.("cam:B87") %>",
      "Policy ROI Maximum (%)": "<%= @cell.("cam:D87") %>",
      "Pricing Rationale*": "<%= @cell.("cam:H89") %>",
      "Interest Calculation Basis": "<%= @cell.("cam:F86") %>",
      "Rate Fixed for Loan Life*": "<%= @cell.("cam:H85") %>",
      "Sanction Reference*": "<%= @cell.("cam:H88") %>",
      "Sanction Date*": "<%= @cell_date.("cam:B88") %>",
      "Maturity Date*": "<%= @cell_date.("cam:D88") %>",
      "Maturity LTV Obligation (₹)": "<%= @cell.("cam:D89") %>",
      "Bullet Principal Cap (₹)": "<%= @cell.("cam:F89") %>",
      "Sanction Approval Decision*": "<%= @cell.("cam:B90") %>",
      "Sanction Approval Notes": "<%= @cell.("cam:H90") %>",
      "KFS Generated*": "<%= @cell.("Charges & KFS:B16") %>",
      "KFS Reference*": "<%= @cell.("Charges & KFS:D16") %>",
      "KFS Delivered Before Signature*": "<%= @cell.("Charges & KFS:F16") %>",
      "KFS Acknowledged*": "<%= @cell.("Charges & KFS:H16") %>",
      "Sanction Letter Issued*": "",
      "Sanction Letter Reference*": "",
      "Loan Agreement Signed*": "",
      "Loan Agreement Reference*": "",
      "Borrower Can Read Documents*": "<%= @cell.("cam:F91") %>",
      "Terms Explained in Preferred Language*": "<%= @cell.("cam:H91") %>",
      "Independent Witness Name": "",
      "Independent Witness ID / Reference": "",
      "Witness Not Lender Employee Confirmed": "<%= @cell.("cam:F92") %>",
      "Document Review Decision*": "<%= @cell.("cam:B92") %>",
      "Document Review Notes": "<%= @cell.("cam:D61") %>"
    },
    "loan_amount": "<%= @cell.("cam:B84") %>",
    "secured": "<%= @cell.("cam:F84") %>",
    "tenure": "<%= @cell.("cam:D85") %>",
    "tenure_type": "<%= @cell.("cam:H84") %>",
    "rate_of_interest": "<%= @cell.("cam:B86") %>",
    "annualized_percentage_rate": "<%= @cell.("cam:H87") %>"
  },
  "loan_application_fee": [
    {
      "udfd": {
        "GST Rate Applied (%)": "<%= @cell.("Charges & KFS:D6") %>",
        "GST Amount (₹)": "<%= @cell.("Charges & KFS:E6") %>",
        "Packet Count": "<%= @cell.("Charges & KFS:B11") %>",
        "Stamp Duty Actual (₹)": "<%= @cell.("Charges & KFS:B12") %>",
        "Charge Calculation Reference*": "<%= @cell.("Charges & KFS:G6") %>",
        "Charge Review Decision*": "<%= @cell.("Charges & KFS:B13") %>",
        "Charge Review Notes": "<%= @cell.("Charges & KFS:D13") %>"
      },
      "fee_type": "<%= @cell.("Charges & KFS:A6") %>",
      "fee_amount": "<%= @cell.("Charges & KFS:C6") %>",
      "fee_loan_percentage": "",
      "net_fees": "<%= @cell.("Charges & KFS:F6") %>",
      "payment_method": "<%= @cell.("Charges & KFS:H6") %>"
    },
    {
      "udfd": {
        "GST Rate Applied (%)": "<%= @cell.("Charges & KFS:D7") %>",
        "GST Amount (₹)": "<%= @cell.("Charges & KFS:E7") %>",
        "Packet Count": "<%= @cell.("Charges & KFS:B11") %>",
        "Stamp Duty Actual (₹)": "<%= @cell.("Charges & KFS:B12") %>",
        "Charge Calculation Reference*": "<%= @cell.("Charges & KFS:G7") %>",
        "Charge Review Decision*": "<%= @cell.("Charges & KFS:B13") %>",
        "Charge Review Notes": "<%= @cell.("Charges & KFS:D13") %>"
      },
      "fee_type": "<%= @cell.("Charges & KFS:A7") %>",
      "fee_amount": "<%= @cell.("Charges & KFS:C7") %>",
      "fee_loan_percentage": "",
      "net_fees": "<%= @cell.("Charges & KFS:F7") %>",
      "payment_method": "<%= @cell.("Charges & KFS:H7") %>"
    },
    {
      "udfd": {
        "GST Rate Applied (%)": "<%= @cell.("Charges & KFS:D8") %>",
        "GST Amount (₹)": "<%= @cell.("Charges & KFS:E8") %>",
        "Packet Count": "<%= @cell.("Charges & KFS:B11") %>",
        "Stamp Duty Actual (₹)": "<%= @cell.("Charges & KFS:B12") %>",
        "Charge Calculation Reference*": "<%= @cell.("Charges & KFS:G8") %>",
        "Charge Review Decision*": "<%= @cell.("Charges & KFS:B13") %>",
        "Charge Review Notes": "<%= @cell.("Charges & KFS:D13") %>"
      },
      "fee_type": "<%= @cell.("Charges & KFS:A8") %>",
      "fee_amount": "<%= @cell.("Charges & KFS:C8") %>",
      "fee_loan_percentage": "",
      "net_fees": "<%= @cell.("Charges & KFS:F8") %>",
      "payment_method": "<%= @cell.("Charges & KFS:H8") %>"
    },
    {
      "udfd": {
        "GST Rate Applied (%)": "<%= @cell.("Charges & KFS:D9") %>",
        "GST Amount (₹)": "<%= @cell.("Charges & KFS:E9") %>",
        "Packet Count": "<%= @cell.("Charges & KFS:B11") %>",
        "Stamp Duty Actual (₹)": "<%= @cell.("Charges & KFS:B12") %>",
        "Charge Calculation Reference*": "<%= @cell.("Charges & KFS:G9") %>",
        "Charge Review Decision*": "<%= @cell.("Charges & KFS:B13") %>",
        "Charge Review Notes": "<%= @cell.("Charges & KFS:D13") %>"
      },
      "fee_type": "<%= @cell.("Charges & KFS:A9") %>",
      "fee_amount": "<%= @cell.("Charges & KFS:C9") %>",
      "fee_loan_percentage": "",
      "net_fees": "<%= @cell.("Charges & KFS:F9") %>",
      "payment_method": "<%= @cell.("Charges & KFS:H9") %>"
    }
  ],
  "disbursal_details": {
      "udfd": {
        "Packet Sealed in Borrower Presence*": "<%= @cell.("Custody & Disbursement:B5") %>",
        "First Packet Sealing Officer ID*": "<%= @cell.("Custody & Disbursement:B6") %>",
        "Second Packet Sealing Officer ID*": "<%= @cell.("Custody & Disbursement:B7") %>",
        "Dual Officer Signatures Confirmed": "<%= @cell.("Custody & Disbursement:B8") %>",
        "Tamper-evident Seal Number*": "<%= @cell.("Custody & Disbursement:B9") %>",
        "Sealed Packet Weight (g)*": "<%= @cell.("Custody & Disbursement:B10") %>",
        "First Custodian ID*": "<%= @cell.("Custody & Disbursement:B14") %>",
        "Second Custodian ID*": "<%= @cell.("Custody & Disbursement:B15") %>",
        "Packet Stored in Branch Vault*": "<%= @cell.("Custody & Disbursement:B16") %>",
        "Vault Location / ID*": "<%= @cell.("Custody & Disbursement:B17") %>",
        "Vault Entry Reference*": "<%= @cell.("Custody & Disbursement:B18") %>",
        "Vault Entry Date*": "<%= @cell_date.("Custody & Disbursement:B19") %>",
        "Joint Lock Confirmed*": "<%= @cell.("Custody & Disbursement:B20") %>",
        "Lender Staff Custody Confirmed*": "<%= @cell.("Custody & Disbursement:B21") %>",
        "Collateral Insurance Active*": "<%= @cell.("Custody & Disbursement:B22") %>",
        "Insurance Policy Reference*": "<%= @cell.("Custody & Disbursement:B23") %>",
        "No Re-pledge Confirmation*": "<%= @cell.("Custody & Disbursement:B24") %>",
        "Custody Review Decision*": "<%= @cell.("Custody & Disbursement:D16") %>",
        "Custody Review Notes": "<%= @cell.("Custody & Disbursement:D17") %>",
        "Verified Payout Account Match Confirmed*": "<%= @cell.("Custody & Disbursement:B27") %>",
        "Bank Verification Reference*": "<%= @cell.("Custody & Disbursement:D27") %>",
        "Disbursement Authorization Decision*": "<%= @cell.("Custody & Disbursement:B28") %>",
        "Disbursement Authorization Reference*": "<%= @cell.("Custody & Disbursement:D28") %>",
        "Disbursement Authorization Notes": "",
        "Funds Transfer Reference*": "<%= @cell.("Custody & Disbursement:F33") %>",
        "Transfer Recording Notes": "<%= @cell.("Custody & Disbursement:B35") %>",
        "Pledge Release Completed*": "<%= @cell.("Custody & Disbursement:B38") %>",
        "Pledge Released On*": "<%= @cell_date.("Custody & Disbursement:B39") %>",
        "Pledge Release Reference*": "<%= @cell.("Custody & Disbursement:B40") %>",
        "Borrower Receipt Acknowledged": "<%= @cell.("Custody & Disbursement:B41") %>",
        "Pledge Release Remarks": "<%= @cell.("Custody & Disbursement:D38") %>",
        "PDD Status*": "<%= @cell.("Monitoring:B5") %>",
        "PDD Due Date*": "<%= @cell_date.("Monitoring:B6") %>",
        "PDD Overdue Block Active*": "<%= @cell.("Monitoring:B7") %>",
        "PDD Evidence Reference": "<%= @cell.("Monitoring:B8") %>",
        "PDD Review Notes": "<%= @cell.("Monitoring:B9") %>",
        "MTM Date*": "<%= @cell_date.("Monitoring:B12") %>",
        "Current Gold Rate (₹/g)*": "<%= @cell.("Monitoring:D12") %>",
        "Single-day Gold Move (%)*": "<%= @cell.("Monitoring:F12") %>",
        "Current Collateral Value (₹)*": "<%= @cell.("Monitoring:B13") %>",
        "Current Outstanding (₹)*": "<%= @cell.("Monitoring:D13") %>",
        "Current LTV (%)*": "<%= @cell.("Monitoring:F13") %>",
        "Margin Call Required*": "<%= @cell.("Monitoring:B14") %>",
        "Margin Call Status*": "<%= @cell.("Monitoring:D14") %>",
        "Margin Call Notice Date": "<%= @cell_date.("Monitoring:B15") %>",
        "Margin Cure Due Date": "<%= @cell_date.("Monitoring:D15") %>",
        "MTM Review Notes": "<%= @cell.("Monitoring:B16") %>",
        "Part Release Requested*": "<%= @cell.("Monitoring:B19") %>",
        "Part Release Request Date": "<%= @cell_date.("Monitoring:B20") %>",
        "Items Requested for Release": "<%= @cell.("Monitoring:B21") %>",
        "Outstanding Before Part Release (₹)": "<%= @cell.("Monitoring:B22") %>",
        "Remaining Collateral Value (₹)": "<%= @cell.("Monitoring:B23") %>",
        "Previous Seal Number": "<%= @cell.("Monitoring:B24") %>",
        "New Seal Number": "<%= @cell.("Monitoring:B25") %>",
        "Fresh Assay Certificate Reference": "<%= @cell.("Monitoring:B26") %>",
        "Borrower Present for Re-seal": "<%= @cell.("Monitoring:B27") %>",
        "Part Release Decision*": "<%= @cell.("Monitoring:B28") %>",
        "Post-release LTV (%)": "<%= @cell.("Monitoring:D19") %>",
        "Part Release Notes": "<%= @cell.("Monitoring:D21") %>"
      },
      "disbursal_amount": "<%= @cell.("Custody & Disbursement:F32") %>",
      "deductions": "<%= @cell.("Custody & Disbursement:D32") %>",
      "disbursal_date": "<%= @cell_date.("Custody & Disbursement:B33") %>",
      "effective_loan_date": "<%= @cell_date.("Custody & Disbursement:D33") %>",
      "disbursal_bank_account": {
        "beneficiary_account_name": "<%= @cell.("Custody & Disbursement:B34") %>",
        "beneficiary_account_number": "<%= @cell.("Custody & Disbursement:D34") %>",
        "ifsc_code": "<%= @cell.("Custody & Disbursement:F34") %>",
        "beneficiary_bank_name": "",
        "transaction_type": ""
      }
  }
}
"""

info = %{ info | extraction_config: template}

info = if info.application.gpt_extract do
  check info, "cam Extraction Completed", :passed, required: true
else
  check info, "cam Extraction In Progress", :pending, required: true
end
