# Integration module index

All 142 modules returned by the nine captured provider indexes have an API
contract snapshot here. Read that contract before choosing a function. A null
documentation/typespec or missing input/result shape is an explicit evidence
gap, not permission to invent a payload. Module availability does not establish
client credentials, consent, commercial enablement or successful execution.

## allcloud

| Module contract | Listed functions |
| --- | --- |
| [Dash.Integrations.Allcloud.Ace](api-Dash-Integrations-Allcloud-Ace.json) | `create_finance/1`, `create_finance/2`, `create_lead/1`, `create_lead/2`, `record_repayment/1`, `record_repayment/2`, `save_customer/1`, `save_customer/2`, `upload_customer_document/1`, `upload_customer_document/2` |

## decentro

| Module contract | Listed functions |
| --- | --- |
| [Dash.Integrations.Decentro.Bytes.CompanyFinancialsAPI](api-Dash-Integrations-Decentro-Bytes-CompanyFinancialsAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Bytes.CreditReportAPI](api-Dash-Integrations-Decentro-Bytes-CreditReportAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Bytes.CreditReportSummaryAPI](api-Dash-Integrations-Decentro-Bytes-CreditReportSummaryAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Bytes.CreditScoreAPI](api-Dash-Integrations-Decentro-Bytes-CreditScoreAPI.json) | `fetch_score/1`, `fetch_score/2` |
| [Dash.Integrations.Decentro.Bytes.CustomerDataPullAPI](api-Dash-Integrations-Decentro-Bytes-CustomerDataPullAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Enach.CheckBankSupportApi](api-Dash-Integrations-Decentro-Enach-CheckBankSupportApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Enach.CheckMandateExecutionStatusApi](api-Dash-Integrations-Decentro-Enach-CheckMandateExecutionStatusApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Enach.MandateExecutionApi](api-Dash-Integrations-Decentro-Enach-MandateExecutionApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Enach.MandateExecutionCancelApi](api-Dash-Integrations-Decentro-Enach-MandateExecutionCancelApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Enach.MandateRegistrationApi](api-Dash-Integrations-Decentro-Enach-MandateRegistrationApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.KYB.PanToGstinAPI](api-Dash-Integrations-Decentro-KYB-PanToGstinAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.KYB.PanToUdyamAPI](api-Dash-Integrations-Decentro-KYB-PanToUdyamAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.KYB.ShopEstablishmentAPI](api-Dash-Integrations-Decentro-KYB-ShopEstablishmentAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.KYC.CkycDownloadAPI](api-Dash-Integrations-Decentro-KYC-CkycDownloadAPI.json) | `generate_otp/1`, `generate_otp/2`, `validate_otp/1`, `validate_otp/2` |
| [Dash.Integrations.Decentro.KYC.CkycSearchAPI](api-Dash-Integrations-Decentro-KYC-CkycSearchAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.KYC.DigiLockerAPI](api-Dash-Integrations-Decentro-KYC-DigiLockerAPI.json) | `download_file/1`, `download_file/2`, `initiate_session/1`, `initiate_session/2`, `issued_files/1`, `issued_files/2` |
| [Dash.Integrations.Decentro.KYC.FaceMatchAPI](api-Dash-Integrations-Decentro-KYC-FaceMatchAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.KYC.IdExtractionAPI](api-Dash-Integrations-Decentro-KYC-IdExtractionAPI.json) | `call_api/2`, `call_api/3` |
| [Dash.Integrations.Decentro.KYC.PassiveLivenessAPI](api-Dash-Integrations-Decentro-KYC-PassiveLivenessAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.KYC.PublicRegistryValidationAPI](api-Dash-Integrations-Decentro-KYC-PublicRegistryValidationAPI.json) | `call_api/2`, `call_api/3`, `call_api/4` |
| [Dash.Integrations.Decentro.KYC.UistreamAPI](api-Dash-Integrations-Decentro-KYC-UistreamAPI.json) | `classify_callback/1`, `generate_link/1`, `generate_link/2`, `normalize_callback/1` |
| [Dash.Integrations.Decentro.Payments.BankAccountValidationApi](api-Dash-Integrations-Decentro-Payments-BankAccountValidationApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Payments.BankAccountValidationV3API](api-Dash-Integrations-Decentro-Payments-BankAccountValidationV3API.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Payments.BulkBankAccountValidationApi](api-Dash-Integrations-Decentro-Payments-BulkBankAccountValidationApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Payments.PennyPullIntentApi](api-Dash-Integrations-Decentro-Payments-PennyPullIntentApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Payments.TransactionStatusApi](api-Dash-Integrations-Decentro-Payments-TransactionStatusApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Payments.VerificationStatusV3API](api-Dash-Integrations-Decentro-Payments-VerificationStatusV3API.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.Payments.VerifyPayV3API](api-Dash-Integrations-Decentro-Payments-VerifyPayV3API.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.UpiAutopay.CancelMandateApi](api-Dash-Integrations-Decentro-UpiAutopay-CancelMandateApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.UpiAutopay.CheckMandateExecuteStatusApi](api-Dash-Integrations-Decentro-UpiAutopay-CheckMandateExecuteStatusApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.UpiAutopay.CheckMandateStatusApi](api-Dash-Integrations-Decentro-UpiAutopay-CheckMandateStatusApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.UPIAutopay.CreateMandateAPI](api-Dash-Integrations-Decentro-UPIAutopay-CreateMandateAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.UpiAutopay.MandateExecuteApi](api-Dash-Integrations-Decentro-UpiAutopay-MandateExecuteApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Decentro.UpiAutopay.PreDebitNotificationApi](api-Dash-Integrations-Decentro-UpiAutopay-PreDebitNotificationApi.json) | `call_api/1`, `call_api/2` |

## digitap

| Module contract | Listed functions |
| --- | --- |
| [Dash.Integrations.Digitap.DigiLocker.GenerateURLAPI](api-Dash-Integrations-Digitap-DigiLocker-GenerateURLAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.DigiLocker.GetDetailsAPI](api-Dash-Integrations-Digitap-DigiLocker-GetDetailsAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CINBasicAPI](api-Dash-Integrations-Digitap-KYB-CINBasicAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.DINBasicAPI](api-Dash-Integrations-Digitap-KYB-DINBasicAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.GSTINAdvancedAPI](api-Dash-Integrations-Digitap-KYB-GSTINAdvancedAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.GSTINBasicAPI](api-Dash-Integrations-Digitap-KYB-GSTINBasicAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.GSTINSearchByPANAPI](api-Dash-Integrations-Digitap-KYB-GSTINSearchByPANAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.PANToCINAPI](api-Dash-Integrations-Digitap-KYB-PANToCINAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.PANToUdyamBasicAPI](api-Dash-Integrations-Digitap-KYB-PANToUdyamBasicAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.DrivingLicenceValidationAPI](api-Dash-Integrations-Digitap-KYC-DrivingLicenceValidationAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.ITRBasicAPI](api-Dash-Integrations-Digitap-KYC-ITRBasicAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PanAadhaarLinkAPI](api-Dash-Integrations-Digitap-KYC-PanAadhaarLinkAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANBasicValidationAPI](api-Dash-Integrations-Digitap-KYC-PANBasicValidationAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PassportValidationAPI](api-Dash-Integrations-Digitap-KYC-PassportValidationAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.VoterIDValidationAPI](api-Dash-Integrations-Digitap-KYC-VoterIDValidationAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANBasicV1API](api-Dash-Integrations-Digitap-KYC-PANBasicV1API.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANDetailsAPI](api-Dash-Integrations-Digitap-KYC-PANDetailsAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANDetailsBackwardCompatibleAPI](api-Dash-Integrations-Digitap-KYC-PANDetailsBackwardCompatibleAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANDetailsPlusAPI](api-Dash-Integrations-Digitap-KYC-PANDetailsPlusAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PAN206ABComplianceAPI](api-Dash-Integrations-Digitap-KYC-PAN206ABComplianceAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANToNameAPI](api-Dash-Integrations-Digitap-KYC-PANToNameAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANToFatherNameAPI](api-Dash-Integrations-Digitap-KYC-PANToFatherNameAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANProfileAPI](api-Dash-Integrations-Digitap-KYC-PANProfileAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANAccountLinkAPI](api-Dash-Integrations-Digitap-KYC-PANAccountLinkAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.PANToMaskedAadhaarAPI](api-Dash-Integrations-Digitap-KYC-PANToMaskedAadhaarAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.AadhaarToMaskedPANAPI](api-Dash-Integrations-Digitap-KYC-AadhaarToMaskedPANAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.DrivingLicenceValidationPlusAPI](api-Dash-Integrations-Digitap-KYC-DrivingLicenceValidationPlusAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.UDIDValidationAPI](api-Dash-Integrations-Digitap-KYC-UDIDValidationAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYC.AadhaarToUnmaskedPANAPI](api-Dash-Integrations-Digitap-KYC-AadhaarToUnmaskedPANAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CINAdvancedAPI](api-Dash-Integrations-Digitap-KYB-CINAdvancedAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CompanySearchByNameAPI](api-Dash-Integrations-Digitap-KYB-CompanySearchByNameAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.GSTINToContactDetailsAPI](api-Dash-Integrations-Digitap-KYB-GSTINToContactDetailsAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.UdyamAuthenticationBasicAPI](api-Dash-Integrations-Digitap-KYB-UdyamAuthenticationBasicAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.UdyamAdvancedGenerateOTPAPI](api-Dash-Integrations-Digitap-KYB-UdyamAdvancedGenerateOTPAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.UdyamAdvancedSubmitOTPAPI](api-Dash-Integrations-Digitap-KYB-UdyamAdvancedSubmitOTPAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.UdyamAdvancedStatusAPI](api-Dash-Integrations-Digitap-KYB-UdyamAdvancedStatusAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.MobileToUdyamLookupGenerateOTPAPI](api-Dash-Integrations-Digitap-KYB-MobileToUdyamLookupGenerateOTPAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.MobileToUdyamLookupSubmitOTPAPI](api-Dash-Integrations-Digitap-KYB-MobileToUdyamLookupSubmitOTPAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.PANToDINAPI](api-Dash-Integrations-Digitap-KYB-PANToDINAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.DINToPANAPI](api-Dash-Integrations-Digitap-KYB-DINToPANAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CINEnhancedAPI](api-Dash-Integrations-Digitap-KYB-CINEnhancedAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CompanyNameToCINAPI](api-Dash-Integrations-Digitap-KYB-CompanyNameToCINAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.ContactToGSTAPI](api-Dash-Integrations-Digitap-KYB-ContactToGSTAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CompanyNameToPANAPI](api-Dash-Integrations-Digitap-KYB-CompanyNameToPANAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.TANValidationAPI](api-Dash-Integrations-Digitap-KYB-TANValidationAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.FSSAIValidationAPI](api-Dash-Integrations-Digitap-KYB-FSSAIValidationAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.IECValidationBasicAPI](api-Dash-Integrations-Digitap-KYB-IECValidationBasicAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.IECValidationAdvancedAPI](api-Dash-Integrations-Digitap-KYB-IECValidationAdvancedAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.MobileToUdyamAPI](api-Dash-Integrations-Digitap-KYB-MobileToUdyamAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CompanyDocsBasicRequestAPI](api-Dash-Integrations-Digitap-KYB-CompanyDocsBasicRequestAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CompanyDocsBasicStatusAPI](api-Dash-Integrations-Digitap-KYB-CompanyDocsBasicStatusAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CompanyDocsAdvancedRequestAPI](api-Dash-Integrations-Digitap-KYB-CompanyDocsAdvancedRequestAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CompanyDocsAdvancedStatusAPI](api-Dash-Integrations-Digitap-KYB-CompanyDocsAdvancedStatusAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.PANToGSTDetailsAPI](api-Dash-Integrations-Digitap-KYB-PANToGSTDetailsAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.TANLookupAPI](api-Dash-Integrations-Digitap-KYB-TANLookupAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CINToPANAPI](api-Dash-Integrations-Digitap-KYB-CINToPANAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.GSTEnhancedAPI](api-Dash-Integrations-Digitap-KYB-GSTEnhancedAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.CompanyNameToGSTAPI](api-Dash-Integrations-Digitap-KYB-CompanyNameToGSTAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.LEIBasicValidationAPI](api-Dash-Integrations-Digitap-KYB-LEIBasicValidationAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.DINAdvancedValidationAPI](api-Dash-Integrations-Digitap-KYB-DINAdvancedValidationAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.DigiLocker.ListDocumentsAPI](api-Dash-Integrations-Digitap-DigiLocker-ListDocumentsAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.MobilePrefill.RequestAPI](api-Dash-Integrations-Digitap-MobilePrefill-RequestAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.SkipTracing.LookupAPI](api-Dash-Integrations-Digitap-SkipTracing-LookupAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.CreditAnalytics.RequestAPI](api-Dash-Integrations-Digitap-CreditAnalytics-RequestAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.CreditAnalytics.MaskedMobileReportAPI](api-Dash-Integrations-Digitap-CreditAnalytics-MaskedMobileReportAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.CreditAnalytics.CRIFAPI](api-Dash-Integrations-Digitap-CreditAnalytics-CRIFAPI.json) | `call/2` |
| [Dash.Integrations.Digitap.KYB.UdyamAdvancedGenerateOTPAsyncAPI](api-Dash-Integrations-Digitap-KYB-UdyamAdvancedGenerateOTPAsyncAPI.json) | `call/2` |

## equifax

| Module contract | Listed functions |
| --- | --- |
| [Dash.Integrations.Equifax.Commercial](api-Dash-Integrations-Equifax-Commercial.json) | `pull_report/2` |
| [Dash.Integrations.Equifax.Retail](api-Dash-Integrations-Equifax-Retail.json) | `pull_report/2` |

## protean

| Module contract | Listed functions |
| --- | --- |
| [Dash.Integrations.Protean.Esign](api-Dash-Integrations-Protean-Esign.json) | `add_attachment/1`, `add_attachment/2`, `delete_attachment/1`, `delete_attachment/2`, `fetch_document/1`, `fetch_document/2`, `fetch_signing_url/1`, `fetch_signing_url/2`, `get_approval_status/1`, `get_approval_status/2`, `get_audit_trail/1`, `get_audit_trail/2`, `get_template_data/1`, `get_template_data/2`, `get_wallet_balance/0`, `get_wallet_balance/1`, `list_digital_stamp_article_codes/1`, `list_digital_stamp_article_codes/2`, `list_estamp_article_codes/1`, `list_estamp_article_codes/2`, `list_stamp_states/0`, `list_stamp_states/1`, `list_templates/1`, `list_templates/2`, `lookup_pincode/1`, `lookup_pincode/2`, `resend_email/1`, `resend_email/2`, `start_workflow/1`, `start_workflow/2`, `submit_bulk_esign/1`, `submit_bulk_esign/2` |

## samfin

| Module contract | Listed functions |
| --- | --- |
| [Dash.Integrations.Samfin.CrifAPI](api-Dash-Integrations-Samfin-CrifAPI.json) | `call_api/1`, `call_api/2` |

## scoreme

| Module contract | Listed functions |
| --- | --- |
| [Dash.Integrations.Scoreme.BSAWithPayloadAPI](api-Dash-Integrations-Scoreme-BSAWithPayloadAPI.json) | `call_api/1`, `call_api/2` |

## signzy

| Module contract | Listed functions |
| --- | --- |
| [Dash.Integrations.Signzy.Bureau.EquifaxLite.API](api-Dash-Integrations-Signzy-Bureau-EquifaxLite-API.json) | `make_request/3` |
| [Dash.Integrations.Signzy.DocumentQualityAPI](api-Dash-Integrations-Signzy-DocumentQualityAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Esign.CompleteContractApi](api-Dash-Integrations-Signzy-Esign-CompleteContractApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Esign.DeleteContractApi](api-Dash-Integrations-Signzy-Esign-DeleteContractApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Esign.DeleteSignerApi](api-Dash-Integrations-Signzy-Esign-DeleteSignerApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Esign.GenerateQueryApi](api-Dash-Integrations-Signzy-Esign-GenerateQueryApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Esign.InitiateContractApi](api-Dash-Integrations-Signzy-Esign-InitiateContractApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Esign.InitiateQueryApi](api-Dash-Integrations-Signzy-Esign-InitiateQueryApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Esign.PullContractApi](api-Dash-Integrations-Signzy-Esign-PullContractApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Esign.RemindSignerApi](api-Dash-Integrations-Signzy-Esign-RemindSignerApi.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.GSTR.GstrFetchDataAPI](api-Dash-Integrations-Signzy-GSTR-GstrFetchDataAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.GSTR.GstrOcrCreateRequestAPI](api-Dash-Integrations-Signzy-GSTR-GstrOcrCreateRequestAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.ITR.ItrOcrFetchReportsAPI](api-Dash-Integrations-Signzy-ITR-ItrOcrFetchReportsAPI.json) | `call_api/1`, `call_api/2`, `call_api/3` |
| [Dash.Integrations.Signzy.ITR.ItrOcrPullAPI](api-Dash-Integrations-Signzy-ITR-ItrOcrPullAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.KYB.BusinessPanVerificationAPI](api-Dash-Integrations-Signzy-KYB-BusinessPanVerificationAPI.json) | `call_api/2`, `call_api/3` |
| [Dash.Integrations.Signzy.KYB.DocClassificationAPI](api-Dash-Integrations-Signzy-KYB-DocClassificationAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.KYB.Extraction.CoiAPI](api-Dash-Integrations-Signzy-KYB-Extraction-CoiAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.KYB.Extraction.FssaiAPI](api-Dash-Integrations-Signzy-KYB-Extraction-FssaiAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.KYB.Extraction.GstRcAPI](api-Dash-Integrations-Signzy-KYB-Extraction-GstRcAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.KYB.Extraction.UdyamAPI](api-Dash-Integrations-Signzy-KYB-Extraction-UdyamAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyb.Udyam.PanToMsmeValidationAPI](api-Dash-Integrations-Signzy-Kyb-Udyam-PanToMsmeValidationAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.KYB.Udyam.PanToUdyamAPI](api-Dash-Integrations-Signzy-KYB-Udyam-PanToUdyamAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.KYB.Udyam.PhoneToUdyamAPI](api-Dash-Integrations-Signzy-KYB-Udyam-PhoneToUdyamAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyb.Udyam.UdyamRegistrationDetailsAPI](api-Dash-Integrations-Signzy-Kyb-Udyam-UdyamRegistrationDetailsAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyb.Udyam.UdyamCertificateWithOTPAPI](api-Dash-Integrations-Signzy-Kyb-Udyam-UdyamCertificateWithOTPAPI.json) | `generate_otp/1`, `generate_otp/2`, `submit_otp/1`, `submit_otp/2` |
| [Dash.Integrations.Signzy.Kyc.AadharExtractionAPI](api-Dash-Integrations-Signzy-Kyc-AadharExtractionAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyc.DrivingLicenseExtractionAPI](api-Dash-Integrations-Signzy-Kyc-DrivingLicenseExtractionAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyc.ExtractionAPI](api-Dash-Integrations-Signzy-Kyc-ExtractionAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyc.IDClassificationAPI](api-Dash-Integrations-Signzy-Kyc-IDClassificationAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyc.PanExtractionAPI](api-Dash-Integrations-Signzy-Kyc-PanExtractionAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyc.PanKycIdLinkStatusAPI](api-Dash-Integrations-Signzy-Kyc-PanKycIdLinkStatusAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyc.SingleKYCUtilityExtractionAPI](api-Dash-Integrations-Signzy-Kyc-SingleKYCUtilityExtractionAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.Kyc.VoterIdExtractionAPI](api-Dash-Integrations-Signzy-Kyc-VoterIdExtractionAPI.json) | `call_api/1`, `call_api/2` |
| [Dash.Integrations.Signzy.OtherDocs.ChequeExtractionApi](api-Dash-Integrations-Signzy-OtherDocs-ChequeExtractionApi.json) | `call_api/1`, `call_api/2` |

## transunion

| Module contract | Listed functions |
| --- | --- |
| [Dash.Integrations.Transunion.PullCibilReportApi](api-Dash-Integrations-Transunion-PullCibilReportApi.json) | `call_api/1`, `call_api/2` |
