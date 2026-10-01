# B SBL product workflow — upload via Product → Workflows
# Workflow stub for upload: "cam-pdf-extraction-v2demo"
#
# CAM PDF Extraction Workflow — Build 3C.1 KYC / CIR / Existing Loans / Bank Accounts
# (Build 3C.0 multi-section population plus conservative child-association writes and routed checker validation).
#
# PURPOSE
#   Prove Sarvam document-digitization inside one uploadable .exs:
#
#     cam_intake_0          — resolve 1–2 exact cam_attachment_ids, order,
#                            readability check
#       → POST /doc-ai/v1/job/digitise  (repeated multipart `file` parts,
#                                         single billable job)
#       → retain job_id + run_id
#       → GET  /doc-ai/v1/job/{job_id}/status  (scheduled self-wakeup poll)
#       → GET  /doc-ai/v1/job/{job_id}/download-url
#       → download + store raw output ZIP
#       → archive inventory (names/types only) on same zip_body
#       → raw MD / manifest / metadata-bundle extraction on same zip_body
#       → ordered raw Markdown merge (cam_merged_raw.md) on same bytes
#       → deterministic cleaned Markdown (cam_cleaned.md) from merged binary
#       → Build 3A.0 pre-call checks + frozen-contract payload construction
#       → durable paid-call checkpoint
#       → exactly one Sarvam 105B request with the complete cleaned CAM
#       → strict-schema response parsing + compact root validation
#       → canonical core extraction + audit artifact storage
#       → deterministic match-or-create sole-proprietorship borrowers
#       → create/populate top-level borrower identity + contact + normalized options
#       → populate Loan Requirement / Sanction / Property / Business Info
#       → populate PAN KYC, borrower-level Credit/CIR, Existing Loans and Bank Accounts
#       → preserve nonblank matched Dash values and surface field conflicts for review
#       → route unsafe mappings into the respective UDC checker section
#       → operator completion summary
#       → no model retry calls
#
# BUILD 3C.1 SAFETY:
#   The paid extraction path remains the Build 3A.1 at-most-once call using starter-demo
#   contract v0.3.0. PAN and explicitly attributable bank-account numbers are permitted;
#   Aadhaar remains excluded. Child records are created/updated only through
#   ExecutorUtils. Nonblank Dash values are never silently overwritten, ambiguous parent
#   or record matches are skipped, and unsupported enum/FOIR semantics become checker
#   validation issues instead of guessed writes. The original CAM PDF remains the source
#   of truth.
#
# INPUT CONTRACT (create the run with):
#   %{
#     "application_id" => "<application UUID>",
#     "cam_attachment_ids" => [
#       "<exact attachments map key for part 1>",
#       # optional second part:
#       "<exact attachments map key for part 2>"
#     ]
#   }
#
#   Operator uploads 1–2 CAM PDF parts on the application in FOS first.
#   Split files should be named with page ranges (e.g. CAM-1-10.pdf,
#   CAM-11-16.pdf). Legacy single key cam_attachment_id / attachment_id /
#   attachment_key is normalized to a one-element list.
#
# BUILD 1 NON-GOALS (deliberately not implemented):
#   In-workflow ProductApplication form upload, PDF page counting/splitting,
#   multiple Sarvam jobs, markdown cleaning / merging, section classification,
#   Sarvam 105B extraction, CAM master-schema prompting, JSON repair,
#   normalization, entity resolution, formula validation, benchmark
#   comparison, checker review UI, Dash field updates, parent/child workflows,
#   automatic resubmission after failure.
#
# ZIP HANDLING:
#   Build 1: raw output ZIP storage is MANDATORY.
#   Build 2A.1: inventory entry names + cam_archive_inventory.json.
#   Build 2A.2: :zip.unzip(zip_body, [:memory]) on same body; store raw MD,
#   raw manifest(s), page-metadata bundle; map source via parent folder name
#   (== input PDF filename). Extraction failures after ZIP store are non-terminal.
#   Build 2B.1: concatenate mapped raw MD parts (input sequence only) with
#   part-boundary markers into cam_merged_raw.md + cam_merge_summary.json.
#   Build 2B.1a application review publication has been removed.
#   Build 2B.2: create cam_cleaned.md + cam_cleaning_summary.json from the
#   in-memory merged binary using conservative deterministic rules 1.0.0.
#   Raw Markdown parts and cam_merged_raw.md remain unchanged. No 105B,
#   CAM schema, application writes, or Dash field updates. Cleaning failures
#   are non-terminal. No new DAG step; no ZIP re-fetch; no Markdown re-fetch.
#
# CREDENTIAL:
#   SARVAM_API_CONFIG/DEFAULT must provide api_key through managed integration
#   secrets. NEVER log, render, persist in step results, or write the key into
#   audit attachment payloads.
#
# This is a SCRIPT (.exs). It binds `workflow_config` and `orchestrator` for
# the workflow uploader to capture.

# ── Non-secret Sarvam configuration ───────────────────────────────────────────
sarvam_config = %{
  "digitization_submit_url" => "https://api.sarvam.ai/doc-ai/v1/job/digitise",
  "digitization_status_url_template" =>
    "https://api.sarvam.ai/doc-ai/v1/job/{job_id}/status",
  "digitization_download_url_template" =>
    "https://api.sarvam.ai/doc-ai/v1/job/{job_id}/download-url",
  "core_extraction_url" => "https://api.sarvam.ai/v1/chat/completions",
  "language" => "en-IN",
  "output_format" => "md",
  "content_type" => "printed",
  "auto_orient" => "true"
}

# ── Workflow constants ────────────────────────────────────────────────────────
digitization_poll_interval_seconds = 30
digitization_max_polls = 40
digitization_http_timeout_ms = 120_000
digitization_download_timeout_ms = 180_000
workflow_build_version = "build-3c1-starter-demo-kyc-credit-bank"
core_extraction_model = "sarvam-105b"
core_extraction_temperature = 0
core_extraction_seed = 42
core_extraction_stream = false
core_extraction_max_tokens = 4096
core_extraction_http_timeout_ms = 300_000
# Full-core contract pack removed from this workflow: the active extraction path uses only
# the starter-demo v0.3.0 contract below.

# Starter-demo contract embeds (active extraction contract).
# Outer constant names distinct for unquote hygiene.
demo_contract_mode = "starter_demo_core_v0.3.0"
demo_contract_version = "0.3.0"
demo_extraction_schema_version = "0.3.0"
demo_extraction_rules_version = "0.3.0"
demo_extraction_definitions_version = "0.3.0"
demo_extraction_enum_contract_version = "0.3.0"
demo_schema_sha256 = "855281733d0d731bdbf0ab98e1178c187de8d766e7f3ff6937ea775d2cc5c975"
demo_rules_sha256 = "eaab91f292d450606323a3650997028ee9725a852f7cbd6db02e437e19e82658"
demo_enums_sha256 = "66946f0196ef78b0c8d2ecc1385248114eb892edf1420d21b2dd4a7990ddcafb"
demo_definitions_sha256 = "75f76c3400f94bf8e799caa2cc84bf19fde9b56009a7e470947e019297e37c50"
demo_core_extraction_filename = "cam_demo_core_extraction.json"
demo_core_audit_filename = "cam_demo_core_extraction_audit.json"
demo_core_unparsed_filename = "cam_demo_core_unparsed_response.json"
demo_response_schema_name = "cam_demo_core_v0_3_0"
demo_applicants_max_items = 4
demo_deviations_max_items = 5
demo_review_issues_max_items = 10
# Single paid model path using the starter-demo contract.
demo_extraction_model_call_enabled = true
demo_expected_root_keys = [
  "schema_version",
  "case_overview",
  "loan_request",
  "applicants",
  "property",
  "eligibility",
  "recommendation",
  "deviations",
  "review_issues",
]

demo_schema_gzip_base64 =
  "H4sIAAAAAAAC/+0dXW/bOPI9v0Iw9jFp3N4WuGafHNe9DeB8YJtcF1f4BFoa29xIoo6inHgD//cjJcsWJZKSkziJYhUoWnNG5Mxw" <>
  "OF8iqYcDy+r8Ejkz8FHnxOrMGAujk+PjvyISHKXNHwidHrsUTdjxp+6n7tHHT8cr/EPxMMPMA/Fov3dufQWfWH1CwRrcM4ochklg" <>
  "zbsf/vGhu8JehAkyGf8FDkvbkOtigYi8K0pCoAxDxHEmyIsgQaDwvxhTcHnjT/6bt6QE2HOgEX8w6Ya3OigCm/DGOYa7rNEjKLBF" <>
  "DxCxrA2FoYcdFLAoawnTkRfZb/DwFI+xhzdNFBzi+xC4iOXGdGGOk4ZogyeGt3EU8SE7vG2UMBHmeXtQspG1C1Z4h0wIKpVd0rxU" <>
  "spl7SCHclN0KAa/ILgg5LynxtB3E/hjoutvkmZBQZnOJQL7ZI1MclFojFCT6UAaQmDpgB8iHzqp1tCZLITYdYXk4xyABXE4kbsSf" <>
  "B+lXTmgRoziYdiTw8rDes0HseYUnc79GB4r+JNk1i/Lc9DaLcFkDG0Z7bpE0gPKD/L9LlSnerd3iZsONc31lo4cxDQk3nxTdyYYs" <>
  "IQpcO8FCPokD6eHE5uKAewCwE6uddlHbXGX0FKZOw3lt7vUSSCESl0lTQKiPPPw3R9dAUpsaMcTiKD/XI2lQDaPrYU/KSqTWU5W+" <>
  "VeqrQmcr+ynrblF/ZR1WjJGX3rMzeKjCAe7blD0m0N+5Oiqf47Bh70oHOh3qIFfDjgIwelOyl/TzpNLOFSnVi7Rz3ru6GnxVyKYz" <>
  "+LPXv1YBbi7Sh+zBxc25CuHi8trmGMOzfu90ONBhfLu8uVAO3Ds/PfvXzeXNdxXwatjrD36/HH4d/GH/uze8UXb//fLmj/7A7l9e" <>
  "fONEXHfMMj9Q/X9psqJNi7pUhv5pPKzCzxfjQeOLmhoV5JIxRUyAKEWLTUjg4+CMgS9Qu5tGdJ81/rpuxKuWnBPWetuavlbnaTuR" <>
  "0KrAkW2xFLKpAJR4BQAFL80lZzi07zCb2SHFPqILey0k+QHsQsA2OeomeWSoGE4Ajz/ymetadhQz5GX2tOjjJ9jjSgZTnvcW+iOO" <>
  "E4epLSbUHscRDiCKFNy6EOFpoBiaETEw3HN5YyE9ewGIRsWHHQ9xids+52nmLVZ6X4iUoogPXYF0u3BskcJTtzDEGAW3NnIcYQmK" <>
  "oJgCiu00VSvA4B5HjC+ZxJDkAqVcmKQPkjYaUwqeMiXFAYOplG5nCwD7iQP7eKBZqYZcwRCklP13RQRWigEMPaj8v+z9R1XcJKul" <>
  "+dzUWeLN53Jtl7Tqrch4tsh5TFmPsBpkXI770FRlYRLQFAK3tNREyIlSYooWNh0ETyZAOZ/c4KCxV0qoxPpHgSzBUYEJQxa1YuNE" <>
  "NUX6REMdh9fIppQxfWVv6ri+HNmXc4ilYX6em2dVgPY2eF4p3olpHSpXyparpWrFaKoFVTWDmpUDpe5X67+hllBDJ/QzWXM9aPWj" <>
  "Zs86PVHrijrP1lBgrkM8u3AO9ZjG+kSWViMPDH1wjG/gV+JcUx5maQy1hHjJZkCjjhZl1NC5rqh7bDN1VdOmr4RU1ENqVkXq1kZq" <>
  "VEhq1Em2qJbUq5kYZrCyxrU0BhmtI2gdwft1BGeBi1HQWu/Wer8f613OAp87exkT4kExkXwb6YvIb3eUoGpUP0SMARWjdv77s3f0" <>
  "n9HD5+XP7tGX0cOvy+T3L68gJ4U/cyFyKA5Zuq2n08tqO9ZV78Iigbew7mYQWHAv2jFXHoszRvE4ZkKJLBS41kRYDnYUoQn8ZhFh" <>
  "Fu9wBJag64O5LrPU1mWyyvDrlGV4lI+9cpXEJ2NRZS5tL8oG98SMIwa2jPiEwkpKyP6UVmTB7VFJSaM671YCNc3A5l3Q6xgCVYJh" <>
  "Si5qJBbbGQBdMvE+l0FFkrA7b10VqPbFhlrqgCGWc3DpxaocOhZfzMmR8GnPAOwbgGceT8iByltVCzif2UwP/KcJ+LFrhH4yQU+5" <>
  "1AzQ744BaGD41Ag0ier0GhwDvedmsHES+j9M82eCmcQwHJ6atIKL92lJ3yss7cr0snrFmlarKaU0pJM1Usk6aWRFClmRPtZMHavT" <>
  "xsd628IWi9blti739VzuTcDVkWJNBXf1vqYC4Qd2yZ0J4SueE+7W3daOtnb0+exocTtaa0hbQ/p6hnTghx5ZgGt9Syg0VNszxLNg" <>
  "UoH6HbyJleEbKuqEWT8IvdW+r2otbGthH2NhTXt6m78pMb8RufncaHZPPwdj6v1yLzdN6i3fzedMt0+9+ZzlN9drwzL5KEeWHCsO" <>
  "dKzz5vKxjhWofLijTgi45U4Z8z6ZjkucWMShdjLmoQEhxipn3kluCHDt8UIHFKcLXHUFsjPnvtS1GS7P2aj8mta8uabAycmuTite" <>
  "9S4efbpQFqaGRPNGF91GkLqbXB757lm7NaWSHv22lOWjxbjRuZ3KsBFyWC+v/RZFzpLskSAeGSHLh8X2xdWtGLZnxHOBls/4FdA0" <>
  "OzlyGDqXmYi3qntxUCSJoFQv/sS9KmiReIoVvgopvcmHRU/3nSrR7Lc9KWhBK4y4IrLaE1Fs1narEgUzthuB6I+9vS2BlC32buRh" <>
  "2Ej7tgSy9k5tPFYZj8kn9PclIHM4BDM74155XidDihxClfFUAtAWGCj4iN4+Q4RUpnW/7b80LbsRhfruCFnzV7dIdPU46H6F8+XL" <>
  "lzcv1Zwy77d6Zeu29R1VvqNwg8sufMfH7ht0Hl5yiFqbZicXY+kS9PUVmqUrEjcaFrOIocAVktVjZa9AyNjD0/LlQFlfa6gtbsTF" <>
  "nG7li/FcDCmuHb7V8qU+k7q9U8vLcL/tzUZd9lsOxZWx3zmdwgjst0AU9m7PNURp2vc88y+6sda1mI/M73k4W3Gz5vqjBru9a5un" <>
  "9DZ/nEKUfyGzHj0JDooXbvNZnYJNJsnaZzROXWcoDoPJF2+jKQVIVsQcebH03QCR54CinYdmdhxteUF3nolmXWlblnPDbrY3qkKz" <>
  "ruYtamuzqJcWVLNIz6/5pl6EnP/mzM6/6kLJXL4E24Z7x4uTgD2ENHCfgGRXJ5iPpftAQgoEH5cbJwRTlWlPodgE9NjcAHQ2T27z" <>
  "3Zi6rDdrBZRnp4n0CwVqIt2SjjeRAdxw+vOWopH0O42Sv9KBFb6QtlsfNhZfQdA4oykEQIVSB1FMkTgcUcbx8ASMCJkr4P7C4VnB" <>
  "tg5RvIPj2QSzxR0SKifGIIipYidbR9jA2v6sJIZmKb92pprFhlqZmsWDRt/bKOgl6VdbjWbxIBu2p9Ge7WR4uUSyGQGo0v/mvkX6" <>
  "9C/pfH6VL+nk702UL1HhvU7RJtOr+6EV+SLGph/6XEuhkaxUho/5D+c+XYM3my9eVIUnGDzXDlHhDi+9aq/4Xve3pYbnxnsXZ7Tf" <>
  "0XItzqx2i5HiBaV2tRyIv8uD/wMuERqXunsAAA=="

demo_rules_gzip_base64 =
  "H4sIAAAAAAAC/5VYbXPbuBH+rl+Bb73OSJRtOcmlnnZGluVUd5blsexe0kxGA5GQhJoEVIC0497cf79nF+CLdEmnzTgUCQKL3Wd3" <>
  "n11wMp6Lq+l8ISaL+6mYfny4H08eZotbcf94M12K55NklJz0eqeJuFdl5YywRomflphg1/9SaSkKWaY7bbai3Cnhq/0+1yoTTvm9" <>
  "NR4j6U4VMumdNQKMFXtn8WqtNtYpYZ2Qm1I5FkCSk94oEVcWE0uxkWunU1kq8SzzSvmkd56IRyw2VZ6Ll50yQmIPmUsnNlrlmdCe" <>
  "F+6hgTIlSU+loZG1EpnCPoU2UNDLjcpfk96bIO7zl1qYU3slS7nOoTvs09aQSLkmaUnvbSLuSLJ7VkKSrRBOm2TQf+NswUZMgKm3" <>
  "lUtV0nsX5Hv170qZtDZDnPbFWV+MhDSZOBfaxPlBUtL7kbfZQKj6SpvoMn8VvgQOGcw0Mh86ldqiUCbDSJRpnzFfY2RPw4aWAJi0" <>
  "ynlZjd97ckSBuSKtnINOEPxarG3uWZmts9We3EnipQ+oOPYcjZqqUHCIkIWtTAlxpyeNY/cKFphSbqELVtZT2+GoQ58dlKlUFzIH" <>
  "apJRJlmnHXSdfBGl+loSOMY6TNX/keyOEHg0H0F1G18BOgODEVlZlZZ9utnoXK282gIlDGwJFIe9WQiWlK99oTA5CCXbC+l0KfMV" <>
  "AV2R/FFw3u3iYXW9eLy9Cmisbblj9WhNrVrrBomYrsPlNEbr9COyimJxPr67m14FXVkYxcuxDAo4ik/eYK1ya7ZelPYwwxTwxQYx" <>
  "fh9vg+TV9PZx3hfj+eXsw+PicUl7LheP95PparK4vb6ZQY1Dtf/aZlKMQUZdfdW+9GJdlZSwMs/tizqwlvan1KK88iqHRzpZdYo8" <>
  "GTfpcbW4FEXlOQVny4X4hH+D+XxwFQENq5rspNy7EABZuRcdUx0i33VFglN0PizsGj6G315JdIhSaNGi28keWZZOwxzObAZTlm0K" <>
  "N4SjzYaiJAVD+YH0Xm8Nc4jdvzL1NSv+5DGIsAYFZuALEikNKw1dkb+XlQYbjSbJKesH5SQi+W58G7wqzdNApillEWXKWjn/v+qt" <>
  "umqPZbaTID9HiBiPlWleESlENqJQKqUDsoMMac86U8ZBSTABqcOeYRYPAVZCP+kycXoySHeS5hK3keNL8Xk8+OeXX9/89vlk8P7L" <>
  "r+e/8XMiZhte+qy9Ji2bINYGLLLP4dc+dvBPKqPfnISRm1xjXGTZCgzpCKd+dGageQJMZhmT87NWL5jqsQEjBa3AMhIBcgYmuobM" <>
  "p9d0RezoMjANNCA42NA4yDA3/k6douoSYeyLx+xVFqQau1L8/GkinH0hUwKYa3IrW8yu3KNYwHNMCZjSlgRNDAyOCcqzHHZhX1QI" <>
  "aQZaFjVUlcmV92E05CDctIGk0l80t0S/tGekGYeKop2KkMB8kOdlN6pqc7+fHRxKcfbO5lTDYLhHWcBQRvtxJSsdGLVyqs7TUqug" <>
  "K4D5Via1BTLIXoX4pppA1HIhsgi9pcogdMm5E7OgHzJQFPAxaZDprQYP1SkYUwyAQ8kX5ZCFcRcgcHaYxVTK5Sux/6qeI+7snush" <>
  "7XoIBJnaSbvgv01tag2TjJbXkofT+ayjwSiE4BpoyQpRuLeuRBTCasojoSSSrN6ksWGQq2eVo4uhbggjCQVlpstVGKmZE1SrTam2" <>
  "dadxQrC9f48sHovJ7H44mV3ObpqeZackexDaoPJxIX5BODCkVtU9ErUBMqrLjzDbXYhcSeoPgha1MSh4nI2dYK1XUO7+oVEBHKh+" <>
  "09p0qifYfZVbaSLVsRnfg4NMqhcNaNFwo7+qbGDXud6Gms2JCQORCShQ6Hagt2vjNesWtKPQyGM3wNxIBI7EpE1EqP1MAO1GJZEE" <>
  "uTuoXBmnQlNlpHOY8oxG7wyVuF2yQtZ6gkZxR7q2FrqZ/x5yXr568Un54a0VPxA5GrJMI99p58rIYq23la18AJj0+fORWbpsu1CO" <>
  "zCIG5tumoQwc30BEMF8TsGJxAGzoJhv7Op1PpnwK0u6Q2EammvoppsWakMkfHebaQHXHtFXU/C61iTJIr45OgRS/zfqwBY3AB3bf" <>
  "YV/4l7Y7iZGABzXcKP5BFBofesAmEZA/c3p3HaY8tFMumKUXRDX+yGkxprpUAa6kI4pv2CnuQ4Nb69APnaEhuG0bz2PFZ5Agh3w1" <>
  "YvC38GyQ2OYb/b+xZhCndnpZWhb0ZS903zTHl6aqIpe57esf94H9tteF0qCWadMgH6n89+VkeHpW7oYfZzPam+4vxJJGT2iUx05o" <>
  "7DKZICLxeIlfelym/LRM6WGc8MMY95fj4eUE/x9UuhvOwxVjc4zhbzb5Bff4W6bDm5tLDEMqxciEzkFwyXCZajpiDcfgXPh+/+1+" <>
  "KpIThRCz4gcnswpDwzsLnq2fiAAqQ802GBygE8OgGgQsfODkEMp/bKU1kuSgH2c1j+v1CO3KPBw4BpF0jiBeIkbRTQGeR4OjiUPX" <>
  "f9HeHo3P29F5PfaLzuzLkK/hTby9EFf62RJk8Zdf1veJWKK6OY61IxTqxKmbzf/PdN/ajl7lSm+Q9nxMHVBj9B2e/IbnDhhvI3Nk" <>
  "KpMeBzmduUdnx+1dSNqVompl+JjddliYj7J9owvd6WL4vHXeB9k96+hzDLyJ5pAVK6YjHsYZuDdCrftZqX2kx31Yg01SHGHwGtVh" <>
  "/J0WNvA6ZWqHOyXQgXK8gJgS+HD/zh850FH4Pc7PPBMOorNiUz6Biz0MpX7oVdteu394/jh8E5qB0Ht0+3MqtN16XFM6jHvbcUro" <>
  "t58UapmtSqqBsWM6+iA0etcsQp/Ex3ZFofuEEDWhV45dtyJB+wplbPRjdw08e9xI6xAwEvQH3g3fmbDsfWcZEyCV1mJP3Xn7DYe/" <>
  "KiS985M2eOqvJ003er2Y3ffFjC43D//AZYI7KrQAhzFpvouc07cM5eioAx/yNxs6Jm9wplLpU+yZkTIxNxBVFjsybFz4uq9aJcN7" <>
  "p+rPW0nvdyY+MZvAEwAA"

demo_enums_gzip_base64 =
  "H4sIAAAAAAAC/3VU247aMBB936+w8lwh6KpStX1KQugi5YIWUipVleXaA1ib2Mhx2NKq/94BajtI6duZMzNnLp7k9wMh0QlMJ7WK" <>
  "nkg0nTxOptG7C9vp3nCgXCtrGLd0EDWbTH0UP0DL6LiE0qZljfzFLPpoZ5ntOwz5hj70FvFqlc2vkWhlX+N044y6vDlpVtaFI8tq" <>
  "Q5HNl2mc5NmQXVR16YXiIll+rqt67YhVHqfZc5XPsxf6Jc5rn7qu6pc0o2lVLlB0EyH7/dr30WjR48iufxCh62fdghPI45WDSR7K" <>
  "3QntZAO0g30Lalwwa4+NPoMgi6vT78PRS7W7c6yh2RHn9VvQlmy1eZVqH6rvQQkwo0UL1vgpFviAwdoYprpbpqMqe8DnDbrq+p4o" <>
  "ac+j4kslJFP/ywZc7e0gxnJT3baAd+en5RJUMGNjO4eLJPYw9XDZYF9gmPU5H+zBwY8BzqYD/D7gBDvweM099AWSAQxlkw1wr1EM" <>
  "jUFr6TZ0HFAokudJmAjb8DtrmZGWNf8+odHF1QqDjAwnUdybWyn0WzDn8qRxzSLUeD1zKjTvr4dqz0foqIBWhwqruAzR3ICQlv7o" <>
  "DbAeG8J1P13OkNwYgpd/knhD5O4fQKQiSS8bQR7TyewTMWAZUj5Yq+ZM3g6gCPw8NpJLi/ZlaBCT6OHPw1/1dnD2rwQAAA=="

demo_definitions_gzip_base64 =
  "H4sIAAAAAAAC/51ZW2/cNhZ+z68g8uyZSdDdh6yfHDtdeNdOgiRdICgKgZKoGa4lcUpKtmeL/vf9zuFF0tystEDqES/fOTw8d/7x" <>
  "SojXj8o6bdrX/xCv3yx/Wr55fUGjzvS2UFlh2s7KostGq94u36RVxUY1MjsOsa5NLuvMYUXb6cJh+g+MD+CPsu4VbfrwzESEaeud" <>
  "4FEn1PO21oXuMLK1yqm2E7oV3UaJolayVaW4vroX99I+lOapXTJJQLd9XWcb2Za1bteE/YtTggZFZaxwhayldaI1XULFMH06WSnQ" <>
  "KlWnbKOBfyl6bP31N94oc14rrZU7NyLWKKuLCb2vndVbUfTWqrbYCbdrclM7gRVibU2/xTJRmKaR7lJY1fW2FVsFabSdXOPY0o0+" <>
  "wXiTq8BvqQrdSJyDRAVpD2zILYkKQs6MLZUlLj7T4eyjEl7UgicuhVO/92ALw520Hah14m2CsfIpe3RZayzI6P+pkoA+xi/Iy5Q9" <>
  "Lmlb907kxlrzpCyNVrpWuOV1A6YvxFq1IHUhWklMYmu3uxAKO/mb5dBIqzvSjE52wJJrqVtHB2yMUDgyJPOg1FaAIdGp507kyukS" <>
  "0kicBSVZis9XH1e5bB8g1VVhVam7VW1kKyqt6hLQVrHsCHUxbE9HJg5UmVnizY010U+Inz/dflnd4t/dt/+s7q6/rD7c33oCsjF9" <>
  "CwmSyl6KVsEEBJSr6GtsFI12ji660useNzGIWD1q9ZRhFtwTvauyFJNB1rYGGFbjrmWTAwEiBB3SFkmK6QXlT3gBoyjqviRi8U4W" <>
  "uq1MEhaL/YIEdSFIUgtZFMQ67h6amvd+Ogebsod9GEhsNMP3pZ6160BhEUQbzoQj/cmG7lkZmfeBV7iGunZQUMHugc/Ih2Byyssc" <>
  "S5OcCulUZgBAklkG/aYVmbcIxry6X41mIJ5KWVZuXYX7O4Fn1dbYLiuxhIC+8KegT+yzJEqyQu8eIO6njWr33YPMa3UCvTZr3Sbw" <>
  "O/oi1SR0JvESd062LIwE8TUMrKwixwH78geeh+ZdbSsbj8Wfq5uvV4KGhu2kYKrWa51rMlnhNkrBmsl4yOdG3UpUSBUyS+7Edcvg" <>
  "GrwweQiA0V886W5Dprwa7G8VLJ9c5UiOE0z+2PZ2a3AcbB+4F6yGYUo8wbXhyo6D2MhNxsPeaKds+jG4mIp0MQpfyPK/vevIpbnj" <>
  "0CxmGJ9p4PxI4ROX15hZ1PAItfDzws9HVi+9S5LF5qQbPXTt7C1+2YrOiL+JYZRi4tjFL8X7Xtel+Ol6+TY4jJGzpmhO3g2aI70f" <>
  "H0XZaPWk2oO7EMFduKmPcEccA2jAc1/JciOlBfGGiatn8k8j/RyY//W3ZQxI7AvjhD+Kj1FsjeMoNd0+1e4BgZVbOmcKzdrNSjhW" <>
  "ZJFbXPXmLKw1tXcQ+BsvT7ge9wb/8D4CwZddm8X7fQOZAFpVs826jd5mxEu2tQjmdpelZV4rh2WJIGjtWfgEek9zCCaxBoiHVdDB" <>
  "sO6sJaZQfCPdZl8nhdmeSDuIDVMU/da7aGOzvEf4U86lm/mUpklecTpe09kDlgj+a59NENK/TC5GQ8E7n9nfGco1oOgIqaRq2U4h" <>
  "BfSpGusGLxDDAsELTjFTIIGEP2lgSpt6FzwAod2EKRGmovEfeugJIpQUkjiKeBWmXkbEVYH7brekHE6WJQzU+TTQj4sw5tMpUkDT" <>
  "c0ZpGjhRPYm9CSv+yLrdNjm3hEiDB8437XWUvmamogICMbX3ES1ktikjCOOUD0P7+GdYcu6Mcm2VIo0cCoirOOQTw3O7YXUParT1" <>
  "nr9f3oewm/VDKPrQlot+CD+c0pB/iet9lniIN4qxlNdYBOpJcMq8vwQkpNXy30qpkbbGTTFwpfUirBdYf5RchbSl3g+EAZXnJgnA" <>
  "KMs9g6YafYCCHPnMjspoO1aEr0OmHS//zG59dPPtrL1193hkLzL7OXuLY3RRERzsnSZpy5zShIPkIywBBM0flfUeDsoqZUkAresp" <>
  "cqkR3j/9nEhzUTcO1W8PtdaVOgp5h4m/gBdVFipaKC6BovZ+Dso5zJCevox4VGnHAvQ6N0OCGsk8fGBH1Z4aX+YYLS4StOilu+1Q" <>
  "VlrlHbfbR/KTlJ/5+VMgwYLGW8cGVKI49DnBkAD+nR0mJ3JxlpOvI5t8/CwQ3WP8vElbRhPHdzYIDOuQmtyH30d3HZS1ns+3b4ZK" <>
  "lsq9BReKod6lJPhUZQzavDRDyrDxTMeKV9AQSbU0HbscpDInQfaOfkvjLx+A8zX+plxfW98I+Waxl5ONTd9QtutPoZHEKHUyv9Ul" <>
  "9IfcSGnySWrGxZupRK5tx/nk7ddP4jv+W9zfL25uThadl8IgzNgnHdpaL5ClKLyf71BjCQLkYU8n1LovYPnOTnA4lKCfLerE0Dni" <>
  "th704V7W6kL8jMKA/n6Da3Eek3LCT3Qs9wILo6YSN6eGz9nM3MIPyRX/vyWm/K/LVAlBL9tFmB6Ro6Wexf0b8CL0DcKXlEBX3KNA" <>
  "uZXRZZZeJQw1NL2UGIvyCGpujoozdpJOjAAWDLAqtZOxZOcjz1OQUAkuqUirp6UTD6WEUT1jGVWHMUm/IJnCU5WXM08fSTUmp2pi" <>
  "aOAMJEMxJPyS1XZj2tj7HBgYl6e4jG6DsjAR+lFmZA2TaikQHLIVpwb0wFhkabip/Rsq50k/tUM5k4wfq997qFqV+lmzC7UEh0g5" <>
  "xThbsk3bsCEXppGgST/AQYBahCVnySZr2Mp2qgafrz4el+3k7n0HuSs2lEOQqVBnsZS2RLxZFBtJvURcEoFRcJDdvDt52BUZhWZb" <>
  "+soJ2//9/VqEIc8XvObQXlmKG8OdHN+BVanzAWfWt1zxw9kSRmmKftpJOkWZYlZYzFXXpHcaTrTXBx4x+UPwvS7jObn2uRiEOuj9" <>
  "+K5wqJpLyE16VYA1VVh56mDUP8pi/2gc/RaTCx23mTiPYWHDZ/umujXOLVAlo+JPzSiRq+5Jka0nejNYoGrb/8w2pkbcGRpHgbof" <>
  "HpxdfHIibxyeGYjDH6M1ci2BTPAj2/BIUxJBrsyjs1Ot6dcbvm3fijHb3reG4luDbhEI0jtDiXrlR0UQ9SsyxQX9yM3HLgG9nYh1" <>
  "75P2eST4O8r2PV3vnEbPKUYphxly7MguRleP2j+TpST7nGsmu6SnQ4uRWuaqrr3g99LzsyxZtZU7Np8weDyAj2h7C0LqyrTSfnpI" <>
  "ito8j7QvD7wdXYf0Pz9pT6yoinodMzI839jN/LNIeAYLyVCi4PvZfuXqGvW2fyriskN8tuZRc0YYmr4cjIO/OLiIOUzQgfk5L4vj" <>
  "vu3y3vegt5HgUZmTspUj91z5BrvfUVnTCK6mdSFwEBzm/e3dQSdrFm8sg6Py8uK54Hpyjc83i3fv3s0E563D6w99rezojQo186Fy" <>
  "x/7Tae+0T8arx0SfmDLfbpgUneYGKaC1O3wEmiY14TGAi/WzWjR5NlhV+lmVC5PXqC9TKXtJGlvxIwA1CXvqq9JljZaxssPiyRu2" <>
  "9DDf6Uc1hzUM1Fx2JBd1F6qQpEx7Qq1k4ZtBM9GpWxHd6x2fMQDsOdmZeOlF8KBtF2eQnRmLGNDymzH7x7/IOzw+51M0dkBuNLnf" <>
  "bDmPGnvbw/WNUOlNPXa4hwVz+U0buNVMJu7LqqR835VbfTQj5MWwEPZZUq5s7MzEfZ/8EBDoDfshPCf7oQUPzX3HOa5FQ25OehQT" <>
  "8zNRzj/Lv/rz1f8BicVNS9wjAAA="


# ── Encoded DAG executor config (3-arity fn, re-resolved every spawn) ─────────
dag_executor_config_fn_ast =
  quote do
    fn workflow_inputs, _workflow_state, application ->
      # Resolve credentials at runtime; never encode them into the workflow.
      sarvam_cfg =
        case Dash.Repo.get_by(Dash.Integrations.IntegrationSecrets,
               type: "SARVAM_API_CONFIG",
               stub: "DEFAULT"
             ) do
          nil -> raise "Sarvam credentials (SARVAM_API_CONFIG / DEFAULT) not configured"
          secret -> Map.merge(unquote(Macro.escape(sarvam_config)), Jason.decode!(secret.value))
        end
      poll_interval_s = unquote(digitization_poll_interval_seconds)
      max_polls = unquote(digitization_max_polls)
      http_timeout_ms = unquote(digitization_http_timeout_ms)
      download_timeout_ms = unquote(digitization_download_timeout_ms)
      build_version = unquote(workflow_build_version)
      core_model = unquote(core_extraction_model)
      core_temperature = unquote(core_extraction_temperature)
      core_seed = unquote(core_extraction_seed)
      core_stream = unquote(core_extraction_stream)
      core_max_tokens = unquote(core_extraction_max_tokens)
      core_http_timeout_ms = unquote(core_extraction_http_timeout_ms)
      demo_mode = unquote(demo_contract_mode)
      demo_version = unquote(demo_contract_version)
      demo_schema_version = unquote(demo_extraction_schema_version)
      demo_rules_version = unquote(demo_extraction_rules_version)
      demo_definitions_version = unquote(demo_extraction_definitions_version)
      demo_enum_contract_version = unquote(demo_extraction_enum_contract_version)
      demo_schema_expected_sha256 = unquote(demo_schema_sha256)
      demo_rules_expected_sha256 = unquote(demo_rules_sha256)
      demo_enums_expected_sha256 = unquote(demo_enums_sha256)
      demo_definitions_expected_sha256 = unquote(demo_definitions_sha256)
      demo_schema_gzip_b64 = unquote(demo_schema_gzip_base64)
      demo_rules_gzip_b64 = unquote(demo_rules_gzip_base64)
      demo_enums_gzip_b64 = unquote(demo_enums_gzip_base64)
      demo_definitions_gzip_b64 = unquote(demo_definitions_gzip_base64)
      demo_core_filename = unquote(demo_core_extraction_filename)
      demo_audit_filename = unquote(demo_core_audit_filename)
      demo_unparsed_filename = unquote(demo_core_unparsed_filename)
      demo_response_name = unquote(demo_response_schema_name)
      demo_applicants_max = unquote(demo_applicants_max_items)
      demo_deviations_max = unquote(demo_deviations_max_items)
      demo_review_issues_max = unquote(demo_review_issues_max_items)
      demo_root_keys = unquote(demo_expected_root_keys)
      demo_model_call_enabled = unquote(demo_extraction_model_call_enabled)

      api_key = Map.get(sarvam_cfg, "api_key")
      if not is_binary(api_key) or String.trim(api_key) == "" do
        raise "Sarvam credentials (SARVAM_API_CONFIG / DEFAULT) missing api_key"
      end
      submit_url = Map.get(sarvam_cfg, "digitization_submit_url")
      status_url_tpl = Map.get(sarvam_cfg, "digitization_status_url_template")
      download_url_tpl = Map.get(sarvam_cfg, "digitization_download_url_template")
      core_url = Map.get(sarvam_cfg, "core_extraction_url")
      dig_language = Map.get(sarvam_cfg, "language")
      dig_output_format = Map.get(sarvam_cfg, "output_format")
      dig_content_type = Map.get(sarvam_cfg, "content_type")
      dig_auto_orient = Map.get(sarvam_cfg, "auto_orient")

      # ── Logging (never log credentials, PDF/ZIP/Markdown bytes, or PII) ────
      workflow_log = fn step_id, event, details ->
        try do
          detail_str =
            (details || %{})
            |> Enum.map(fn {k, v} -> "#{k}=#{inspect(v)}" end)
            |> Enum.join(" ")

          :logger.info("[cam-pdf-extraction-v2demo] #{step_id} #{event} #{detail_str}")
        rescue
          _ -> :ok
        end
      end

      # ── JSON-safe helpers ──────────────────────────────────────────────────
      now_iso = fn ->
        DateTime.utc_now() |> DateTime.to_iso8601()
      end

      safe_str = fn
        nil -> nil
        v when is_binary(v) -> v
        v when is_atom(v) -> Atom.to_string(v)
        v when is_integer(v) or is_float(v) or is_boolean(v) -> to_string(v)
        v -> inspect(v)
      end

      non_empty? = fn
        v when is_binary(v) -> String.trim(v) != ""
        _ -> false
      end

      # ── Render builders ────────────────────────────────────────────────────
      list_render = fn title, rows ->
        ["list", [title, rows]]
      end

      fail_render = fn title, reason, extra_rows ->
        list_render.(title, [["Status", "Failed"], ["Reason", to_string(reason)] | extra_rows || []])
      end

      render_intake_failed = fn reason, meta ->
        files =
          Enum.map(Map.get(meta || %{}, "cam_attachments") || [], fn a ->
            Map.get(a, "filename") || Map.get(a, "attachment_id") || "—"
          end)

        rows =
          [
            ["Application ID", Map.get(meta || %{}, "application_id") || "—"],
            ["Attachment count", to_string(Map.get(meta || %{}, "attachment_count") || "—")]
          ] ++
            if(files == [], do: [], else: [["Files", inspect(files)]])

        fail_render.("CAM Intake Failed", reason, rows)
      end

      render_cam_ready = fn meta ->
        atts = Map.get(meta, "cam_attachments") || []

        file_rows =
          Enum.flat_map(atts, fn a ->
            seq = Map.get(a, "sequence")
            pf = Map.get(a, "page_from")
            pt = Map.get(a, "page_to")

            range =
              if pf != nil and pt != nil, do: "#{pf}–#{pt}", else: "—"

            [
              ["File #{seq}", Map.get(a, "filename") || "—"],
              ["  page range", range],
              ["  attachment_id", Map.get(a, "attachment_id") || "—"]
            ]
          end)

        list_render.(
          "CAM Ready for Digitization",
          [
            ["Status", "OK"],
            ["Application ID", Map.get(meta, "application_id") || "—"],
            ["Attachment count", to_string(Map.get(meta, "attachment_count") || length(atts))],
            ["Build", build_version]
          ] ++ file_rows
        )
      end

      render_job_submitted = fn meta ->
        list_render.("Sarvam Job Submitted", [
          ["Status", "Submitted"],
          ["Job ID", Map.get(meta, "digitization_job_id") || "—"],
          ["Run ID", Map.get(meta, "digitization_run_id") || "—"],
          ["Provider status", Map.get(meta, "provider_status") || "—"],
          ["Submitted at", Map.get(meta, "submitted_at") || "—"],
          ["Input file count", to_string(Map.get(meta, "input_file_count") || "—")],
          ["Input files", inspect(Map.get(meta, "input_files") || [])]
        ])
      end

      usage_rows = fn usage ->
        usage = usage || %{}

        [
          ["Pages total", to_string(Map.get(usage, "pages_total") || "—")],
          ["Pages processed", to_string(Map.get(usage, "pages_processed") || "—")],
          ["Pages succeeded", to_string(Map.get(usage, "pages_succeeded") || "—")],
          ["Pages failed", to_string(Map.get(usage, "pages_failed") || "—")]
        ]
      end

      render_in_progress = fn meta ->
        list_render.(
          "Digitization In Progress",
          [
            ["Status", "In progress"],
            ["Job ID", Map.get(meta, "digitization_job_id") || "—"],
            ["Run ID", Map.get(meta, "digitization_run_id") || "—"],
            ["Provider status", Map.get(meta, "provider_status") || "—"],
            ["Poll count", to_string(Map.get(meta, "poll_count") || 0)],
            ["Last checked", Map.get(meta, "last_checked_at") || "—"]
          ] ++ usage_rows.(Map.get(meta, "usage"))
        )
      end

      render_partial = fn meta ->
        list_render.(
          "Digitization Partially Completed",
          [
            ["Status", "Partially completed"],
            ["Job ID", Map.get(meta, "digitization_job_id") || "—"],
            ["Run ID", Map.get(meta, "digitization_run_id") || "—"],
            ["Poll count", to_string(Map.get(meta, "poll_count") || 0)]
          ] ++ usage_rows.(Map.get(meta, "usage"))
        )
      end

      render_download_completed = fn meta ->
        title =
          if Map.get(meta, "status") == "partially_completed",
            do: "Digitization Partially Completed",
            else: "Digitization Completed"

        list_render.(
          title,
          [
            ["Status", Map.get(meta, "status") || "—"],
            ["Job ID", Map.get(meta, "digitization_job_id") || "—"],
            ["Run ID", Map.get(meta, "digitization_run_id") || "—"],
            ["Input file count", to_string(Map.get(meta, "input_file_count") || "—")],
            ["Input files", inspect(Map.get(meta, "input_files") || [])],
            ["Output ZIP stored", if(non_empty?.(Map.get(meta, "output_zip_attachment_key")), do: "Yes", else: "No")],
            ["Archive entries", to_string(Map.get(meta, "archive_entry_count") || "—")],
            ["Markdown entries", to_string(Map.get(meta, "markdown_entry_count") || "—")],
            ["manifest.json", if(Map.get(meta, "manifest_present") == true, do: "Yes", else: "No")],
            ["Metadata entries", to_string(Map.get(meta, "metadata_entry_count") || "—")],
            ["Archive inspection", Map.get(meta, "archive_inspection_status") || "—"],
            ["Inventory stored", if(non_empty?.(Map.get(meta, "archive_inventory_attachment_key")), do: "Yes", else: "No")],
            ["MD entry names", inspect(Map.get(meta, "markdown_entry_names") || [])],
            ["Manifest names", inspect(Map.get(meta, "manifest_entry_names") || [])],
            ["Metadata names", inspect(Map.get(meta, "metadata_entry_names") || [])],
            ["Unknown names", inspect(Map.get(meta, "unknown_entry_names") || [])],
            ["Extraction status", Map.get(meta, "archive_extraction_status") || "—"],
            ["Extraction warnings", inspect(Map.get(meta, "archive_extraction_warnings") || [])],
            ["Markdown stored", to_string(length(Map.get(meta, "raw_markdown_parts") || []))],
            ["Manifest stored", to_string(Map.get(meta, "manifest_count") || 0)],
            ["Manifest valid", to_string(Map.get(meta, "manifest_valid"))],
            ["Metadata parsed", to_string(Map.get(meta, "metadata_parsed_count") || "—")],
            ["Metadata invalid", to_string(Map.get(meta, "metadata_invalid_count") || "—")],
            ["Metadata bundle", if(non_empty?.(Map.get(meta, "page_metadata_bundle_attachment_key")), do: "Yes", else: "No")],
            ["Successful original pages", inspect(Map.get(meta, "successful_original_pages") || [])],
            ["Missing original pages", inspect(Map.get(meta, "missing_original_pages") || [])],
            ["Merge status", Map.get(meta, "merge_status") || "—"],
            ["Merge warnings", inspect(Map.get(meta, "merge_warnings") || [])],
            ["Merged Markdown stored", if(non_empty?.(Map.get(meta, "merged_markdown_attachment_key")), do: "Yes", else: "No")],
            ["Merge summary stored", if(non_empty?.(Map.get(meta, "merge_summary_attachment_key")), do: "Yes", else: "No")],
            ["Merged part count", to_string(Map.get(meta, "merged_markdown_part_count") || 0)],
            ["Merged Markdown bytes", to_string(Map.get(meta, "merged_markdown_byte_size") || "—")],
            ["Source part order", inspect(Map.get(meta, "merged_markdown_sources") || [])],
            ["Markdown merged", to_string(Map.get(meta, "markdown_merged") == true)],
            [
              "Cleaning status",
              Map.get(meta, "cleaning_status") || "—"
            ],
            [
              "Cleaning warnings",
              inspect(Map.get(meta, "cleaning_warnings") || [])
            ],
            [
              "Cleaning rules version",
              Map.get(meta, "cleaning_rules_version") || "—"
            ],
            [
              "Cleaned Markdown stored",
              if(non_empty?.(Map.get(meta, "cleaned_markdown_attachment_key")),
                do: "Yes",
                else: "No"
              )
            ],
            [
              "Cleaning summary stored",
              if(non_empty?.(Map.get(meta, "cleaning_summary_attachment_key")),
                do: "Yes",
                else: "No"
              )
            ],
            [
              "Cleaning input bytes",
              to_string(Map.get(meta, "cleaning_input_byte_size") || "—")
            ],
            [
              "Cleaned Markdown bytes",
              to_string(Map.get(meta, "cleaned_markdown_byte_size") || "—")
            ],
            [
              "Cleaning changed",
              if(Map.get(meta, "cleaning_changed") == true, do: "Yes", else: "No")
            ],
            [
              "UTF-8 BOM removed",
              to_string(
                get_in(meta, ["cleaning_transform_counts", "utf8_bom_removed"]) || 0
              )
            ],
            [
              "CRLF normalized",
              to_string(
                get_in(meta, ["cleaning_transform_counts", "crlf_normalized"]) || 0
              )
            ],
            [
              "Lone CR normalized",
              to_string(
                get_in(meta, ["cleaning_transform_counts", "lone_cr_normalized"]) || 0
              )
            ],
            [
              "NUL bytes removed",
              to_string(
                get_in(meta, ["cleaning_transform_counts", "nul_bytes_removed"]) || 0
              )
            ],
            [
              "Markdown inline base64 images removed",
              to_string(
                get_in(
                  meta,
                  ["cleaning_transform_counts", "markdown_inline_base64_images_removed"]
                ) || 0
              )
            ],
            [
              "HTML base64 images removed",
              to_string(
                get_in(meta, ["cleaning_transform_counts", "html_base64_images_removed"]) ||
                  0
              )
            ],
            [
              "Markdown-reference base64 images removed",
              to_string(
                get_in(
                  meta,
                  [
                    "cleaning_transform_counts",
                    "markdown_reference_base64_images_removed"
                  ]
                ) || 0
              )
            ],
            [
              "Final newline added",
              to_string(
                get_in(meta, ["cleaning_transform_counts", "final_newline_added"]) || 0
              )
            ],
            [
              "Part boundaries preserved",
              case Map.get(meta, "cleaning_part_boundaries_preserved") do
                true -> "Yes"
                false -> "No"
                _ -> "Not checked"
              end
            ],
            [
              "Markdown cleaned",
              if(Map.get(meta, "markdown_cleaned") == true, do: "Yes", else: "No")
            ],
            ["105B extraction", "Runs in next workflow step"],
            ["Downloaded at", Map.get(meta, "downloaded_at") || "—"]
          ] ++ usage_rows.(Map.get(meta, "usage"))
        )
      end

      core_extraction_defaults = %{
        "core_extraction_status" => "not_started",
        "core_extraction_warnings" => [],
        "core_extraction_failure_type" => nil,
        "pre_call_check_status" => "not_started",
        "pre_call_check_warnings" => [],
        "core_extraction_model" => "sarvam-105b",
        "core_extraction_provider_model" => nil,
        "core_extraction_provider_response_id" => nil,
        "demo_contract_mode" => demo_mode,
        "core_extraction_schema_version" => demo_schema_version,
        "core_extraction_rules_version" => demo_rules_version,
        "core_extraction_definitions_version" => demo_definitions_version,
        "core_extraction_enum_contract_version" => demo_enum_contract_version,
        "digitization_status" => nil,
        "missing_original_pages" => [],
        "missing_original_pages_count" => 0,
        "model_call_enabled" => true,
        "model_call_checkpointed" => false,
        "model_call_attempted" => false,
        "model_call_count" => 0,
        "model_call_started_at" => nil,
        "model_call_completed_at" => nil,
        "model_call_duration_ms" => nil,
        "core_extraction_input_attachment_key" => nil,
        "core_extraction_input_byte_size" => nil,
        "core_extraction_input_sha256" => nil,
        "core_extraction_request_payload_constructed" => false,
        "core_extraction_request_payload_json_encodable" => false,
        "core_extraction_request_payload_sha256" => nil,
        "core_extraction_http_status" => nil,
        "core_extraction_finish_reason" => nil,
        "core_extraction_usage" => %{},
        "core_extraction_response_received" => false,
        "core_extraction_response_content_present" => false,
        "core_extraction_response_content_byte_size" => nil,
        "core_extraction_response_content_sha256" => nil,
        "core_extraction_json_parsed" => false,
        "core_extraction_root_shape_valid" => false,
        "core_extraction_missing_root_keys" => [],
        "core_extraction_unexpected_root_keys" => [],
        "core_extraction_handoff_audit_attachment_key" => nil,
        "core_extraction_attachment_key" => nil,
        "core_extraction_attachment_map" => %{},
        "core_extraction_audit_attachment_key" => nil,
        "core_extraction_unparsed_attachment_key" => nil,
        "core_extraction_completed" => false,
        "dash_fields_updated" => false,
        "application_artifact_publish_status" => "not_started",
        "application_artifact_publish_failure_type" => nil,
        "application_artifact_published_count" => 0,
        "application_artifacts_visible_in_overview" => false
      }

      render_core_extraction = fn result ->
        usage = Map.get(result, "core_extraction_usage") || %{}
        status = Map.get(result, "core_extraction_status") || "not_started"
        warnings = Map.get(result, "core_extraction_warnings") || []
        publish_status =
          Map.get(result, "application_artifact_publish_status") || "not_started"
        publish_visible =
          Map.get(result, "application_artifacts_visible_in_overview") == true
        publish_count =
          Map.get(result, "application_artifact_published_count") || 0

        publish_status_label =
          case publish_status do
            "completed" -> "Completed"
            "failed" -> "Failed"
            "not_started" -> "Not started"
            _ -> "—"
          end

        rows = [
          ["Status", status],
          ["Build", build_version],
          ["Contract mode", Map.get(result, "demo_contract_mode") || demo_mode],
          ["Digitization status", Map.get(result, "digitization_status") || "—"],
          [
            "Missing source-page count",
            to_string(Map.get(result, "missing_original_pages_count") || 0)
          ],
          ["Warnings", if(warnings == [], do: "None", else: Enum.join(warnings, ", "))],
          ["Failure code", Map.get(result, "core_extraction_failure_type") || "—"],
          ["Input", "cam_cleaned.md"],
          ["Pre-call checks", Map.get(result, "pre_call_check_status") || "not_started"],
          ["Model", Map.get(result, "core_extraction_model") || core_model],
          [
            "Model call checkpointed",
            if(Map.get(result, "model_call_checkpointed") == true, do: "Yes", else: "No")
          ],
          [
            "Model call attempted",
            if(Map.get(result, "model_call_attempted") == true, do: "Yes", else: "No")
          ],
          ["Model call count", to_string(Map.get(result, "model_call_count") || 0)],
          ["HTTP status", to_string(Map.get(result, "core_extraction_http_status") || "—")],
          ["Finish reason", Map.get(result, "core_extraction_finish_reason") || "—"],
          ["Prompt tokens", to_string(Map.get(usage, "prompt_tokens") || "—")],
          ["Completion tokens", to_string(Map.get(usage, "completion_tokens") || "—")],
          ["Total tokens", to_string(Map.get(usage, "total_tokens") || "—")],
          [
            "JSON parsed",
            if(Map.get(result, "core_extraction_json_parsed") == true, do: "Yes", else: "No")
          ],
          [
            "Root shape valid",
            if(Map.get(result, "core_extraction_root_shape_valid") == true,
              do: "Yes",
              else: "No"
            )
          ],
          [
            "Core extraction JSON stored",
            if(non_empty?.(Map.get(result, "core_extraction_attachment_key")),
              do: "Yes",
              else: "No"
            )
          ],
          [
            "Extraction audit stored",
            if(non_empty?.(Map.get(result, "core_extraction_audit_attachment_key")),
              do: "Yes",
              else: "No"
            )
          ],
          [
            "Unparsed response stored",
            if(non_empty?.(Map.get(result, "core_extraction_unparsed_attachment_key")),
              do: "Yes",
              else: "No"
            )
          ],
          [
            "Application response files",
            if(publish_visible, do: "Published", else: "Not published")
          ],
          ["Files published to Overview", to_string(publish_count)],
          ["Application attachment publishing", publish_status_label],
          [
            "Schema version",
            Map.get(result, "core_extraction_schema_version") || demo_schema_version
          ],
          [
            "Rules version",
            Map.get(result, "core_extraction_rules_version") || demo_rules_version
          ],
          [
            "Definitions version",
            Map.get(result, "core_extraction_definitions_version") || demo_definitions_version
          ],
          [
            "Enum contract version",
            Map.get(result, "core_extraction_enum_contract_version") ||
              demo_enum_contract_version
          ],
          [
            "Retry",
            if(status == "failed", do: "Fresh workflow run required", else: "Not required")
          ],
          ["Dash fields updated", "No"]
        ]

        list_render.("Starter Demo Core CAM Extraction — Sarvam 105B", rows)
      end

      render_population = fn result ->
        warnings = Map.get(result, "warnings") || []
        validation_summary = Map.get(result, "validation_summary") || %{}
        validation_issues = Map.get(validation_summary, "issues") || []

        population_list =
          list_render.("Build 3C.1 — CAM KYC / CIR / Banking Population", [
            ["Status", Map.get(result, "status") || "not_started"],
            ["Source applicants", to_string(Map.get(result, "source_applicant_count") || 0)],
            ["Dash sole props", to_string(Map.get(result, "dash_sole_proprietorship_count") || 0)],
            ["Matched borrowers", to_string(Map.get(result, "matched_borrower_count") || 0)],
            ["Created borrowers", to_string(Map.get(result, "created_borrower_count") || 0)],
            ["Updated borrowers", to_string(Map.get(result, "updated_borrower_count") || 0)],
            ["Create failures", to_string(Map.get(result, "create_failed_count") || 0)],
            ["Section records created", to_string(Map.get(result, "section_created_count") || 0)],
            ["Section records updated", to_string(Map.get(result, "section_updated_count") || 0)],
            ["Section write failures", to_string((Map.get(result, "section_create_failed_count") || 0) + (Map.get(result, "section_update_failed_count") || 0))],
            ["Sections touched", case Map.get(result, "sections_touched") || [] do [] -> "None"; sections -> Enum.join(sections, ", ") end],
            ["Fields written", to_string(Map.get(result, "fields_written_count") || 0)],
            ["Fields overwritten", to_string(Map.get(result, "fields_overwritten_count") || 0)],
            ["Fields already equal", to_string(Map.get(result, "fields_noop_count") || 0)],
            ["Unresolved matches", to_string(Map.get(result, "unresolved_match_count") || 0)],
            ["Ambiguous matches", to_string(Map.get(result, "ambiguous_match_count") || 0)],
            ["Validation issues", to_string(Map.get(result, "validation_issue_count") || 0)],
            [
              "Review-required issues",
              to_string(Map.get(result, "validation_review_required_count") || 0)
            ],
            [
              "Validation summary persisted",
              Map.get(result, "validation_summary_persist_status") || "not_started"
            ],
            ["Dash fields updated", if(Map.get(result, "dash_fields_updated") == true, do: "Yes", else: "No")],
            ["Warnings", if(warnings == [], do: "None", else: Enum.join(warnings, ", "))],
            ["Failure code", Map.get(result, "failure_type") || "—"]
          ])

        global_issues =
          Enum.filter(validation_issues, fn issue -> Map.get(issue, "scope") == "application" end)

        borrower_issues =
          validation_issues
          |> Enum.filter(fn issue ->
            Map.get(issue, "entity_type") == "sole_proprietorship" and
              Map.get(issue, "scope") != "application" and
              Map.get(issue, "section") == "borrower_info"
          end)
          |> Enum.group_by(fn issue ->
            Map.get(issue, "entity_id") ||
              Map.get(issue, "entity_name") ||
              "source-#{Map.get(issue, "source_sequence") || 0}"
          end)

        # NOTE: list_render is a two-column key/value component. The previous
        # 3-column rows rendered only the title and produced an empty body.
        # Keep workflow-step validation as a compact summary; the richer table
        # belongs in the respective UDC AST.
        global_ast =
          if global_issues == [] do
            []
          else
            rows =
              global_issues
              |> Enum.with_index(1)
              |> Enum.flat_map(fn {issue, idx} ->
                [
                  ["Review item #{idx}", Map.get(issue, "field_label") || Map.get(issue, "code") || "CAM validation"],
                  ["CAM value / context #{idx}", safe_str.(Map.get(issue, "source_value")) || "—"],
                  ["Checker action #{idx}", Map.get(issue, "message") || "Review required"]
                ]
              end)

            [list_render.("CAM Validation — Application", rows)]
          end

        borrower_ast =
          borrower_issues
          |> Enum.sort_by(fn {_key, issues} ->
            first = List.first(issues) || %{}
            {Map.get(first, "source_sequence") || 999, Map.get(first, "entity_name") || ""}
          end)
          |> Enum.map(fn {_key, issues} ->
            first = List.first(issues) || %{}
            name = Map.get(first, "entity_name") || "Borrower"

            rows =
              issues
              |> Enum.with_index(1)
              |> Enum.flat_map(fn {issue, idx} ->
                [
                  ["Field #{idx}", Map.get(issue, "field_label") || Map.get(issue, "field") || "Borrower record"],
                  ["CAM value #{idx}", safe_str.(Map.get(issue, "source_value")) || "—"],
                  [
                    "Status / checker action #{idx}",
                    "Review required — " <> (Map.get(issue, "message") || "Review extracted value")
                  ]
                ]
              end)

            list_render.("CAM Validation — #{name} — Borrower Info", rows)
          end)

        ["rows", [population_list] ++ global_ast ++ borrower_ast]
      end

      render_complete = fn summary ->
        core_status = Map.get(summary, "core_extraction_status") || "failed"
        usage = Map.get(summary, "core_extraction_usage") || %{}
        warnings = Map.get(summary, "core_extraction_warnings") || []
        population_warnings = Map.get(summary, "dash_population_warnings") || []
        title =
          case core_status do
            "completed" -> "Starter Demo CAM Extraction Completed"
            "completed_with_warnings" ->
              "Starter Demo CAM Extraction Completed with Warnings"
            _ -> "Starter Demo CAM Processing Completed — Extraction Failed"
          end

        list =
          list_render.(title, [
            ["Digitization status", Map.get(summary, "digitization_status") || "—"],
            [
              "Missing source-page count",
              to_string(Map.get(summary, "missing_original_pages_count") || 0)
            ],
            ["ZIP stored", if(Map.get(summary, "output_zip_stored") == true, do: "Yes", else: "No")],
            ["Archive extraction status", Map.get(summary, "archive_extraction_status") || "—"],
            ["Merge status", Map.get(summary, "merge_status") || "—"],
            ["Cleaning status", Map.get(summary, "cleaning_status") || "—"],
            ["Cleaned Markdown stored", if(non_empty?.(Map.get(summary, "cleaned_markdown_attachment_key")), do: "Yes", else: "No")],
            ["Core extraction status", core_status],
            ["Core extraction warnings", if(warnings == [], do: "None", else: Enum.join(warnings, ", "))],
            ["Core extraction failure code", Map.get(summary, "core_extraction_failure_type") || "—"],
            ["Contract mode", Map.get(summary, "demo_contract_mode") || demo_mode],
            ["Schema version", Map.get(summary, "core_extraction_schema_version") || demo_schema_version],
            ["Rules version", Map.get(summary, "core_extraction_rules_version") || demo_rules_version],
            ["Definitions version", Map.get(summary, "core_extraction_definitions_version") || demo_definitions_version],
            ["Enum contract version", Map.get(summary, "core_extraction_enum_contract_version") || demo_enum_contract_version],
            ["Pre-call checks", Map.get(summary, "pre_call_check_status") || "not_started"],
            ["105B model", core_model],
            ["Model call checkpointed", if(Map.get(summary, "model_call_checkpointed") == true, do: "Yes", else: "No")],
            ["Model call attempted", if(Map.get(summary, "model_call_attempted") == true, do: "Yes", else: "No")],
            ["Model call count", to_string(Map.get(summary, "model_call_count") || 0)],
            ["HTTP status", to_string(Map.get(summary, "core_extraction_http_status") || "—")],
            ["Finish reason", Map.get(summary, "core_extraction_finish_reason") || "—"],
            ["Prompt tokens", to_string(Map.get(usage, "prompt_tokens") || "—")],
            ["Completion tokens", to_string(Map.get(usage, "completion_tokens") || "—")],
            ["Total tokens", to_string(Map.get(usage, "total_tokens") || "—")],
            ["JSON parsed", if(Map.get(summary, "core_extraction_json_parsed") == true, do: "Yes", else: "No")],
            ["Root shape valid", if(Map.get(summary, "core_extraction_root_shape_valid") == true, do: "Yes", else: "No")],
            ["Core CAM JSON stored", if(non_empty?.(Map.get(summary, "core_extraction_attachment_key")), do: "Yes", else: "No")],
            ["Extraction audit stored", if(non_empty?.(Map.get(summary, "core_extraction_audit_attachment_key")), do: "Yes", else: "No")],
            ["Unparsed response stored", if(non_empty?.(Map.get(summary, "core_extraction_unparsed_attachment_key")), do: "Yes", else: "No")],
            [
              "Application response files",
              if(Map.get(summary, "application_artifacts_visible_in_overview") == true,
                do: "Published",
                else: "Not published"
              )
            ],
            [
              "Files published to Overview",
              to_string(Map.get(summary, "application_artifact_published_count") || 0)
            ],
            ["Dash population status", Map.get(summary, "dash_population_status") || "not_started"],
            ["Borrowers matched", to_string(Map.get(summary, "dash_population_matched_borrower_count") || 0)],
            ["Borrowers created", to_string(Map.get(summary, "dash_population_created_borrower_count") || 0)],
            ["Borrowers updated", to_string(Map.get(summary, "dash_population_updated_borrower_count") || 0)],
            ["Borrower fields written", to_string(Map.get(summary, "dash_population_fields_written_count") || 0)],
            ["Borrower fields overwritten", to_string(Map.get(summary, "dash_population_fields_overwritten_count") || 0)],
            ["Unresolved borrower matches", to_string(Map.get(summary, "dash_population_unresolved_match_count") || 0)],
            ["Ambiguous borrower matches", to_string(Map.get(summary, "dash_population_ambiguous_match_count") || 0)],
            ["Dash population warnings", if(population_warnings == [], do: "None", else: Enum.join(population_warnings, ", "))],
            ["CAM validation issues", to_string(Map.get(summary, "dash_validation_issue_count") || 0)],
            ["CAM review-required issues", to_string(Map.get(summary, "dash_validation_review_required_count") || 0)],
            ["Validation summary persisted", Map.get(summary, "dash_validation_summary_persist_status") || "not_started"],
            ["Dash fields updated", if(Map.get(summary, "dash_fields_updated") == true, do: "Yes", else: "No")]
          ])

        [
          "rows",
          [
            list,
            [
              "text",
              "The original CAM PDF remains the source of truth. Build 2B.2 preserves the raw digitization artifacts and produces a separate deterministically cleaned Markdown artifact. Starter Demo sends the complete cleaned artifact to Sarvam 105B exactly once using the reduced demo CAM contract (starter_demo_core_v0.3.0). Build 3C.1 then performs deterministic Dash population: it matches or creates sole-proprietorship borrowers, fills supported blank borrower fields, and conservatively creates or updates supported Business Info, Loan Requirement, Sanction Details, Property Info, PAN KYC, Credit Info, Existing Loans and Bank Account records. Existing nonblank Dash values are preserved when they conflict with CAM values and are surfaced for checker review. Aadhaar remains out of scope, ambiguous child-record matches are not guessed, and obligation_considered is not automatically mapped to the Dash FOIR flag until that flag semantics are confirmed. Structured CAM validation issues are persisted by application/entity/section/field and rendered in the relevant checker AST. completed_with_warnings requires checker review."
            ]
          ]
        ]
      end

      # ── Application / attachment helpers ───────────────────────────────────
      get_application_id = fn inputs, app ->
        Map.get(inputs, "application_id") ||
          Map.get(inputs, :application_id) ||
          (app && Map.get(app, :id)) ||
          (app && Map.get(app, "id"))
      end

      load_application = fn application_id, ctx_app ->
        cond do
          ctx_app && to_string(Map.get(ctx_app, :id) || Map.get(ctx_app, "id")) ==
                       to_string(application_id) ->
            {:ok, ctx_app}

          application_id in [nil, ""] ->
            {:error, "missing_application_id"}

          true ->
            try do
              case Dash.Automation.ExecutorUtils.get_application_details(application_id) do
                {:ok, app} ->
                  {:ok, app}

                {:error, msg} ->
                  {:error, safe_str.(msg)}

                other ->
                  # Fallback path when the helper is unavailable / unexpected shape
                  try do
                    {:ok, Dash.Applications.get_application!(application_id)}
                  rescue
                    e -> {:error, safe_str.(Exception.message(e)) <> " (also: #{inspect(other)})"}
                  end
              end
            rescue
              _ ->
                try do
                  {:ok, Dash.Applications.get_application!(application_id)}
                rescue
                  e -> {:error, safe_str.(Exception.message(e))}
                end
            end
        end
      end

      load_fresh_application = fn application_id, preloads ->
        try do
          app = Dash.Applications.get_application!(application_id)

          loaded =
            case preloads do
              nil -> app
              [] -> app
              value -> Dash.Repo.preload(app, value)
            end

          {:ok, loaded}
        rescue
          e -> {:error, safe_str.(Exception.message(e))}
        catch
          kind, reason -> {:error, safe_str.({kind, reason})}
        end
      end

      attachments_map = fn app ->
        Map.get(app, :attachments) || Map.get(app, "attachments") || %{}
      end

      # Exact key lookup only — no filename scan, no multipick fallback.
      resolve_attachment = fn app, attachment_id ->
        atts = attachments_map.(app)
        id = to_string(attachment_id || "")

        cond do
          id == "" ->
            {:error, "missing_attachment_id"}

          Map.has_key?(atts, id) ->
            {:ok, id, Map.get(atts, id)}

          Map.has_key?(atts, attachment_id) ->
            key = attachment_id
            {:ok, to_string(key), Map.get(atts, key)}

          true ->
            # Also try atom key when the map was not string-keyed after load
            atom_key =
              try do
                String.to_existing_atom(id)
              rescue
                _ -> nil
              end

            if atom_key && Map.has_key?(atts, atom_key) do
              {:ok, id, Map.get(atts, atom_key)}
            else
              {:error, "attachment_not_found"}
            end
        end
      end

      file_info_field = fn info, key ->
        info = info || %{}
        atom_key =
          try do
            String.to_existing_atom(to_string(key))
          rescue
            _ -> nil
          end

        Map.get(info, key) ||
          Map.get(info, to_string(key)) ||
          (atom_key && Map.get(info, atom_key))
      end

      is_pdf? = fn info ->
        ct = String.downcase(to_string(file_info_field.(info, "content_type") || ""))
        name = String.downcase(to_string(file_info_field.(info, "client_name") || ""))
        String.contains?(ct, "pdf") or String.ends_with?(name, ".pdf")
      end

      # ── FileUtils + HTTP ───────────────────────────────────────────────────
      file_utils = Dash.Integrations.Utils.FileUtils

      auth_headers = fn ->
        [{"api-subscription-key", api_key}, {"accept", "application/json"}]
      end

      # Rebuild a Finch.Response so upload_response_attachment can store bytes.
      rebuild_response = fn status, body, content_type, client_name ->
        body = body || ""
        headers = [
          {"content-type", content_type || "application/octet-stream"},
          {"content-length", Integer.to_string(byte_size(body))}
        ]

        headers =
          if non_empty?.(client_name) do
            [{"content-disposition", "attachment; filename=\"#{client_name}\""} | headers]
          else
            headers
          end

        %Finch.Response{status: status || 200, headers: headers, body: body}
      end

      store_bytes_attachment = fn bytes, content_type, client_name ->
        try do
          resp = rebuild_response.(200, bytes, content_type, client_name)

          case file_utils.upload_response_attachment(resp, client_name) do
            map when is_map(map) and map_size(map) > 0 ->
              {:ok, map}

            other ->
              # Some builds take only the response
              case file_utils.upload_response_attachment(resp) do
                map when is_map(map) and map_size(map) > 0 -> {:ok, map}
                _ -> {:error, "upload_response_attachment unexpected: #{inspect(other)}"}
              end
          end
        rescue
          e -> {:error, safe_str.(Exception.message(e))}
        end
      end

      store_json_attachment = fn data, client_name ->
        case Jason.encode(data) do
          {:ok, body} -> store_bytes_attachment.(body, "application/json", client_name)
          {:error, err} -> {:error, "json_encode_failed: #{inspect(err)}"}
        end
      end

      first_attachment_key = fn
        map when is_map(map) and map_size(map) > 0 ->
          map |> Map.keys() |> List.first() |> to_string()

        _ ->
          nil
      end

      # Active starter-demo contract loader: decode, validate shape/version, and verify hashes.
      load_demo_contract_assets = fn ->
        try do
          decode_gzip = fn encoded ->
            with {:ok, compressed} <- Base.decode64(encoded),
                 decoded when is_binary(decoded) <- :zlib.gunzip(compressed) do
              {:ok, decoded}
            else
              _ -> {:error, :invalid_asset}
            end
          end

          sha256 = fn bytes ->
            :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)
          end

          with {:ok, schema_bytes} <- decode_gzip.(demo_schema_gzip_b64),
               {:ok, rules_bytes} <- decode_gzip.(demo_rules_gzip_b64),
               {:ok, enums_bytes} <- decode_gzip.(demo_enums_gzip_b64),
               {:ok, definitions_bytes} <- decode_gzip.(demo_definitions_gzip_b64),
               {:ok, schema_map} <- Jason.decode(schema_bytes),
               {:ok, enums_map} <- Jason.decode(enums_bytes),
               {:ok, definitions_map} <- Jason.decode(definitions_bytes),
               true <- is_map(schema_map),
               "object" <- Map.get(schema_map, "type"),
               properties when is_map(properties) <- Map.get(schema_map, "properties"),
               required when is_list(required) and required != [] <-
                 Map.get(schema_map, "required"),
               true <-
                 get_in(schema_map, ["properties", "schema_version", "const"]) ==
                   demo_schema_version,
               true <- Enum.all?(demo_root_keys, &(&1 in Map.keys(properties))),
               true <- Enum.all?(demo_root_keys, &(&1 in required)),
               true <- Map.get(enums_map, "schema_version") == demo_schema_version,
               true <- Map.get(enums_map, "version") == demo_version,
               true <- Map.get(definitions_map, "schema_version") == demo_schema_version,
               true <- Map.get(definitions_map, "version") == demo_version,
               true <- String.valid?(rules_bytes),
               true <-
                 String.contains?(
                   rules_bytes,
                   "CAM DEMO CORE EXTRACTION RULES v#{demo_rules_version}"
                 ),
               schema_sha256 <- sha256.(schema_bytes),
               rules_sha256 <- sha256.(rules_bytes),
               enums_sha256 <- sha256.(enums_bytes),
               definitions_sha256 <- sha256.(definitions_bytes),
               true <- schema_sha256 == demo_schema_expected_sha256,
               true <- rules_sha256 == demo_rules_expected_sha256,
               true <- enums_sha256 == demo_enums_expected_sha256,
               true <- definitions_sha256 == demo_definitions_expected_sha256 do
            {:ok,
             %{
               "schema_bytes" => schema_bytes,
               "schema_map" => schema_map,
               "schema_sha256" => schema_sha256,
               "rules_bytes" => rules_bytes,
               "rules_sha256" => rules_sha256,
               "enums_bytes" => enums_bytes,
               "enums_sha256" => enums_sha256,
               "definitions_bytes" => definitions_bytes,
               "definitions_sha256" => definitions_sha256
             }}
          else
            _ -> {:error, :invalid_asset}
          end
        rescue
          _ -> {:error, :invalid_asset}
        catch
          _, _ -> {:error, :invalid_asset}
        end
      end


      # ── Build 2B.2: deterministic Markdown cleaning (rules 1.0.0) ──────────
      cleaning_rules_version = "1.0.0"

      zero_transform_counts = %{
        "utf8_bom_removed" => 0,
        "crlf_normalized" => 0,
        "lone_cr_normalized" => 0,
        "nul_bytes_removed" => 0,
        "markdown_inline_base64_images_removed" => 0,
        "html_base64_images_removed" => 0,
        "markdown_reference_base64_images_removed" => 0,
        "final_newline_added" => 0
      }

      count_binary_occurrences = fn bin, needle ->
        needle_size = byte_size(needle)

        if needle_size == 0 do
          0
        else
          do_count = fn
            do_count, <<>>, acc ->
              acc

            do_count, rest, acc ->
              case :binary.match(rest, needle) do
                {pos, ^needle_size} ->
                  <<_::binary-size(pos), _::binary-size(needle_size), more::binary>> = rest
                  do_count.(do_count, more, acc + 1)

                :nomatch ->
                  acc
              end
          end

          do_count.(do_count, bin, 0)
        end
      end

      # Allowlisted data:image/...;base64,payload (no unbounded greedy).
      # Payload may include CR/LF for multi-line base64 inside () or quotes.
      # Reference definitions are hard-bounded to a single line (no newlines in payload).
      data_image_uri_body =
        "data:image/[A-Za-z0-9.+-]+(?:;[A-Za-z0-9._=-]+)*;base64,[A-Za-z0-9+/=\\r\\n]*"

      data_image_uri_body_oneline =
        "data:image/[A-Za-z0-9.+-]+(?:;[A-Za-z0-9._=-]+)*;base64,[A-Za-z0-9+/=]*"

      re_md_inline =
        Regex.compile!(
          "!\\[[^\\]]*\\]\\(" <> data_image_uri_body <> "\\)"
        )

      re_md_ref =
        Regex.compile!(
          "^\\[[^\\]]+\\]:\\s*" <> data_image_uri_body_oneline <> "[ \\t]*$",
          [:multiline]
        )

      re_img_tag = Regex.compile!("<img\\b[^>]*>", [:caseless])

      re_img_src_data =
        Regex.compile!(
          "\\bsrc\\s*=\\s*([\"'])(" <> data_image_uri_body <> ")\\1",
          [:caseless]
        )

      marker_md_inline = "<!-- CAM_EMBEDDED_IMAGE_REMOVED format: markdown-inline -->"
      marker_html_img = "<!-- CAM_EMBEDDED_IMAGE_REMOVED format: html-img -->"
      marker_md_ref = "<!-- CAM_EMBEDDED_IMAGE_REMOVED format: markdown-reference -->"

      clean_markdown = fn merged_bin ->
        try do
          cond do
            not is_binary(merged_bin) ->
              {:error, "CLEANING_INVALID_UTF8"}

            not String.valid?(merged_bin) ->
              {:error, "CLEANING_INVALID_UTF8"}

            true ->
              input_byte_size = byte_size(merged_bin)

              # R1 — leading UTF-8 BOM only
              {bin1, bom_n} =
                case merged_bin do
                  <<0xEF, 0xBB, 0xBF, rest::binary>> -> {rest, 1}
                  other -> {other, 0}
                end

              # R2 — line endings
              crlf_n = count_binary_occurrences.(bin1, "\r\n")
              bin2 = :binary.replace(bin1, "\r\n", "\n", [:global])
              lone_cr_n = count_binary_occurrences.(bin2, "\r")
              bin3 = :binary.replace(bin2, "\r", "\n", [:global])

              # R3 — NUL bytes only
              nul_n = count_binary_occurrences.(bin3, <<0>>)
              bin4 = :binary.replace(bin3, <<0>>, <<>>, [:global])

              # R4a — Markdown inline base64 images
              md_inline_n = length(Regex.scan(re_md_inline, bin4))
              bin5 = Regex.replace(re_md_inline, bin4, marker_md_inline)

              # R4b — HTML img two-stage: bounded tag, then src check
              html_n =
                re_img_tag
                |> Regex.scan(bin5)
                |> Enum.count(fn
                  [tag] -> Regex.match?(re_img_src_data, tag)
                  _ -> false
                end)

              bin6 =
                Regex.replace(re_img_tag, bin5, fn tag ->
                  if Regex.match?(re_img_src_data, tag) do
                    marker_html_img
                  else
                    tag
                  end
                end)

              # R4c — Markdown reference definitions
              md_ref_n = length(Regex.scan(re_md_ref, bin6))
              bin7 = Regex.replace(re_md_ref, bin6, marker_md_ref)

              # R5 — final newline
              {cleaned_bin, final_nl} =
                cond do
                  byte_size(bin7) == 0 ->
                    {bin7, 0}

                  String.ends_with?(bin7, "\n") ->
                    {bin7, 0}

                  true ->
                    {bin7 <> "\n", 1}
                end

              transform_counts = %{
                "utf8_bom_removed" => bom_n,
                "crlf_normalized" => crlf_n,
                "lone_cr_normalized" => lone_cr_n,
                "nul_bytes_removed" => nul_n,
                "markdown_inline_base64_images_removed" => md_inline_n,
                "html_base64_images_removed" => html_n,
                "markdown_reference_base64_images_removed" => md_ref_n,
                "final_newline_added" => final_nl
              }

              {:ok, cleaned_bin,
               %{
                 "cleaning_rules_version" => cleaning_rules_version,
                 "input_byte_size" => input_byte_size,
                 "output_byte_size" => byte_size(cleaned_bin),
                 "changed" => cleaned_bin != merged_bin,
                 "transform_counts" => transform_counts
               }}
          end
        rescue
          e ->
            _ = e
            {:error, "CLEANING_PROCESSING_FAILED"}
        catch
          _kind, _reason ->
            {:error, "CLEANING_PROCESSING_FAILED"}
        end
      end

      merge_att_maps = fn maps ->
        Enum.reduce(maps, %{}, fn
          map, acc when is_map(map) -> Map.merge(acc, map)
          _, acc -> acc
        end)
      end

      # ── Application Overview artifact publish (Option A, devel) ─────────
      # Success artifacts only: reuse core + audit descriptors.
      # Direct application.attachments merge; non-terminal publish failures.
      # No ExecutorUtils("application"), no fallback targets, no audit rewrite.

      publish_application_attachments = fn application_id, new_files ->
        try do
          cond do
            application_id in [nil, ""] ->
              {:error, "APPLICATION_ARTIFACT_PUBLISH_MISSING_APPLICATION_ID"}

            not is_map(new_files) or map_size(new_files) == 0 ->
              {:ok, 0}

            true ->
              application = Dash.Applications.get_application!(application_id)

              existing_attachments =
                case Map.get(application, :attachments) do
                  nil -> %{}
                  attachments when is_map(attachments) -> attachments
                  _ -> :invalid
                end

              case existing_attachments do
                :invalid ->
                  {:error, "APPLICATION_ARTIFACT_PUBLISH_ATTACHMENTS_INVALID"}

                existing when is_map(existing) ->
                  merge_result =
                    Enum.reduce_while(Map.to_list(new_files), {:ok, existing, false}, fn {raw_key,
                                                                                         desc},
                                                                                        {:ok, acc,
                                                                                         need_write} ->
                      key = to_string(raw_key)

                      existing_desc =
                        Map.get(existing, key) ||
                          Map.get(existing, raw_key) ||
                          Map.get(acc, key)

                      cond do
                        is_nil(existing_desc) ->
                          {:cont, {:ok, Map.put(acc, key, desc), true}}

                        existing_desc == desc ->
                          {:cont, {:ok, acc, need_write}}

                        true ->
                          {:halt, {:error, "APPLICATION_ARTIFACT_PUBLISH_KEY_CONFLICT"}}
                      end
                    end)

                  case merge_result do
                    {:error, code} ->
                      {:error, code}

                    {:ok, _merged, false} ->
                      {:ok, map_size(new_files)}

                    {:ok, merged, true} ->
                      changeset =
                        Ecto.Changeset.change(application, %{attachments: merged})

                      case Dash.Repo.update(changeset) do
                        {:ok, _} ->
                          {:ok, map_size(new_files)}

                        {:error, _} ->
                          {:error, "APPLICATION_ARTIFACT_PUBLISH_FAILED"}

                        _ ->
                          {:error, "APPLICATION_ARTIFACT_PUBLISH_FAILED"}
                      end
                  end
              end
          end
        rescue
          _ ->
            {:error, "APPLICATION_ARTIFACT_PUBLISH_APPLICATION_LOAD_FAILED"}
        catch
          _, _ ->
            {:error, "APPLICATION_ARTIFACT_PUBLISH_FAILED"}
        end
      end

      extract_download_urls = fn raw ->
        cond do
          is_list(raw) ->
            Enum.flat_map(raw, fn
              url when is_binary(url) ->
                [url]

              {url, _name} when is_binary(url) ->
                [url]

              {url, _name, _} when is_binary(url) ->
                [url]

              map when is_map(map) ->
                url =
                  Map.get(map, "url") || Map.get(map, :url) || Map.get(map, "file_url") ||
                    Map.get(map, :file_url) || Map.get(map, "download_url") ||
                    Map.get(map, :download_url)

                if is_binary(url), do: [url], else: []

              _ ->
                []
            end)

          is_map(raw) ->
            raw
            |> Map.values()
            |> Enum.flat_map(fn
              url when is_binary(url) ->
                [url]

              map when is_map(map) ->
                url =
                  Map.get(map, "url") || Map.get(map, :url) || Map.get(map, "file_url") ||
                    Map.get(map, :file_url)

                if is_binary(url), do: [url], else: []

              _ ->
                []
            end)

          is_binary(raw) ->
            [raw]

          true ->
            []
        end
      end

      fetch_pdf_bytes = fn attachment_key, file_info ->
        try do
          att_map = %{attachment_key => file_info}

          urls =
            case file_utils.get_file_urls_with_file_name(att_map) do
              raw -> extract_download_urls.(raw)
            end

          case urls do
            [url | _] when is_binary(url) and url != "" ->
              case Finch.build(:get, url, [])
                   |> Finch.request(Dash.Finch, receive_timeout: http_timeout_ms) do
                {:ok, %Finch.Response{status: status, body: body}}
                when status in 200..299 and is_binary(body) and byte_size(body) > 0 ->
                  {:ok, body}

                {:ok, %Finch.Response{status: status}} ->
                  {:error, "attachment_download_http_#{status}"}

                {:error, reason} ->
                  {:error, "attachment_download_transport: #{safe_str.(reason)}"}
              end

            _ ->
              {:error, "attachment_bytes_unavailable"}
          end
        rescue
          e -> {:error, safe_str.(Exception.message(e))}
        end
      end

      http_json = fn method, url, headers, body, timeout_ms ->
        try do
          request =
            case body do
              nil -> Finch.build(method, url, headers)
              value -> Finch.build(method, url, headers, value)
            end

          case Finch.request(request, Dash.Finch, receive_timeout: timeout_ms) do
            {:ok, %Finch.Response{status: status, body: response_body, headers: response_headers}} ->
              decoded =
                case Jason.decode(response_body || "") do
                  {:ok, value} -> value
                  {:error, _} -> nil
                end

              {:ok, status, response_body, decoded, response_headers || []}

            {:error, reason} ->
              {:error, reason}

            other ->
              {:error, other}
          end
        rescue
          e -> {:error, {:exception, Exception.message(e)}}
        catch
          kind, reason -> {:error, {kind, reason}}
        end
      end

      # Build multipart body for POST /digitise — repeated `file` parts (1–2 PDFs).
      # file_entries: list of %{"filename" => name, "bytes" => binary} in sequence order.
      build_digitise_multipart = fn file_entries ->
        boundary = "----camPdfBoundary#{System.unique_integer([:positive])}"
        crlf = "\r\n"

        text_part = fn name, value ->
          [
            "--",
            boundary,
            crlf,
            "Content-Disposition: form-data; name=\"",
            name,
            "\"",
            crlf,
            crlf,
            to_string(value),
            crlf
          ]
        end

        file_part = fn filename, pdf_bytes ->
          [
            "--",
            boundary,
            crlf,
            "Content-Disposition: form-data; name=\"file\"; filename=\"",
            filename || "cam.pdf",
            "\"",
            crlf,
            "Content-Type: application/pdf",
            crlf,
            crlf,
            pdf_bytes,
            crlf
          ]
        end

        file_parts =
          Enum.flat_map(file_entries || [], fn entry ->
            file_part.(
              Map.get(entry, "filename") || "cam.pdf",
              Map.get(entry, "bytes") || ""
            )
          end)

        parts =
          text_part.("language", dig_language) ++
            text_part.("output_format", dig_output_format) ++
            text_part.("content_type", dig_content_type) ++
            text_part.("auto_orient", dig_auto_orient) ++
            file_parts ++
            ["--", boundary, "--", crlf]

        body = IO.iodata_to_binary(parts)
        content_type = "multipart/form-data; boundary=#{boundary}"
        {body, content_type}
      end

      status_url_for = fn job_id ->
        String.replace(status_url_tpl, "{job_id}", to_string(job_id))
      end

      download_url_for = fn job_id ->
        String.replace(download_url_tpl, "{job_id}", to_string(job_id))
      end

      schedule_wakeup = fn ctx, step_id, seconds ->
        Dash.Automation.Workflows.DAGExecutor.create_message(
          ctx.run_id,
          %{"step_id" => step_id, "wakeup" => true},
          type: "scheduled_message",
          deliver_at: DateTime.add(DateTime.utc_now(), seconds, :second),
          orchestrator: ctx.orchestrator
        )
      end

      normalize_provider_status = fn status ->
        case String.downcase(to_string(status || "")) do
          "pending" -> "in_progress"
          "running" -> "in_progress"
          "completed" -> "completed"
          "partially_completed" -> "partially_completed"
          "failed" -> "failed"
          "rejected" -> "failed"
          other -> other
        end
      end

      compact_usage = fn
        usage when is_map(usage) ->
          %{
            "pages_total" => Map.get(usage, "pages_total"),
            "pages_processed" => Map.get(usage, "pages_processed"),
            "pages_succeeded" => Map.get(usage, "pages_succeeded"),
            "pages_failed" => Map.get(usage, "pages_failed")
          }

        _ ->
          %{
            "pages_total" => nil,
            "pages_processed" => nil,
            "pages_succeeded" => nil,
            "pages_failed" => nil
          }
      end

      provider_limit_error? = fn status, body_text, decoded ->
        text =
          [
            to_string(body_text || ""),
            safe_str.(Map.get(decoded || %{}, "detail")),
            safe_str.(Map.get(decoded || %{}, "title")),
            safe_str.(Map.get(decoded || %{}, "message")),
            safe_str.(get_in(decoded || %{}, ["error", "message"]))
          ]
          |> Enum.join(" ")
          |> String.downcase()

        status == 413 or
          String.contains?(text, "page limit") or
          String.contains?(text, "page-count") or
          String.contains?(text, "pages limit") or
          String.contains?(text, "too many pages") or
          String.contains?(text, "document too large") or
          String.contains?(text, "file too large") or
          String.contains?(text, "file size") or
          String.contains?(text, "size limit") or
          String.contains?(text, "document limit") or
          String.contains?(text, "max pages") or
          String.contains?(text, "maximum page")
      end

      # ── STEP: cam_intake_0 ──────────────────────────────────────────────────
      parse_page_range = fn filename ->
        name = to_string(filename || "")

        case Regex.run(~r/(?:pages[-_])?(\d+)[-_](\d+)\.pdf\z/i, name) do
          [_, from_s, to_s] ->
            case {Integer.parse(from_s), Integer.parse(to_s)} do
              {{from, ""}, {to, ""}} when from > 0 and to >= from -> {:ok, from, to}
              _ -> :error
            end

          _ ->
            :error
        end
      end

      zip_entry_name = fn
        {:zip_file, name, _, _, _, _} ->
          if is_list(name), do: List.to_string(name), else: to_string(name)

        {:zip_comment, _} ->
          nil

        entry when is_tuple(entry) and tuple_size(entry) >= 2 ->
          case elem(entry, 1) do
            name when is_list(name) -> List.to_string(name)
            name when is_binary(name) -> name
            _ -> nil
          end

        _ ->
          nil
      end

      normalize_cam_attachment_ids = fn inputs ->
        case Map.get(inputs, "cam_attachment_ids") || Map.get(inputs, :cam_attachment_ids) do
          list when is_list(list) ->
            list
            |> Enum.map(&to_string/1)
            |> Enum.reject(&(&1 in [nil, ""]))

          one when is_binary(one) ->
            if String.trim(one) == "", do: [], else: [one]

          _ ->
            legacy =
              Map.get(inputs, "cam_attachment_id") ||
                Map.get(inputs, :cam_attachment_id) ||
                Map.get(inputs, "attachment_id") ||
                Map.get(inputs, :attachment_id) ||
                Map.get(inputs, "attachment_key") ||
                Map.get(inputs, :attachment_key)

            if legacy in [nil, ""] do
              []
            else
              [to_string(legacy)]
            end
        end
      end

      order_cam_attachments = fn resolved ->
        cond do
          length(resolved) == 1 ->
            [e] = resolved
            {:ok, [Map.put(e, "sequence", 1)]}

          length(resolved) == 2 ->
            parsed =
              Enum.map(resolved, fn e ->
                case parse_page_range.(e["filename"]) do
                  {:ok, f, t} ->
                    {:ok, Map.merge(e, %{"page_from" => f, "page_to" => t})}

                  :error ->
                    {:error, e["filename"]}
                end
              end)

            if Enum.any?(parsed, &match?({:error, _}, &1)) do
              {:error, "CAM_FILE_ORDER_AMBIGUOUS",
               "Unable to determine CAM part order from filenames. Rename files using page ranges such as CAM-1-10.pdf and CAM-11-16.pdf."}
            else
              with_range = Enum.map(parsed, fn {:ok, e} -> e end)
              sorted = Enum.sort_by(with_range, & &1["page_from"])
              froms = Enum.map(sorted, & &1["page_from"])

              cond do
                length(Enum.uniq(froms)) != length(froms) ->
                  {:error, "CAM_FILE_ORDER_AMBIGUOUS",
                   "Unable to determine CAM part order from filenames (tied page_from). Rename files using distinct page ranges such as CAM-1-10.pdf and CAM-11-16.pdf."}

                true ->
                  [first, second] = sorted

                  cond do
                    first["page_from"] != 1 ->
                      {:error, "CAM_FILE_ORDER_AMBIGUOUS",
                       "First CAM part must begin at page 1 (got page_from=#{first["page_from"]} for #{first["filename"]}). Rename files using continuous page ranges such as CAM-1-10.pdf and CAM-11-16.pdf."}

                    second["page_from"] != first["page_to"] + 1 ->
                      {:error, "CAM_FILE_ORDER_AMBIGUOUS",
                       "CAM page ranges must be continuous without gaps or overlaps (#{first["filename"]} ends at #{first["page_to"]}, #{second["filename"]} starts at #{second["page_from"]})."}

                    true ->
                      ordered =
                        sorted
                        |> Enum.with_index(1)
                        |> Enum.map(fn {e, i} -> Map.put(e, "sequence", i) end)

                      {:ok, ordered}
                  end
              end
            end

          true ->
            {:error, "CAM_ATTACHMENT_MISSING", "Expected 1 or 2 CAM attachments"}
        end
      end

      cam_intake_0 = [
        "cam_intake_0",
        "CAM Intake",
        [[]],
        fn inputs, step_results, _message, ctx ->
          prior = Map.get(step_results, "cam_intake_0") || %{}
          application_id = get_application_id.(inputs, ctx.application || application)

          fail = fn reason, meta ->
            meta = meta || %{}
            workflow_log.("cam_intake_0", "failed", Map.put(meta, "reason", reason))

            {:failed,
             %{
               "status" => "failed",
               "failure_type" => Map.get(meta, "failure_type") || "INTAKE_FAILED",
               "application_id" =>
                 Map.get(meta, "application_id") || safe_str.(application_id),
               "attachment_count" => Map.get(meta, "attachment_count"),
               "cam_attachments" => Map.get(meta, "cam_attachments"),
               "reason" => to_string(reason),
               "render_component" => render_intake_failed.(reason, meta)
             }}
          end

          # Idempotent: already successfully completed intake.
          if Map.get(prior, "status") == "ok" and
               is_list(Map.get(prior, "cam_attachments")) and
               length(Map.get(prior, "cam_attachments")) in 1..2 do
            {:ok, prior}
          else
            try do
              cam_ids = normalize_cam_attachment_ids.(inputs)

              cond do
                application_id in [nil, ""] ->
                  fail.("Missing application_id", %{"failure_type" => "MISSING_APPLICATION_ID"})

                cam_ids == [] ->
                  fail.(
                    "Missing cam_attachment_ids — upload 1–2 CAM PDF parts on the application, then pass their exact attachment keys",
                    %{
                      "failure_type" => "CAM_ATTACHMENT_MISSING",
                      "application_id" => safe_str.(application_id),
                      "attachment_count" => 0
                    }
                  )

                length(cam_ids) > 2 ->
                  fail.(
                    "Too many cam_attachment_ids (#{length(cam_ids)}). Pass at most two CAM PDF parts.",
                    %{
                      "failure_type" => "CAM_TOO_MANY_ATTACHMENTS",
                      "application_id" => safe_str.(application_id),
                      "attachment_count" => length(cam_ids)
                    }
                  )

                length(Enum.uniq(cam_ids)) != length(cam_ids) ->
                  fail.("Duplicate cam_attachment_ids in input list", %{
                    "failure_type" => "CAM_DUPLICATE_ATTACHMENT",
                    "application_id" => safe_str.(application_id),
                    "attachment_count" => length(cam_ids)
                  })

                true ->
                  case load_application.(application_id, ctx.application || application) do
                    {:error, reason} ->
                      fail.("Application not found: #{reason}", %{
                        "failure_type" => "APPLICATION_NOT_FOUND",
                        "application_id" => to_string(application_id)
                      })

                    {:ok, app} ->
                      app_id_loaded =
                        to_string(Map.get(app, :id) || Map.get(app, "id") || application_id)

                      resolve_one = fn att_id ->
                        case resolve_attachment.(app, att_id) do
                          {:ok, resolved_key, info} when is_map(info) ->
                            if is_pdf?.(info) do
                              case fetch_pdf_bytes.(resolved_key, info) do
                                {:ok, bytes} when is_binary(bytes) and byte_size(bytes) > 0 ->
                                  filename =
                                    file_info_field.(info, "client_name") || "cam.pdf"

                                  content_type =
                                    file_info_field.(info, "content_type") || "application/pdf"

                                  file_size =
                                    file_info_field.(info, "size") ||
                                      file_info_field.(info, "file_size") ||
                                      byte_size(bytes)

                                  {page_from, page_to} =
                                    case parse_page_range.(filename) do
                                      {:ok, f, t} -> {f, t}
                                      :error -> {nil, nil}
                                    end

                                  {:ok,
                                   %{
                                     "attachment_id" => resolved_key,
                                     "filename" => to_string(filename),
                                     "content_type" => to_string(content_type),
                                     "file_size" => file_size,
                                     "page_from" => page_from,
                                     "page_to" => page_to
                                   }}

                                {:error, reason} ->
                                  {:error, "CAM_ATTACHMENT_UNREADABLE",
                                   "Attachment #{att_id} unreadable: #{reason}"}

                                _ ->
                                  {:error, "CAM_ATTACHMENT_UNREADABLE",
                                   "Attachment #{att_id} unreadable"}
                              end
                            else
                              {:error, "CAM_NON_PDF_ATTACHMENT",
                               "Attachment #{att_id} is not a PDF"}
                            end

                          {:error, _} ->
                            {:error, "ATTACHMENT_NOT_FOUND",
                             "Attachment not found for key #{inspect(att_id)}"}

                          _ ->
                            {:error, "ATTACHMENT_INVALID",
                             "Invalid attachment metadata for #{inspect(att_id)}"}
                        end
                      end

                      resolved =
                        Enum.reduce_while(cam_ids, {:ok, []}, fn att_id, {:ok, acc} ->
                          case resolve_one.(att_id) do
                            {:ok, meta} -> {:cont, {:ok, acc ++ [meta]}}
                            {:error, ft, msg} -> {:halt, {:error, ft, msg}}
                          end
                        end)

                      case resolved do
                        {:error, ft, msg} ->
                          fail.(msg, %{
                            "failure_type" => ft,
                            "application_id" => app_id_loaded,
                            "attachment_count" => length(cam_ids)
                          })

                        {:ok, resolved_list} ->
                          filenames = Enum.map(resolved_list, & &1["filename"])

                          if length(Enum.uniq(Enum.map(filenames, &String.downcase/1))) !=
                               length(filenames) do
                            fail.("Duplicate filenames among CAM attachments: #{inspect(filenames)}", %{
                              "failure_type" => "CAM_DUPLICATE_FILENAME",
                              "application_id" => app_id_loaded,
                              "cam_attachments" => resolved_list,
                              "attachment_count" => length(resolved_list)
                            })
                          else
                            case order_cam_attachments.(resolved_list) do
                              {:error, ft, msg} ->
                                fail.(msg, %{
                                  "failure_type" => ft,
                                  "application_id" => app_id_loaded,
                                  "cam_attachments" => resolved_list,
                                  "attachment_count" => length(resolved_list)
                                })

                              {:ok, ordered} ->
                                ordered_names = Enum.map(ordered, & &1["filename"])

                                result = %{
                                  "status" => "ok",
                                  "application_id" => app_id_loaded,
                                  "attachment_count" => length(ordered),
                                  "cam_attachments" => ordered,
                                  "input_files" => ordered_names,
                                  "build" => build_version,
                                  "render_component" =>
                                    render_cam_ready.(%{
                                      "application_id" => app_id_loaded,
                                      "attachment_count" => length(ordered),
                                      "cam_attachments" => ordered
                                    })
                                }

                                workflow_log.("cam_intake_0", "ok", %{
                                  "application_id" => app_id_loaded,
                                  "attachment_count" => length(ordered),
                                  "filenames" => ordered_names
                                })

                                {:ok, result}
                            end
                          end
                      end
                  end
              end
            rescue
              e ->
                fail.(Exception.message(e), %{
                  "failure_type" => "INTAKE_EXCEPTION",
                  "application_id" => safe_str.(application_id)
                })
            end
          end
        end
      ]

      # ── STEP: digitize_submit_0 ────────────────────────────────────────────
      digitize_submit_0 = [
        "digitize_submit_0",
        "Sarvam Digitize Submit",
        [
          ["cam_intake_0"],
          fn _inputs, step_results, _ctx ->
            get_in(step_results, ["cam_intake_0", "status"]) == "ok"
          end
        ],
        fn _inputs, step_results, _message, ctx ->
          intake = Map.get(step_results, "cam_intake_0") || %{}
          prior_submit = Map.get(step_results, "digitize_submit_0") || %{}

          fail = fn reason, failure_type, extra, att_delta ->
            meta =
              Map.merge(
                %{
                  "application_id" => Map.get(intake, "application_id"),
                  "input_files" => Map.get(intake, "input_files"),
                  "failure_type" => failure_type
                },
                extra || %{}
              )

            workflow_log.("digitize_submit_0", "failed", %{
              "failure_type" => failure_type,
              "reason" => to_string(reason),
              "application_id" => Map.get(meta, "application_id"),
              "input_file_count" => length(Map.get(meta, "input_files") || [])
            })

            result = %{
              "status" => "failed",
              "failure_type" => failure_type,
              "reason" => to_string(reason),
              "application_id" => Map.get(meta, "application_id"),
              "input_files" => Map.get(meta, "input_files"),
              "input_file_count" => length(Map.get(meta, "input_files") || []),
              "digitization_job_id" => Map.get(meta, "digitization_job_id"),
              "digitization_run_id" => Map.get(meta, "digitization_run_id"),
              "request_audit_attachment_key" => Map.get(meta, "request_audit_attachment_key"),
              "response_audit_attachment_key" => Map.get(meta, "response_audit_attachment_key"),
              "render_component" =>
                fail_render.("Sarvam Submission Failed", reason, [
                  ["Failure type", Map.get(meta, "failure_type") || "—"],
                  ["Application ID", Map.get(meta, "application_id") || "—"],
                  ["Input files", inspect(Map.get(meta, "input_files") || [])]
                ])
            }

            if is_map(att_delta) and map_size(att_delta) > 0 do
              {:failed, result, %{add: att_delta}}
            else
              {:failed, result}
            end
          end

          # Billable submission idempotency: never re-POST after a valid job_id.
          existing_job_id = Map.get(prior_submit, "digitization_job_id")

          cond do
            Map.get(intake, "status") != "ok" ->
              fail.("cam_intake_0 did not succeed", "DEPENDENCY_FAILED", %{}, %{})

            non_empty?.(existing_job_id) ->
              workflow_log.("digitize_submit_0", "reuse_existing_job", %{
                "digitization_job_id" => existing_job_id,
                "digitization_run_id" => Map.get(prior_submit, "digitization_run_id")
              })

              reused =
                prior_submit
                |> Map.put("status", Map.get(prior_submit, "status") || "submitted")
                |> Map.put_new("render_component", render_job_submitted.(prior_submit))

              {:ok, reused}

            true ->
              try do
                application_id = Map.get(intake, "application_id")
                cam_atts = Map.get(intake, "cam_attachments") || []

                if not is_list(cam_atts) or length(cam_atts) not in 1..2 do
                  fail.(
                    "Intake did not provide 1–2 ordered CAM attachments",
                    "SUBMISSION_NOT_SENT",
                    %{},
                    %{}
                  )
                else
                  case load_application.(application_id, ctx.application || application) do
                    {:error, reason} ->
                      fail.(
                        "Cannot re-resolve application: #{reason}",
                        "SUBMISSION_NOT_SENT",
                        %{},
                        %{}
                      )

                    {:ok, app} ->
                      # Fetch all ordered PDFs first; abort without sending if any fails.
                      fetch_all =
                        Enum.reduce_while(cam_atts, {:ok, []}, fn entry, {:ok, acc} ->
                          att_id = Map.get(entry, "attachment_id")

                          case resolve_attachment.(app, att_id) do
                            {:ok, resolved_key, info} ->
                              case fetch_pdf_bytes.(resolved_key, info) do
                                {:ok, pdf_bytes} ->
                                  filename =
                                    Map.get(entry, "filename") ||
                                      file_info_field.(info, "client_name") || "cam.pdf"

                                  {:cont,
                                   {:ok,
                                    acc ++
                                      [
                                        %{
                                          "filename" => to_string(filename),
                                          "bytes" => pdf_bytes,
                                          "byte_size" => byte_size(pdf_bytes)
                                        }
                                      ]}}

                                {:error, reason} ->
                                  {:halt, {:error, "Could not read #{att_id}: #{reason}"}}
                              end

                            _ ->
                              {:halt, {:error, "Attachment no longer resolvable: #{inspect(att_id)}"}}
                          end
                        end)

                      case fetch_all do
                        {:error, reason} ->
                          fail.(reason, "SUBMISSION_NOT_SENT", %{}, %{})

                        {:ok, file_entries} ->
                          filenames = Enum.map(file_entries, & &1["filename"])
                          {multipart_body, multipart_ct} = build_digitise_multipart.(file_entries)

                          request_audit = %{
                            "method" => "POST",
                            "url" => submit_url,
                            "headers" => %{
                              "api-subscription-key" => "[REDACTED]",
                              "content-type" => multipart_ct,
                              "accept" => "application/json"
                            },
                            "multipart_fields" => %{
                              "language" => dig_language,
                              "output_format" => dig_output_format,
                              "content_type" => dig_content_type,
                              "auto_orient" => dig_auto_orient,
                              "file_parts" =>
                                Enum.map(file_entries, fn e ->
                                  %{
                                    "field" => "file",
                                    "filename" => e["filename"],
                                    "content_type" => "application/pdf",
                                    "byte_size" => e["byte_size"]
                                  }
                                end)
                            },
                            "input_file_count" => length(file_entries),
                            "input_files" => filenames,
                            "submitted_at" => now_iso.()
                          }

                          req_audit_map =
                            case store_json_attachment.(
                                   request_audit,
                                   "cam_digitise_request_audit.json"
                                 ) do
                              {:ok, m} -> m
                              _ -> %{}
                            end

                          req_audit_key = first_attachment_key.(req_audit_map)

                          headers = [
                            {"api-subscription-key", api_key},
                            {"accept", "application/json"},
                            {"content-type", multipart_ct}
                          ]

                          case http_json.(
                                 :post,
                                 submit_url,
                                 headers,
                                 multipart_body,
                                 http_timeout_ms
                               ) do
                            {:error, reason} ->
                              fail.(
                                "Transport uncertainty after digitise attempt: #{safe_str.(reason)}",
                                "SUBMISSION_OUTCOME_UNKNOWN",
                                %{
                                  "request_audit_attachment_key" => req_audit_key,
                                  "input_files" => filenames
                                },
                                req_audit_map
                              )

                            {:ok, status, resp_body, decoded, _resp_headers} ->
                              resp_audit_map =
                                case store_bytes_attachment.(
                                       resp_body || "",
                                       "application/json",
                                       "cam_digitise_response_audit.json"
                                     ) do
                                  {:ok, m} -> m
                                  _ -> %{}
                                end

                              resp_audit_key = first_attachment_key.(resp_audit_map)
                              all_audit = merge_att_maps.([req_audit_map, resp_audit_map])

                              job_id =
                                if is_map(decoded), do: Map.get(decoded, "job_id"), else: nil

                              run_id =
                                if is_map(decoded), do: Map.get(decoded, "run_id"), else: nil

                              provider_status =
                                if is_map(decoded), do: Map.get(decoded, "status"), else: nil

                              cond do
                                status == 201 and non_empty?.(job_id) ->
                                  submitted_at = now_iso.()

                                  result = %{
                                    "status" => "submitted",
                                    "digitization_job_id" => to_string(job_id),
                                    "digitization_run_id" =>
                                      if(non_empty?.(run_id), do: to_string(run_id), else: nil),
                                    "provider_status" =>
                                      if(provider_status, do: to_string(provider_status), else: "pending"),
                                    "submitted_at" => submitted_at,
                                    "application_id" => application_id,
                                    "input_file_count" => length(file_entries),
                                    "input_files" => filenames,
                                    "request_audit_attachment_key" => req_audit_key,
                                    "response_audit_attachment_key" => resp_audit_key,
                                    "render_component" =>
                                      render_job_submitted.(%{
                                        "digitization_job_id" => to_string(job_id),
                                        "digitization_run_id" =>
                                          if(non_empty?.(run_id), do: to_string(run_id), else: nil),
                                        "provider_status" =>
                                          if(provider_status,
                                            do: to_string(provider_status),
                                            else: "pending"
                                          ),
                                        "submitted_at" => submitted_at,
                                        "input_file_count" => length(file_entries),
                                        "input_files" => filenames
                                      })
                                  }

                                  workflow_log.("digitize_submit_0", "submitted", %{
                                    "digitization_job_id" => to_string(job_id),
                                    "digitization_run_id" =>
                                      if(non_empty?.(run_id), do: to_string(run_id), else: nil),
                                    "provider_status" => provider_status,
                                    "http_status" => status,
                                    "input_file_count" => length(file_entries),
                                    "input_files" => filenames
                                  })

                                  {:ok, result, %{add: all_audit}}

                                status == 201 ->
                                  fail.(
                                    "Provider returned 201 without a usable job_id",
                                    "SUBMISSION_OUTCOME_UNKNOWN",
                                    %{
                                      "request_audit_attachment_key" => req_audit_key,
                                      "response_audit_attachment_key" => resp_audit_key,
                                      "input_files" => filenames
                                    },
                                    all_audit
                                  )

                                provider_limit_error?.(status, resp_body, decoded) ->
                                  fail.(
                                    "Provider rejected the document due to page/size/document limits. Manual intervention or a future backend splitting helper is required. Do not auto-retry.",
                                    "PROVIDER_DOCUMENT_LIMIT",
                                    %{
                                      "request_audit_attachment_key" => req_audit_key,
                                      "response_audit_attachment_key" => resp_audit_key,
                                      "http_status" => status,
                                      "input_files" => filenames
                                    },
                                    all_audit
                                  )

                                status in 400..499 ->
                                  detail =
                                    (is_map(decoded) &&
                                       (Map.get(decoded, "detail") || Map.get(decoded, "title") ||
                                          inspect(decoded))) ||
                                      String.slice(to_string(resp_body || ""), 0, 300)

                                  fail.(
                                    "Provider rejected submission (HTTP #{status}): #{detail}",
                                    "PROVIDER_REJECTED_SUBMISSION",
                                    %{
                                      "request_audit_attachment_key" => req_audit_key,
                                      "response_audit_attachment_key" => resp_audit_key,
                                      "http_status" => status,
                                      "input_files" => filenames
                                    },
                                    all_audit
                                  )

                                true ->
                                  fail.(
                                    "Unexpected digitise response HTTP #{status}; job_id not obtained",
                                    "SUBMISSION_OUTCOME_UNKNOWN",
                                    %{
                                      "request_audit_attachment_key" => req_audit_key,
                                      "response_audit_attachment_key" => resp_audit_key,
                                      "http_status" => status,
                                      "input_files" => filenames
                                    },
                                    all_audit
                                  )
                              end
                          end
                      end
                  end
                end
              rescue
                e ->
                  fail.(Exception.message(e), "SUBMISSION_NOT_SENT", %{}, %{})
              end
          end
        end
      ]

      # ── STEP: digitize_poll_0 ──────────────────────────────────────────────
      digitize_poll_0 = [
        "digitize_poll_0",
        "Sarvam Digitize Poll",
        [
          ["digitize_submit_0"],
          fn _inputs, step_results, _ctx ->
            job = get_in(step_results, ["digitize_submit_0", "digitization_job_id"])
            is_binary(job) and String.trim(job) != ""
          end
        ],
        fn _inputs, step_results, _message, ctx ->
          submit = Map.get(step_results, "digitize_submit_0") || %{}
          prior = Map.get(step_results, "digitize_poll_0") || %{}
          job_id = Map.get(submit, "digitization_job_id")
          run_id = Map.get(submit, "digitization_run_id")
          poll_count = Map.get(prior, "poll_count") || 0

          fail = fn reason, failure_type, meta ->
            meta =
              Map.merge(
                %{
                  "digitization_job_id" => job_id,
                  "digitization_run_id" => run_id,
                  "poll_count" => poll_count,
                  "failure_type" => failure_type
                },
                meta || %{}
              )

            workflow_log.("digitize_poll_0", "failed", %{
              "failure_type" => failure_type,
              "reason" => to_string(reason),
              "digitization_job_id" => job_id,
              "poll_count" => poll_count
            })

            {:failed,
             %{
               "status" => "failed",
               "failure_type" => failure_type,
               "reason" => to_string(reason),
               "digitization_job_id" => job_id,
               "digitization_run_id" => run_id,
               "provider_status" => Map.get(meta, "provider_status"),
               "poll_count" => Map.get(meta, "poll_count") || poll_count,
               "usage" => Map.get(meta, "usage"),
               "last_error" => to_string(reason),
               "render_component" =>
                 fail_render.("Digitization Failed", reason, [
                   ["Failure type", Map.get(meta, "failure_type") || "—"],
                   ["Job ID", Map.get(meta, "digitization_job_id") || "—"],
                   ["Run ID", Map.get(meta, "digitization_run_id") || "—"],
                   ["Provider status", Map.get(meta, "provider_status") || "—"],
                   ["Poll count", to_string(Map.get(meta, "poll_count") || "—")]
                 ])
             }}
          end

          repark = fn provider_status, usage, last_error ->
            next_count = poll_count + 1

            if next_count > max_polls do
              fail.(
                "Digitization still in progress after #{max_polls} polls (job_id=#{job_id})",
                "POLL_MAX_EXCEEDED",
                %{
                  "provider_status" => provider_status,
                  "poll_count" => next_count,
                  "usage" => usage
                }
              )
            else
              schedule_wakeup.(ctx, "digitize_poll_0", poll_interval_s)
              checked = now_iso.()

              state = %{
                "status" => "in_progress",
                "digitization_job_id" => job_id,
                "digitization_run_id" => run_id,
                "provider_status" => provider_status,
                "poll_count" => next_count,
                "last_checked_at" => checked,
                "usage" => usage,
                "last_error" => last_error,
                "render_component" =>
                  render_in_progress.(%{
                    "digitization_job_id" => job_id,
                    "digitization_run_id" => run_id,
                    "provider_status" => provider_status,
                    "poll_count" => next_count,
                    "last_checked_at" => checked,
                    "usage" => usage
                  })
              }

              workflow_log.("digitize_poll_0", "in_progress", %{
                "digitization_job_id" => job_id,
                "provider_status" => provider_status,
                "poll_count" => next_count,
                "usage" => usage
              })

              {:waiting, "message", state}
            end
          end

          if not non_empty?.(job_id) do
            fail.("Missing digitization_job_id from submit", "DEPENDENCY_FAILED", %{})
          else
            try do
              url = status_url_for.(job_id)

              case http_json.(:get, url, auth_headers.(), nil, http_timeout_ms) do
                {:error, reason} ->
                  repark.("unknown", Map.get(prior, "usage"), "transport: #{safe_str.(reason)}")

                {:ok, status, resp_body, decoded, _h} when status in 500..599 ->
                  repark.(
                    "unknown",
                    Map.get(prior, "usage"),
                    "http_#{status}: #{String.slice(to_string(resp_body || ""), 0, 200)}"
                  )

                {:ok, status, resp_body, decoded, _h} when status in 400..499 ->
                  fail.(
                    "Status poll terminal HTTP #{status}: #{String.slice(to_string(resp_body || ""), 0, 300)}",
                    "PROVIDER_STATUS_HTTP_4XX",
                    %{"poll_count" => poll_count + 1}
                  )

                {:ok, status, _resp_body, decoded, _h} when status in 200..299 and is_map(decoded) ->
                  raw_status = Map.get(decoded, "status")
                  normalized = normalize_provider_status.(raw_status)
                  usage = compact_usage.(Map.get(decoded, "usage"))
                  next_count = poll_count + 1
                  checked = now_iso.()

                  case normalized do
                    "in_progress" ->
                      repark.(to_string(raw_status || normalized), usage, nil)

                    "completed" ->
                      result = %{
                        "status" => "completed",
                        "digitization_job_id" => job_id,
                        "digitization_run_id" => run_id,
                        "provider_status" => to_string(raw_status || "completed"),
                        "poll_count" => next_count,
                        "last_checked_at" => checked,
                        "usage" => usage,
                        "last_error" => nil,
                        "pipeline" => Map.get(decoded, "pipeline"),
                        "render_component" =>
                          list_render.("Digitization Completed", [
                            ["Status", "Completed"],
                            ["Job ID", job_id],
                            ["Run ID", run_id || "—"],
                            ["Poll count", to_string(next_count)]
                          ] ++ usage_rows.(usage))
                      }

                      workflow_log.("digitize_poll_0", "completed", %{
                        "digitization_job_id" => job_id,
                        "poll_count" => next_count,
                        "usage" => usage
                      })

                      {:ok, result}

                    "partially_completed" ->
                      result = %{
                        "status" => "partially_completed",
                        "digitization_job_id" => job_id,
                        "digitization_run_id" => run_id,
                        "provider_status" => to_string(raw_status || "partially_completed"),
                        "poll_count" => next_count,
                        "last_checked_at" => checked,
                        "usage" => usage,
                        "last_error" => nil,
                        "pipeline" => Map.get(decoded, "pipeline"),
                        "render_component" =>
                          render_partial.(%{
                            "digitization_job_id" => job_id,
                            "digitization_run_id" => run_id,
                            "poll_count" => next_count,
                            "usage" => usage
                          })
                      }

                      workflow_log.("digitize_poll_0", "partially_completed", %{
                        "digitization_job_id" => job_id,
                        "poll_count" => next_count,
                        "usage" => usage
                      })

                      {:ok, result}

                    "failed" ->
                      fail.(
                        "Provider digitization status=#{raw_status}",
                        "PROVIDER_DIGITIZATION_FAILED",
                        %{
                          "provider_status" => to_string(raw_status),
                          "poll_count" => next_count,
                          "usage" => usage
                        }
                      )

                    other ->
                      # Unknown status: do not treat as completed.
                      fail.(
                        "Unknown provider status '#{other}' — refuse to mark completed",
                        "PROVIDER_CONTRACT_MISMATCH",
                        %{
                          "provider_status" => to_string(raw_status),
                          "poll_count" => next_count,
                          "usage" => usage
                        }
                      )
                  end

                {:ok, status, resp_body, _decoded, _h} ->
                  fail.(
                    "Unusable status response HTTP #{status}: #{String.slice(to_string(resp_body || ""), 0, 200)}",
                    "PROVIDER_CONTRACT_MISMATCH",
                    %{"poll_count" => poll_count + 1}
                  )
              end
            rescue
              e ->
                repark.("unknown", Map.get(prior, "usage"), "exception: #{Exception.message(e)}")
            end
          end
        end
      ]

      # ── STEP: digitize_download_0 ──────────────────────────────────────────
      # Confirmed download-url response (Sarvam Doc AI Get Download URL):
      #   {
      #     "method": "GET",
      #     "url": "<presigned URL>",
      #     "headers": { ... optional ... },
      #     "expires_at": "<timestamp>"
      #   }
      # Only these field names are used. Missing non-empty "url" →
      # PROVIDER_CONTRACT_MISMATCH.
      digitize_download_0 = [
        "digitize_download_0",
        "Sarvam Digitize Download",
        [
          ["digitize_poll_0"],
          fn _inputs, step_results, _ctx ->
            st = get_in(step_results, ["digitize_poll_0", "status"])
            st in ["completed", "partially_completed"]
          end
        ],
        fn _inputs, step_results, _message, _ctx ->
          poll = Map.get(step_results, "digitize_poll_0") || %{}
          prior = Map.get(step_results, "digitize_download_0") || %{}
          job_id = Map.get(poll, "digitization_job_id")
          run_id = Map.get(poll, "digitization_run_id")
          poll_status = Map.get(poll, "status")
          usage = Map.get(poll, "usage")
          poll_count = Map.get(poll, "poll_count")

          fail = fn reason, failure_type, extra, att_delta ->
            meta =
              Map.merge(
                %{
                  "digitization_job_id" => job_id,
                  "digitization_run_id" => run_id,
                  "failure_type" => failure_type
                },
                extra || %{}
              )

            workflow_log.("digitize_download_0", "failed", %{
              "failure_type" => failure_type,
              "reason" => to_string(reason),
              "digitization_job_id" => job_id
            })

            result = %{
              "status" => "failed",
              "failure_type" => failure_type,
              "reason" => to_string(reason),
              "digitization_job_id" => job_id,
              "digitization_run_id" => run_id,
              "provider_status" => Map.get(poll, "provider_status"),
              "poll_count" => poll_count,
              "usage" => usage,
              "download_url_audit_attachment_key" =>
                Map.get(meta, "download_url_audit_attachment_key"),
              "cleaned_markdown_attachment_map" => %{},
              "render_component" =>
                fail_render.("Digitization Output Download Failed", reason, [
                  ["Failure type", Map.get(meta, "failure_type") || "—"],
                  ["Job ID", Map.get(meta, "digitization_job_id") || "—"],
                  ["Run ID", Map.get(meta, "digitization_run_id") || "—"]
                ])
            }

            if is_map(att_delta) and map_size(att_delta) > 0 do
              {:failed, result, %{add: att_delta}}
            else
              {:failed, result}
            end
          end

          # Download idempotency: reuse stored ZIP key; never re-download.
          existing_zip = Map.get(prior, "output_zip_attachment_key")

          cond do
            poll_status not in ["completed", "partially_completed"] ->
              fail.("digitize_poll_0 is not completed/partially_completed", "DEPENDENCY_FAILED", %{}, %{})

            non_empty?.(existing_zip) and
                Map.get(prior, "status") in ["completed", "partially_completed"] ->
              workflow_log.("digitize_download_0", "reuse_existing_zip", %{
                "digitization_job_id" => job_id,
                "output_zip_attachment_key" => existing_zip
              })

              reused =
                prior
                |> Map.put_new("raw_markdown_attachment_key", nil)
                |> Map.put_new("manifest_attachment_key", nil)
                |> Map.put_new("page_metadata_attachment_keys", [])
                |> Map.put_new("extraction_status", "deferred_build_2")
                |> Map.put_new("cleaned_markdown_attachment_map", %{})
                |> Map.put_new("render_component", render_download_completed.(prior))

              {:ok, reused}

            not non_empty?.(job_id) ->
              fail.("Missing digitization_job_id", "DEPENDENCY_FAILED", %{}, %{})

            true ->
              try do
                # Confirmed response fields only: method, url, headers, expires_at.
                url = download_url_for.(job_id)

                case http_json.(:get, url, auth_headers.(), nil, http_timeout_ms) do
                  {:error, reason} ->
                    fail.(
                      "Download-url request failed: #{safe_str.(reason)}",
                      "DOWNLOAD_URL_REQUEST_FAILED",
                      %{},
                      %{}
                    )

                  {:ok, status, resp_body, decoded, _h} when status not in 200..299 ->
                    audit_map =
                      case store_bytes_attachment.(
                             resp_body || "",
                             "application/json",
                             "cam_download_url_error_audit.json"
                           ) do
                        {:ok, m} -> m
                        _ -> %{}
                      end

                    fail.(
                      "Download-url HTTP #{status}",
                      "DOWNLOAD_URL_REQUEST_FAILED",
                      %{
                        "download_url_audit_attachment_key" => first_attachment_key.(audit_map)
                      },
                      audit_map
                    )

                  {:ok, _status, resp_body, decoded, _h} when not is_map(decoded) ->
                    audit_map =
                      case store_bytes_attachment.(
                             resp_body || "",
                             "application/json",
                             "cam_download_url_bad_body.json"
                           ) do
                        {:ok, m} -> m
                        _ -> %{}
                      end

                    fail.(
                      "Download-url response is not a JSON object",
                      "PROVIDER_CONTRACT_MISMATCH",
                      %{
                        "download_url_audit_attachment_key" => first_attachment_key.(audit_map)
                      },
                      audit_map
                    )

                  {:ok, _status, resp_body, decoded, _h} ->
                    # Redacted audit: do not store the long presigned URL in step
                    # results; the full response body is stored as an encrypted
                    # workflow attachment only.
                    redacted = %{
                      "method" => Map.get(decoded, "method"),
                      "expires_at" => Map.get(decoded, "expires_at"),
                      "has_url" => non_empty?.(Map.get(decoded, "url")),
                      "header_keys" =>
                        case Map.get(decoded, "headers") do
                          h when is_map(h) -> Enum.map(Map.keys(h), &to_string/1)
                          _ -> []
                        end
                    }

                    audit_map =
                      case store_json_attachment.(
                             redacted,
                             "cam_download_url_response_audit.json"
                           ) do
                        {:ok, m} -> m
                        _ -> %{}
                      end

                    # Also store raw provider body (may contain presigned URL) as
                    # encrypted attachment for operators; not put in step state.
                    raw_audit_map =
                      case store_bytes_attachment.(
                             resp_body || "",
                             "application/json",
                             "cam_download_url_response_raw.json"
                           ) do
                        {:ok, m} -> m
                        _ -> %{}
                      end

                    all_audit = merge_att_maps.([audit_map, raw_audit_map])
                    audit_key = first_attachment_key.(audit_map)

                    presigned_url = Map.get(decoded, "url")
                    method_raw = Map.get(decoded, "method")
                    headers_raw = Map.get(decoded, "headers") || %{}
                    expires_at = Map.get(decoded, "expires_at")

                    if not non_empty?.(presigned_url) do
                      fail.(
                        "Download-url response missing required non-empty field 'url'",
                        "PROVIDER_CONTRACT_MISMATCH",
                        %{"download_url_audit_attachment_key" => audit_key},
                        all_audit
                      )
                    else
                      method_atom =
                        case String.downcase(to_string(method_raw || "get")) do
                          "get" -> :get
                          "post" -> :post
                          "put" -> :put
                          "head" -> :head
                          other ->
                            # Unsupported method string — contract mismatch.
                            {:unsupported, other}
                        end

                      case method_atom do
                        {:unsupported, other} ->
                          fail.(
                            "Download-url response has unsupported method '#{other}'",
                            "PROVIDER_CONTRACT_MISMATCH",
                            %{"download_url_audit_attachment_key" => audit_key},
                            all_audit
                          )

                        http_method ->
                          # Presigned headers only — do NOT send api-subscription-key
                          # unless the provider returned it in headers.
                          dl_headers =
                            if is_map(headers_raw) do
                              Enum.map(headers_raw, fn {k, v} -> {to_string(k), to_string(v)} end)
                            else
                              []
                            end

                          # Binary ZIP download (do not Jason-decode the body).
                          zip_req = Finch.build(http_method, presigned_url, dl_headers)

                          case Finch.request(zip_req, Dash.Finch,
                                 receive_timeout: download_timeout_ms
                               ) do
                            {:error, reason} ->
                              fail.(
                                "Presigned ZIP download failed/expired: #{safe_str.(reason)}",
                                "ZIP_DOWNLOAD_FAILED",
                                %{
                                  "download_url_audit_attachment_key" => audit_key,
                                  "expires_at" => expires_at
                                },
                                all_audit
                              )

                            {:ok, %Finch.Response{status: zstatus, body: zip_body}}
                            when zstatus not in 200..299 ->
                              fail.(
                                "Presigned ZIP download HTTP #{zstatus}",
                                "ZIP_DOWNLOAD_FAILED",
                                %{
                                  "download_url_audit_attachment_key" => audit_key,
                                  "expires_at" => expires_at
                                },
                                all_audit
                              )

                            {:ok, %Finch.Response{status: _zstatus, body: zip_body}}
                            when not is_binary(zip_body) or byte_size(zip_body) == 0 ->
                              fail.(
                                "Presigned download returned empty body",
                                "ZIP_DOWNLOAD_FAILED",
                                %{"download_url_audit_attachment_key" => audit_key},
                                all_audit
                              )

                            {:ok, %Finch.Response{body: zip_body}} ->
                              # Minimal PK magic-number check for zip-like payload.
                              valid_zip? =
                                byte_size(zip_body) >= 4 and
                                  binary_part(zip_body, 0, 2) == "PK"

                              if not valid_zip? do
                                # Store raw bytes when possible for operator inspection.
                                maybe_invalid =
                                  case store_bytes_attachment.(
                                         zip_body,
                                         "application/octet-stream",
                                         "cam_digitization_invalid_output.bin"
                                       ) do
                                    {:ok, m} -> m
                                    _ -> %{}
                                  end

                                fail.(
                                  "Downloaded output is not a valid ZIP archive",
                                  "INVALID_OUTPUT_ARCHIVE",
                                  %{
                                    "download_url_audit_attachment_key" => audit_key,
                                    "invalid_output_attachment_key" =>
                                      first_attachment_key.(maybe_invalid)
                                  },
                                  merge_att_maps.([all_audit, maybe_invalid])
                                )
                              else
                                case store_bytes_attachment.(
                                       zip_body,
                                       "application/zip",
                                       "cam_digitization_output.zip"
                                     ) do
                                  {:error, reason} ->
                                    fail.(
                                      "Failed to store output ZIP: #{reason}",
                                      "ZIP_STORE_FAILED",
                                      %{"download_url_audit_attachment_key" => audit_key},
                                      all_audit
                                    )

                                  {:ok, zip_map} ->
                                    zip_key = first_attachment_key.(zip_map)
                                    downloaded_at = now_iso.()
                                    submit = Map.get(step_results, "digitize_submit_0") || %{}

                                    # Build 2A.1 + 2A.2: inventory then raw artifact extraction
                                    # on zip_body already in memory (no re-fetch).
                                    classify_entry = fn path_s ->
                                      p = to_string(path_s || "")
                                      base = String.downcase(Path.basename(p))
                                      pl = String.downcase(p)

                                      cond do
                                        String.ends_with?(p, "/") ->
                                          "DIRECTORY"

                                        base == "manifest.json" ->
                                          "MANIFEST"

                                        String.ends_with?(base, ".md") ->
                                          "MARKDOWN"

                                        (String.starts_with?(pl, "metadata/") or
                                           String.contains?(pl, "/metadata/")) and
                                            String.ends_with?(base, ".json") ->
                                          "PAGE_METADATA"

                                        String.ends_with?(base, ".json") ->
                                          "JSON_OTHER"

                                        true ->
                                          "UNKNOWN"
                                      end
                                    end

                                    parse_page_num = fn basename ->
                                      case Regex.run(~r/^page_(\d+)\.json$/i, to_string(basename || "")) do
                                        [_, digits] ->
                                          case Integer.parse(digits) do
                                            {n, ""} when n > 0 -> {:ok, n}
                                            _ -> :error
                                          end

                                        _ ->
                                          :error
                                      end
                                    end

                                    parent_folder = fn archive_path ->
                                      parts =
                                        to_string(archive_path || "")
                                        |> String.replace("\\", "/")
                                        |> String.split("/", trim: true)

                                      case parts do
                                        [folder | _] when folder != "" -> folder
                                        _ -> nil
                                      end
                                    end

                                    map_source_index = fn folder, index_by_exact, index_by_ci ->
                                      cond do
                                        not is_binary(folder) or String.trim(folder) == "" ->
                                          :unmapped

                                        Map.has_key?(index_by_exact, folder) ->
                                          {:ok, Map.get(index_by_exact, folder)}

                                        true ->
                                          ci = String.downcase(folder)

                                          case Map.get(index_by_ci, ci) do
                                            {:unique, idx} -> {:ok, idx}
                                            :ambiguous -> :ambiguous
                                            _ -> :unmapped
                                          end
                                      end
                                    end

                                    max_zip_bytes = 10 * 1024 * 1024
                                    max_entries = 100
                                    max_uncompressed_bytes = 25 * 1024 * 1024

                                    empty_extraction_fields = %{
                                      "raw_markdown_parts" => [],
                                      "raw_markdown_attachment_key" => nil,
                                      "manifest_attachment_key" => nil,
                                      "manifest_attachment_keys" => [],
                                      "manifest_count" => 0,
                                      "manifest_valid" => false,
                                      "page_metadata_attachment_keys" => [],
                                      "page_metadata_bundle_attachment_key" => nil,
                                      "metadata_parsed_count" => 0,
                                      "metadata_invalid_count" => 0,
                                      "successful_local_pages_by_part" => %{},
                                      "successful_original_pages" => [],
                                      "missing_local_pages_by_part" => %{},
                                      "missing_original_pages" => [],
                                      "extraction_status" => "failed",
                                      "merge_status" => "not_started",
                                      "merge_warnings" => [],
                                      "merged_markdown_attachment_key" => nil,
                                      "merge_summary_attachment_key" => nil,
                                      "merged_markdown_part_count" => 0,
                                      "merged_markdown_byte_size" => nil,
                                      "merged_markdown_sources" => [],
                                      "markdown_merged" => false,
                                      "markdown_cleaned" => false,
                                      "cleaning_status" => "not_started",
                                      "cleaning_warnings" => [],
                                      "cleaning_rules_version" => "1.0.0",
                                      "cleaned_markdown_attachment_key" => nil,
                                      "cleaned_markdown_attachment_map" => %{},
                                      "cleaning_summary_attachment_key" => nil,
                                      "cleaning_input_byte_size" => nil,
                                      "cleaned_markdown_byte_size" => nil,
                                      "cleaning_changed" => false,
                                      "cleaning_transform_counts" => %{
                                        "utf8_bom_removed" => 0,
                                        "crlf_normalized" => 0,
                                        "lone_cr_normalized" => 0,
                                        "nul_bytes_removed" => 0,
                                        "markdown_inline_base64_images_removed" => 0,
                                        "html_base64_images_removed" => 0,
                                        "markdown_reference_base64_images_removed" => 0,
                                        "final_newline_added" => 0
                                      },
                                      "cleaning_part_boundaries_preserved" => nil,
                                      "cleaning_boundary_counts" => %{
                                        "input_start_count" => nil,
                                        "input_end_count" => nil,
                                        "output_start_count" => nil,
                                        "output_end_count" => nil
                                      }
                                    }

                                    empty_stats =
                                      Map.merge(
                                        %{
                                          "archive_entry_count" => nil,
                                          "markdown_entry_count" => nil,
                                          "manifest_present" => false,
                                          "metadata_entry_count" => nil,
                                          "archive_inspection_status" => "failed",
                                          "archive_inventory_attachment_key" => nil,
                                          "markdown_entry_names" => [],
                                          "manifest_entry_names" => [],
                                          "metadata_entry_names" => [],
                                          "unknown_entry_names" => [],
                                          "archive_extraction_status" => "failed",
                                          "archive_extraction_warnings" => []
                                        },
                                        empty_extraction_fields
                                      )

                                    # Accumulator of successfully stored attachment maps (clarification 4).
                                    extract_att_acc = %{
                                      "inventory" => %{},
                                      "markdown_maps" => [],
                                      "manifest_maps" => [],
                                      "bundle" => %{},
                                      "merged" => %{},
                                      "merge_summary" => %{},
                                      "cleaned" => %{},
                                      "cleaning_summary" => %{}
                                    }

                                    put_extract_acc = fn acc ->
                                      Process.put({:cam_2a2_att_acc, self()}, acc)
                                      acc
                                    end

                                    extract_att_acc = put_extract_acc.(extract_att_acc)

                                    {archive_stats, extract_att_acc} =
                                      try do
                                        listed =
                                          case :zip.table(zip_body) do
                                            {:ok, entries} when is_list(entries) ->
                                              {:ok, entries}

                                            _ ->
                                              case :zip.zip_open(zip_body, [:memory]) do
                                                {:ok, handle} ->
                                                  result =
                                                    case :zip.zip_list_dir(handle) do
                                                      {:ok, entries} when is_list(entries) ->
                                                        {:ok, entries}

                                                      other ->
                                                        {:error, other}
                                                    end

                                                  _ = :zip.zip_close(handle)
                                                  result

                                                other ->
                                                  {:error, other}
                                              end
                                          end

                                        case listed do
                                          {:ok, raw_entries} ->
                                            names =
                                              raw_entries
                                              |> Enum.map(zip_entry_name)
                                              |> Enum.reject(&is_nil/1)
                                              |> Enum.reject(fn n -> String.contains?(n, "..") end)

                                            classified =
                                              Enum.map(names, fn n ->
                                                %{
                                                  "archive_path" => n,
                                                  "entry_type" => classify_entry.(n)
                                                }
                                              end)

                                            md_names =
                                              classified
                                              |> Enum.filter(&(&1["entry_type"] == "MARKDOWN"))
                                              |> Enum.map(& &1["archive_path"])

                                            man_names =
                                              classified
                                              |> Enum.filter(&(&1["entry_type"] == "MANIFEST"))
                                              |> Enum.map(& &1["archive_path"])

                                            meta_names =
                                              classified
                                              |> Enum.filter(&(&1["entry_type"] == "PAGE_METADATA"))
                                              |> Enum.map(& &1["archive_path"])

                                            unknown_names =
                                              classified
                                              |> Enum.filter(&(&1["entry_type"] == "UNKNOWN"))
                                              |> Enum.map(& &1["archive_path"])

                                            inventory_doc = %{
                                              "archive_version" => "1.0.0",
                                              "digitization_job_id" => job_id,
                                              "digitization_run_id" => run_id,
                                              "entry_count" => length(classified),
                                              "entries" => classified
                                            }

                                            {inv_map, inv_warnings} =
                                              case store_json_attachment.(
                                                     inventory_doc,
                                                     "cam_archive_inventory.json"
                                                   ) do
                                                {:ok, m} ->
                                                  {m, []}

                                                {:error, reason} ->
                                                  workflow_log.(
                                                    "digitize_download_0",
                                                    "inventory_store_failed",
                                                    %{"reason" => safe_str.(reason)}
                                                  )

                                                  {%{}, ["INVENTORY_STORE_FAILED"]}
                                              end

                                            extract_att_acc =
                                              put_extract_acc.(
                                                Map.put(extract_att_acc, "inventory", inv_map || %{})
                                              )

                                            inv_stats = %{
                                              "archive_entry_count" => length(classified),
                                              "markdown_entry_count" => length(md_names),
                                              "manifest_present" => man_names != [],
                                              "metadata_entry_count" => length(meta_names),
                                              "archive_inspection_status" => "completed",
                                              "archive_inventory_attachment_key" =>
                                                first_attachment_key.(inv_map),
                                              "markdown_entry_names" => md_names,
                                              "manifest_entry_names" => man_names,
                                              "metadata_entry_names" => meta_names,
                                              "unknown_entry_names" => unknown_names
                                            }

                                            warnings = inv_warnings
                                            zip_size = byte_size(zip_body)

                                            limit_hit? =
                                              zip_size > max_zip_bytes or
                                                length(classified) > max_entries

                                            if limit_hit? do
                                              stats =
                                                Map.merge(
                                                  inv_stats,
                                                  Map.merge(empty_extraction_fields, %{
                                                    "archive_extraction_status" => "failed",
                                                    "archive_extraction_warnings" =>
                                                      Enum.uniq([
                                                        "ARCHIVE_EXTRACTION_LIMIT_EXCEEDED"
                                                        | warnings
                                                      ]),
                                                    "extraction_status" => "failed"
                                                  })
                                                )

                                              {stats, extract_att_acc}
                                            else
                                              unzipped =
                                                case :zip.unzip(zip_body, [:memory]) do
                                                  {:ok, files} when is_list(files) ->
                                                    {:ok, files}

                                                  {:error, reason} ->
                                                    {:error, reason}

                                                  other ->
                                                    {:error, other}
                                                end

                                              case unzipped do
                                                {:error, reason} ->
                                                  workflow_log.(
                                                    "digitize_download_0",
                                                    "unzip_failed",
                                                    %{"reason" => safe_str.(reason)}
                                                  )

                                                  stats =
                                                    Map.merge(
                                                      inv_stats,
                                                      Map.merge(empty_extraction_fields, %{
                                                        "archive_extraction_status" => "failed",
                                                        "archive_extraction_warnings" =>
                                                          Enum.uniq(["ARCHIVE_UNZIP_FAILED" | warnings]),
                                                        "extraction_status" => "failed"
                                                      })
                                                    )

                                                  {stats, extract_att_acc}

                                                {:ok, mem_files} ->
                                                  unsafe_path? = fn n ->
                                                    s = to_string(n || "")
                                                    norm = String.replace(s, "\\", "/")
                                                    parts = String.split(norm, "/")

                                                    cond do
                                                      String.contains?(s, <<0>>) ->
                                                        true

                                                      String.starts_with?(norm, "/") ->
                                                        true

                                                      String.match?(s, ~r/^[A-Za-z]:/) ->
                                                        true

                                                      Enum.any?(parts, &(&1 == "..")) ->
                                                        true

                                                      true ->
                                                        false
                                                    end
                                                  end

                                                  {safe_files, unsafe_seen?} =
                                                    mem_files
                                                    |> Enum.reduce({[], false}, fn item,
                                                                                  {acc, unsafe?} ->
                                                      case item do
                                                        {name, bin}
                                                        when (is_list(name) or is_binary(name)) and
                                                               is_binary(bin) ->
                                                          n =
                                                            if is_list(name),
                                                              do: List.to_string(name),
                                                              else: to_string(name)

                                                          n = String.replace(n, "\\", "/")

                                                          if unsafe_path?.(n) do
                                                            {acc, true}
                                                          else
                                                            {[{n, bin} | acc], unsafe?}
                                                          end

                                                        _ ->
                                                          {acc, unsafe?}
                                                      end
                                                    end)

                                                  safe_files = Enum.reverse(safe_files)

                                                  warnings =
                                                    if unsafe_seen? do
                                                      ["ARCHIVE_UNSAFE_ENTRY" | warnings]
                                                    else
                                                      warnings
                                                    end

                                                  total_uncomp =
                                                    Enum.reduce(safe_files, 0, fn {_n, b}, s ->
                                                      s + byte_size(b)
                                                    end)

                                                  if total_uncomp > max_uncompressed_bytes do
                                                    stats =
                                                      Map.merge(
                                                        inv_stats,
                                                        Map.merge(empty_extraction_fields, %{
                                                          "archive_extraction_status" => "failed",
                                                          "archive_extraction_warnings" =>
                                                            Enum.uniq([
                                                              "ARCHIVE_EXTRACTION_LIMIT_EXCEEDED"
                                                              | warnings
                                                            ]),
                                                          "extraction_status" => "failed"
                                                        })
                                                      )

                                                    {stats, extract_att_acc}
                                                  else
                                                    intake_local =
                                                      Map.get(step_results, "cam_intake_0") || %{}

                                                    cam_atts_raw =
                                                      Map.get(intake_local, "cam_attachments") || []

                                                    cam_atts_raw =
                                                      if is_list(cam_atts_raw),
                                                        do: cam_atts_raw,
                                                        else: []

                                                    submit_local =
                                                      Map.get(step_results, "digitize_submit_0") ||
                                                        %{}

                                                    # Canonical source sources with sequence stamped
                                                    # once from intake order (Build 2A.2 mapping base).
                                                    cam_atts_local =
                                                      cond do
                                                        cam_atts_raw != [] ->
                                                          cam_atts_raw
                                                          |> Enum.with_index(1)
                                                          |> Enum.map(fn {a, i} ->
                                                            a = if is_map(a), do: a, else: %{}
                                                            name =
                                                              Map.get(a, "filename") ||
                                                                Map.get(a, "name")

                                                            seq0 = Map.get(a, "sequence")

                                                            seq =
                                                              if is_integer(seq0) and seq0 > 0,
                                                                do: seq0,
                                                                else: i

                                                            pf = Map.get(a, "page_from")
                                                            pt = Map.get(a, "page_to")

                                                            {pf, pt} =
                                                              cond do
                                                                is_integer(pf) and is_integer(pt) and
                                                                    pf > 0 and pt >= pf ->
                                                                  {pf, pt}

                                                                true ->
                                                                  case parse_page_range.(name) do
                                                                    {:ok, f, t} -> {f, t}
                                                                    _ -> {pf, pt}
                                                                  end
                                                              end

                                                            Map.merge(a, %{
                                                              "sequence" => seq,
                                                              "filename" => name,
                                                              "page_from" => pf,
                                                              "page_to" => pt
                                                            })
                                                          end)

                                                        true ->
                                                          files0 =
                                                            Map.get(submit_local, "input_files") ||
                                                              Map.get(poll, "input_files") ||
                                                              []

                                                          files0 =
                                                            if is_list(files0), do: files0, else: []

                                                          files0
                                                          |> Enum.with_index(1)
                                                          |> Enum.map(fn {name, i} ->
                                                            {pf, pt} =
                                                              case parse_page_range.(name) do
                                                                {:ok, f, t} -> {f, t}
                                                                _ -> {nil, nil}
                                                              end

                                                            %{
                                                              "sequence" => i,
                                                              "filename" => name,
                                                              "attachment_id" => nil,
                                                              "page_from" => pf,
                                                              "page_to" => pt
                                                            }
                                                          end)
                                                      end

                                                    input_files_local =
                                                      Enum.map(cam_atts_local, & &1["filename"])

                                                    # filename / sequence lookup; sequence is the
                                                    # canonical source_sequence for mapping.
                                                    source_by_sequence =
                                                      Enum.reduce(cam_atts_local, %{}, fn a, acc ->
                                                        Map.put(acc, a["sequence"], a)
                                                      end)

                                                    index_by_exact =
                                                      Enum.reduce(cam_atts_local, %{}, fn a, acc ->
                                                        name = a["filename"]
                                                        seq = a["sequence"]

                                                        if is_binary(name),
                                                          do: Map.put(acc, name, seq),
                                                          else: acc
                                                      end)

                                                    index_by_ci =
                                                      Enum.reduce(cam_atts_local, %{}, fn a, acc ->
                                                        name = a["filename"]
                                                        seq = a["sequence"]

                                                        if is_binary(name) do
                                                          k = String.downcase(name)

                                                          case Map.get(acc, k) do
                                                            nil ->
                                                              Map.put(acc, k, {:unique, seq})

                                                            {:unique, _} ->
                                                              Map.put(acc, k, :ambiguous)

                                                            :ambiguous ->
                                                              acc
                                                          end
                                                        else
                                                          acc
                                                        end
                                                      end)

                                                    part_ranges =
                                                      Enum.reduce(cam_atts_local, %{}, fn a, acc ->
                                                        seq = a["sequence"]
                                                        pf = a["page_from"]
                                                        pt = a["page_to"]

                                                        range =
                                                          if is_integer(pf) and is_integer(pt) and
                                                               pf > 0 and pt >= pf do
                                                            %{"from" => pf, "to" => pt}
                                                          else
                                                            nil
                                                          end

                                                        Map.put(acc, seq, range)
                                                      end)

                                                    {md_candidates, man_candidates, meta_candidates,
                                                     map_warnings} =
                                                      Enum.reduce(
                                                        safe_files,
                                                        {[], [], [], []},
                                                        fn {apath, bin}, {mds, mans, metas, ws} ->
                                                          et = classify_entry.(apath)
                                                          folder = parent_folder.(apath)

                                                          case et do
                                                            "MARKDOWN" ->
                                                              case map_source_index.(
                                                                     folder,
                                                                     index_by_exact,
                                                                     index_by_ci
                                                                   ) do
                                                                {:ok, seq} ->
                                                                  src =
                                                                    Map.get(source_by_sequence, seq) ||
                                                                      %{}

                                                                  entry = %{
                                                                    "path" => apath,
                                                                    "bin" => bin,
                                                                    "source_index" => seq,
                                                                    "source_sequence" => seq,
                                                                    "source_attachment_id" =>
                                                                      Map.get(src, "attachment_id"),
                                                                    "source_filename" =>
                                                                      Map.get(src, "filename") ||
                                                                        Map.get(
                                                                          src,
                                                                          "source_filename"
                                                                        ),
                                                                    "page_from" =>
                                                                      Map.get(src, "page_from"),
                                                                    "page_to" =>
                                                                      Map.get(src, "page_to"),
                                                                    "unmapped" => false
                                                                  }

                                                                  {[entry | mds], mans, metas, ws}

                                                                :ambiguous ->
                                                                  entry = %{
                                                                    "path" => apath,
                                                                    "bin" => bin,
                                                                    "source_index" => nil,
                                                                    "source_filename" => nil,
                                                                    "unmapped" => true
                                                                  }

                                                                  {[entry | mds], mans, metas,
                                                                   [
                                                                     "MARKDOWN_SOURCE_AMBIGUOUS"
                                                                     | ws
                                                                   ]}

                                                                :unmapped ->
                                                                  entry = %{
                                                                    "path" => apath,
                                                                    "bin" => bin,
                                                                    "source_index" => nil,
                                                                    "source_filename" => nil,
                                                                    "unmapped" => true
                                                                  }

                                                                  {[entry | mds], mans, metas,
                                                                   [
                                                                     "MARKDOWN_SOURCE_UNMAPPED"
                                                                     | ws
                                                                   ]}
                                                              end

                                                            "MANIFEST" ->
                                                              {mds, [{apath, bin} | mans], metas, ws}

                                                            "PAGE_METADATA" ->
                                                              case map_source_index.(
                                                                     folder,
                                                                     index_by_exact,
                                                                     index_by_ci
                                                                   ) do
                                                                {:ok, seq} ->
                                                                  src =
                                                                    Map.get(source_by_sequence, seq) ||
                                                                      %{}

                                                                  entry = %{
                                                                    "path" => apath,
                                                                    "bin" => bin,
                                                                    "source_index" => seq,
                                                                    "source_filename" =>
                                                                      Map.get(src, "filename"),
                                                                    "basename" =>
                                                                      Path.basename(apath),
                                                                    "mapped" => true
                                                                  }

                                                                  {mds, mans, [entry | metas], ws}

                                                                :ambiguous ->
                                                                  entry = %{
                                                                    "path" => apath,
                                                                    "bin" => bin,
                                                                    "source_index" => nil,
                                                                    "source_filename" => nil,
                                                                    "basename" =>
                                                                      Path.basename(apath),
                                                                    "mapped" => false
                                                                  }

                                                                  {mds, mans, [entry | metas],
                                                                   [
                                                                     "METADATA_SOURCE_AMBIGUOUS"
                                                                     | ws
                                                                   ]}

                                                                :unmapped ->
                                                                  entry = %{
                                                                    "path" => apath,
                                                                    "bin" => bin,
                                                                    "source_index" => nil,
                                                                    "source_filename" => nil,
                                                                    "basename" =>
                                                                      Path.basename(apath),
                                                                    "mapped" => false
                                                                  }

                                                                  {mds, mans, [entry | metas],
                                                                   [
                                                                     "METADATA_SOURCE_UNMAPPED"
                                                                     | ws
                                                                   ]}
                                                              end

                                                            _ ->
                                                              {mds, mans, metas, ws}
                                                          end
                                                        end
                                                      )

                                                    warnings =
                                                      Enum.uniq(map_warnings ++ warnings)

                                                    {md_mapped, md_unmapped} =
                                                      Enum.split_with(
                                                        md_candidates,
                                                        fn e -> e["unmapped"] != true end
                                                      )

                                                    md_by_index =
                                                      md_mapped
                                                      |> Enum.group_by(& &1["source_index"])
                                                      |> Enum.map(fn {idx, list} ->
                                                        chosen =
                                                          list
                                                          |> Enum.sort_by(& &1["path"])
                                                          |> List.first()

                                                        {idx, chosen}
                                                      end)
                                                      |> Map.new()

                                                    warnings =
                                                      if length(md_mapped) > map_size(md_by_index) do
                                                        ["MARKDOWN_MULTI_PER_SOURCE" | warnings]
                                                      else
                                                        warnings
                                                      end

                                                    # Storage labels use sorted sequences; identity
                                                    # fields come from item source_* stamps (C1).
                                                    {raw_parts, md_maps, md_warnings, merge_parts} =
                                                      Enum.reduce(
                                                        Enum.sort(Map.keys(md_by_index)),
                                                        {[], [], [], []},
                                                        fn seq, {parts, maps, ws, mparts} ->
                                                          item = Map.get(md_by_index, seq)

                                                          label_n =
                                                            length(parts) + 1

                                                          fname =
                                                            "cam_raw_part_#{String.pad_leading(to_string(label_n), 2, "0")}.md"

                                                          case store_bytes_attachment.(
                                                                 item["bin"],
                                                                 "text/markdown",
                                                                 fname
                                                               ) do
                                                            {:ok, m} ->
                                                              key = first_attachment_key.(m)

                                                              part = %{
                                                                "part" => item["source_sequence"],
                                                                "source_filename" =>
                                                                  item["source_filename"],
                                                                "archive_path" => item["path"],
                                                                "attachment_key" => key
                                                              }

                                                              mpart = %{
                                                                "source_attachment_id" =>
                                                                  item["source_attachment_id"],
                                                                "source_filename" =>
                                                                  item["source_filename"],
                                                                "sequence" =>
                                                                  item["source_sequence"],
                                                                "page_from" => item["page_from"],
                                                                "page_to" => item["page_to"],
                                                                "archive_entry_name" =>
                                                                  item["path"],
                                                                "markdown_attachment_key" => key,
                                                                "markdown_bytes" => item["bin"]
                                                              }

                                                              {parts ++ [part], maps ++ [m], ws,
                                                               mparts ++ [mpart]}

                                                            {:error, reason} ->
                                                              workflow_log.(
                                                                "digitize_download_0",
                                                                "markdown_store_failed",
                                                                %{
                                                                  "sequence" =>
                                                                    item["source_sequence"],
                                                                  "reason" => safe_str.(reason)
                                                                }
                                                              )

                                                              {parts, maps,
                                                               ["MARKDOWN_STORE_FAILED" | ws],
                                                               mparts}
                                                          end
                                                        end
                                                      )

                                                    unmapped_markdown_count = length(md_unmapped)

                                                    {raw_parts, md_maps, md_warnings} =
                                                      md_unmapped
                                                      |> Enum.sort_by(& &1["path"])
                                                      |> Enum.with_index(1)
                                                      |> Enum.reduce(
                                                        {raw_parts, md_maps, md_warnings},
                                                        fn {item, uidx}, {parts, maps, ws} ->
                                                          fname =
                                                            "cam_raw_unmapped_#{String.pad_leading(to_string(uidx), 2, "0")}.md"

                                                          case store_bytes_attachment.(
                                                                 item["bin"],
                                                                 "text/markdown",
                                                                 fname
                                                               ) do
                                                            {:ok, m} ->
                                                              key = first_attachment_key.(m)

                                                              part = %{
                                                                "part" => nil,
                                                                "source_filename" => nil,
                                                                "archive_path" => item["path"],
                                                                "attachment_key" => key,
                                                                "unmapped" => true
                                                              }

                                                              {parts ++ [part], maps ++ [m], ws}

                                                            {:error, reason} ->
                                                              workflow_log.(
                                                                "digitize_download_0",
                                                                "markdown_store_failed",
                                                                %{
                                                                  "unmapped" => true,
                                                                  "reason" => safe_str.(reason)
                                                                }
                                                              )

                                                              {parts, maps,
                                                               ["MARKDOWN_STORE_FAILED" | ws]}
                                                          end
                                                        end
                                                      )

                                                    extract_att_acc =
                                                      put_extract_acc.(
                                                        Map.put(
                                                          extract_att_acc,
                                                          "markdown_maps",
                                                          md_maps
                                                        )
                                                      )

                                                    warnings = Enum.uniq(md_warnings ++ warnings)

                                                    man_list = Enum.reverse(man_candidates)

                                                    man_ws0 =
                                                      cond do
                                                        man_list == [] ->
                                                          ["MANIFEST_MISSING"]

                                                        length(man_list) > 1 ->
                                                          ["ARCHIVE_MANIFEST_AMBIGUOUS"]

                                                        true ->
                                                          []
                                                      end

                                                    {man_keys, man_maps, man_valid_any?, man_ws} =
                                                      Enum.reduce(
                                                        Enum.with_index(man_list, 1),
                                                        {[], [], false, man_ws0},
                                                        fn {{apath, bin}, i},
                                                           {keys, maps, valid?, ws} ->
                                                          fname =
                                                            if length(man_list) == 1 do
                                                              "cam_manifest.json"
                                                            else
                                                              "cam_manifest_#{String.pad_leading(to_string(i), 2, "0")}.json"
                                                            end

                                                          decode_ok? =
                                                            case Jason.decode(bin) do
                                                              {:ok, _} -> true
                                                              _ -> false
                                                            end

                                                          case store_bytes_attachment.(
                                                                 bin,
                                                                 "application/json",
                                                                 fname
                                                               ) do
                                                            {:ok, m} ->
                                                              key = first_attachment_key.(m)

                                                              ws2 =
                                                                if decode_ok? do
                                                                  ws
                                                                else
                                                                  ["MANIFEST_JSON_INVALID" | ws]
                                                                end

                                                              {keys ++ [key], maps ++ [m],
                                                               valid? or decode_ok?, ws2}

                                                            {:error, reason} ->
                                                              workflow_log.(
                                                                "digitize_download_0",
                                                                "manifest_store_failed",
                                                                %{
                                                                  "path" => apath,
                                                                  "reason" => safe_str.(reason)
                                                                }
                                                              )

                                                              {keys, maps, valid?,
                                                               ["MANIFEST_STORE_FAILED" | ws]}
                                                          end
                                                        end
                                                      )

                                                    extract_att_acc =
                                                      put_extract_acc.(
                                                        Map.put(
                                                          extract_att_acc,
                                                          "manifest_maps",
                                                          man_maps
                                                        )
                                                      )

                                                    warnings = Enum.uniq(man_ws ++ warnings)

                                                    meta_list = Enum.reverse(meta_candidates)

                                                    {bundle_pages, succ_local_by_part, succ_original,
                                                     meta_parsed, meta_invalid, meta_ws} =
                                                      Enum.reduce(
                                                        meta_list,
                                                        {[], %{}, MapSet.new(), 0, 0, []},
                                                        fn item,
                                                           {pages, local_map, orig_set, parsed,
                                                            invalid, ws} ->
                                                          idx = item["source_index"]
                                                          mapped? = item["mapped"] == true
                                                          base = item["basename"]
                                                          path = item["path"]
                                                          bin = item["bin"]
                                                          range =
                                                            if is_integer(idx),
                                                              do: Map.get(part_ranges, idx),
                                                              else: nil

                                                          {local_page, page_ok?} =
                                                            case parse_page_num.(base) do
                                                              {:ok, n} -> {n, true}
                                                              _ -> {nil, false}
                                                            end

                                                          {decoded, parse_ok?} =
                                                            case Jason.decode(bin) do
                                                              {:ok, obj} when is_map(obj) ->
                                                                {obj, true}

                                                              {:ok, _} ->
                                                                {nil, false}

                                                              _ ->
                                                                {nil, false}
                                                            end

                                                          page_count =
                                                            if is_map(range) do
                                                              range["to"] - range["from"] + 1
                                                            else
                                                              nil
                                                            end

                                                          out_of_range? =
                                                            page_ok? and is_integer(page_count) and
                                                              (local_page < 1 or
                                                                 local_page > page_count)

                                                          original =
                                                            cond do
                                                              not page_ok? or out_of_range? ->
                                                                nil

                                                              is_map(range) ->
                                                                range["from"] + local_page - 1

                                                              true ->
                                                                nil
                                                            end

                                                          {parsed2, invalid2, ws2} =
                                                            cond do
                                                              not page_ok? ->
                                                                {parsed, invalid + 1,
                                                                 [
                                                                   "METADATA_PAGE_UNPARSEABLE"
                                                                   | ws
                                                                 ]}

                                                              out_of_range? ->
                                                                # Preserve entry in bundle;
                                                                # exclude from success/missing sets.
                                                                parsed_n =
                                                                  if parse_ok?,
                                                                    do: parsed + 1,
                                                                    else: parsed

                                                                invalid_n =
                                                                  if parse_ok?,
                                                                    do: invalid,
                                                                    else: invalid + 1

                                                                {parsed_n, invalid_n,
                                                                 [
                                                                   "METADATA_PAGE_OUT_OF_RANGE"
                                                                   | ws
                                                                 ]}

                                                              parse_ok? ->
                                                                {parsed + 1, invalid, ws}

                                                              true ->
                                                                {parsed, invalid + 1,
                                                                 ["METADATA_JSON_INVALID" | ws]}
                                                            end

                                                          page_row = %{
                                                            "source_index" => idx,
                                                            "source_filename" =>
                                                              item["source_filename"],
                                                            "mapped" => mapped?,
                                                            "archive_path" => path,
                                                            "local_page_number" => local_page,
                                                            "original_page_number" => original,
                                                            "out_of_range" => out_of_range?,
                                                            "json_parsed" => parse_ok?,
                                                            "metadata" =>
                                                              if(parse_ok?, do: decoded, else: nil),
                                                            "raw_preview" =>
                                                              if parse_ok? do
                                                                nil
                                                              else
                                                                bin
                                                                |> safe_str.()
                                                                |> String.slice(0, 500)
                                                              end
                                                          }

                                                          # Clarification 1: successful local pages
                                                          # from mapped + parsable page_NNN, even if
                                                          # JSON body did not decode.
                                                          # Clarification 3: exclude out-of-range.
                                                          {local_map2, orig_set2} =
                                                            if mapped? and page_ok? and not out_of_range? do
                                                              part_key = to_string(idx)
                                                              prev =
                                                                Map.get(local_map, part_key) || []

                                                              local_map =
                                                                Map.put(
                                                                  local_map,
                                                                  part_key,
                                                                  prev
                                                                  |> Kernel.++([local_page])
                                                                  |> Enum.uniq()
                                                                  |> Enum.sort()
                                                                )

                                                              orig_set =
                                                                if is_integer(original) do
                                                                  MapSet.put(orig_set, original)
                                                                else
                                                                  orig_set
                                                                end

                                                              {local_map, orig_set}
                                                            else
                                                              {local_map, orig_set}
                                                            end

                                                          {[page_row | pages], local_map2, orig_set2,
                                                           parsed2, invalid2, ws2}
                                                        end
                                                      )

                                                    bundle_pages = Enum.reverse(bundle_pages)
                                                    warnings = Enum.uniq(meta_ws ++ warnings)

                                                    successful_original_pages =
                                                      succ_original
                                                      |> MapSet.to_list()
                                                      |> Enum.sort()

                                                    successful_local_pages_by_part =
                                                      succ_local_by_part

                                                    {missing_local_by_part, missing_original} =
                                                      Enum.reduce(
                                                        Map.keys(part_ranges),
                                                        {%{}, MapSet.new()},
                                                        fn idx, {ml, mo} ->
                                                          range = Map.get(part_ranges, idx)
                                                          part_key = to_string(idx)

                                                          if is_map(range) do
                                                            count =
                                                              range["to"] - range["from"] + 1

                                                            expected = Enum.to_list(1..count)

                                                            have =
                                                              Map.get(
                                                                successful_local_pages_by_part,
                                                                part_key
                                                              ) || []

                                                            miss =
                                                              Enum.filter(expected, fn p ->
                                                                p not in have
                                                              end)

                                                            ml = Map.put(ml, part_key, miss)

                                                            mo =
                                                              Enum.reduce(miss, mo, fn p, acc ->
                                                                MapSet.put(
                                                                  acc,
                                                                  range["from"] + p - 1
                                                                )
                                                              end)

                                                            {ml, mo}
                                                          else
                                                            {ml, mo}
                                                          end
                                                        end
                                                      )

                                                    missing_original_pages =
                                                      missing_original
                                                      |> MapSet.to_list()
                                                      |> Enum.sort()

                                                    # Clarification 2: metadata_entry_count vs pages_succeeded
                                                    pages_succeeded =
                                                      Map.get(usage, "pages_succeeded")

                                                    warnings =
                                                      if is_integer(pages_succeeded) and
                                                           length(meta_names) != pages_succeeded do
                                                        ["METADATA_COUNT_MISMATCH" | warnings]
                                                      else
                                                        warnings
                                                      end

                                                    warnings =
                                                      if unknown_names != [] do
                                                        ["UNKNOWN_ARCHIVE_ENTRIES_PRESENT" | warnings]
                                                      else
                                                        warnings
                                                      end

                                                    parts_summary =
                                                      Enum.map(Enum.sort(Map.keys(part_ranges)), fn idx ->
                                                        range = Map.get(part_ranges, idx)
                                                        part_key = to_string(idx)

                                                        local_ok =
                                                          Map.get(
                                                            successful_local_pages_by_part,
                                                            part_key
                                                          ) || []

                                                        local_miss =
                                                          Map.get(missing_local_by_part, part_key) ||
                                                            []

                                                        {from, to} =
                                                          if is_map(range) do
                                                            {range["from"], range["to"]}
                                                          else
                                                            {nil, nil}
                                                          end

                                                        orig_ok =
                                                          if is_integer(from) do
                                                            Enum.map(local_ok, &(&1 + from - 1))
                                                          else
                                                            []
                                                          end

                                                        orig_miss =
                                                          if is_integer(from) do
                                                            Enum.map(local_miss, &(&1 + from - 1))
                                                          else
                                                            []
                                                          end

                                                        %{
                                                          "part" => idx,
                                                          "source_filename" =>
                                                            Enum.at(input_files_local, idx - 1),
                                                          "page_from" => from,
                                                          "page_to" => to,
                                                          "successful_local_pages" => local_ok,
                                                          "missing_local_pages" => local_miss,
                                                          "successful_original_pages" => orig_ok,
                                                          "missing_original_pages" => orig_miss
                                                        }
                                                      end)

                                                    bundle_doc = %{
                                                      "bundle_version" => "1.0.0",
                                                      "digitization_job_id" => job_id,
                                                      "digitization_run_id" => run_id,
                                                      "usage" => usage,
                                                      "metadata_entry_count" => length(meta_names),
                                                      "metadata_mapped_count" =>
                                                        Enum.count(meta_list, &(&1["mapped"] == true)),
                                                      "metadata_parsed_count" => meta_parsed,
                                                      "metadata_invalid_count" => meta_invalid,
                                                      "entries" => bundle_pages,
                                                      "parts" => parts_summary,
                                                      "pages" => bundle_pages
                                                    }

                                                    {bundle_map, bundle_ws} =
                                                      case store_json_attachment.(
                                                             bundle_doc,
                                                             "cam_page_metadata_bundle.json"
                                                           ) do
                                                        {:ok, m} ->
                                                          {m, []}

                                                        {:error, reason} ->
                                                          workflow_log.(
                                                            "digitize_download_0",
                                                            "metadata_bundle_store_failed",
                                                            %{"reason" => safe_str.(reason)}
                                                          )

                                                          {%{}, ["METADATA_BUNDLE_STORE_FAILED"]}
                                                      end

                                                    extract_att_acc =
                                                      put_extract_acc.(
                                                        Map.put(
                                                          extract_att_acc,
                                                          "bundle",
                                                          bundle_map || %{}
                                                        )
                                                      )

                                                    warnings = Enum.uniq(bundle_ws ++ warnings)

                                                    hard_fail_codes = [
                                                      "ARCHIVE_EXTRACTION_LIMIT_EXCEEDED",
                                                      "ARCHIVE_UNZIP_FAILED",
                                                      "ARCHIVE_UNSAFE_ENTRY",
                                                      "MARKDOWN_STORE_FAILED",
                                                      "METADATA_BUNDLE_STORE_FAILED"
                                                    ]

                                                    extraction_status =
                                                      cond do
                                                        Enum.any?(warnings, &(&1 in hard_fail_codes)) ->
                                                          "failed"

                                                        warnings != [] ->
                                                          "completed_with_warnings"

                                                        true ->
                                                          "completed"
                                                      end

                                                    # ── Build 2B.1: ordered raw Markdown merge ──
                                                    sanitize_boundary_meta = fn val ->
                                                      s = to_string(val || "")

                                                      s
                                                      |> String.replace("\r", " ")
                                                      |> String.replace("\n", " ")
                                                      |> String.replace("-->", "--&gt;")
                                                    end

                                                    merge_default = %{
                                                      "merge_status" => "not_started",
                                                      "merge_warnings" => [],
                                                      "merged_markdown_attachment_key" => nil,
                                                      "merge_summary_attachment_key" => nil,
                                                      "merged_markdown_part_count" => 0,
                                                      "merged_markdown_byte_size" => nil,
                                                      "merged_markdown_sources" => [],
                                                      "markdown_merged" => false,
                                                      "markdown_cleaned" => false,
                                                      "cleaning_status" => "not_started",
                                                      "cleaning_warnings" => [
                                                        "CLEANING_NOT_STARTED_MERGE_UNAVAILABLE"
                                                      ],
                                                      "cleaning_rules_version" => "1.0.0",
                                                      "cleaned_markdown_attachment_key" => nil,
                                                      "cleaned_markdown_attachment_map" => %{},
                                                      "cleaning_summary_attachment_key" => nil,
                                                      "cleaning_input_byte_size" => nil,
                                                      "cleaned_markdown_byte_size" => nil,
                                                      "cleaning_changed" => false,
                                                      "cleaning_transform_counts" => %{
                                                        "utf8_bom_removed" => 0,
                                                        "crlf_normalized" => 0,
                                                        "lone_cr_normalized" => 0,
                                                        "nul_bytes_removed" => 0,
                                                        "markdown_inline_base64_images_removed" =>
                                                          0,
                                                        "html_base64_images_removed" => 0,
                                                        "markdown_reference_base64_images_removed" =>
                                                          0,
                                                        "final_newline_added" => 0
                                                      },
                                                      "cleaning_part_boundaries_preserved" => nil,
                                                      "cleaning_boundary_counts" => %{
                                                        "input_start_count" => nil,
                                                        "input_end_count" => nil,
                                                        "output_start_count" => nil,
                                                        "output_end_count" => nil
                                                      }
                                                    }

                                                    {merge_fields, extract_att_acc} =
                                                      try do
                                                        extraction_ok? =
                                                          extraction_status in [
                                                            "completed",
                                                            "completed_with_warnings"
                                                          ]

                                                        cond do
                                                          not extraction_ok? ->
                                                            {Map.put(
                                                               merge_default,
                                                               "merge_warnings",
                                                               [
                                                                 "MERGE_NOT_STARTED_EXTRACTION_UNAVAILABLE"
                                                               ]
                                                             ), extract_att_acc}

                                                          merge_parts == [] and
                                                              unmapped_markdown_count == 0 and
                                                                length(cam_atts_local) == 0 ->
                                                            {Map.put(
                                                               merge_default,
                                                               "merge_warnings",
                                                               [
                                                                 "MERGE_NOT_STARTED_EXTRACTION_UNAVAILABLE"
                                                               ]
                                                             ), extract_att_acc}

                                                          true ->
                                                            expected_markdown_count =
                                                              length(cam_atts_local)

                                                            expected_sequences =
                                                              cam_atts_local
                                                              |> Enum.map(& &1["sequence"])
                                                              |> Enum.sort()

                                                            actual_sequences =
                                                              merge_parts
                                                              |> Enum.map(& &1["sequence"])
                                                              |> Enum.sort()

                                                            fail_order = fn codes ->
                                                              fields =
                                                                Map.merge(merge_default, %{
                                                                  "merge_status" => "failed",
                                                                  "merge_warnings" =>
                                                                    Enum.uniq(codes),
                                                                  "markdown_merged" => false
                                                                })

                                                              workflow_log.(
                                                                "digitize_download_0",
                                                                "markdown_merge_failed",
                                                                %{
                                                                  "merge_status" => "failed",
                                                                  "merge_warnings" =>
                                                                    Enum.uniq(codes),
                                                                  "merge_part_count" =>
                                                                    length(merge_parts),
                                                                  "expected_markdown_count" =>
                                                                    expected_markdown_count,
                                                                  "unmapped_markdown_count" =>
                                                                    unmapped_markdown_count
                                                                }
                                                              )

                                                              {fields, extract_att_acc}
                                                            end

                                                            seqs_valid? =
                                                              Enum.all?(merge_parts, fn p ->
                                                                is_integer(p["sequence"]) and
                                                                  p["sequence"] > 0 and
                                                                  is_binary(p["source_filename"]) and
                                                                  p["source_filename"] != "" and
                                                                  is_binary(p["markdown_bytes"])
                                                              end)

                                                            uniq_seqs? =
                                                              length(actual_sequences) ==
                                                                length(Enum.uniq(actual_sequences))

                                                            cond do
                                                              unmapped_markdown_count != 0 or
                                                                  length(merge_parts) !=
                                                                    expected_markdown_count or
                                                                    actual_sequences !=
                                                                      expected_sequences ->
                                                                fail_order.([
                                                                  "MERGE_SOURCE_ORDER_UNAVAILABLE"
                                                                ])

                                                              not uniq_seqs? ->
                                                                fail_order.([
                                                                  "MERGE_DUPLICATE_SEQUENCE"
                                                                ])

                                                              not seqs_valid? ->
                                                                codes =
                                                                  if Enum.any?(merge_parts, fn p ->
                                                                       not is_binary(
                                                                         p["markdown_bytes"]
                                                                       )
                                                                     end) do
                                                                    [
                                                                      "MERGE_MARKDOWN_BYTES_UNAVAILABLE"
                                                                    ]
                                                                  else
                                                                    [
                                                                      "MERGE_SOURCE_ORDER_UNAVAILABLE"
                                                                    ]
                                                                  end

                                                                fail_order.(codes)

                                                              true ->
                                                                ordered =
                                                                  Enum.sort_by(
                                                                    merge_parts,
                                                                    & &1["sequence"]
                                                                  )

                                                                iodata =
                                                                  ordered
                                                                  |> Enum.with_index()
                                                                  |> Enum.flat_map(fn {p, i} ->
                                                                    seq = p["sequence"]
                                                                    src_f =
                                                                      sanitize_boundary_meta.(
                                                                        p["source_filename"]
                                                                      )

                                                                    arch =
                                                                      sanitize_boundary_meta.(
                                                                        p["archive_entry_name"]
                                                                      )

                                                                    range_s =
                                                                      case {p["page_from"],
                                                                            p["page_to"]} do
                                                                        {f, t}
                                                                        when is_integer(f) and
                                                                               is_integer(t) ->
                                                                          "#{f}-#{t}"

                                                                        _ ->
                                                                          "unknown"
                                                                      end

                                                                    start_m =
                                                                      "<!-- CAM_PART_START\n" <>
                                                                        "sequence: #{seq}\n" <>
                                                                        "source_file: #{src_f}\n" <>
                                                                        "original_page_range: #{range_s}\n" <>
                                                                        "archive_entry: #{arch}\n" <>
                                                                        "-->"

                                                                    end_m =
                                                                      "<!-- CAM_PART_END\n" <>
                                                                        "sequence: #{seq}\n" <>
                                                                        "-->"

                                                                    # Fixed wrappers; raw binary untouched (C3).
                                                                    mid = [
                                                                      start_m,
                                                                      "\n\n",
                                                                      p["markdown_bytes"],
                                                                      "\n\n",
                                                                      end_m
                                                                    ]

                                                                    if i == 0 do
                                                                      mid
                                                                    else
                                                                      ["\n\n" | mid]
                                                                    end
                                                                  end)

                                                                merged_bin =
                                                                  IO.iodata_to_binary(iodata)

                                                                merged_byte_size =
                                                                  byte_size(merged_bin)

                                                                compact_sources =
                                                                  Enum.map(ordered, fn p ->
                                                                    %{
                                                                      "source_filename" =>
                                                                        p["source_filename"],
                                                                      "sequence" => p["sequence"],
                                                                      "page_from" => p["page_from"],
                                                                      "page_to" => p["page_to"],
                                                                      "archive_entry_name" =>
                                                                        p["archive_entry_name"]
                                                                    }
                                                                  end)

                                                                summary_parts =
                                                                  Enum.map(ordered, fn p ->
                                                                    %{
                                                                      "source_attachment_id" =>
                                                                        p["source_attachment_id"],
                                                                      "source_filename" =>
                                                                        p["source_filename"],
                                                                      "sequence" => p["sequence"],
                                                                      "page_from" => p["page_from"],
                                                                      "page_to" => p["page_to"],
                                                                      "archive_entry_name" =>
                                                                        p["archive_entry_name"],
                                                                      "raw_markdown_attachment_key" =>
                                                                        p[
                                                                          "markdown_attachment_key"
                                                                        ],
                                                                      "raw_markdown_byte_size" =>
                                                                        byte_size(
                                                                          p["markdown_bytes"]
                                                                        )
                                                                    }
                                                                  end)

                                                                {merged_map, merge_ws, merged_key,
                                                                 markdown_merged?} =
                                                                  case store_bytes_attachment.(
                                                                         merged_bin,
                                                                         "text/markdown",
                                                                         "cam_merged_raw.md"
                                                                       ) do
                                                                    {:ok, m} ->
                                                                      {m, [],
                                                                       first_attachment_key.(m),
                                                                       true}

                                                                    {:error, reason} ->
                                                                      workflow_log.(
                                                                        "digitize_download_0",
                                                                        "merged_markdown_store_failed",
                                                                        %{
                                                                          "reason" =>
                                                                            safe_str.(reason)
                                                                        }
                                                                      )

                                                                      {%{},
                                                                       ["MERGED_MARKDOWN_STORE_FAILED"],
                                                                       nil, false}
                                                                  end

                                                                extract_att_acc =
                                                                  put_extract_acc.(
                                                                    Map.put(
                                                                      extract_att_acc,
                                                                      "merged",
                                                                      merged_map || %{}
                                                                    )
                                                                  )

                                                                {summary_map, merge_ws, summary_key} =
                                                                  if markdown_merged? do
                                                                    # Final merge_status may flip later if summary fails
                                                                    prelim_status = "completed"

                                                                    summary_doc = %{
                                                                      "merge_summary_version" =>
                                                                        "1.0.0",
                                                                      "boundary_format_version" =>
                                                                        "1.0.0",
                                                                      "build" => build_version,
                                                                      "digitization_job_id" =>
                                                                        job_id,
                                                                      "digitization_run_id" =>
                                                                        run_id,
                                                                      "merge_status" =>
                                                                        prelim_status,
                                                                      "part_count" =>
                                                                        length(ordered),
                                                                      "merged_byte_size" =>
                                                                        merged_byte_size,
                                                                      "successful_original_pages" =>
                                                                        successful_original_pages,
                                                                      "missing_original_pages" =>
                                                                        missing_original_pages,
                                                                      "parts" => summary_parts,
                                                                      "warnings" => merge_ws
                                                                    }

                                                                    case store_json_attachment.(
                                                                           summary_doc,
                                                                           "cam_merge_summary.json"
                                                                         ) do
                                                                      {:ok, m} ->
                                                                        {m, merge_ws,
                                                                         first_attachment_key.(m)}

                                                                      {:error, reason} ->
                                                                        workflow_log.(
                                                                          "digitize_download_0",
                                                                          "merge_summary_store_failed",
                                                                          %{
                                                                            "reason" =>
                                                                              safe_str.(reason)
                                                                          }
                                                                        )

                                                                        {%{},
                                                                         [
                                                                           "MERGE_SUMMARY_STORE_FAILED"
                                                                           | merge_ws
                                                                         ], nil}
                                                                    end
                                                                  else
                                                                    {%{}, merge_ws, nil}
                                                                  end

                                                                extract_att_acc =
                                                                  put_extract_acc.(
                                                                    Map.put(
                                                                      extract_att_acc,
                                                                      "merge_summary",
                                                                      summary_map || %{}
                                                                    )
                                                                  )

                                                                # Re-store summary with final status if needed
                                                                merge_status =
                                                                  cond do
                                                                    not markdown_merged? ->
                                                                      "failed"

                                                                    "MERGE_SUMMARY_STORE_FAILED" in
                                                                        merge_ws ->
                                                                      "failed"

                                                                    merge_ws != [] ->
                                                                      "completed_with_warnings"

                                                                    true ->
                                                                      "completed"
                                                                  end

                                                                # If summary was stored but status was prelim completed,
                                                                # leave attachment as-is (status inside may be completed;
                                                                # step fields hold truth). Optional: only rewrite when
                                                                # both stores succeeded with no warnings.
                                                                fields = %{
                                                                  "merge_status" => merge_status,
                                                                  "merge_warnings" =>
                                                                    Enum.uniq(merge_ws),
                                                                  "merged_markdown_attachment_key" =>
                                                                    merged_key,
                                                                  "merge_summary_attachment_key" =>
                                                                    summary_key,
                                                                  "merged_markdown_part_count" =>
                                                                    if(markdown_merged?,
                                                                      do: length(ordered),
                                                                      else: 0
                                                                    ),
                                                                  "merged_markdown_byte_size" =>
                                                                    if(markdown_merged?,
                                                                      do: merged_byte_size,
                                                                      else: nil
                                                                    ),
                                                                  "merged_markdown_sources" =>
                                                                    if(markdown_merged?,
                                                                      do: compact_sources,
                                                                      else: []
                                                                    ),
                                                                  "markdown_merged" =>
                                                                    markdown_merged?,
                                                                  "markdown_cleaned" => false
                                                                }

                                                                if merge_status == "failed" do
                                                                  workflow_log.(
                                                                    "digitize_download_0",
                                                                    "markdown_merge_failed",
                                                                    %{
                                                                      "merge_status" =>
                                                                        merge_status,
                                                                      "merge_warnings" =>
                                                                        Enum.uniq(merge_ws),
                                                                      "merged_part_count" =>
                                                                        length(ordered),
                                                                      "markdown_merged" =>
                                                                        markdown_merged?,
                                                                      "merged_markdown_attachment_key" =>
                                                                        merged_key,
                                                                      "merge_summary_attachment_key" =>
                                                                        summary_key
                                                                    }
                                                                  )
                                                                else
                                                                  workflow_log.(
                                                                    "digitize_download_0",
                                                                    "markdown_merge_completed",
                                                                    %{
                                                                      "merge_status" =>
                                                                        merge_status,
                                                                      "merged_part_count" =>
                                                                        length(ordered),
                                                                      "merged_byte_size" =>
                                                                        merged_byte_size,
                                                                      "source_sequences" =>
                                                                        Enum.map(
                                                                          ordered,
                                                                          & &1["sequence"]
                                                                        ),
                                                                      "merge_warnings" =>
                                                                        Enum.uniq(merge_ws),
                                                                      "merged_markdown_attachment_key" =>
                                                                        merged_key,
                                                                      "merge_summary_attachment_key" =>
                                                                        summary_key
                                                                    }
                                                                  )
                                                                end

                                                                # ── Build 2B.2: deterministic Markdown cleaning ──
                                                                cleaning_default = %{
                                                                  "cleaning_status" => "not_started",
                                                                  "cleaning_warnings" => [],
                                                                  "cleaning_rules_version" =>
                                                                    cleaning_rules_version,
                                                                  "cleaned_markdown_attachment_key" =>
                                                                    nil,
                                                                  "cleaned_markdown_attachment_map" =>
                                                                    %{},
                                                                  "cleaning_summary_attachment_key" =>
                                                                    nil,
                                                                  "cleaning_input_byte_size" => nil,
                                                                  "cleaned_markdown_byte_size" =>
                                                                    nil,
                                                                  "cleaning_changed" => false,
                                                                  "cleaning_transform_counts" =>
                                                                    zero_transform_counts,
                                                                  "markdown_cleaned" => false,
                                                                  "cleaning_part_boundaries_preserved" =>
                                                                    nil,
                                                                  "cleaning_boundary_counts" => %{
                                                                    "input_start_count" => nil,
                                                                    "input_end_count" => nil,
                                                                    "output_start_count" => nil,
                                                                    "output_end_count" => nil
                                                                  }
                                                                }

                                                                clean_eligible? =
                                                                  merge_status in [
                                                                    "completed",
                                                                    "completed_with_warnings"
                                                                  ] and markdown_merged? and
                                                                    is_binary(merged_key) and
                                                                      String.trim(
                                                                        to_string(merged_key)
                                                                      ) != "" and
                                                                      is_binary(merged_bin) and
                                                                        byte_size(merged_bin) > 0

                                                                {fields, extract_att_acc} =
                                                                  if clean_eligible? do
                                                                    clean_result =
                                                                      try do
                                                                        clean_markdown.(merged_bin)
                                                                      rescue
                                                                        e ->
                                                                          workflow_log.(
                                                                            "digitize_download_0",
                                                                            "markdown_cleaning_failed",
                                                                            %{
                                                                              "cleaning_status" =>
                                                                                "failed",
                                                                              "cleaning_warnings" =>
                                                                                [
                                                                                  "CLEANING_PROCESSING_FAILED"
                                                                                ],
                                                                              "exception_module" =>
                                                                                inspect(
                                                                                  e.__struct__
                                                                                ),
                                                                              "exception_message" =>
                                                                                Exception.message(
                                                                                  e
                                                                                )
                                                                            }
                                                                          )

                                                                          {:error,
                                                                           "CLEANING_PROCESSING_FAILED"}
                                                                      catch
                                                                        kind, reason ->
                                                                          workflow_log.(
                                                                            "digitize_download_0",
                                                                            "markdown_cleaning_failed",
                                                                            %{
                                                                              "cleaning_status" =>
                                                                                "failed",
                                                                              "cleaning_warnings" =>
                                                                                [
                                                                                  "CLEANING_PROCESSING_FAILED"
                                                                                ],
                                                                              "caught_kind" =>
                                                                                inspect(kind),
                                                                              "caught_reason" =>
                                                                                inspect(reason,
                                                                                  limit: 20,
                                                                                  printable_limit:
                                                                                    2_000
                                                                                )
                                                                            }
                                                                          )

                                                                          {:error,
                                                                           "CLEANING_PROCESSING_FAILED"}
                                                                      end

                                                                    {clean_fields, extract_att_acc} =
                                                                      case clean_result do
                                                                        {:error, code}
                                                                        when code in [
                                                                               "CLEANING_INVALID_UTF8",
                                                                               "CLEANING_PROCESSING_FAILED"
                                                                             ] ->
                                                                          {Map.merge(
                                                                             cleaning_default,
                                                                             %{
                                                                               "cleaning_status" =>
                                                                                 "failed",
                                                                               "cleaning_warnings" =>
                                                                                 [code],
                                                                               "cleaning_input_byte_size" =>
                                                                                 if(
                                                                                   is_binary(
                                                                                     merged_bin
                                                                                   ),
                                                                                   do:
                                                                                     byte_size(
                                                                                       merged_bin
                                                                                     ),
                                                                                   else: nil
                                                                                 )
                                                                             }
                                                                           ), extract_att_acc}

                                                                        {:ok, cleaned_bin, clean_stats} ->
                                                                          cond do
                                                                            not is_binary(
                                                                                  cleaned_bin
                                                                                ) or
                                                                                not String.valid?(
                                                                                  cleaned_bin
                                                                                ) ->
                                                                              {Map.merge(
                                                                                 cleaning_default,
                                                                                 %{
                                                                                   "cleaning_status" =>
                                                                                     "failed",
                                                                                   "cleaning_warnings" =>
                                                                                     [
                                                                                       "CLEANING_OUTPUT_INVALID"
                                                                                     ],
                                                                                   "cleaning_input_byte_size" =>
                                                                                     Map.get(
                                                                                       clean_stats,
                                                                                       "input_byte_size"
                                                                                     ),
                                                                                   "cleaning_transform_counts" =>
                                                                                     Map.get(
                                                                                       clean_stats,
                                                                                       "transform_counts"
                                                                                     ) ||
                                                                                       zero_transform_counts
                                                                                 }
                                                                               ), extract_att_acc}

                                                                            byte_size(cleaned_bin) ==
                                                                                0 ->
                                                                              {Map.merge(
                                                                                 cleaning_default,
                                                                                 %{
                                                                                   "cleaning_status" =>
                                                                                     "failed",
                                                                                   "cleaning_warnings" =>
                                                                                     [
                                                                                       "CLEANING_OUTPUT_EMPTY"
                                                                                     ],
                                                                                   "cleaning_input_byte_size" =>
                                                                                     Map.get(
                                                                                       clean_stats,
                                                                                       "input_byte_size"
                                                                                     ),
                                                                                   "cleaning_transform_counts" =>
                                                                                     Map.get(
                                                                                       clean_stats,
                                                                                       "transform_counts"
                                                                                     ) ||
                                                                                       zero_transform_counts
                                                                                 }
                                                                               ), extract_att_acc}

                                                                            true ->
                                                                              in_start =
                                                                                count_binary_occurrences.(
                                                                                  merged_bin,
                                                                                  "<!-- CAM_PART_START"
                                                                                )

                                                                              in_end =
                                                                                count_binary_occurrences.(
                                                                                  merged_bin,
                                                                                  "<!-- CAM_PART_END"
                                                                                )

                                                                              out_start =
                                                                                count_binary_occurrences.(
                                                                                  cleaned_bin,
                                                                                  "<!-- CAM_PART_START"
                                                                                )

                                                                              out_end =
                                                                                count_binary_occurrences.(
                                                                                  cleaned_bin,
                                                                                  "<!-- CAM_PART_END"
                                                                                )

                                                                              boundary_counts = %{
                                                                                "input_start_count" =>
                                                                                  in_start,
                                                                                "input_end_count" =>
                                                                                  in_end,
                                                                                "output_start_count" =>
                                                                                  out_start,
                                                                                "output_end_count" =>
                                                                                  out_end
                                                                              }

                                                                              boundaries_ok? =
                                                                                in_start ==
                                                                                  out_start and
                                                                                  in_end == out_end

                                                                              if not boundaries_ok? do
                                                                                {Map.merge(
                                                                                   cleaning_default,
                                                                                   %{
                                                                                     "cleaning_status" =>
                                                                                       "failed",
                                                                                     "cleaning_warnings" =>
                                                                                       [
                                                                                         "CLEANING_PART_BOUNDARY_MISMATCH"
                                                                                       ],
                                                                                     "cleaning_input_byte_size" =>
                                                                                       Map.get(
                                                                                         clean_stats,
                                                                                         "input_byte_size"
                                                                                       ),
                                                                                     "cleaned_markdown_byte_size" =>
                                                                                       Map.get(
                                                                                         clean_stats,
                                                                                         "output_byte_size"
                                                                                       ),
                                                                                     "cleaning_changed" =>
                                                                                       Map.get(
                                                                                         clean_stats,
                                                                                         "changed"
                                                                                       ) == true,
                                                                                     "cleaning_transform_counts" =>
                                                                                       Map.get(
                                                                                         clean_stats,
                                                                                         "transform_counts"
                                                                                       ) ||
                                                                                         zero_transform_counts,
                                                                                     "cleaning_part_boundaries_preserved" =>
                                                                                       false,
                                                                                     "cleaning_boundary_counts" =>
                                                                                       boundary_counts
                                                                                   }
                                                                                 ),
                                                                                 extract_att_acc}
                                                                              else
                                                                                {cleaned_map,
                                                                                 cleaned_key,
                                                                                 clean_ws,
                                                                                 markdown_cleaned?} =
                                                                                  case store_bytes_attachment.(
                                                                                         cleaned_bin,
                                                                                         "text/markdown",
                                                                                         "cam_cleaned.md"
                                                                                       ) do
                                                                                    {:ok, m} ->
                                                                                      {m,
                                                                                       first_attachment_key.(
                                                                                         m
                                                                                       ), [], true}

                                                                                    {:error,
                                                                                     _reason} ->
                                                                                      {%{}, nil,
                                                                                       [
                                                                                         "CLEANED_MARKDOWN_STORE_FAILED"
                                                                                       ], false}
                                                                                  end

                                                                                extract_att_acc =
                                                                                  put_extract_acc.(
                                                                                    Map.put(
                                                                                      extract_att_acc,
                                                                                      "cleaned",
                                                                                      cleaned_map ||
                                                                                        %{}
                                                                                    )
                                                                                  )

                                                                                transform_counts =
                                                                                  Map.get(
                                                                                    clean_stats,
                                                                                    "transform_counts"
                                                                                  ) ||
                                                                                    zero_transform_counts

                                                                                summary_payload = %{
                                                                                  "cleaning_summary_version" =>
                                                                                    "1.0.0",
                                                                                  "cleaning_rules_version" =>
                                                                                    cleaning_rules_version,
                                                                                  "build" =>
                                                                                    build_version,
                                                                                  "digitization_job_id" =>
                                                                                    job_id,
                                                                                  "digitization_run_id" =>
                                                                                    run_id,
                                                                                  "cleaning_status" =>
                                                                                    "completed",
                                                                                  "cleaning_warnings" =>
                                                                                    [],
                                                                                  "source" => %{
                                                                                    "merged_markdown_attachment_key" =>
                                                                                      merged_key,
                                                                                    "input_byte_size" =>
                                                                                      Map.get(
                                                                                        clean_stats,
                                                                                        "input_byte_size"
                                                                                      ),
                                                                                    "merged_part_count" =>
                                                                                      if(
                                                                                        markdown_merged?,
                                                                                        do:
                                                                                          length(
                                                                                            ordered
                                                                                          ),
                                                                                        else: 0
                                                                                      )
                                                                                  },
                                                                                  "output" => %{
                                                                                    "cleaned_markdown_attachment_key" =>
                                                                                      cleaned_key,
                                                                                    "output_byte_size" =>
                                                                                      Map.get(
                                                                                        clean_stats,
                                                                                        "output_byte_size"
                                                                                      ),
                                                                                    "changed" =>
                                                                                      Map.get(
                                                                                        clean_stats,
                                                                                        "changed"
                                                                                      ) == true
                                                                                  },
                                                                                  "transform_counts" =>
                                                                                    transform_counts,
                                                                                  "successful_original_pages" =>
                                                                                    successful_original_pages,
                                                                                  "missing_original_pages" =>
                                                                                    missing_original_pages,
                                                                                  "part_boundaries" => %{
                                                                                    "input_start_count" =>
                                                                                      in_start,
                                                                                    "input_end_count" =>
                                                                                      in_end,
                                                                                    "output_start_count" =>
                                                                                      out_start,
                                                                                    "output_end_count" =>
                                                                                      out_end,
                                                                                    "preserved" =>
                                                                                      true
                                                                                  }
                                                                                }

                                                                                {summary_map,
                                                                                 summary_key,
                                                                                 clean_ws} =
                                                                                  if markdown_cleaned? do
                                                                                    case store_json_attachment.(
                                                                                           Map.put(
                                                                                             summary_payload,
                                                                                             "cleaning_status",
                                                                                             if(
                                                                                               clean_ws ==
                                                                                                 [],
                                                                                               do:
                                                                                                 "completed",
                                                                                               else:
                                                                                                 "failed"
                                                                                             )
                                                                                           ),
                                                                                           "cam_cleaning_summary.json"
                                                                                         ) do
                                                                                      {:ok, sm} ->
                                                                                        {sm,
                                                                                         first_attachment_key.(
                                                                                           sm
                                                                                         ),
                                                                                         clean_ws}

                                                                                      {:error,
                                                                                       _} ->
                                                                                        {%{}, nil,
                                                                                         clean_ws ++
                                                                                           [
                                                                                             "CLEANING_SUMMARY_STORE_FAILED"
                                                                                           ]}
                                                                                    end
                                                                                  else
                                                                                    {%{}, nil,
                                                                                     clean_ws}
                                                                                  end

                                                                                extract_att_acc =
                                                                                  put_extract_acc.(
                                                                                    Map.put(
                                                                                      extract_att_acc,
                                                                                      "cleaning_summary",
                                                                                      summary_map ||
                                                                                        %{}
                                                                                    )
                                                                                  )

                                                                                clean_ws =
                                                                                  clean_ws
                                                                                  |> Enum.uniq()
                                                                                  |> Enum.sort()

                                                                                cleaning_status =
                                                                                  cond do
                                                                                    not markdown_cleaned? ->
                                                                                      "failed"

                                                                                    "CLEANING_SUMMARY_STORE_FAILED" in
                                                                                        clean_ws ->
                                                                                      "failed"

                                                                                    clean_ws != [] ->
                                                                                      "completed_with_warnings"

                                                                                    true ->
                                                                                      "completed"
                                                                                  end

                                                                                conf = %{
                                                                                  "cleaning_status" =>
                                                                                    cleaning_status,
                                                                                  "cleaning_warnings" =>
                                                                                    clean_ws,
                                                                                  "cleaning_rules_version" =>
                                                                                    cleaning_rules_version,
                                                                                  "cleaned_markdown_attachment_key" =>
                                                                                    cleaned_key,
                                                                                  "cleaned_markdown_attachment_map" =>
                                                                                    cleaned_map,
                                                                                  "cleaning_summary_attachment_key" =>
                                                                                    summary_key,
                                                                                  "cleaning_input_byte_size" =>
                                                                                    Map.get(
                                                                                      clean_stats,
                                                                                      "input_byte_size"
                                                                                    ),
                                                                                  "cleaned_markdown_byte_size" =>
                                                                                    if(
                                                                                      markdown_cleaned?,
                                                                                      do:
                                                                                        Map.get(
                                                                                          clean_stats,
                                                                                          "output_byte_size"
                                                                                        ),
                                                                                      else: nil
                                                                                    ),
                                                                                  "cleaning_changed" =>
                                                                                    Map.get(
                                                                                      clean_stats,
                                                                                      "changed"
                                                                                    ) == true,
                                                                                  "cleaning_transform_counts" =>
                                                                                    transform_counts,
                                                                                  "markdown_cleaned" =>
                                                                                    markdown_cleaned?,
                                                                                  "cleaning_part_boundaries_preserved" =>
                                                                                    true,
                                                                                  "cleaning_boundary_counts" =>
                                                                                    boundary_counts
                                                                                }

                                                                                {Map.merge(
                                                                                   cleaning_default,
                                                                                   conf
                                                                                 ),
                                                                                 extract_att_acc}
                                                                              end
                                                                          end

                                                                        other ->
                                                                          {Map.merge(
                                                                             cleaning_default,
                                                                             %{
                                                                               "cleaning_status" =>
                                                                                 "failed",
                                                                               "cleaning_warnings" =>
                                                                                 [
                                                                                   "CLEANING_PROCESSING_FAILED"
                                                                                 ]
                                                                             }
                                                                           ), extract_att_acc}
                                                                      end

                                                                    # Log outcome
                                                                    if Map.get(
                                                                         clean_fields,
                                                                         "cleaning_status"
                                                                       ) in [
                                                                         "completed",
                                                                         "completed_with_warnings"
                                                                       ] do
                                                                      workflow_log.(
                                                                        "digitize_download_0",
                                                                        "markdown_cleaning_completed",
                                                                        %{
                                                                          "cleaning_status" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_status"
                                                                            ),
                                                                          "cleaning_rules_version" =>
                                                                            cleaning_rules_version,
                                                                          "input_byte_size" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_input_byte_size"
                                                                            ),
                                                                          "output_byte_size" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaned_markdown_byte_size"
                                                                            ),
                                                                          "cleaning_changed" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_changed"
                                                                            ),
                                                                          "transform_counts" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_transform_counts"
                                                                            ),
                                                                          "boundary_counts" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_boundary_counts"
                                                                            ),
                                                                          "cleaning_warnings" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_warnings"
                                                                            ) || [],
                                                                          "cleaned_markdown_attachment_key" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaned_markdown_attachment_key"
                                                                            ),
                                                                          "cleaning_summary_attachment_key" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_summary_attachment_key"
                                                                            )
                                                                        }
                                                                      )
                                                                    else
                                                                      workflow_log.(
                                                                        "digitize_download_0",
                                                                        "markdown_cleaning_failed",
                                                                        %{
                                                                          "cleaning_status" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_status"
                                                                            ),
                                                                          "cleaning_warnings" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_warnings"
                                                                            ) || [],
                                                                          "input_byte_size" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_input_byte_size"
                                                                            ),
                                                                          "output_byte_size" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaned_markdown_byte_size"
                                                                            ),
                                                                          "transform_counts" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_transform_counts"
                                                                            ),
                                                                          "boundary_counts" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_boundary_counts"
                                                                            ),
                                                                          "markdown_cleaned" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "markdown_cleaned"
                                                                            ) == true,
                                                                          "cleaned_markdown_attachment_key" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaned_markdown_attachment_key"
                                                                            ),
                                                                          "cleaning_summary_attachment_key" =>
                                                                            Map.get(
                                                                              clean_fields,
                                                                              "cleaning_summary_attachment_key"
                                                                            )
                                                                        }
                                                                      )
                                                                    end

                                                                    {Map.merge(
                                                                       fields,
                                                                       clean_fields
                                                                     ), extract_att_acc}
                                                                  else
                                                                    {Map.merge(
                                                                       fields,
                                                                       Map.merge(
                                                                         cleaning_default,
                                                                         %{
                                                                           "cleaning_warnings" =>
                                                                             [
                                                                               "CLEANING_NOT_STARTED_MERGE_UNAVAILABLE"
                                                                             ]
                                                                         }
                                                                       )
                                                                     ), extract_att_acc}
                                                                  end
                                                            end
                                                        end
                                                      rescue
                                                        e ->
                                                          workflow_log.(
                                                            "digitize_download_0",
                                                            "markdown_merge_failed",
                                                            %{
                                                              "merge_status" => "failed",
                                                              "reason" => Exception.message(e),
                                                              "merge_warnings" => [
                                                                "MERGE_SOURCE_ORDER_UNAVAILABLE"
                                                              ]
                                                            }
                                                          )

                                                          saved =
                                                            Process.get(
                                                              {:cam_2a2_att_acc, self()}
                                                            ) || extract_att_acc

                                                          {Map.merge(merge_default, %{
                                                             "merge_status" => "failed",
                                                             "merge_warnings" => [
                                                               "MERGE_SOURCE_ORDER_UNAVAILABLE"
                                                             ]
                                                           }), saved}
                                                      end

                                                    first_md_key =
                                                      case raw_parts do
                                                        [%{"attachment_key" => k} | _] -> k
                                                        _ -> nil
                                                      end

                                                    first_man_key = List.first(man_keys)
                                                    bundle_key = first_attachment_key.(bundle_map)

                                                    stats =
                                                      Map.merge(
                                                        inv_stats,
                                                        Map.merge(
                                                          %{
                                                            "archive_extraction_status" =>
                                                              extraction_status,
                                                            "archive_extraction_warnings" =>
                                                              Enum.uniq(warnings),
                                                            "raw_markdown_parts" => raw_parts,
                                                            "raw_markdown_attachment_key" =>
                                                              first_md_key,
                                                            "manifest_attachment_key" =>
                                                              first_man_key,
                                                            "manifest_attachment_keys" => man_keys,
                                                            "manifest_count" => length(man_keys),
                                                            "manifest_valid" => man_valid_any?,
                                                            "page_metadata_attachment_keys" =>
                                                              if(bundle_key,
                                                                do: [bundle_key],
                                                                else: []
                                                              ),
                                                            "page_metadata_bundle_attachment_key" =>
                                                              bundle_key,
                                                            "metadata_parsed_count" => meta_parsed,
                                                            "metadata_invalid_count" =>
                                                              meta_invalid,
                                                            "successful_local_pages_by_part" =>
                                                              successful_local_pages_by_part,
                                                            "successful_original_pages" =>
                                                              successful_original_pages,
                                                            "missing_local_pages_by_part" =>
                                                              missing_local_by_part,
                                                            "missing_original_pages" =>
                                                              missing_original_pages,
                                                            "extraction_status" => extraction_status
                                                          },
                                                          merge_fields
                                                        )
                                                      )

                                                    {stats, extract_att_acc}
                                                  end
                                              end
                                            end

                                          _ ->
                                            stats =
                                              Map.merge(empty_stats, %{
                                                "archive_extraction_warnings" => [
                                                  "ARCHIVE_LIST_FAILED"
                                                ]
                                              })

                                            {stats, extract_att_acc}
                                        end
                                      rescue
                                        e ->
                                          workflow_log.(
                                            "digitize_download_0",
                                            "extraction_exception",
                                            %{"reason" => Exception.message(e)}
                                          )

                                          stats =
                                            Map.merge(empty_stats, %{
                                              "archive_extraction_warnings" => [
                                                "ARCHIVE_EXTRACTION_EXCEPTION"
                                              ]
                                            })

                                          saved =
                                            Process.get({:cam_2a2_att_acc, self()}) ||
                                              extract_att_acc

                                          {stats, saved}
                                      end

                                    input_files =
                                      Map.get(submit, "input_files") ||
                                        Map.get(poll, "input_files") ||
                                        []

                                    input_file_count =
                                      Map.get(submit, "input_file_count") || length(input_files)

                                    result =
                                      Map.merge(
                                        %{
                                          "status" => poll_status,
                                          "digitization_job_id" => job_id,
                                          "digitization_run_id" => run_id,
                                          "provider_status" => Map.get(poll, "provider_status"),
                                          "poll_count" => poll_count,
                                          "usage" => usage,
                                          "output_zip_attachment_key" => zip_key,
                                          "downloaded_at" => downloaded_at,
                                          "download_url_audit_attachment_key" => audit_key,
                                          "expires_at" => expires_at,
                                          "input_file_count" => input_file_count,
                                          "input_files" => input_files
                                        },
                                        archive_stats
                                      )
                                      |> Map.put(
                                        "render_component",
                                        render_download_completed.(
                                          Map.merge(
                                            %{
                                              "status" => poll_status,
                                              "digitization_job_id" => job_id,
                                              "digitization_run_id" => run_id,
                                              "output_zip_attachment_key" => zip_key,
                                              "downloaded_at" => downloaded_at,
                                              "usage" => usage,
                                              "input_file_count" => input_file_count,
                                              "input_files" => input_files
                                            },
                                            archive_stats
                                          )
                                        )
                                      )

                                    workflow_log.("digitize_download_0", "completed", %{
                                      "digitization_job_id" => job_id,
                                      "output_zip_attachment_key" => zip_key,
                                      "zip_byte_size" => byte_size(zip_body),
                                      "archive_entry_count" =>
                                        Map.get(archive_stats, "archive_entry_count"),
                                      "archive_inspection_status" =>
                                        Map.get(archive_stats, "archive_inspection_status"),
                                      "archive_inventory_attachment_key" =>
                                        Map.get(archive_stats, "archive_inventory_attachment_key"),
                                      "status" => poll_status,
                                      "input_file_count" => input_file_count
                                    })

                                    workflow_log.("digitize_download_0", "archive_extraction_completed", %{
                                      "digitization_job_id" => job_id,
                                      "archive_extraction_status" =>
                                        Map.get(archive_stats, "archive_extraction_status"),
                                      "archive_extraction_warnings" =>
                                        Map.get(archive_stats, "archive_extraction_warnings") || [],
                                      "markdown_part_count" =>
                                        length(Map.get(archive_stats, "raw_markdown_parts") || []),
                                      "manifest_count" =>
                                        Map.get(archive_stats, "manifest_count") || 0,
                                      "metadata_entry_count" =>
                                        Map.get(archive_stats, "metadata_entry_count"),
                                      "metadata_parsed_count" =>
                                        Map.get(archive_stats, "metadata_parsed_count"),
                                      "page_metadata_bundle_attachment_key" =>
                                        Map.get(
                                          archive_stats,
                                          "page_metadata_bundle_attachment_key"
                                        ),
                                      "successful_original_pages_count" =>
                                        length(
                                          Map.get(archive_stats, "successful_original_pages") || []
                                        ),
                                      "missing_original_pages_count" =>
                                        length(
                                          Map.get(archive_stats, "missing_original_pages") || []
                                        )
                                    })

                                    # Clarification 4: always {:ok, ...} after ZIP store; include
                                    # every successfully created attachment map in %{add: ...}.
                                    add_maps =
                                      [
                                        all_audit,
                                        zip_map,
                                        Map.get(extract_att_acc, "inventory") || %{}
                                      ] ++
                                        (Map.get(extract_att_acc, "markdown_maps") || []) ++
                                        (Map.get(extract_att_acc, "manifest_maps") || []) ++
                                        [
                                          Map.get(extract_att_acc, "bundle") || %{},
                                          Map.get(extract_att_acc, "merged") || %{},
                                          Map.get(extract_att_acc, "merge_summary") || %{},
                                          Map.get(extract_att_acc, "cleaned") || %{},
                                          Map.get(extract_att_acc, "cleaning_summary") || %{}
                                        ]

                                    {:ok, result, %{add: merge_att_maps.(add_maps)}}
                                end
                              end
                          end
                      end
                    end
                end
              rescue
                e ->
                  fail.(Exception.message(e), "DOWNLOAD_EXCEPTION", %{}, %{})
              end
          end
        end
      ]

      # ── STEP: extract_core_cam_105b_0 ──────────────────────────────────────
      extract_core_cam_105b_0 = [
        "extract_core_cam_105b_0",
        "Starter Demo Core CAM Extraction — Sarvam 105B",
        [
          ["digitize_download_0"],
          fn _inputs, step_results, _ctx ->
            download = Map.get(step_results, "digitize_download_0") || %{}
            status = Map.get(download, "status")
            zip_key = Map.get(download, "output_zip_attachment_key")

            status in ["completed", "partially_completed"] and non_empty?.(zip_key)
          end
        ],
        fn _inputs, step_results, _message, ctx ->
          prior = Map.get(step_results, "extract_core_cam_105b_0") || %{}

          cond do
            Map.get(prior, "core_extraction_status") in [
              "completed",
              "completed_with_warnings"
            ] and
                non_empty?.(Map.get(prior, "core_extraction_attachment_key")) ->
              workflow_log.("extract_core_cam_105b_0", "reuse_existing_extraction", %{
                "status" => Map.get(prior, "core_extraction_status"),
                "model" => Map.get(prior, "core_extraction_model") || core_model,
                "model_call_count" => Map.get(prior, "model_call_count") || 1,
                "core_extraction_attachment_key" =>
                  Map.get(prior, "core_extraction_attachment_key")
              })

              {:ok, prior}

            Map.get(prior, "model_call_attempted") == true or
                (Map.get(prior, "model_call_count") || 0) >= 1 ->
              result =
                core_extraction_defaults
                |> Map.merge(Map.drop(prior, ["render_component"]))
                |> Map.merge(%{
                  "core_extraction_status" => "failed",
                  "core_extraction_failure_type" =>
                    "CORE_EXTRACTION_PREVIOUS_ATTEMPT_UNRESOLVED",
                  "core_extraction_warnings" =>
                    Map.get(prior, "core_extraction_warnings") || [],
                  "model_call_enabled" => true,
                  "model_call_attempted" => true,
                  "model_call_count" => 1,
                  "core_extraction_completed" => false,
                  "dash_fields_updated" => false
                })

              workflow_log.("extract_core_cam_105b_0", "previous_attempt_unresolved", %{
                "status" => "failed",
                "failure_type" => "CORE_EXTRACTION_PREVIOUS_ATTEMPT_UNRESOLVED",
                "model" => Map.get(result, "core_extraction_model") || core_model,
                "model_call_count" => 1
              })

              {:error, Map.put(result, "render_component", render_core_extraction.(result))}

            true ->
            download = Map.get(step_results, "digitize_download_0") || %{}
            intake = Map.get(step_results, "cam_intake_0") || %{}

            canonical_parts =
              (Map.get(intake, "cam_attachments") || [])
              |> Enum.sort_by(fn part -> Map.get(part, "sequence") || 0 end)

            expected_part_count = length(canonical_parts)
            part_sequences = Enum.map(canonical_parts, &Map.get(&1, "sequence"))
            cleaned_key = Map.get(download, "cleaned_markdown_attachment_key")
            cleaned_map = Map.get(download, "cleaned_markdown_attachment_map")

            failure_result = fn failure_type, input_fields ->
              digi_missing =
                case Map.get(download, "missing_original_pages") do
                  list when is_list(list) -> list
                  _ -> []
                end

              result =
                core_extraction_defaults
                |> Map.merge(%{
                  "core_extraction_status" => "failed",
                  "core_extraction_failure_type" => failure_type,
                  "pre_call_check_status" => "failed",
                  "pre_call_check_warnings" => [failure_type],
                  "core_extraction_input_attachment_key" =>
                    if(non_empty?.(cleaned_key), do: cleaned_key, else: nil),
                  "core_extraction_expected_part_count" => expected_part_count,
                  "digitization_status" => Map.get(download, "status"),
                  "missing_original_pages" => digi_missing,
                  "missing_original_pages_count" => length(digi_missing)
                })
                |> Map.merge(input_fields || %{})

              workflow_log.("extract_core_cam_105b_0", "pre_call_failed", %{
                "status" => "failed",
                "failure_type" => failure_type,
                "input_byte_size" =>
                  Map.get(result, "core_extraction_input_byte_size"),
                "expected_part_count" => expected_part_count,
                "part_start_count" =>
                  Map.get(result, "core_extraction_part_start_count"),
                "part_end_count" =>
                  Map.get(result, "core_extraction_part_end_count"),
                "model" => core_model,
                "model_call_attempted" => false
              })

              {:error, Map.put(result, "render_component", render_core_extraction.(result))}
            end

            descriptor_contains_key? =
              try do
                is_map(cleaned_map) and
                  Enum.any?(cleaned_map, fn {key, _descriptor} ->
                    to_string(key) == to_string(cleaned_key)
                  end)
              rescue
                _ -> false
              catch
                _, _ -> false
              end

            initial_failure =
              cond do
                Map.get(download, "cleaning_status") not in [
                  "completed",
                  "completed_with_warnings"
                ] ->
                  "CORE_EXTRACTION_CLEANING_UNAVAILABLE"

                Map.get(download, "markdown_cleaned") != true ->
                  "CORE_EXTRACTION_CLEANING_UNAVAILABLE"

                not non_empty?.(cleaned_key) ->
                  "CORE_EXTRACTION_CLEANED_MD_UNAVAILABLE"

                not is_map(cleaned_map) or map_size(cleaned_map) == 0 ->
                  "CORE_EXTRACTION_ATTACHMENT_DESCRIPTOR_INVALID"

                not descriptor_contains_key? ->
                  "CORE_EXTRACTION_ATTACHMENT_DESCRIPTOR_INVALID"

                true ->
                  nil
              end

            if initial_failure do
              failure_result.(initial_failure, %{})
            else
              url_result =
                try do
                  case file_utils.get_file_urls_with_file_name(cleaned_map) do
                    raw ->
                      case extract_download_urls.(raw) do
                        [url | _] when is_binary(url) ->
                          if String.trim(url) == "", do: {:error, :unavailable}, else: {:ok, url}

                        _ ->
                          {:error, :unavailable}
                      end
                  end
                rescue
                  _ -> {:error, :unavailable}
                catch
                  _, _ -> {:error, :unavailable}
                end

              case url_result do
                {:error, _} ->
                  failure_result.("CORE_EXTRACTION_INPUT_URL_UNAVAILABLE", %{})

                {:ok, cleaned_url} ->
                  fetch_result =
                    try do
                      request = Finch.build(:get, cleaned_url, [])

                      case Finch.request(request, Dash.Finch,
                             receive_timeout: http_timeout_ms
                           ) do
                        {:ok, %Finch.Response{status: status, body: body}}
                        when status in 200..299 ->
                          {:ok, body}

                        _ ->
                          {:error, :fetch_failed}
                      end
                    rescue
                      _ -> {:error, :fetch_failed}
                    catch
                      _, _ -> {:error, :fetch_failed}
                    end

                  case fetch_result do
                    {:error, _} ->
                      failure_result.("CORE_EXTRACTION_INPUT_FETCH_FAILED", %{})

                    {:ok, cleaned_bin} ->
                      input_byte_size =
                        if is_binary(cleaned_bin), do: byte_size(cleaned_bin), else: nil

                      body_failure =
                        cond do
                          not is_binary(cleaned_bin) or byte_size(cleaned_bin) == 0 ->
                            "CORE_EXTRACTION_INPUT_EMPTY"

                          not String.valid?(cleaned_bin) ->
                            "CORE_EXTRACTION_INVALID_UTF8"

                          String.contains?(String.downcase(cleaned_bin), ";base64,") ->
                            "CORE_EXTRACTION_RESIDUAL_BASE64"

                          true ->
                            nil
                        end

                      if body_failure do
                        failure_result.(body_failure, %{
                          "core_extraction_input_byte_size" => input_byte_size
                        })
                      else
                        part_start_count =
                          count_binary_occurrences.(cleaned_bin, "<!-- CAM_PART_START")

                        part_end_count =
                          count_binary_occurrences.(cleaned_bin, "<!-- CAM_PART_END")

                        boundary_fields = %{
                          "core_extraction_input_byte_size" => input_byte_size,
                          "core_extraction_part_start_count" => part_start_count,
                          "core_extraction_part_end_count" => part_end_count
                        }

                        boundary_failure =
                          cond do
                            part_start_count != expected_part_count ->
                              "CORE_EXTRACTION_PART_BOUNDARY_MISMATCH"

                            part_end_count != expected_part_count ->
                              "CORE_EXTRACTION_PART_BOUNDARY_MISMATCH"

                            part_start_count != part_end_count ->
                              "CORE_EXTRACTION_PART_BOUNDARY_MISMATCH"

                            true ->
                              nil
                          end

                        if boundary_failure do
                          failure_result.(boundary_failure, boundary_fields)
                        else
                          input_sha256 =
                            :crypto.hash(:sha256, cleaned_bin)
                            |> Base.encode16(case: :lower)

                          case load_demo_contract_assets.() do
                            {:error, _} ->
                              result =
                                core_extraction_defaults
                                |> Map.merge(boundary_fields)
                                |> Map.merge(%{
                                  "core_extraction_status" => "failed",
                                  "core_extraction_failure_type" =>
                                    "CORE_EXTRACTION_CONTRACT_ASSET_INVALID",
                                  "pre_call_check_status" => "passed",
                                  "core_extraction_input_attachment_key" => cleaned_key,
                                  "core_extraction_input_byte_size" => input_byte_size,
                                  "core_extraction_input_sha256" => input_sha256,
                                  "core_extraction_expected_part_count" =>
                                    expected_part_count
                                })

                              workflow_log.("extract_core_cam_105b_0", "contract_asset_failed", %{
                                "status" => "failed",
                                "failure_type" =>
                                  "CORE_EXTRACTION_CONTRACT_ASSET_INVALID",
                                "input_byte_size" => input_byte_size,
                                "expected_part_count" => expected_part_count,
                                "part_start_count" => part_start_count,
                                "part_end_count" => part_end_count,
                                "model" => core_model,
                                "model_call_attempted" => false,
                                "contract" => demo_mode
                              })

                              {:error,
                               Map.put(
                                 result,
                                 "render_component",
                                 render_core_extraction.(result)
                               )}

                            {:ok, assets} ->
                              payload_result =
                                try do
                                  successful_original_pages =
                                    Map.get(download, "successful_original_pages") || []

                                  missing_original_pages =
                                    Map.get(download, "missing_original_pages") || []

                                  system_prompt =
                                    "You are a CAM extraction engine.\n\n" <>
                                      "Use only the supplied CAM Markdown and digitization context.\n\n" <>
                                      "Return exactly one JSON object matching the supplied response schema.\n\n" <>
                                      "Do not invent, silently correct, or cross-assign values.\n\n" <>
                                      "<cam_demo_extraction_rules>\n" <>
                                      Map.fetch!(assets, "rules_bytes") <>
                                      "\n</cam_demo_extraction_rules>\n\n" <>
                                      "<cam_demo_field_definitions>\n" <>
                                      Map.fetch!(assets, "definitions_bytes") <>
                                      "\n</cam_demo_field_definitions>\n\n" <>
                                      "<cam_demo_allowed_enums>\n" <>
                                      Map.fetch!(assets, "enums_bytes") <>
                                      "\n</cam_demo_allowed_enums>"

                                  user_prompt =
                                    "<digitization_context>\n" <>
                                      "provider_status: #{Map.get(download, "provider_status") || ""}\n" <>
                                      "successful_original_pages: #{inspect(successful_original_pages)}\n" <>
                                      "missing_original_pages: #{inspect(missing_original_pages)}\n" <>
                                      "missing_page_meaning: no successful metadata row was observed\n" <>
                                      "input_part_count: #{expected_part_count}\n" <>
                                      "part_sequences: #{inspect(part_sequences)}\n" <>
                                      "cleaning_rules_version: #{Map.get(download, "cleaning_rules_version") || "1.0.0"}\n" <>
                                      "</digitization_context>\n\n" <>
                                      "<cam_markdown>\n" <>
                                      cleaned_bin <>
                                      "</cam_markdown>"

                                      request_payload = %{
                                        "model" => core_model,
                                        "messages" => [
                                          %{"role" => "system", "content" => system_prompt},
                                          %{"role" => "user", "content" => user_prompt}
                                        ],
                                        "temperature" => core_temperature,
                                        "reasoning_effort" => nil,
                                        "stream" => core_stream,
                                        "seed" => core_seed,
                                        "max_tokens" => core_max_tokens,
                                        "response_format" => %{
                                          "type" => "json_schema",
                                          "json_schema" => %{
                                            "name" => demo_response_name,
                                            "description" => "Starter demo CAM core extraction",
                                            "strict" => true,
                                            "schema" => Map.fetch!(assets, "schema_map")
                                          }
                                        }
                                      }

                                  case Jason.encode(request_payload) do
                                    {:ok, encoded_payload} ->
                                      {:ok, encoded_payload, successful_original_pages,
                                       missing_original_pages, system_prompt, request_payload}

                                    {:error, _} -> {:error, :payload_invalid}
                                  end
                                rescue
                                  _ -> {:error, :payload_invalid}
                                catch
                                  _, _ -> {:error, :payload_invalid}
                                end

                              case payload_result do
                                {:error, _} ->
                                  result =
                                    core_extraction_defaults
                                    |> Map.merge(boundary_fields)
                                    |> Map.merge(%{
                                      "core_extraction_status" => "failed",
                                      "core_extraction_failure_type" =>
                                        "CORE_EXTRACTION_REQUEST_PAYLOAD_INVALID",
                                      "pre_call_check_status" => "passed",
                                      "core_extraction_input_attachment_key" => cleaned_key,
                                      "core_extraction_input_byte_size" => input_byte_size,
                                      "core_extraction_input_sha256" => input_sha256,
                                      "core_extraction_expected_part_count" =>
                                        expected_part_count,
                                      "core_extraction_request_payload_constructed" => true,
                                      "core_extraction_request_payload_json_encodable" => false,
                                      "core_extraction_schema_loaded" => true,
                                      "core_extraction_rules_loaded" => true,
                                      "core_extraction_enum_contract_loaded" => true,
                                      "core_extraction_definitions_loaded" => true
                                    })

                                  workflow_log.("extract_core_cam_105b_0", "request_payload_failed", %{
                                    "status" => "failed",
                                    "failure_type" =>
                                      "CORE_EXTRACTION_REQUEST_PAYLOAD_INVALID",
                                    "input_byte_size" => input_byte_size,
                                    "expected_part_count" => expected_part_count,
                                    "part_start_count" => part_start_count,
                                    "part_end_count" => part_end_count,
                                    "model" => core_model,
                                    "model_call_attempted" => false
                                  })

                                  {:error,
                                   Map.put(
                                     result,
                                     "render_component",
                                     render_core_extraction.(result)
                                   )}

                                {:ok, encoded_payload, successful_original_pages,
                                 missing_original_pages, system_prompt, request_payload} ->
                                  request_payload_sha256 =
                                    :crypto.hash(:sha256, encoded_payload)
                                    |> Base.encode16(case: :lower)

                                  schema_map = Map.fetch!(assets, "schema_map")
                                  expected_roots = demo_root_keys
                                  actual_required = Map.get(schema_map, "required") || []
                                  actual_props = Map.get(schema_map, "properties") || %{}

                                  demo_payload_ok =
                                    actual_required == expected_roots and
                                      Enum.all?(expected_roots, &Map.has_key?(actual_props, &1)) and
                                      get_in(request_payload, ["response_format", "json_schema", "name"]) ==
                                        demo_response_name and
                                      not String.contains?(system_prompt, "borrowers[].identity") and
                                      not String.contains?(system_prompt, "Girish") and
                                      not String.contains?(system_prompt, "cam_master")

                                  if not demo_model_call_enabled do
                                    result =
                                      core_extraction_defaults
                                      |> Map.merge(boundary_fields)
                                      |> Map.merge(%{
                                        "core_extraction_status" => "ready_for_model_call",
                                        "pre_call_check_status" => "passed",
                                        "model_call_enabled" => false,
                                        "model_call_attempted" => false,
                                        "model_call_count" => 0,
                                        "core_extraction_input_attachment_key" => cleaned_key,
                                        "core_extraction_input_byte_size" => input_byte_size,
                                        "core_extraction_input_sha256" => input_sha256,
                                        "core_extraction_expected_part_count" =>
                                          expected_part_count,
                                        "core_extraction_request_payload_constructed" => true,
                                        "core_extraction_request_payload_json_encodable" => true,
                                        "core_extraction_request_payload_sha256" =>
                                          request_payload_sha256,
                                        "core_extraction_schema_loaded" => true,
                                        "core_extraction_rules_loaded" => true,
                                        "core_extraction_enum_contract_loaded" => true,
                                        "core_extraction_definitions_loaded" => true,
                                        "demo_contract_mode" => demo_mode,
                                        "demo_payload_contract_ok" => demo_payload_ok,
                                        "demo_expected_root_keys" => expected_roots,
                                        "demo_system_prompt_byte_size" => byte_size(system_prompt),
                                        "demo_request_payload_byte_size" => byte_size(encoded_payload),
                                        "dash_fields_updated" => false
                                      })

                                    workflow_log.(
                                      "extract_core_cam_105b_0",
                                      "demo_payload_ready_model_call_disabled",
                                      %{
                                        "status" => "ready_for_model_call",
                                        "model_call_enabled" => false,
                                        "payload_sha256" => request_payload_sha256,
                                        "payload_bytes" => byte_size(encoded_payload),
                                        "system_prompt_bytes" => byte_size(system_prompt),
                                        "demo_contract_ok" => demo_payload_ok,
                                        "roots" => expected_roots
                                      }
                                    )

                                    {:ok,
                                     Map.put(
                                       result,
                                       "render_component",
                                       render_core_extraction.(result)
                                     )}
                                  else
                                    started_at = now_iso.()
                                    started_mono = System.monotonic_time(:millisecond)

                                    checkpoint_result =
                                      core_extraction_defaults
                                      |> Map.merge(boundary_fields)
                                      |> Map.merge(%{
                                        "core_extraction_status" => "in_progress",
                                        "pre_call_check_status" => "passed",
                                        "model_call_enabled" => true,
                                        "model_call_checkpointed" => true,
                                        "model_call_attempted" => true,
                                        "model_call_count" => 1,
                                        "model_call_started_at" => started_at,
                                        "core_extraction_input_attachment_key" => cleaned_key,
                                        "core_extraction_input_byte_size" => input_byte_size,
                                        "core_extraction_input_sha256" => input_sha256,
                                        "core_extraction_expected_part_count" =>
                                          expected_part_count,
                                        "core_extraction_request_payload_constructed" => true,
                                        "core_extraction_request_payload_json_encodable" => true,
                                        "core_extraction_request_payload_sha256" =>
                                          request_payload_sha256,
                                        "demo_contract_mode" => demo_mode,
                                        "dash_fields_updated" => false
                                      })

                                  checkpoint_result =
                                    Map.put(
                                      checkpoint_result,
                                      "render_component",
                                      render_core_extraction.(checkpoint_result)
                                    )

                                  checkpoint_status =
                                    try do
                                      case Dash.Automation.Workflows.DAGExecutor.save_state(
                                             ctx.run_id,
                                             ctx.step_id,
                                             checkpoint_result,
                                             application: ctx.application || application
                                           ) do
                                        {:ok, _} -> :ok
                                        _ -> :error
                                      end
                                    rescue
                                      _ -> :error
                                    catch
                                      _, _ -> :error
                                    end

                                  if checkpoint_status != :ok do
                                    result =
                                      checkpoint_result
                                      |> Map.merge(%{
                                        "core_extraction_status" => "failed",
                                        "core_extraction_failure_type" =>
                                          "CORE_EXTRACTION_CHECKPOINT_FAILED",
                                        "model_call_checkpointed" => false,
                                        "model_call_attempted" => false,
                                        "model_call_count" => 0,
                                        "core_extraction_completed" => false
                                      })

                                    workflow_log.(
                                      "extract_core_cam_105b_0",
                                      "model_call_checkpoint_failed",
                                      %{
                                        "status" => "failed",
                                        "failure_type" =>
                                          "CORE_EXTRACTION_CHECKPOINT_FAILED",
                                        "model" => core_model,
                                        "model_call_count" => 0
                                      }
                                    )

                                    {:error,
                                     Map.put(
                                       result,
                                       "render_component",
                                       render_core_extraction.(result)
                                     )}
                                  else
                                    workflow_log.(
                                      "extract_core_cam_105b_0",
                                      "model_call_checkpointed",
                                      %{
                                        "status" => "in_progress",
                                        "model" => core_model,
                                        "model_call_count" => 1,
                                        "input_byte_size" => input_byte_size
                                      }
                                    )

                                    http_result =
                                      http_json.(
                                        :post,
                                        core_url,
                                        auth_headers.() ++ [{"content-type", "application/json"}],
                                        encoded_payload,
                                        core_http_timeout_ms
                                      )
                                    completed_at = now_iso.()

                                    duration_ms =
                                      max(
                                        System.monotonic_time(:millisecond) - started_mono,
                                        0
                                      )

                                    case http_result do
                                      {:ok, http_status, _raw_body, _decoded_response,
                                       _response_headers} ->
                                        workflow_log.(
                                          "extract_core_cam_105b_0",
                                          "model_response_received",
                                          %{
                                            "http_status" => http_status,
                                            "model" => core_model,
                                            "model_call_count" => 1,
                                            "model_call_duration_ms" => duration_ms
                                          }
                                        )

                                      _ ->
                                        :ok
                                    end

                                    common_attempt_fields =
                                      checkpoint_result
                                      |> Map.drop(["render_component"])
                                      |> Map.merge(%{
                                        "model_call_completed_at" => completed_at,
                                        "model_call_duration_ms" => duration_ms
                                      })

                                    response_evaluation =
                                      case http_result do
                                        {:error, _transport_reason} ->
                                          {:failure, "CORE_EXTRACTION_TRANSPORT_FAILED", "",
                                           %{
                                             "core_extraction_response_received" => false
                                           }, []}

                                        {:ok, http_status, raw_body, decoded_response,
                                         _response_headers} ->
                                          raw_body =
                                            if is_binary(raw_body), do: raw_body, else: ""

                                          outer =
                                            if is_map(decoded_response),
                                              do: decoded_response,
                                              else: %{}

                                          provider_model = Map.get(outer, "model")
                                          provider_response_id = Map.get(outer, "id")
                                          raw_usage = Map.get(outer, "usage")

                                          compact_usage =
                                            if is_map(raw_usage) do
                                              %{
                                                "prompt_tokens" =>
                                                  Map.get(raw_usage, "prompt_tokens"),
                                                "completion_tokens" =>
                                                  Map.get(raw_usage, "completion_tokens"),
                                                "total_tokens" =>
                                                  Map.get(raw_usage, "total_tokens")
                                              }
                                            else
                                              %{}
                                            end

                                          choices = Map.get(outer, "choices")

                                          first_choice =
                                            if is_list(choices) and choices != [],
                                              do: List.first(choices),
                                              else: nil

                                          message =
                                            if is_map(first_choice),
                                              do: Map.get(first_choice, "message"),
                                              else: nil

                                          refusal =
                                            if is_map(message),
                                              do: Map.get(message, "refusal"),
                                              else: nil

                                          content =
                                            if is_map(message),
                                              do: Map.get(message, "content"),
                                              else: nil

                                          finish_reason =
                                            if is_map(first_choice),
                                              do: Map.get(first_choice, "finish_reason"),
                                              else: nil

                                          content_present =
                                            is_binary(content) and
                                              String.trim(content) != ""

                                          content_byte_size =
                                            if content_present, do: byte_size(content), else: nil

                                          content_sha256 =
                                            if content_present do
                                              :crypto.hash(:sha256, content)
                                              |> Base.encode16(case: :lower)
                                            else
                                              nil
                                            end

                                          response_fields = %{
                                            "core_extraction_http_status" => http_status,
                                            "core_extraction_provider_model" =>
                                              provider_model,
                                            "core_extraction_provider_response_id" =>
                                              provider_response_id,
                                            "core_extraction_finish_reason" =>
                                              finish_reason,
                                            "core_extraction_usage" => compact_usage,
                                            "core_extraction_response_received" => true,
                                            "core_extraction_response_content_present" =>
                                              content_present,
                                            "core_extraction_response_content_byte_size" =>
                                              content_byte_size,
                                            "core_extraction_response_content_sha256" =>
                                              content_sha256
                                          }

                                          base_warnings =
                                            if non_empty?.(provider_model) and
                                                 provider_model != core_model do
                                              [
                                                "CORE_EXTRACTION_PROVIDER_MODEL_MISMATCH"
                                              ]
                                            else
                                              []
                                            end

                                          cond do
                                            http_status not in 200..299 ->
                                              {:failure,
                                               "CORE_EXTRACTION_HTTP_FAILED", raw_body,
                                               response_fields, base_warnings}

                                            not is_map(decoded_response) ->
                                              {:failure,
                                               "CORE_EXTRACTION_RESPONSE_SHAPE_INVALID",
                                               raw_body, response_fields, base_warnings}

                                            not is_list(choices) or choices == [] ->
                                              {:failure,
                                               "CORE_EXTRACTION_RESPONSE_SHAPE_INVALID",
                                               raw_body, response_fields, base_warnings}

                                            not is_map(first_choice) ->
                                              {:failure,
                                               "CORE_EXTRACTION_RESPONSE_SHAPE_INVALID",
                                               raw_body, response_fields, base_warnings}

                                            not is_map(message) ->
                                              {:failure,
                                               "CORE_EXTRACTION_RESPONSE_SHAPE_INVALID",
                                               raw_body, response_fields, base_warnings}

                                            non_empty?.(refusal) ->
                                              {:failure, "CORE_EXTRACTION_REFUSAL",
                                               if(content_present,
                                                 do: content,
                                                 else: raw_body
                                               ), response_fields, base_warnings}

                                            not content_present ->
                                              {:failure,
                                               "CORE_EXTRACTION_CONTENT_MISSING",
                                               raw_body, response_fields, base_warnings}

                                            finish_reason == "length" ->
                                              {:failure,
                                               "CORE_EXTRACTION_FINISH_REASON_LENGTH",
                                               content, response_fields, base_warnings}

                                            true ->
                                              case Jason.decode(content) do
                                                {:ok, parsed_cam} when is_map(parsed_cam) ->
                                                  schema_map =
                                                    Map.fetch!(assets, "schema_map")

                                                  required_root_keys =
                                                    Map.get(schema_map, "required") || []

                                                  allowed_root_keys =
                                                    schema_map
                                                    |> Map.get("properties", %{})
                                                    |> Map.keys()

                                                  parsed_keys = Map.keys(parsed_cam)

                                                  string_keys? =
                                                    Enum.all?(parsed_keys, &is_binary/1)

                                                  missing_root_keys =
                                                    (required_root_keys -- parsed_keys)
                                                    |> Enum.sort()

                                                  unexpected_root_keys =
                                                    (parsed_keys -- allowed_root_keys)
                                                    |> Enum.sort()

                                                  root_shape_valid =
                                                    string_keys? and
                                                      missing_root_keys == [] and
                                                      unexpected_root_keys == [] and
                                                      Map.get(
                                                        parsed_cam,
                                                        "schema_version"
                                                      ) == demo_schema_version and
                                                      is_list(
                                                        Map.get(parsed_cam, "applicants")
                                                      ) and
                                                      is_list(
                                                        Map.get(parsed_cam, "deviations")
                                                      ) and
                                                      is_list(
                                                        Map.get(parsed_cam, "review_issues")
                                                      ) and
                                                      is_map(
                                                        Map.get(parsed_cam, "case_overview")
                                                      ) and
                                                      is_map(
                                                        Map.get(parsed_cam, "loan_request")
                                                      ) and
                                                      is_map(
                                                        Map.get(parsed_cam, "property")
                                                      ) and
                                                      is_map(
                                                        Map.get(parsed_cam, "eligibility")
                                                      ) and
                                                      is_map(
                                                        Map.get(
                                                          parsed_cam,
                                                          "recommendation"
                                                        )
                                                      )

                                                  parsed_fields =
                                                    Map.merge(response_fields, %{
                                                      "core_extraction_json_parsed" =>
                                                        true,
                                                      "core_extraction_root_shape_valid" =>
                                                        root_shape_valid,
                                                      "core_extraction_missing_root_keys" =>
                                                        missing_root_keys,
                                                      "core_extraction_unexpected_root_keys" =>
                                                        unexpected_root_keys
                                                    })

                                                  if root_shape_valid do
                                                    warnings =
                                                      if finish_reason == "stop" do
                                                        base_warnings
                                                      else
                                                        base_warnings ++
                                                          [
                                                            "CORE_EXTRACTION_UNEXPECTED_FINISH_REASON"
                                                          ]
                                                      end

                                                    case Jason.encode(parsed_cam) do
                                                      {:ok, canonical_json_bytes} ->
                                                        {:success,
                                                         canonical_json_bytes, content,
                                                         parsed_fields, warnings}

                                                      {:error, _} ->
                                                        {:failure,
                                                         "CORE_EXTRACTION_CANONICAL_JSON_ENCODE_FAILED",
                                                         content, parsed_fields,
                                                         base_warnings}
                                                    end
                                                  else
                                                    {:failure,
                                                     "CORE_EXTRACTION_ROOT_SHAPE_INVALID",
                                                     content, parsed_fields,
                                                     base_warnings}
                                                  end

                                                _ ->
                                                  invalid_fields =
                                                    Map.merge(response_fields, %{
                                                      "core_extraction_json_parsed" =>
                                                        false,
                                                      "core_extraction_root_shape_valid" =>
                                                        false
                                                    })

                                                  {:failure,
                                                   "CORE_EXTRACTION_JSON_INVALID",
                                                   content, invalid_fields,
                                                   base_warnings}
                                              end
                                          end
                                      end

                                    storage_outcome =
                                      case response_evaluation do
                                        {:success, canonical_json_bytes, content,
                                         response_fields, warnings} ->
                                          canonical_json_sha256 =
                                            :crypto.hash(
                                              :sha256,
                                              canonical_json_bytes
                                            )
                                            |> Base.encode16(case: :lower)

                                          case store_bytes_attachment.(
                                                 canonical_json_bytes,
                                                 "application/json",
                                                 demo_core_filename
                                               ) do
                                            {:ok, core_map} ->
                                              {:success, core_map, content,
                                               response_fields, warnings,
                                               canonical_json_sha256}

                                            {:error, _} ->
                                              {:failure,
                                               "CORE_EXTRACTION_STORE_FAILED", content,
                                               response_fields, warnings}
                                          end

                                        {:failure, failure_type, recovery_bytes,
                                         response_fields, warnings} ->
                                          {:failure, failure_type, recovery_bytes,
                                           response_fields, warnings}
                                      end

                                    {outcome_kind, failure_type, core_map,
                                     unparsed_map, response_fields, warnings,
                                     canonical_json_sha256} =
                                      case storage_outcome do
                                        {:success, core_map, _content, response_fields,
                                         warnings, canonical_json_sha256} ->
                                          {:success, nil, core_map, %{},
                                           response_fields, warnings,
                                           canonical_json_sha256}

                                        {:failure, failure_type, recovery_bytes,
                                         response_fields, warnings} ->
                                          unparsed_map =
                                            if is_binary(recovery_bytes) and
                                                 byte_size(recovery_bytes) > 0 do
                                              unparsed_payload =
                                                case Jason.encode(%{
                                                       "raw_content" => recovery_bytes
                                                     }) do
                                                  {:ok, j} -> j
                                                  _ -> recovery_bytes
                                                end

                                              case store_bytes_attachment.(
                                                     unparsed_payload,
                                                     "application/json",
                                                     demo_unparsed_filename
                                                   ) do
                                                {:ok, map} -> map
                                                {:error, _} -> %{}
                                              end
                                            else
                                              %{}
                                            end

                                          {:failure, failure_type, %{}, unparsed_map,
                                           response_fields, warnings, nil}
                                      end

                                    core_key = first_attachment_key.(core_map)
                                    unparsed_key =
                                      first_attachment_key.(unparsed_map)

                                    normalized_missing_original_pages =
                                      if is_list(missing_original_pages),
                                        do: missing_original_pages,
                                        else: []

                                    digitization_status = Map.get(download, "status")

                                    source_missing? =
                                      digitization_status == "partially_completed" or
                                        normalized_missing_original_pages != []

                                    source_warnings =
                                      if source_missing?,
                                        do: ["CORE_EXTRACTION_SOURCE_PAGES_MISSING"],
                                        else: []

                                    warnings =
                                      if outcome_kind == :success do
                                        Enum.uniq((warnings || []) ++ source_warnings)
                                      else
                                        warnings || []
                                      end

                                    provisional_status =
                                      cond do
                                        outcome_kind == :failure -> "failed"
                                        warnings == [] -> "completed"
                                        true -> "completed_with_warnings"
                                      end

                                    audit = %{
                                      "audit_version" => "1.0.0",
                                      "build" => build_version,
                                      "status" => provisional_status,
                                      "failure_type" => failure_type,
                                      "warnings" => warnings,
                                      "model_requested" => core_model,
                                      "provider_model" =>
                                        Map.get(
                                          response_fields,
                                          "core_extraction_provider_model"
                                        ),
                                      "provider_response_id" =>
                                        Map.get(
                                          response_fields,
                                          "core_extraction_provider_response_id"
                                        ),
                                      "schema_version" => demo_schema_version,
                                      "rules_version" => demo_rules_version,
                                      "definitions_version" =>
                                        demo_definitions_version,
                                      "enum_contract_version" =>
                                        demo_enum_contract_version,
                                      "demo_contract_mode" => demo_mode,
                                      "digitization_status" => digitization_status,
                                      "missing_original_pages_count" =>
                                        length(normalized_missing_original_pages),
                                      "schema_sha256" =>
                                        Map.fetch!(assets, "schema_sha256"),
                                      "rules_sha256" =>
                                        Map.fetch!(assets, "rules_sha256"),
                                      "definitions_sha256" =>
                                        Map.fetch!(assets, "definitions_sha256"),
                                      "enums_sha256" =>
                                        Map.fetch!(assets, "enums_sha256"),
                                      "model_call_checkpointed" => true,
                                      "model_call_attempted" => true,
                                      "model_call_count" => 1,
                                      "model_call_started_at" => started_at,
                                      "model_call_completed_at" => completed_at,
                                      "model_call_duration_ms" => duration_ms,
                                      "request" => %{
                                        "temperature" => core_temperature,
                                        "seed" => core_seed,
                                        "stream" => core_stream,
                                        "max_tokens" => core_max_tokens,
                                        "strict_json_schema" => true,
                                        "payload_sha256" =>
                                          request_payload_sha256
                                      },
                                      "input" => %{
                                        "attachment_key" => cleaned_key,
                                        "byte_size" => input_byte_size,
                                        "sha256" => input_sha256,
                                        "expected_part_count" =>
                                          expected_part_count,
                                        "part_start_count" => part_start_count,
                                        "part_end_count" => part_end_count,
                                        "successful_original_pages" =>
                                          successful_original_pages,
                                        "missing_original_pages" =>
                                          normalized_missing_original_pages
                                      },
                                      "response" => %{
                                        "http_status" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_http_status"
                                          ),
                                        "finish_reason" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_finish_reason"
                                          ),
                                        "usage" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_usage"
                                          ) || %{},
                                        "content_present" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_response_content_present"
                                          ) == true,
                                        "content_byte_size" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_response_content_byte_size"
                                          ),
                                        "content_sha256" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_response_content_sha256"
                                          ),
                                        "json_parsed" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_json_parsed"
                                          ) == true,
                                        "root_shape_valid" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_root_shape_valid"
                                          ) == true,
                                        "missing_root_keys" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_missing_root_keys"
                                          ) || [],
                                        "unexpected_root_keys" =>
                                          Map.get(
                                            response_fields,
                                            "core_extraction_unexpected_root_keys"
                                          ) || []
                                      },
                                      "artifacts" => %{
                                        "core_extraction_attachment_key" =>
                                          core_key,
                                        "core_extraction_sha256" =>
                                          canonical_json_sha256,
                                        "unparsed_response_attachment_key" =>
                                          unparsed_key
                                      },
                                      "dash_fields_updated" => false,
                                      "created_at" => completed_at
                                    }

                                    audit_store_result =
                                      store_json_attachment.(
                                        audit,
                                        "cam_demo_core_extraction_audit.json"
                                      )

                                    {audit_map, audit_key, final_warnings} =
                                      case audit_store_result do
                                        {:ok, map} ->
                                          {map, first_attachment_key.(map),
                                           warnings}

                                        {:error, _} ->
                                          workflow_log.(
                                            "extract_core_cam_105b_0",
                                            "audit_store_failed",
                                            %{
                                              "status" => provisional_status,
                                              "failure_type" => failure_type,
                                              "model" => core_model,
                                              "model_call_count" => 1
                                            }
                                          )

                                          {%{}, nil,
                                           Enum.uniq(
                                             warnings ++
                                               [
                                                 "CORE_EXTRACTION_AUDIT_STORE_FAILED"
                                               ]
                                           )}
                                      end

                                    final_status =
                                      cond do
                                        outcome_kind == :failure -> "failed"
                                        final_warnings == [] -> "completed"
                                        true -> "completed_with_warnings"
                                      end

                                    result =
                                      core_extraction_defaults
                                      |> Map.merge(common_attempt_fields)
                                      |> Map.merge(response_fields)
                                      |> Map.merge(%{
                                        "core_extraction_status" => final_status,
                                        "core_extraction_warnings" =>
                                          final_warnings,
                                        "core_extraction_failure_type" =>
                                          failure_type,
                                        "core_extraction_attachment_key" =>
                                          core_key,
                                        "core_extraction_attachment_map" =>
                                          if(is_map(core_map), do: core_map, else: %{}),
                                        "core_extraction_audit_attachment_key" =>
                                          audit_key,
                                        "core_extraction_unparsed_attachment_key" =>
                                          unparsed_key,
                                        "core_extraction_completed" =>
                                          outcome_kind == :success and
                                            non_empty?.(core_key),
                                        "digitization_status" => digitization_status,
                                        "missing_original_pages" =>
                                          normalized_missing_original_pages,
                                        "missing_original_pages_count" =>
                                          length(normalized_missing_original_pages),
                                        "demo_contract_mode" => demo_mode,
                                        "core_extraction_schema_version" =>
                                          demo_schema_version,
                                        "core_extraction_rules_version" =>
                                          demo_rules_version,
                                        "core_extraction_definitions_version" =>
                                          demo_definitions_version,
                                        "core_extraction_enum_contract_version" =>
                                          demo_enum_contract_version,
                                        "dash_fields_updated" => false
                                      })

                                    # Application Overview publish (success only, after audit store).
                                    # Does not rewrite audit; does not affect core_extraction status.
                                    publish_fields =
                                      if outcome_kind == :success and
                                           non_empty?.(core_key) and
                                           non_empty?.(audit_key) and
                                           is_map(core_map) and
                                           map_size(core_map) > 0 and
                                           is_map(audit_map) and
                                           map_size(audit_map) > 0 do
                                        publish_files =
                                          merge_att_maps.([core_map, audit_map])

                                        app_id_for_publish =
                                          Map.get(intake, "application_id") ||
                                            Map.get(download, "application_id")

                                        case publish_application_attachments.(
                                               app_id_for_publish,
                                               publish_files
                                             ) do
                                          {:ok, count} ->
                                            workflow_log.(
                                              "extract_core_cam_105b_0",
                                              "application_artifact_publish",
                                              %{
                                                "status" => "completed",
                                                "count" => count
                                              }
                                            )

                                            %{
                                              "application_artifact_publish_status" =>
                                                "completed",
                                              "application_artifact_publish_failure_type" =>
                                                nil,
                                              "application_artifact_published_count" =>
                                                count,
                                              "application_artifacts_visible_in_overview" =>
                                                true
                                            }

                                          {:error, code} ->
                                            workflow_log.(
                                              "extract_core_cam_105b_0",
                                              "application_artifact_publish",
                                              %{
                                                "status" => "failed",
                                                "failure_type" => code,
                                                "count" => 0
                                              }
                                            )

                                            %{
                                              "application_artifact_publish_status" =>
                                                "failed",
                                              "application_artifact_publish_failure_type" =>
                                                code,
                                              "application_artifact_published_count" =>
                                                0,
                                              "application_artifacts_visible_in_overview" =>
                                                false
                                            }
                                        end
                                      else
                                        %{
                                          "application_artifact_publish_status" =>
                                            "not_started",
                                          "application_artifact_publish_failure_type" =>
                                            nil,
                                          "application_artifact_published_count" => 0,
                                          "application_artifacts_visible_in_overview" =>
                                            false
                                        }
                                      end

                                    result = Map.merge(result, publish_fields)

                                    result =
                                      Map.put(
                                        result,
                                        "render_component",
                                        render_core_extraction.(result)
                                      )

                                    attachment_delta =
                                      merge_att_maps.([
                                        core_map,
                                        unparsed_map,
                                        audit_map
                                      ])

                                    if outcome_kind == :success do
                                      workflow_log.(
                                        "extract_core_cam_105b_0",
                                        "extraction_completed",
                                        %{
                                          "status" => final_status,
                                          "http_status" =>
                                            Map.get(
                                              result,
                                              "core_extraction_http_status"
                                            ),
                                          "model" => core_model,
                                          "provider_model" =>
                                            Map.get(
                                              result,
                                              "core_extraction_provider_model"
                                            ),
                                          "finish_reason" =>
                                            Map.get(
                                              result,
                                              "core_extraction_finish_reason"
                                            ),
                                          "usage" =>
                                            Map.get(
                                              result,
                                              "core_extraction_usage"
                                            ) || %{},
                                          "model_call_count" => 1,
                                          "model_call_duration_ms" =>
                                            duration_ms,
                                          "core_extraction_attachment_key" =>
                                            core_key,
                                          "audit_attachment_key" => audit_key
                                        }
                                      )

                                      if map_size(attachment_delta) > 0 do
                                        {:ok, result, %{add: attachment_delta}}
                                      else
                                        {:ok, result}
                                      end
                                    else
                                      workflow_log.(
                                        "extract_core_cam_105b_0",
                                        "extraction_failed",
                                        %{
                                          "status" => "failed",
                                          "failure_type" => failure_type,
                                          "http_status" =>
                                            Map.get(
                                              result,
                                              "core_extraction_http_status"
                                            ),
                                          "model" => core_model,
                                          "provider_model" =>
                                            Map.get(
                                              result,
                                              "core_extraction_provider_model"
                                            ),
                                          "finish_reason" =>
                                            Map.get(
                                              result,
                                              "core_extraction_finish_reason"
                                            ),
                                          "usage" =>
                                            Map.get(
                                              result,
                                              "core_extraction_usage"
                                            ) || %{},
                                          "json_parsed" =>
                                            Map.get(
                                              result,
                                              "core_extraction_json_parsed"
                                            ) == true,
                                          "root_shape_valid" =>
                                            Map.get(
                                              result,
                                              "core_extraction_root_shape_valid"
                                            ) == true,
                                          "missing_root_key_count" =>
                                            length(
                                              Map.get(
                                                result,
                                                "core_extraction_missing_root_keys"
                                              ) || []
                                            ),
                                          "unexpected_root_key_count" =>
                                            length(
                                              Map.get(
                                                result,
                                                "core_extraction_unexpected_root_keys"
                                              ) || []
                                            ),
                                          "model_call_count" => 1,
                                          "model_call_duration_ms" =>
                                            duration_ms,
                                          "unparsed_attachment_key" =>
                                            unparsed_key,
                                          "audit_attachment_key" => audit_key
                                        }
                                      )

                                      if map_size(attachment_delta) > 0 do
                                        {:error, result,
                                         %{add: attachment_delta}}
                                      else
                                        {:error, result}
                                      end
                                    end
                                  end
                                  end
                              end
                          end
                        end
                      end
                  end
              end
            end
          end
        end
      ]

      # ── STEP: populate_dash_fields_0 — Build 3C.1 KYC/CIR/banking population ───────
      # Contract is demo 0.3.0. This step creates/updates borrower info and
      # additionally populates Loan Requirement, Sanction Details, Property Info,
      # and the supported Sole Proprietorship Business Info slice. Every unsafe
      # mapping/conflict becomes a structured validation issue routed to its AST.
      populate_dash_fields_0 = [
        "populate_dash_fields_0",
        "Populate CAM Fields in Dash",
        [
          ["extract_core_cam_105b_0"],
          fn _inputs, step_results, _ctx ->
            core = Map.get(step_results, "extract_core_cam_105b_0") || %{}

            Map.get(core, "core_extraction_status") in [
              "completed",
              "completed_with_warnings",
              "failed"
            ]
          end
        ],
        fn _inputs, step_results, _message, ctx ->
          step_id = "populate_dash_fields_0"
          prior = Map.get(step_results, step_id) || %{}
          intake = Map.get(step_results, "cam_intake_0") || %{}
          core = Map.get(step_results, "extract_core_cam_105b_0") || %{}
          application_id = Map.get(intake, "application_id")
          core_status = Map.get(core, "core_extraction_status")
          core_key = Map.get(core, "core_extraction_attachment_key")

          base_result = %{
            "status" => "not_started",
            "failure_type" => nil,
            "dash_fields_updated" => false,
            "source_applicant_count" => 0,
            "dash_sole_proprietorship_count" => 0,
            "matched_borrower_count" => 0,
            "created_borrower_count" => 0,
            "updated_borrower_count" => 0,
            "create_failed_count" => 0,
            "section_created_count" => 0,
            "section_updated_count" => 0,
            "section_create_failed_count" => 0,
            "section_update_failed_count" => 0,
            "sections_touched" => [],
            "fields_written_count" => 0,
            "fields_overwritten_count" => 0,
            "fields_noop_count" => 0,
            "unresolved_match_count" => 0,
            "ambiguous_match_count" => 0,
            "updated_fields" => [],
            "warnings" => [],
            "validation_summary_version" => "1.0.0",
            "validation_issue_count" => 0,
            "validation_review_required_count" => 0,
            "validation_summary" => %{},
            "validation_summary_persist_status" => "not_started",
            "validation_summary_persist_failure_type" => nil,
            "source_attachment_key" => core_key
          }

          finish = fn result ->
            Map.put(result, "render_component", render_population.(result))
          end

          hard_fail = fn failure_type, warnings ->
            result =
              base_result
              |> Map.merge(%{
                "status" => "failed",
                "failure_type" => failure_type,
                "warnings" => Enum.uniq(warnings || [])
              })

            result = finish.(result)

            workflow_log.(step_id, "failed", %{
              "failure_type" => failure_type,
              "application_id" => application_id
            })

            {:error, result}
          end

          placeholder_string? = fn
            value when is_binary(value) ->
              String.downcase(String.trim(value)) in [
                "na",
                "n/a",
                "not available",
                "not applicable",
                "-",
                "--"
              ]

            _ ->
              false
          end

          blank_value? = fn
            nil -> true
            value when is_binary(value) -> String.trim(value) == "" or placeholder_string?.(value)
            _ -> false
          end

          normalize_name = fn value ->
            value = to_string(value || "") |> String.trim()

            if value == "" do
              nil
            else
              value
              |> String.replace(~r/^(MR|MRS|MS|MISS|SHRI|SMT)\.?\s+/i, "")
              |> String.replace(~r/\s+/, " ")
              |> String.trim()
              |> String.upcase()
            end
          end

          canonical_option = fn value, allowed ->
            if blank_value?.(value) do
              nil
            else
              needle = value |> to_string() |> String.trim() |> String.downcase()

              Enum.find(allowed, fn option ->
                String.downcase(option) == needle
              end)
            end
          end

          normalize_enum_object = fn object, allowed ->
            object = if is_map(object), do: object, else: %{}
            raw = Map.get(object, "raw")
            normalized = Map.get(object, "normalized")
            status = Map.get(object, "normalization_status")
            mapped = canonical_option.(normalized, allowed)
            success? = status in ["EXACT", "MAPPED"] and not is_nil(mapped)
            review? = not blank_value?.(raw) and not success?

            %{
              "raw" => raw,
              "mapped" => if(success?, do: mapped, else: nil),
              "status" => status,
              "review_required" => review?
            }
          end

          normalize_iso_date = fn value ->
            if blank_value?.(value) do
              %{"raw" => value, "mapped" => nil, "review_required" => false}
            else
              raw = value |> to_string() |> String.trim()

              case Date.from_iso8601(raw) do
                {:ok, date} ->
                  %{"raw" => raw, "mapped" => Date.to_iso8601(date), "review_required" => false}

                _ ->
                  %{"raw" => raw, "mapped" => nil, "review_required" => true}
              end
            end
          end

          normalize_email = fn value ->
            if blank_value?.(value) do
              %{"raw" => value, "mapped" => nil, "review_required" => false}
            else
              raw = value |> to_string() |> String.trim()
              valid? = Regex.match?(~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/u, raw)
              %{"raw" => raw, "mapped" => if(valid?, do: raw, else: nil), "review_required" => not valid?}
            end
          end

          normalize_phone = fn value ->
            if blank_value?.(value) do
              %{"raw" => value, "mapped" => nil, "review_required" => false}
            else
              raw = value |> to_string() |> String.trim()
              digits = String.replace(raw, ~r/[^0-9]/u, "")
              valid? = String.length(digits) >= 10 and String.length(digits) <= 15
              %{"raw" => raw, "mapped" => if(valid?, do: digits, else: nil), "review_required" => not valid?}
            end
          end

          map_applicant_type = fn source_role ->
            role =
              source_role
              |> to_string()
              |> String.trim()
              |> String.downcase()
              |> String.replace(~r/[_\s]+/, "-")

            case role do
              "borrower" -> "Applicant"
              "applicant" -> "Applicant"
              "co-borrower" -> "Co-Applicant"
              "coborrower" -> "Co-Applicant"
              "co-applicant" -> "Co-Applicant"
              "coapplicant" -> "Co-Applicant"
              "guarantor" -> "Guarantor"
              "minor-applicant" -> "Minor Applicant"
              _ -> nil
            end
          end

          validation_issue = fn attrs ->
            defaults = %{
              "severity" => "review_required",
              "scope" => "field",
              "entity_type" => "sole_proprietorship",
              "entity_id" => nil,
              "entity_name" => nil,
              "source_sequence" => nil,
              "section" => "borrower_info",
              "field" => nil,
              "field_label" => nil,
              "source_value" => nil,
              "mapped_value" => nil,
              "message" => nil
            }

            Map.merge(defaults, attrs || %{})
          end

          bind_validation_entity = fn issues, sp, fallback_name ->
            entity_id =
              if is_map(sp) do
                Map.get(sp, :id) || Map.get(sp, "id")
              else
                nil
              end

            entity_name =
              cond do
                is_map(sp) and not blank_value?.(Map.get(sp, :name) || Map.get(sp, "name")) ->
                  Map.get(sp, :name) || Map.get(sp, "name")

                true ->
                  fallback_name
              end

            Enum.map(issues || [], fn issue ->
              issue
              |> Map.put("entity_id", if(is_nil(entity_id), do: nil, else: to_string(entity_id)))
              |> Map.put("entity_name", entity_name)
            end)
          end

          persist_validation_summary = fn summary ->
            try do
              with {:ok, encoded} <- Jason.encode(summary),
                   app <- Dash.Applications.get_application!(application_id),
                   existing_udfd when is_map(existing_udfd) <- Map.get(app, :udfd) || %{},
                   new_udfd <- Map.put(existing_udfd, "__cam_validation_summary_v1", encoded) do
                if Map.get(existing_udfd, "__cam_validation_summary_v1") == encoded do
                  {:ok, "already_current"}
                else
                  case Dash.Repo.update(Ecto.Changeset.change(app, %{udfd: new_udfd})) do
                    {:ok, _} -> {:ok, "completed"}
                    {:error, _} -> {:error, "VALIDATION_SUMMARY_PERSIST_FAILED"}
                    _ -> {:error, "VALIDATION_SUMMARY_PERSIST_FAILED"}
                  end
                end
              else
                _ -> {:error, "VALIDATION_SUMMARY_ENCODE_FAILED"}
              end
            rescue
              _ -> {:error, "VALIDATION_SUMMARY_PERSIST_FAILED"}
            catch
              _, _ -> {:error, "VALIDATION_SUMMARY_PERSIST_FAILED"}
            end
          end

          issue_value = fn value ->
            case value do
              %Money{amount: amount} -> amount / 100
              %Date{} = date -> Date.to_iso8601(date)
              other -> other
            end
          end

          to_money = fn value ->
            cond do
              match?(%Money{}, value) -> value
              is_integer(value) or is_float(value) ->
                %Money{amount: trunc(value * 100), currency: :INR}
              true -> nil
            end
          end

          comparable_equal? = fn field, current, proposed ->
            cond do
              match?(%Money{}, current) and match?(%Money{}, proposed) ->
                Map.get(current, :amount) == Map.get(proposed, :amount)

              field == "name" ->
                normalize_name.(current) == normalize_name.(proposed)

              field == "dob" or match?(%Date{}, current) or match?(%Date{}, proposed) ->
                current_value =
                  case current do
                    %Date{} = date -> Date.to_iso8601(date)
                    value when is_binary(value) -> String.trim(value)
                    _ -> current
                  end

                proposed_value =
                  case proposed do
                    %Date{} = date -> Date.to_iso8601(date)
                    value when is_binary(value) -> String.trim(value)
                    _ -> proposed
                  end

                current_value == proposed_value

              is_binary(current) and is_binary(proposed) ->
                String.downcase(String.trim(current)) ==
                  String.downcase(String.trim(proposed))

              true ->
                current == proposed
            end
          end

          load_source_json = fn ->
            descriptor_map = Map.get(core, "core_extraction_attachment_map") || %{}

            descriptor_map =
              if is_map(descriptor_map) and map_size(descriptor_map) > 0 do
                descriptor_map
              else
                try do
                  app = Dash.Applications.get_application!(application_id)
                  atts = Map.get(app, :attachments) || %{}

                  descriptor =
                    Map.get(atts, core_key) ||
                      Enum.find_value(atts, fn {key, value} ->
                        if to_string(key) == to_string(core_key), do: value, else: nil
                      end)

                  if is_map(descriptor), do: %{to_string(core_key) => descriptor}, else: %{}
                rescue
                  _ -> %{}
                end
              end

            cond do
              not non_empty?.(core_key) ->
                {:error, "POPULATION_SOURCE_ATTACHMENT_MISSING"}

              not is_map(descriptor_map) or map_size(descriptor_map) == 0 ->
                {:error, "POPULATION_SOURCE_DESCRIPTOR_MISSING"}

              true ->
                url_result =
                  try do
                    case file_utils.get_file_urls_with_file_name(descriptor_map) do
                      raw ->
                        case extract_download_urls.(raw) do
                          [url | _] when is_binary(url) and url != "" -> {:ok, url}
                          _ -> {:error, :url_missing}
                        end
                    end
                  rescue
                    _ -> {:error, :url_missing}
                  catch
                    _, _ -> {:error, :url_missing}
                  end

                with {:ok, url} <- url_result,
                     {:ok, %Finch.Response{status: status, body: body}}
                     when status in 200..299 and is_binary(body) and byte_size(body) > 0 <-
                       Finch.build(:get, url, [])
                       |> Finch.request(Dash.Finch, receive_timeout: http_timeout_ms),
                     {:ok, decoded} when is_map(decoded) <- Jason.decode(body) do
                  {:ok, decoded}
                else
                  {:ok, %Finch.Response{}} -> {:error, "POPULATION_SOURCE_LOAD_FAILED"}
                  {:error, %Jason.DecodeError{}} -> {:error, "POPULATION_SOURCE_JSON_INVALID"}
                  {:error, _} -> {:error, "POPULATION_SOURCE_LOAD_FAILED"}
                  _ -> {:error, "POPULATION_SOURCE_JSON_INVALID"}
                end
            end
          end

          cond do
            Map.get(prior, "status") in ["completed", "completed_with_warnings"] and
                Map.get(prior, "source_attachment_key") == core_key ->
              workflow_log.(step_id, "reuse_existing_population", %{
                "status" => Map.get(prior, "status"),
                "updated_borrower_count" => Map.get(prior, "updated_borrower_count") || 0,
                "fields_written_count" => Map.get(prior, "fields_written_count") || 0
              })

              {:ok, prior}

            core_status == "failed" ->
              warnings = ["POPULATION_SKIPPED_CORE_EXTRACTION_FAILED"]

              result =
                base_result
                |> Map.merge(%{
                  "status" => "not_started",
                  "failure_type" => "CORE_EXTRACTION_FAILED",
                  "warnings" => warnings
                })

              result = finish.(result)

              workflow_log.(step_id, "skipped", %{
                "reason" => "core_extraction_failed",
                "application_id" => application_id
              })

              {:ok, result}

            core_status not in ["completed", "completed_with_warnings"] ->
              hard_fail.("POPULATION_DEPENDENCY_INVALID", ["POPULATION_DEPENDENCY_INVALID"])

            application_id in [nil, ""] ->
              hard_fail.("POPULATION_APPLICATION_ID_MISSING", ["POPULATION_APPLICATION_ID_MISSING"])

            true ->
              case load_source_json.() do
                {:error, code} ->
                  hard_fail.(code, [code])

                {:ok, parsed_cam} ->
                  applicants = Map.get(parsed_cam, "applicants")

                  if not is_list(applicants) do
                    hard_fail.("POPULATION_APPLICANTS_SHAPE_INVALID", [
                      "POPULATION_APPLICANTS_SHAPE_INVALID"
                    ])
                  else
                    app_load =
                      case load_fresh_application.(application_id, :sole_proprietorships) do
                        {:ok, app} -> {:ok, app}
                        {:error, _} -> {:error, "POPULATION_APPLICATION_LOAD_FAILED"}
                      end

                    case app_load do
                      {:error, code} ->
                        hard_fail.(code, [code])

                      {:ok, app} ->
                        sole_props = Map.get(app, :sole_proprietorships) || []

                        relationship_options = [
                          "Self",
                          "Son",
                          "Spouse",
                          "Wife",
                          "Mother",
                          "Father",
                          "Brother",
                          "Sister",
                          "Uncle",
                          "Aunt",
                          "GrandFather",
                          "GrandMother",
                          "Niece"
                        ]

                        profile_options = [
                          "Employed Formal",
                          "Employed Informal",
                          "Self Employed",
                          "Not Working"
                        ]

                        gender_options = ["Male", "Female", "Transgender", "Others"]
                        nationality_options = ["Indian", "Others"]
                        marital_status_options = ["Unmarried", "Married", "Widowed", "Divorced"]

                        education_options = [
                          "Commerce",
                          "Science",
                          "Arts",
                          "MBA",
                          "MCA",
                          "Illiterate",
                          "5th",
                          "8th",
                          "10th",
                          "12th",
                          "BCom",
                          "BSc",
                          "BA",
                          "BBA",
                          "BCA",
                          "BTech",
                          "MTech",
                          "CA",
                          "ICWA",
                          "MA",
                          "MSc",
                          "LLB",
                          "MCom"
                        ]

                        source_pages_missing? =
                          "CORE_EXTRACTION_SOURCE_PAGES_MISSING" in
                            (Map.get(core, "core_extraction_warnings") || [])

                        source_missing_warning =
                          if source_pages_missing? do
                            ["CHECKER_REVIEW_REQUIRED_SOURCE_PAGES_MISSING"]
                          else
                            []
                          end

                        source_missing_issues =
                          if source_pages_missing? do
                            [
                              validation_issue.(%{
                                "code" => "CHECKER_REVIEW_REQUIRED_SOURCE_PAGES_MISSING",
                                "scope" => "application",
                                "entity_type" => "application",
                                "entity_id" => to_string(application_id),
                                "section" => "cam_extraction",
                                "field" => nil,
                                "field_label" => "Source CAM pages",
                                "source_value" =>
                                  to_string(Map.get(core, "missing_original_pages_count") || 0) <>
                                    " source page(s) missing",
                                "mapped_value" => nil,
                                "message" =>
                                  "CAM extraction used incomplete digitization. Review extracted values against the original CAM before approval."
                              })
                            ]
                          else
                            []
                          end

                        initial_acc = %{
                          "matched" => 0,
                          "created" => 0,
                          "updated" => 0,
                          "create_failed" => 0,
                          "written" => 0,
                          "overwritten" => 0,
                          "noop" => 0,
                          "unresolved" => 0,
                          "ambiguous" => 0,
                          "updated_fields" => MapSet.new(),
                          "warnings" => source_missing_warning,
                          "validation_issues" => source_missing_issues
                        }

                        acc =
                          Enum.reduce(applicants, initial_acc, fn applicant, acc ->
                            if not is_map(applicant) do
                              Map.update!(acc, "warnings", fn ws ->
                                Enum.uniq(ws ++ ["BORROWER_SOURCE_ITEM_INVALID"])
                              end)
                            else
                              sequence = Map.get(applicant, "sequence") || 0
                              source_name = Map.get(applicant, "source_name")
                              normalized_source_name = normalize_name.(source_name)
                              mapped_type = map_applicant_type.(Map.get(applicant, "source_role"))

                              relationship =
                                canonical_option.(
                                  Map.get(applicant, "relationship_with_primary_applicant"),
                                  relationship_options
                                )

                              identity = Map.get(applicant, "identity") || %{}
                              contact = Map.get(applicant, "contact") || %{}

                              profile_info =
                                normalize_enum_object.(
                                  Map.get(applicant, "profile_segment") || %{},
                                  profile_options
                                )

                              gender_info =
                                normalize_enum_object.(
                                  Map.get(identity, "gender") || %{},
                                  gender_options
                                )

                              nationality_info =
                                normalize_enum_object.(
                                  Map.get(identity, "nationality") || %{},
                                  nationality_options
                                )

                              education_info =
                                normalize_enum_object.(
                                  Map.get(applicant, "education") || %{},
                                  education_options
                                )

                              marital_info =
                                normalize_enum_object.(
                                  Map.get(applicant, "marital_status") || %{},
                                  marital_status_options
                                )

                              dob_info = normalize_iso_date.(Map.get(identity, "dob"))
                              email_info = normalize_email.(Map.get(contact, "email"))
                              mobile_info = normalize_phone.(Map.get(contact, "mobile_number"))

                              alternate_mobile_info =
                                normalize_phone.(Map.get(contact, "alternate_mobile_number"))

                              differently_abled =
                                case Map.get(identity, "differently_abled") do
                                  value when is_boolean(value) -> value
                                  _ -> nil
                                end

                              raw_role = Map.get(applicant, "source_role")
                              raw_rel = Map.get(applicant, "relationship_with_primary_applicant")

                              proposal_issues =
                                []
                                |> then(fn issues ->
                                  if is_nil(mapped_type) and not blank_value?.(raw_role) do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "APPLICANT_TYPE_UNMAPPED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "applicant_type",
                                          "field_label" => "Applicant Type",
                                          "source_value" => raw_role,
                                          "mapped_value" => nil,
                                          "message" =>
                                            "CAM applicant role could not be mapped to a configured Applicant Type option. Review and select the appropriate value."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if is_nil(relationship) and not blank_value?.(raw_rel) do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "RELATIONSHIP_OPTION_UNMAPPED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "relationship_with_applicant",
                                          "field_label" => "Relationship with Applicant",
                                          "source_value" => raw_rel,
                                          "mapped_value" => nil,
                                          "message" =>
                                            "CAM relationship could not be mapped to a configured Relationship with Applicant option. Review and select the appropriate value."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if Map.get(profile_info, "review_required") do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "PROFILE_SEGMENT_NORMALIZATION_REVIEW_REQUIRED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "profile_segment",
                                          "field_label" => "Profile Segment",
                                          "source_value" => Map.get(profile_info, "raw"),
                                          "mapped_value" => Map.get(profile_info, "mapped"),
                                          "message" =>
                                            "CAM profile segment could not be mapped confidently to a configured Profile Segment option. Review and select the appropriate value."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if Map.get(gender_info, "review_required") do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "GENDER_NORMALIZATION_REVIEW_REQUIRED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "gender",
                                          "field_label" => "Gender",
                                          "source_value" => Map.get(gender_info, "raw"),
                                          "mapped_value" => Map.get(gender_info, "mapped"),
                                          "message" =>
                                            "CAM gender could not be mapped confidently to a configured Gender option. Review and select the appropriate value."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if Map.get(nationality_info, "review_required") do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "NATIONALITY_NORMALIZATION_REVIEW_REQUIRED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "nationality",
                                          "field_label" => "Nationality",
                                          "source_value" => Map.get(nationality_info, "raw"),
                                          "mapped_value" => Map.get(nationality_info, "mapped"),
                                          "message" =>
                                            "CAM nationality could not be mapped confidently to a configured Nationality option. Review and select the appropriate value."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if Map.get(education_info, "review_required") do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "EDUCATIONAL_QUALIFICATION_NORMALIZATION_REVIEW_REQUIRED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "educational_qualification",
                                          "field_label" => "Educational Qualification",
                                          "source_value" => Map.get(education_info, "raw"),
                                          "mapped_value" => Map.get(education_info, "mapped"),
                                          "message" =>
                                            "CAM qualification could not be mapped confidently to a configured Educational Qualification option. Review and select the appropriate value."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if Map.get(marital_info, "review_required") do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "MARITAL_STATUS_NORMALIZATION_REVIEW_REQUIRED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "marital_status",
                                          "field_label" => "Marital Status",
                                          "source_value" => Map.get(marital_info, "raw"),
                                          "mapped_value" => Map.get(marital_info, "mapped"),
                                          "message" =>
                                            "CAM marital status could not be mapped confidently to a configured Marital Status option. Review and select the appropriate value."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if Map.get(dob_info, "review_required") do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "DOB_FORMAT_REVIEW_REQUIRED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "dob",
                                          "field_label" => "DOB",
                                          "source_value" => Map.get(dob_info, "raw"),
                                          "mapped_value" => nil,
                                          "message" =>
                                            "CAM DOB was not a safe ISO date for automatic population. Review the source and enter the correct DOB."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if Map.get(email_info, "review_required") do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "EMAIL_FORMAT_REVIEW_REQUIRED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "email",
                                          "field_label" => "Email",
                                          "source_value" => Map.get(email_info, "raw"),
                                          "mapped_value" => nil,
                                          "message" =>
                                            "CAM email did not pass deterministic format validation. Review the source and enter the correct email."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if Map.get(mobile_info, "review_required") do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "MOBILE_NUMBER_FORMAT_REVIEW_REQUIRED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "mobile_number",
                                          "field_label" => "Mobile Number",
                                          "source_value" => Map.get(mobile_info, "raw"),
                                          "mapped_value" => nil,
                                          "message" =>
                                            "CAM mobile number did not pass deterministic format validation. Review the source and enter the correct mobile number."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)
                                |> then(fn issues ->
                                  if Map.get(alternate_mobile_info, "review_required") do
                                    issues ++
                                      [
                                        validation_issue.(%{
                                          "code" => "ALTERNATE_MOBILE_NUMBER_FORMAT_REVIEW_REQUIRED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "alternate_mobile_number",
                                          "field_label" => "Alternate Mobile Number",
                                          "source_value" => Map.get(alternate_mobile_info, "raw"),
                                          "mapped_value" => nil,
                                          "message" =>
                                            "CAM alternate mobile number did not pass deterministic format validation. Review the source and enter the correct value."
                                        })
                                      ]
                                  else
                                    issues
                                  end
                                end)

                              proposal_warnings =
                                Enum.map(proposal_issues, fn issue ->
                                  "#{Map.get(issue, "code")}_#{sequence}"
                                end)

                              acc =
                                Map.update!(acc, "warnings", fn ws ->
                                  Enum.uniq(ws ++ proposal_warnings)
                                end)

                              proposals = [
                                %{
                                  "field" => "applicant_type",
                                  "field_atom" => :applicant_type,
                                  "label" => "Applicant Type",
                                  "source_value" => raw_role,
                                  "proposed" => mapped_type
                                },
                                %{
                                  "field" => "relationship_with_applicant",
                                  "field_atom" => :relationship_with_applicant,
                                  "label" => "Relationship with Applicant",
                                  "source_value" => raw_rel,
                                  "proposed" => relationship
                                },
                                %{
                                  "field" => "profile_segment",
                                  "field_atom" => :profile_segment,
                                  "label" => "Profile Segment",
                                  "source_value" => Map.get(profile_info, "raw"),
                                  "proposed" => Map.get(profile_info, "mapped")
                                },
                                %{
                                  "field" => "email",
                                  "field_atom" => :email,
                                  "label" => "Email",
                                  "source_value" => Map.get(email_info, "raw"),
                                  "proposed" => Map.get(email_info, "mapped")
                                },
                                %{
                                  "field" => "alternate_mobile_number",
                                  "field_atom" => :alternate_mobile_number,
                                  "label" => "Alternate Mobile Number",
                                  "source_value" => Map.get(alternate_mobile_info, "raw"),
                                  "proposed" => Map.get(alternate_mobile_info, "mapped")
                                },
                                %{
                                  "field" => "dob",
                                  "field_atom" => :dob,
                                  "label" => "DOB",
                                  "source_value" => Map.get(dob_info, "raw"),
                                  "proposed" => Map.get(dob_info, "mapped")
                                },
                                %{
                                  "field" => "educational_qualification",
                                  "field_atom" => :educational_qualification,
                                  "label" => "Educational Qualification",
                                  "source_value" => Map.get(education_info, "raw"),
                                  "proposed" => Map.get(education_info, "mapped")
                                },
                                %{
                                  "field" => "gender",
                                  "field_atom" => :gender,
                                  "label" => "Gender",
                                  "source_value" => Map.get(gender_info, "raw"),
                                  "proposed" => Map.get(gender_info, "mapped")
                                },
                                %{
                                  "field" => "marital_status",
                                  "field_atom" => :marital_status,
                                  "label" => "Marital Status",
                                  "source_value" => Map.get(marital_info, "raw"),
                                  "proposed" => Map.get(marital_info, "mapped")
                                },
                                %{
                                  "field" => "mobile_number",
                                  "field_atom" => :mobile_number,
                                  "label" => "Mobile Number",
                                  "source_value" => Map.get(mobile_info, "raw"),
                                  "proposed" => Map.get(mobile_info, "mapped")
                                },
                                %{
                                  "field" => "nationality",
                                  "field_atom" => :nationality,
                                  "label" => "Nationality",
                                  "source_value" => Map.get(nationality_info, "raw"),
                                  "proposed" => Map.get(nationality_info, "mapped")
                                },
                                %{
                                  "field" => "differently_abled",
                                  "field_atom" => :differently_abled,
                                  "label" => "Differently Abled",
                                  "source_value" => differently_abled,
                                  "proposed" => differently_abled
                                }
                              ]

                              # Reload each iteration so a borrower created earlier in this same
                              # step participates in matching for later source rows. Max 4 applicants.
                              current_sole_props =
                                case load_fresh_application.(application_id, :sole_proprietorships) do
                                  {:ok, current_app} ->
                                    Map.get(current_app, :sole_proprietorships) || []

                                  {:error, _} ->
                                    sole_props
                                end

                              matches =
                                if normalized_source_name in [nil, ""] do
                                  []
                                else
                                  Enum.filter(current_sole_props, fn sp ->
                                    normalize_name.(Map.get(sp, :name)) == normalized_source_name
                                  end)
                                end

                              matches =
                                if length(matches) > 1 and not is_nil(mapped_type) do
                                  role_matches =
                                    Enum.filter(matches, fn sp ->
                                      comparable_equal?.(
                                        "applicant_type",
                                        Map.get(sp, :applicant_type),
                                        mapped_type
                                      )
                                    end)

                                  if length(role_matches) == 1, do: role_matches, else: matches
                                else
                                  matches
                                end

                              case matches do
                                [] when normalized_source_name in [nil, ""] ->
                                  missing_name_issue =
                                    validation_issue.(%{
                                      "code" => "BORROWER_SOURCE_NAME_MISSING",
                                      "entity_name" => source_name,
                                      "source_sequence" => sequence,
                                      "field" => "name",
                                      "field_label" => "Name",
                                      "source_value" => source_name,
                                      "mapped_value" => nil,
                                      "message" =>
                                        "CAM applicant name is missing, so the borrower record cannot be matched or created automatically."
                                    })

                                  acc
                                  |> Map.update!("unresolved", &(&1 + 1))
                                  |> Map.update!("warnings", fn ws ->
                                    Enum.uniq(ws ++ ["BORROWER_SOURCE_NAME_MISSING_#{sequence}"])
                                  end)
                                  |> Map.update!("validation_issues", fn issues ->
                                    issues ++ proposal_issues ++ [missing_name_issue]
                                  end)

                                [] ->
                                  create_attrs =
                                    Enum.reduce(
                                      proposals,
                                      %{
                                        "application_id" => application_id,
                                        "name" => String.trim(to_string(source_name))
                                      },
                                      fn proposal, attrs ->
                                        proposed = Map.get(proposal, "proposed")

                                        if blank_value?.(proposed) do
                                          attrs
                                        else
                                          Map.put(attrs, Map.get(proposal, "field"), proposed)
                                        end
                                      end
                                    )

                                  create_result =
                                    try do
                                      Dash.Automation.ExecutorUtils.create(
                                        ctx,
                                        "sole_proprietorship",
                                        create_attrs,
                                        %{},
                                        nil
                                      )
                                    rescue
                                      _ -> {:error, :runtime_create_failed}
                                    catch
                                      _, _ -> {:error, :runtime_create_failed}
                                    end

                                  case create_result do
                                    {:error, _} ->
                                      create_issue =
                                        validation_issue.(%{
                                          "code" => "BORROWER_CREATE_FAILED",
                                          "entity_name" => source_name,
                                          "source_sequence" => sequence,
                                          "field" => "__record__",
                                          "field_label" => "Borrower record",
                                          "source_value" => source_name,
                                          "mapped_value" => nil,
                                          "message" =>
                                            "Borrower could not be created automatically. Create or correct the borrower record and review the CAM values."
                                        })

                                      acc
                                      |> Map.update!("create_failed", &(&1 + 1))
                                      |> Map.update!("unresolved", &(&1 + 1))
                                      |> Map.update!("warnings", fn ws ->
                                        Enum.uniq(ws ++ ["BORROWER_CREATE_FAILED_#{sequence}"])
                                      end)
                                      |> Map.update!("validation_issues", fn issues ->
                                        issues ++ proposal_issues ++ [create_issue]
                                      end)

                                    _ ->
                                      created_field_names =
                                        create_attrs
                                        |> Map.drop(["application_id"])
                                        |> Map.keys()
                                        |> MapSet.new()

                                      created_sp =
                                        case load_fresh_application.(application_id, :sole_proprietorships) do
                                          {:ok, refreshed} ->
                                            refreshed_props = Map.get(refreshed, :sole_proprietorships) || []

                                            name_matches =
                                              Enum.filter(refreshed_props, fn candidate ->
                                                normalize_name.(Map.get(candidate, :name)) == normalized_source_name
                                              end)

                                            role_matches =
                                              if length(name_matches) > 1 and not is_nil(mapped_type) do
                                                Enum.filter(name_matches, fn candidate ->
                                                  comparable_equal?.(
                                                    "applicant_type",
                                                    Map.get(candidate, :applicant_type),
                                                    mapped_type
                                                  )
                                                end)
                                              else
                                                name_matches
                                              end

                                            case role_matches do
                                              [only] -> only
                                              _ -> nil
                                            end

                                          {:error, _} ->
                                            nil
                                        end

                                      bound_issues =
                                        bind_validation_entity.(proposal_issues, created_sp, source_name)

                                      acc
                                      |> Map.update!("created", &(&1 + 1))
                                      |> Map.update!("written", fn n ->
                                        n + MapSet.size(created_field_names)
                                      end)
                                      |> Map.update!("updated_fields", fn fields ->
                                        MapSet.union(fields, created_field_names)
                                      end)
                                      |> Map.update!("validation_issues", fn issues ->
                                        issues ++ bound_issues
                                      end)
                                  end

                                [_one, _two | _] ->
                                  ambiguous_issue =
                                    validation_issue.(%{
                                      "code" => "BORROWER_MATCH_AMBIGUOUS",
                                      "entity_name" => source_name,
                                      "source_sequence" => sequence,
                                      "field" => "__record__",
                                      "field_label" => "Borrower record",
                                      "source_value" => source_name,
                                      "mapped_value" => nil,
                                      "message" =>
                                        "More than one Dash borrower matched this CAM applicant. Resolve the duplicate/ambiguous borrower records before applying CAM values."
                                    })

                                  acc
                                  |> Map.update!("ambiguous", &(&1 + 1))
                                  |> Map.update!("warnings", fn ws ->
                                    Enum.uniq(ws ++ ["BORROWER_MATCH_AMBIGUOUS_#{sequence}"])
                                  end)
                                  |> Map.update!("validation_issues", fn issues ->
                                    issues ++ proposal_issues ++ [ambiguous_issue]
                                  end)

                                [sp] ->
                                  {attrs, decision} =
                                    Enum.reduce(
                                      proposals,
                                      {%{},
                                       %{
                                         "written" => 0,
                                         "overwritten" => 0,
                                         "noop" => 0,
                                         "fields" => MapSet.new(),
                                         "conflict_issues" => []
                                       }},
                                      fn proposal, {attrs, decision} ->
                                        field = Map.get(proposal, "field")
                                        field_atom = Map.get(proposal, "field_atom")
                                        proposed = Map.get(proposal, "proposed")
                                        current = Map.get(sp, field_atom)

                                        cond do
                                          blank_value?.(proposed) ->
                                            {attrs, decision}

                                          comparable_equal?.(field, current, proposed) ->
                                            {attrs, Map.update!(decision, "noop", &(&1 + 1))}

                                          blank_value?.(current) ->
                                            {
                                              Map.put(attrs, field, proposed),
                                              decision
                                              |> Map.update!("written", &(&1 + 1))
                                              |> Map.update!("fields", &MapSet.put(&1, field))
                                            }

                                          true ->
                                            conflict_issue =
                                              validation_issue.(%{
                                                "code" => "DASH_VALUE_CONFLICT_REVIEW_REQUIRED",
                                                "entity_name" => source_name,
                                                "source_sequence" => sequence,
                                                "field" => field,
                                                "field_label" => Map.get(proposal, "label"),
                                                "source_value" => Map.get(proposal, "source_value"),
                                                "mapped_value" => proposed,
                                                "message" =>
                                                  "Dash already contains a different nonblank value (#{to_string(current)}). The existing Dash value was preserved. Review the CAM value and update the field manually only if required."
                                              })

                                            {attrs,
                                             Map.update!(decision, "conflict_issues", fn issues ->
                                               issues ++ [conflict_issue]
                                             end)}
                                        end
                                      end
                                    )

                                  bound_issues =
                                    bind_validation_entity.(
                                      proposal_issues ++ decision["conflict_issues"],
                                      sp,
                                      source_name
                                    )

                                  conflict_warnings =
                                    if decision["conflict_issues"] == [] do
                                      []
                                    else
                                      ["DASH_BORROWER_VALUE_CONFLICT_#{sequence}"]
                                    end

                                  acc =
                                    acc
                                    |> Map.update!("matched", &(&1 + 1))
                                    |> Map.update!("noop", &(&1 + decision["noop"]))
                                    |> Map.update!("warnings", fn ws ->
                                      Enum.uniq(ws ++ conflict_warnings)
                                    end)
                                    |> Map.update!("validation_issues", fn issues ->
                                      issues ++ bound_issues
                                    end)

                                  if map_size(attrs) == 0 do
                                    acc
                                  else
                                    update_result =
                                      try do
                                        Dash.Automation.ExecutorUtils.update(
                                          ctx,
                                          "sole_proprietorship",
                                          sp,
                                          attrs,
                                          %{},
                                          %{"new_files" => %{}, "delete_files" => []}
                                        )
                                      rescue
                                        _ -> {:error, :runtime_update_failed}
                                      catch
                                        _, _ -> {:error, :runtime_update_failed}
                                      end

                                    case update_result do
                                      {:error, _} ->
                                        update_issue =
                                          validation_issue.(%{
                                            "code" => "BORROWER_UPDATE_FAILED",
                                            "entity_name" => source_name,
                                            "source_sequence" => sequence,
                                            "field" => "__record__",
                                            "field_label" => "Borrower record",
                                            "source_value" => source_name,
                                            "mapped_value" => nil,
                                            "message" =>
                                              "Mapped CAM borrower values could not be written to Dash. Review the borrower record and retry/update manually."
                                          })
                                          |> then(fn issue ->
                                            bind_validation_entity.([issue], sp, source_name) |> List.first()
                                          end)

                                        acc
                                        |> Map.update!("warnings", fn ws ->
                                          Enum.uniq(ws ++ ["BORROWER_UPDATE_FAILED_#{sequence}"])
                                        end)
                                        |> Map.update!("validation_issues", fn issues ->
                                          issues ++ [update_issue]
                                        end)

                                      _ ->
                                        acc
                                        |> Map.update!("updated", &(&1 + 1))
                                        |> Map.update!("written", &(&1 + decision["written"]))
                                        |> Map.update!("overwritten", &(&1 + decision["overwritten"]))
                                        |> Map.update!("updated_fields", fn fields ->
                                          MapSet.union(fields, decision["fields"])
                                        end)
                                    end
                                  end
                              end
                            end
                          end)

                        # Build 3C.1: populate the expanded current-contract sections after
                        # borrower creation, then merge their warnings/issues into the same
                        # validation contract. No Sarvam call is involved in this phase.
                        section_acc = %{
                          "created" => 0,
                          "updated" => 0,
                          "create_failed" => 0,
                          "update_failed" => 0,
                          "written" => 0,
                          "noop" => 0,
                          "updated_fields" => MapSet.new(),
                          "sections_touched" => MapSet.new(),
                          "warnings" => [],
                          "validation_issues" => []
                        }

                        add_section_issue = fn sacc, issue, warning ->
                          sacc
                          |> Map.update!("validation_issues", &(&1 ++ [issue]))
                          |> Map.update!("warnings", fn ws -> Enum.uniq(ws ++ [warning]) end)
                        end

                        process_single_section = fn entity_key, existing_record, parent_attrs, proposals, meta, sacc ->
                          proposals =
                            Enum.filter(proposals || [], fn proposal ->
                              not blank_value?.(Map.get(proposal, "value"))
                            end)

                          {attrs, noop_count, conflict_issues, fields} =
                            if is_map(existing_record) do
                              Enum.reduce(proposals, {%{}, 0, [], MapSet.new()}, fn proposal, {attrs, noops, issues, fields} ->
                                field = Map.get(proposal, "field")
                                atom_field = String.to_atom(field)
                                current = Map.get(existing_record, atom_field)
                                proposed = Map.get(proposal, "value")

                                cond do
                                  blank_value?.(current) ->
                                    {Map.put(attrs, field, proposed), noops, issues, MapSet.put(fields, field)}

                                  comparable_equal?.(field, current, proposed) ->
                                    {attrs, noops + 1, issues, fields}

                                  true ->
                                    issue = validation_issue.(Map.merge(meta, %{
                                      "code" => "DASH_VALUE_CONFLICT_REVIEW_REQUIRED",
                                      "field" => field,
                                      "field_label" => Map.get(proposal, "label") || field,
                                      "source_value" => issue_value.(Map.get(proposal, "source_value") || proposed),
                                      "mapped_value" => issue_value.(proposed),
                                      "message" => "Dash already contains a different value. CAM did not overwrite it; review and keep the correct value."
                                    }))
                                    {attrs, noops, issues ++ [issue], fields}
                                end
                              end)
                            else
                              attrs = Enum.reduce(proposals, %{}, fn proposal, attrs ->
                                Map.put(attrs, Map.get(proposal, "field"), Map.get(proposal, "value"))
                              end)
                              fields = proposals |> Enum.map(&Map.get(&1, "field")) |> MapSet.new()
                              {attrs, 0, [], fields}
                            end

                          sacc =
                            sacc
                            |> Map.update!("noop", &(&1 + noop_count))
                            |> Map.update!("validation_issues", &(&1 ++ conflict_issues))
                            |> then(fn acc0 ->
                              if conflict_issues == [] do
                                acc0
                              else
                                Map.update!(acc0, "warnings", fn ws ->
                                  Enum.uniq(ws ++ [String.upcase(entity_key) <> "_VALUE_CONFLICT"])
                                end)
                              end
                            end)

                          if map_size(attrs) == 0 do
                            sacc
                          else
                            section_name = Map.get(meta, "section") || entity_key
                            sacc = Map.update!(sacc, "sections_touched", &MapSet.put(&1, section_name))

                            if is_map(existing_record) do
                              update_result =
                                try do
                                  Dash.Automation.ExecutorUtils.update(
                                    ctx, entity_key, existing_record, attrs, %{},
                                    %{"new_files" => %{}, "delete_files" => []}
                                  )
                                rescue
                                  _ -> {:error, :runtime_update_failed}
                                catch
                                  _, _ -> {:error, :runtime_update_failed}
                                end

                              case update_result do
                                {:error, _} ->
                                  issue = validation_issue.(Map.merge(meta, %{
                                    "code" => "SECTION_UPDATE_FAILED",
                                    "field" => "__record__",
                                    "field_label" => Map.get(meta, "section_label") || section_name,
                                    "source_value" => section_name,
                                    "mapped_value" => nil,
                                    "message" => "CAM values could not be written to this Dash section. Review the section and update it manually."
                                  }))

                                  sacc
                                  |> Map.update!("update_failed", &(&1 + 1))
                                  |> add_section_issue.(issue, String.upcase(entity_key) <> "_UPDATE_FAILED")

                                _ ->
                                  sacc
                                  |> Map.update!("updated", &(&1 + 1))
                                  |> Map.update!("written", &(&1 + map_size(attrs)))
                                  |> Map.update!("updated_fields", &MapSet.union(&1, fields))
                              end
                            else
                              create_attrs = Map.merge(parent_attrs || %{}, attrs)
                              create_result =
                                try do
                                  Dash.Automation.ExecutorUtils.create(ctx, entity_key, create_attrs, %{}, nil)
                                rescue
                                  _ -> {:error, :runtime_create_failed}
                                catch
                                  _, _ -> {:error, :runtime_create_failed}
                                end

                              case create_result do
                                {:error, _} ->
                                  issue = validation_issue.(Map.merge(meta, %{
                                    "code" => "SECTION_CREATE_FAILED",
                                    "field" => "__record__",
                                    "field_label" => Map.get(meta, "section_label") || section_name,
                                    "source_value" => section_name,
                                    "mapped_value" => nil,
                                    "message" => "The target Dash section did not exist and could not be created automatically. Create/review it manually."
                                  }))

                                  sacc
                                  |> Map.update!("create_failed", &(&1 + 1))
                                  |> add_section_issue.(issue, String.upcase(entity_key) <> "_CREATE_FAILED")

                                _ ->
                                  sacc
                                  |> Map.update!("created", &(&1 + 1))
                                  |> Map.update!("written", &(&1 + map_size(attrs)))
                                  |> Map.update!("updated_fields", &MapSet.union(&1, fields))
                              end
                            end
                          end
                        end

                        fresh_app_result =
                          case load_fresh_application.(application_id, [
                                 :loan_requirement,
                                 :sanction_details,
                                 :property_info,
                                 sole_proprietorships: [
                                   :sole_proprietorship_business_info,
                                   :sole_proprietorship_kyc_info,
                                   sole_proprietorship_credit_info: :sole_proprietorship_existing_loans,
                                   sole_proprietorship_financial_info: :sole_proprietorship_bank_accounts
                                 ]
                               ]) do
                            {:ok, fresh_app} -> {:ok, fresh_app}
                            {:error, _} -> {:error, :section_preload_failed}
                          end

                        section_acc =
                          case fresh_app_result do
                            {:error, _} ->
                              Map.update!(section_acc, "warnings", fn ws ->
                                Enum.uniq(ws ++ ["SECTION_POPULATION_APPLICATION_RELOAD_FAILED"])
                              end)

                            {:ok, fresh_app} ->
                              loan_request = Map.get(parsed_cam, "loan_request") || %{}
                              property = Map.get(parsed_cam, "property") || %{}
                              recommendation = Map.get(parsed_cam, "recommendation") || %{}

                              # Loan Requirement: keep requested terms separate from recommended terms.
                              requested_amount = Map.get(loan_request, "requested_loan_amount")
                              loan_purpose_raw = Map.get(loan_request, "loan_purpose_raw")
                              property_end_use_raw = Map.get(property, "end_use_raw")
                              end_use_source = if blank_value?.(loan_purpose_raw), do: property_end_use_raw, else: loan_purpose_raw

                              end_use_mapped =
                                if blank_value?.(end_use_source) do
                                  nil
                                else
                                  normalized = end_use_source |> to_string() |> String.downcase() |> String.trim()
                                  cond do
                                    String.contains?(normalized, "working capital") -> "Working Capital"
                                    String.contains?(normalized, "machinery") -> "Machinery Purchase"
                                    normalized == "capex" or String.contains?(normalized, "capital expenditure") -> "Capex"
                                    String.contains?(normalized, "cattle") -> "Cattle Purchase"
                                    String.contains?(normalized, "education") -> "Children Education"
                                    String.contains?(normalized, "marriage") -> "Marriage"
                                    String.contains?(normalized, "health") or String.contains?(normalized, "medical") -> "Healthcare"
                                    String.contains?(normalized, "renov") and String.contains?(normalized, "commercial") -> "Renovation / Extension of Commercial Property"
                                    String.contains?(normalized, "renov") -> "Renovation / Extension of Residence"
                                    String.contains?(normalized, "construct") and String.contains?(normalized, "commercial") -> "Construction of Commercial Property"
                                    String.contains?(normalized, "construct") and String.contains?(normalized, "residential") -> "Construction of Residential Property"
                                    true -> nil
                                  end
                                end

                              loan_meta = %{
                                "scope" => "field",
                                "entity_type" => "loan_requirement",
                                "entity_id" => to_string(application_id),
                                "entity_name" => "Loan Requirement",
                                "section" => "loan_requirement",
                                "section_label" => "Loan Requirement"
                              }

                              sacc0 =
                                if not blank_value?.(end_use_source) and is_nil(end_use_mapped) do
                                  issue = validation_issue.(Map.merge(loan_meta, %{
                                    "code" => "END_USE_NORMALIZATION_REVIEW_REQUIRED",
                                    "field" => "end_use",
                                    "field_label" => "End Use",
                                    "source_value" => end_use_source,
                                    "mapped_value" => nil,
                                    "message" => "CAM loan purpose/end use does not map safely to a configured Dash End Use option. Review and select the correct value."
                                  }))
                                  add_section_issue.(section_acc, issue, "END_USE_NORMALIZATION_REVIEW_REQUIRED")
                                else
                                  section_acc
                                end

                              loan_proposals = [
                                %{"field" => "applied_loan_amount", "label" => "Applied Loan Amount", "value" => to_money.(requested_amount), "source_value" => requested_amount},
                                %{"field" => "end_use", "label" => "End Use", "value" => end_use_mapped, "source_value" => end_use_source}
                              ]

                              sacc1 = process_single_section.(
                                "loan_requirement",
                                Map.get(fresh_app, :loan_requirement),
                                %{"application_id" => application_id},
                                loan_proposals, loan_meta, sacc0
                              )

                              # Sanction Details: only recommendation/final terms are written here.
                              product_obj = Map.get(loan_request, "product") || %{}
                              product_normalized = if is_map(product_obj), do: Map.get(product_obj, "normalized"), else: nil
                              loan_type = canonical_option.(product_normalized, ["Home", "LAP", "BL", "PL"])
                              final_loan_amount = Map.get(recommendation, "final_loan_amount")
                              tenure_months = Map.get(recommendation, "tenure_months")
                              roi = Map.get(recommendation, "interest_rate_percent")
                              emi = Map.get(recommendation, "emi")

                              sanction_meta = %{
                                "scope" => "field",
                                "entity_type" => "sanction_details",
                                "entity_id" => to_string(application_id),
                                "entity_name" => "Sanction Details",
                                "section" => "sanction_details",
                                "section_label" => "Sanction Details"
                              }

                              parts = [
                                Map.get(recommendation, "base_loan_amount"),
                                Map.get(recommendation, "general_insurance_amount"),
                                Map.get(recommendation, "life_insurance_amount"),
                                Map.get(recommendation, "pending_processing_fee")
                              ]

                              sacc1 =
                                if Enum.all?(parts, &is_number/1) and is_number(final_loan_amount) and
                                     abs(Enum.sum(parts) - final_loan_amount) > 1 do
                                  issue = validation_issue.(Map.merge(sanction_meta, %{
                                    "code" => "RECOMMENDATION_LOAN_RECONCILIATION_MISMATCH",
                                    "field" => "loan_amount",
                                    "field_label" => "Final Loan Amount",
                                    "source_value" => "Base + General Insurance + Life Insurance + Pending Fee = #{Enum.sum(parts)}",
                                    "mapped_value" => final_loan_amount,
                                    "message" => "The CAM recommendation components do not reconcile to the stated final loan amount. Review the recommendation before approval."
                                  }))
                                  add_section_issue.(sacc1, issue, "RECOMMENDATION_LOAN_RECONCILIATION_MISMATCH")
                                else
                                  sacc1
                                end

                              sanction_proposals = [
                                %{"field" => "loan_amount", "label" => "Loan Amount", "value" => to_money.(final_loan_amount), "source_value" => final_loan_amount},
                                %{"field" => "loan_type", "label" => "Loan Type", "value" => loan_type, "source_value" => product_normalized},
                                %{"field" => "tenure", "label" => "Tenure", "value" => tenure_months, "source_value" => tenure_months},
                                %{"field" => "tenure_type", "label" => "Tenure Type", "value" => if(is_number(tenure_months), do: "Months", else: nil), "source_value" => if(is_number(tenure_months), do: "Months", else: nil)},
                                %{"field" => "rate_of_interest", "label" => "Rate of Interest", "value" => roi, "source_value" => roi},
                                %{"field" => "installment", "label" => "Installment", "value" => to_money.(emi), "source_value" => emi}
                              ]

                              sacc2 = process_single_section.(
                                "sanction_details",
                                Map.get(fresh_app, :sanction_details),
                                %{"application_id" => application_id},
                                sanction_proposals, sanction_meta, sacc1
                              )

                              # Property Info: populate only values with direct schema semantics.
                              property_type_raw = Map.get(property, "property_type_raw")
                              property_type = canonical_option.(property_type_raw, ["Residential", "Commercial", "Mixed Use"])
                              occupancy_raw = Map.get(property, "end_use_raw")
                              occupancy_type =
                                if blank_value?.(occupancy_raw) do
                                  nil
                                else
                                  norm = occupancy_raw |> to_string() |> String.downcase() |> String.replace(~r/[-_]+/, " ") |> String.trim()
                                  cond do
                                    String.contains?(norm, "self occup") -> "Self Occupied"
                                    String.contains?(norm, "rented") -> "Rented Out"
                                    norm == "vacant" -> "Vacant"
                                    String.contains?(norm, "partially rented") -> "Partially Rented"
                                    true -> nil
                                  end
                                end

                              property_meta = %{
                                "scope" => "field",
                                "entity_type" => "property_info",
                                "entity_id" => to_string(application_id),
                                "entity_name" => "Property Info",
                                "section" => "property_info",
                                "section_label" => "Property Info"
                              }

                              sacc2 =
                                if not blank_value?.(property_type_raw) and is_nil(property_type) do
                                  issue = validation_issue.(Map.merge(property_meta, %{
                                    "code" => "PROPERTY_TYPE_NORMALIZATION_REVIEW_REQUIRED",
                                    "field" => "property_type",
                                    "field_label" => "Property Type",
                                    "source_value" => property_type_raw,
                                    "mapped_value" => nil,
                                    "message" => "CAM property type does not map safely to a configured Dash option. Review and select the correct value."
                                  }))
                                  add_section_issue.(sacc2, issue, "PROPERTY_TYPE_NORMALIZATION_REVIEW_REQUIRED")
                                else
                                  sacc2
                                end

                              sacc2 =
                                if not blank_value?.(occupancy_raw) and is_nil(occupancy_type) do
                                  issue = validation_issue.(Map.merge(property_meta, %{
                                    "code" => "OCCUPANCY_TYPE_NORMALIZATION_REVIEW_REQUIRED",
                                    "field" => "occupancy_type",
                                    "field_label" => "Occupancy Type",
                                    "source_value" => occupancy_raw,
                                    "mapped_value" => nil,
                                    "message" => "CAM property end-use wording does not map safely to a configured Dash Occupancy Type. Review the property section."
                                  }))
                                  add_section_issue.(sacc2, issue, "OCCUPANCY_TYPE_NORMALIZATION_REVIEW_REQUIRED")
                                else
                                  sacc2
                                end

                              property_records = Map.get(fresh_app, :property_info) || []
                              property_record = if is_list(property_records), do: List.first(property_records), else: property_records
                              property_proposals = [
                                %{"field" => "property_type", "label" => "Property Type", "value" => property_type, "source_value" => property_type_raw},
                                %{"field" => "occupancy_type", "label" => "Occupancy Type", "value" => occupancy_type, "source_value" => occupancy_raw},
                                %{"field" => "construction_progress", "label" => "Construction Progress", "value" => Map.get(property, "stage_of_construction_percent"), "source_value" => Map.get(property, "stage_of_construction_percent")},
                                %{"field" => "agreement_value", "label" => "Agreement Value", "value" => to_money.(Map.get(property, "agreement_value")), "source_value" => Map.get(property, "agreement_value")},
                                %{"field" => "final_collateral_value", "label" => "Final Collateral Value", "value" => to_money.(Map.get(property, "market_value")), "source_value" => Map.get(property, "market_value")}
                              ]

                              sacc3 = process_single_section.(
                                "property_info", property_record,
                                %{"application_id" => application_id},
                                property_proposals, property_meta, sacc2
                              )

                              # Business Info: current 0.3.0 contract safely supports business name
                              # for applicants explicitly normalized as Self Employed. Do not treat
                              # total experience as years-in-business or infer nature/office type.
                              fresh_sps = Map.get(fresh_app, :sole_proprietorships) || []

                              sacc_business =
                                Enum.reduce(applicants, sacc3, fn applicant, sacc ->
                                  profile = normalize_enum_object.(Map.get(applicant, "profile_segment") || %{}, profile_options)
                                  source_name = Map.get(applicant, "source_name")
                                  business_name = Map.get(applicant, "occupation_or_business_name")

                                  if Map.get(profile, "mapped") == "Self Employed" and not blank_value?.(business_name) do
                                    normalized_source = normalize_name.(source_name)
                                    sp_matches = Enum.filter(fresh_sps, fn sp -> normalize_name.(Map.get(sp, :name) || Map.get(sp, "name")) == normalized_source end)

                                    case sp_matches do
                                      [sp] ->
                                        business_records = Map.get(sp, :sole_proprietorship_business_info) || []
                                        business_records = if is_list(business_records), do: business_records, else: [business_records]
                                        business_meta = %{
                                          "scope" => "field",
                                          "entity_type" => "sole_proprietorship",
                                          "entity_id" => to_string(Map.get(sp, :id) || Map.get(sp, "id")),
                                          "entity_name" => Map.get(sp, :name) || source_name,
                                          "source_sequence" => Map.get(applicant, "sequence"),
                                          "section" => "business_info",
                                          "section_label" => "Business Info"
                                        }

                                        case business_records do
                                          [] ->
                                            process_single_section.(
                                              "sole_proprietorship_business_info", nil,
                                              %{"sole_proprietorship_id" => Map.get(sp, :id) || Map.get(sp, "id")},
                                              [%{"field" => "business_name", "label" => "Business Name", "value" => business_name, "source_value" => business_name}],
                                              business_meta, sacc
                                            )

                                          [business_record] ->
                                            process_single_section.(
                                              "sole_proprietorship_business_info", business_record, %{},
                                              [%{"field" => "business_name", "label" => "Business Name", "value" => business_name, "source_value" => business_name}],
                                              business_meta, sacc
                                            )

                                          _ ->
                                            issue = validation_issue.(Map.merge(business_meta, %{
                                              "code" => "BUSINESS_INFO_RECORD_AMBIGUOUS",
                                              "field" => "__record__",
                                              "field_label" => "Business Info",
                                              "source_value" => business_name,
                                              "mapped_value" => nil,
                                              "message" => "Multiple Business Info records exist for this borrower. CAM did not choose one automatically; review the correct record."
                                            }))
                                            add_section_issue.(sacc, issue, "BUSINESS_INFO_RECORD_AMBIGUOUS")
                                        end

                                      _ ->
                                        sacc
                                    end
                                  else
                                    sacc
                                  end
                                end)

                              # ── Build 3C.1: PAN KYC ──────────────────────────────
                              # Aadhaar remains deliberately excluded. PAN is written only when
                              # the applicant attribution and 10-character PAN format are safe.
                              normalize_pan = fn value ->
                                if blank_value?.(value) do
                                  nil
                                else
                                  pan = value |> to_string() |> String.trim() |> String.upcase()
                                  if Regex.match?(~r/^[A-Z]{5}[0-9]{4}[A-Z]$/, pan), do: pan, else: nil
                                end
                              end

                              sacc_kyc =
                                Enum.reduce(applicants, sacc_business, fn applicant, sacc ->
                                  source_name = Map.get(applicant, "source_name")
                                  normalized_source = normalize_name.(source_name)
                                  sp_matches = Enum.filter(fresh_sps, fn sp -> normalize_name.(Map.get(sp, :name) || Map.get(sp, "name")) == normalized_source end)

                                  case sp_matches do
                                    [sp] ->
                                      sequence = Map.get(applicant, "sequence")
                                      sp_id = Map.get(sp, :id) || Map.get(sp, "id")
                                      identity = Map.get(applicant, "identity") || %{}
                                      identity_pan_raw = Map.get(identity, "pan")
                                      identity_pan = normalize_pan.(identity_pan_raw)

                                      pan_source_records =
                                        (Map.get(applicant, "kyc_records") || [])
                                        |> Enum.filter(fn record ->
                                          is_map(record) and String.upcase(to_string(Map.get(record, "document_type") || "")) == "PAN"
                                        end)

                                      record_pans =
                                        pan_source_records
                                        |> Enum.map(&normalize_pan.(Map.get(&1, "document_uid")))
                                        |> Enum.reject(&is_nil/1)
                                        |> Enum.uniq()

                                      pan_candidates =
                                        ([identity_pan] ++ record_pans)
                                        |> Enum.reject(&is_nil/1)
                                        |> Enum.uniq()

                                      kyc_meta = %{
                                        "scope" => "field",
                                        "entity_type" => "sole_proprietorship",
                                        "entity_id" => to_string(sp_id),
                                        "entity_name" => Map.get(sp, :name) || source_name,
                                        "source_sequence" => sequence,
                                        "section" => "kyc_info",
                                        "section_label" => "KYC Details"
                                      }

                                      sacc =
                                        cond do
                                          not blank_value?.(identity_pan_raw) and is_nil(identity_pan) ->
                                            issue = validation_issue.(Map.merge(kyc_meta, %{
                                              "code" => "PAN_FORMAT_REVIEW_REQUIRED",
                                              "field" => "document_uid",
                                              "field_label" => "PAN",
                                              "source_value" => identity_pan_raw,
                                              "mapped_value" => nil,
                                              "message" => "The PAN extracted from CAM is not a safe 10-character PAN value. It was not written to Dash; review the original CAM."
                                            }))
                                            add_section_issue.(sacc, issue, "PAN_FORMAT_REVIEW_REQUIRED")

                                          true ->
                                            sacc
                                        end

                                      if length(pan_candidates) > 1 do
                                        issue = validation_issue.(Map.merge(kyc_meta, %{
                                          "code" => "PAN_SOURCE_CONFLICT",
                                          "field" => "document_uid",
                                          "field_label" => "PAN",
                                          "source_value" => Enum.join(pan_candidates, " / "),
                                          "mapped_value" => nil,
                                          "message" => "More than one PAN value is attributed to this borrower in the CAM. No PAN was written; review the original source and keep the correct value."
                                        }))
                                        add_section_issue.(sacc, issue, "PAN_SOURCE_CONFLICT")
                                      else
                                        source_pan = List.first(pan_candidates)

                                        if is_nil(source_pan) do
                                          sacc
                                        else
                                          source_record =
                                            Enum.find(pan_source_records, fn record -> normalize_pan.(Map.get(record, "document_uid")) == source_pan end) || %{}

                                          issuing_date_info = normalize_iso_date.(Map.get(source_record, "issuing_date"))
                                          valid_till_info = normalize_iso_date.(Map.get(source_record, "valid_till"))

                                          sacc =
                                            if Map.get(issuing_date_info, "review_required") do
                                              issue = validation_issue.(Map.merge(kyc_meta, %{
                                                "code" => "PAN_ISSUING_DATE_REVIEW_REQUIRED",
                                                "field" => "issuing_date",
                                                "field_label" => "PAN Issuing Date",
                                                "source_value" => Map.get(source_record, "issuing_date"),
                                                "mapped_value" => nil,
                                                "message" => "CAM PAN issuing date is not a safe ISO date. It was not written; review the KYC record."
                                              }))
                                              add_section_issue.(sacc, issue, "PAN_ISSUING_DATE_REVIEW_REQUIRED")
                                            else
                                              sacc
                                            end

                                          sacc =
                                            if Map.get(valid_till_info, "review_required") do
                                              issue = validation_issue.(Map.merge(kyc_meta, %{
                                                "code" => "PAN_VALID_TILL_REVIEW_REQUIRED",
                                                "field" => "valid_till",
                                                "field_label" => "PAN Valid Till",
                                                "source_value" => Map.get(source_record, "valid_till"),
                                                "mapped_value" => nil,
                                                "message" => "CAM PAN validity date is not a safe ISO date. It was not written; review the KYC record."
                                              }))
                                              add_section_issue.(sacc, issue, "PAN_VALID_TILL_REVIEW_REQUIRED")
                                            else
                                              sacc
                                            end

                                          pan_records =
                                            (Map.get(sp, :sole_proprietorship_kyc_info) || [])
                                            |> case do
                                              list when is_list(list) -> list
                                              %{} = record -> [record]
                                              _ -> []
                                            end
                                            |> Enum.filter(fn record ->
                                              String.upcase(to_string(Map.get(record, :document_type) || Map.get(record, "document_type") || "")) == "PAN"
                                            end)

                                          proposals = [
                                            %{"field" => "document_type", "label" => "Document Type", "value" => "PAN", "source_value" => "PAN"},
                                            %{"field" => "document_uid", "label" => "PAN", "value" => source_pan, "source_value" => source_pan},
                                            %{"field" => "issued_by", "label" => "Issued By", "value" => Map.get(source_record, "issued_by"), "source_value" => Map.get(source_record, "issued_by")},
                                            %{"field" => "issuing_date", "label" => "Issuing Date", "value" => Map.get(issuing_date_info, "mapped"), "source_value" => Map.get(source_record, "issuing_date")},
                                            %{"field" => "valid_till", "label" => "Valid Till", "value" => Map.get(valid_till_info, "mapped"), "source_value" => Map.get(source_record, "valid_till")}
                                          ]

                                          case pan_records do
                                            [] ->
                                              process_single_section.(
                                                "sole_proprietorship_kyc_info", nil,
                                                %{"sole_proprietorship_id" => sp_id},
                                                proposals, kyc_meta, sacc
                                              )

                                            [record] ->
                                              process_single_section.(
                                                "sole_proprietorship_kyc_info", record, %{},
                                                proposals, kyc_meta, sacc
                                              )

                                            _ ->
                                              issue = validation_issue.(Map.merge(kyc_meta, %{
                                                "code" => "PAN_KYC_RECORD_AMBIGUOUS",
                                                "field" => "__record__",
                                                "field_label" => "PAN KYC record",
                                                "source_value" => source_pan,
                                                "mapped_value" => nil,
                                                "message" => "Multiple PAN KYC records already exist for this borrower. CAM did not choose one automatically; review the KYC records."
                                              }))
                                              add_section_issue.(sacc, issue, "PAN_KYC_RECORD_AMBIGUOUS")
                                          end
                                        end
                                      end

                                    _ ->
                                      sacc
                                  end
                                end)

                              # ── Build 3C.1: borrower-level bureau / CIR ───────────
                              credit_bureau_options = [
                                "Equifax Lite",
                                "Cibil Commercial (CMR)",
                                "CRIF Business Credit",
                                "Equifax Commercial",
                                "Experian Commercial",
                                "Hunter",
                                "CIBIL",
                                "Equifax",
                                "CRIF",
                                "Experian"
                              ]

                              sacc_credit =
                                Enum.reduce(applicants, sacc_kyc, fn applicant, sacc ->
                                  source_name = Map.get(applicant, "source_name")
                                  normalized_source = normalize_name.(source_name)
                                  sp_matches = Enum.filter(fresh_sps, fn sp -> normalize_name.(Map.get(sp, :name) || Map.get(sp, "name")) == normalized_source end)

                                  case sp_matches do
                                    [sp] ->
                                      sequence = Map.get(applicant, "sequence")
                                      sp_id = Map.get(sp, :id) || Map.get(sp, "id")
                                      credit_infos =
                                        Map.get(sp, :sole_proprietorship_credit_info) || []
                                        |> case do
                                          list when is_list(list) -> list
                                          %{} = record -> [record]
                                          _ -> []
                                        end

                                      reports =
                                        (Map.get(applicant, "bureau_reports") || [])
                                        |> Enum.filter(fn report ->
                                          is_map(report) and
                                            Enum.any?(["credit_bureau_raw", "credit_score", "score_date", "remarks"], fn key ->
                                              not blank_value?.(Map.get(report, key))
                                            end)
                                        end)

                                      report_count = length(reports)

                                      Enum.reduce(reports, sacc, fn report, racc ->
                                        raw_bureau = Map.get(report, "credit_bureau_raw")
                                        mapped_bureau = canonical_option.(raw_bureau, credit_bureau_options)
                                        score = Map.get(report, "credit_score")
                                        score_date_info = normalize_iso_date.(Map.get(report, "score_date"))

                                        credit_meta = %{
                                          "scope" => "field",
                                          "entity_type" => "sole_proprietorship",
                                          "entity_id" => to_string(sp_id),
                                          "entity_name" => Map.get(sp, :name) || source_name,
                                          "source_sequence" => sequence,
                                          "section" => "credit_info",
                                          "section_label" => "Credit Information"
                                        }

                                        racc =
                                          if not blank_value?.(raw_bureau) and is_nil(mapped_bureau) do
                                            issue = validation_issue.(Map.merge(credit_meta, %{
                                              "code" => "CREDIT_BUREAU_NORMALIZATION_REVIEW_REQUIRED",
                                              "field" => "credit_bureau",
                                              "field_label" => "Credit Bureau",
                                              "source_value" => raw_bureau,
                                              "mapped_value" => nil,
                                              "message" => "CAM bureau provider does not map safely to a configured Dash Credit Bureau option. The score may still be usable if the target record is unambiguous; review the provider."
                                            }))
                                            add_section_issue.(racc, issue, "CREDIT_BUREAU_NORMALIZATION_REVIEW_REQUIRED")
                                          else
                                            racc
                                          end

                                        racc =
                                          if Map.get(score_date_info, "review_required") do
                                            issue = validation_issue.(Map.merge(credit_meta, %{
                                              "code" => "CREDIT_SCORE_DATE_REVIEW_REQUIRED",
                                              "field" => "scored_score_date",
                                              "field_label" => "Credit Score Date",
                                              "source_value" => Map.get(report, "score_date"),
                                              "mapped_value" => nil,
                                              "message" => "CAM credit score date is not a safe ISO date. It was not written; review the bureau record."
                                            }))
                                            add_section_issue.(racc, issue, "CREDIT_SCORE_DATE_REVIEW_REQUIRED")
                                          else
                                            racc
                                          end

                                        candidates =
                                          cond do
                                            not is_nil(mapped_bureau) ->
                                              Enum.filter(credit_infos, fn info ->
                                                canonical_option.(Map.get(info, :credit_bureau) || Map.get(info, "credit_bureau"), credit_bureau_options) == mapped_bureau
                                              end)

                                            report_count == 1 and length(credit_infos) <= 1 ->
                                              credit_infos

                                            true ->
                                              []
                                          end

                                        ambiguous_without_provider? = is_nil(mapped_bureau) and report_count > 1

                                        cond do
                                          ambiguous_without_provider? ->
                                            issue = validation_issue.(Map.merge(credit_meta, %{
                                              "code" => "CREDIT_INFO_SOURCE_AMBIGUOUS",
                                              "field" => "__record__",
                                              "field_label" => "Credit Information",
                                              "source_value" => Map.get(report, "credit_score"),
                                              "mapped_value" => nil,
                                              "message" => "Multiple borrower-level bureau rows were extracted without a safe provider identifier. CAM did not choose/create a Dash credit record for this row; review the CIR section."
                                            }))
                                            add_section_issue.(racc, issue, "CREDIT_INFO_SOURCE_AMBIGUOUS")

                                          length(candidates) > 1 ->
                                            issue = validation_issue.(Map.merge(credit_meta, %{
                                              "code" => "CREDIT_INFO_RECORD_AMBIGUOUS",
                                              "field" => "__record__",
                                              "field_label" => "Credit Information",
                                              "source_value" => mapped_bureau || raw_bureau || score,
                                              "mapped_value" => nil,
                                              "message" => "More than one Dash credit record matches this CAM bureau row. No automatic write was made; review the correct credit record."
                                            }))
                                            add_section_issue.(racc, issue, "CREDIT_INFO_RECORD_AMBIGUOUS")

                                          true ->
                                            existing_record = List.first(candidates)
                                            proposals = [
                                              %{"field" => "credit_bureau", "label" => "Credit Bureau", "value" => mapped_bureau, "source_value" => raw_bureau},
                                              %{"field" => "credit_score", "label" => "Credit Score", "value" => score, "source_value" => score},
                                              %{"field" => "scored_score_date", "label" => "Credit Score Date", "value" => Map.get(score_date_info, "mapped"), "source_value" => Map.get(report, "score_date")}
                                            ]

                                            process_single_section.(
                                              "sole_proprietorship_credit_info", existing_record,
                                              if(is_nil(existing_record), do: %{"sole_proprietorship_id" => sp_id}, else: %{}),
                                              proposals, credit_meta, racc
                                            )
                                        end
                                      end)

                                    _ ->
                                      sacc
                                  end
                                end)

                              # Credit writes can create parent records. Reload before attaching
                              # existing-loan children so the actual Dash credit-info ID is used.
                              credit_reload =
                                case load_fresh_application.(application_id, [
                                       sole_proprietorships: [sole_proprietorship_credit_info: :sole_proprietorship_existing_loans]
                                     ]) do
                                  {:ok, reloaded} -> {:ok, reloaded}
                                  {:error, _} -> {:error, :credit_reload_failed}
                                end

                              sacc_loans =
                                case credit_reload do
                                  {:error, _} ->
                                    has_source_loans? = Enum.any?(applicants, fn applicant -> (Map.get(applicant, "existing_loans") || []) != [] end)
                                    if has_source_loans? do
                                      Map.update!(sacc_credit, "warnings", fn ws -> Enum.uniq(ws ++ ["EXISTING_LOAN_PARENT_RELOAD_FAILED"]) end)
                                    else
                                      sacc_credit
                                    end

                                  {:ok, credit_app} ->
                                    credit_sps = Map.get(credit_app, :sole_proprietorships) || []

                                    normalize_loan_subtype = fn raw ->
                                      if blank_value?.(raw) do
                                        nil
                                      else
                                        norm = raw |> to_string() |> String.downcase() |> String.replace(~r/[^a-z0-9]+/, " ") |> String.trim()
                                        cond do
                                          String.contains?(norm, "housing") or String.contains?(norm, "home loan") -> "HomeLoan"
                                          String.contains?(norm, "loan against property") or norm == "lap" -> "LoanAgainstProperty"
                                          String.contains?(norm, "loan against securities") or norm == "las" -> "LoanAgainstSecurities"
                                          String.contains?(norm, "gold") -> "Gold Loan"
                                          String.contains?(norm, "agri") or String.contains?(norm, "agriculture") -> "Agri Loan"
                                          true -> nil
                                        end
                                      end
                                    end

                                    normalize_loan_status = fn raw ->
                                      if blank_value?.(raw) do
                                        nil
                                      else
                                        norm = raw |> to_string() |> String.downcase() |> String.replace(~r/[^a-z0-9]+/, " ") |> String.trim()
                                        cond do
                                          norm in ["active", "open", "live"] -> "active"
                                          String.contains?(norm, "suite filed") or String.contains?(norm, "suit filed") -> "suite_filed"
                                          String.contains?(norm, "settled") -> "settled"
                                          String.contains?(norm, "foreclos") -> "foreclosed"
                                          String.contains?(norm, "write off") or String.contains?(norm, "writeoff") -> "write-off"
                                          true -> nil
                                        end
                                      end
                                    end

                                    money_amount = fn
                                      %Money{amount: amount} -> amount
                                      _ -> nil
                                    end

                                    Enum.reduce(applicants, sacc_credit, fn applicant, sacc ->
                                      source_name = Map.get(applicant, "source_name")
                                      normalized_source = normalize_name.(source_name)
                                      sp_matches = Enum.filter(credit_sps, fn sp -> normalize_name.(Map.get(sp, :name) || Map.get(sp, "name")) == normalized_source end)
                                      source_loans = Map.get(applicant, "existing_loans") || []

                                      case {sp_matches, source_loans} do
                                        {[sp], loans} when is_list(loans) ->
                                          sequence = Map.get(applicant, "sequence")
                                          sp_id = Map.get(sp, :id) || Map.get(sp, "id")
                                          credit_infos =
                                            Map.get(sp, :sole_proprietorship_credit_info) || []
                                            |> case do
                                              list when is_list(list) -> list
                                              %{} = record -> [record]
                                              _ -> []
                                            end

                                          Enum.reduce(loans, sacc, fn loan, lacc ->
                                            if not is_map(loan) do
                                              lacc
                                            else
                                              raw_subtype = Map.get(loan, "loan_type")
                                              mapped_subtype = normalize_loan_subtype.(raw_subtype)
                                              mapped_loan_type =
                                                cond do
                                                  not is_nil(mapped_subtype) -> "Secured"
                                                  is_binary(raw_subtype) and String.contains?(String.downcase(raw_subtype), "unsecured") -> "Unsecured"
                                                  is_binary(raw_subtype) and String.contains?(String.downcase(raw_subtype), "secured") -> "Secured"
                                                  true -> nil
                                                end
                                              raw_status = Map.get(loan, "loan_status")
                                              mapped_status = normalize_loan_status.(raw_status)
                                              lender = Map.get(loan, "lender_name")
                                              sanction_money = to_money.(Map.get(loan, "sanction_amount"))
                                              outstanding_money = to_money.(Map.get(loan, "outstanding_amount"))
                                              monthly_money = to_money.(Map.get(loan, "monthly_obligation"))

                                              loan_meta = %{
                                                "scope" => "field",
                                                "entity_type" => "sole_proprietorship",
                                                "entity_id" => to_string(sp_id),
                                                "entity_name" => Map.get(sp, :name) || source_name,
                                                "source_sequence" => sequence,
                                                "section" => "existing_loans",
                                                "section_label" => "Existing Loans"
                                              }

                                              lacc =
                                                if not blank_value?.(raw_subtype) and is_nil(mapped_subtype) do
                                                  issue = validation_issue.(Map.merge(loan_meta, %{
                                                    "code" => "LOAN_SUBTYPE_NORMALIZATION_REVIEW_REQUIRED",
                                                    "field" => "loan_subtype",
                                                    "field_label" => "Loan Sub-Type",
                                                    "source_value" => raw_subtype,
                                                    "mapped_value" => nil,
                                                    "message" => "CAM loan type does not map safely to a configured sole-proprietorship loan sub-type. Other safe loan fields may still be populated; review the loan type."
                                                  }))
                                                  add_section_issue.(lacc, issue, "LOAN_SUBTYPE_NORMALIZATION_REVIEW_REQUIRED")
                                                else
                                                  lacc
                                                end

                                              lacc =
                                                if not blank_value?.(raw_status) and is_nil(mapped_status) do
                                                  issue = validation_issue.(Map.merge(loan_meta, %{
                                                    "code" => "LOAN_STATUS_NORMALIZATION_REVIEW_REQUIRED",
                                                    "field" => "loan_status",
                                                    "field_label" => "Loan Status",
                                                    "source_value" => raw_status,
                                                    "mapped_value" => nil,
                                                    "message" => "CAM loan status does not map safely to a configured Dash loan-status option. The status was not written; review the existing-loan record."
                                                  }))
                                                  add_section_issue.(lacc, issue, "LOAN_STATUS_NORMALIZATION_REVIEW_REQUIRED")
                                                else
                                                  lacc
                                                end

                                              lacc =
                                                case Map.get(loan, "obligation_considered") do
                                                  value when is_boolean(value) ->
                                                    issue = validation_issue.(Map.merge(loan_meta, %{
                                                      "code" => "OBLIGATION_CONSIDERED_NOT_AUTO_MAPPED",
                                                      "field" => "obligated_for_foir",
                                                      "field_label" => "Obligation Considered",
                                                      "source_value" => if(value, do: "Yes", else: "No"),
                                                      "mapped_value" => nil,
                                                      "message" => "CAM obligation-considered value is retained for review but is not auto-mapped to Dash because the current obligated_for_foir flag semantics require backend confirmation."
                                                    }))
                                                    add_section_issue.(lacc, issue, "OBLIGATION_CONSIDERED_NOT_AUTO_MAPPED")
                                                  _ ->
                                                    lacc
                                                end

                                              case credit_infos do
                                                [credit_info] ->
                                                  existing_records =
                                                    Map.get(credit_info, :sole_proprietorship_existing_loans) || []
                                                    |> case do
                                                      list when is_list(list) -> list
                                                      %{} = record -> [record]
                                                      _ -> []
                                                    end

                                                  normalized_lender = normalize_name.(lender)
                                                  source_amount = money_amount.(sanction_money)

                                                  candidates =
                                                    Enum.filter(existing_records, fn record ->
                                                      lender_match = not is_nil(normalized_lender) and normalize_name.(Map.get(record, :lender_name) || Map.get(record, "lender_name")) == normalized_lender
                                                      subtype_match = not is_nil(mapped_subtype) and (Map.get(record, :loan_subtype) || Map.get(record, "loan_subtype")) == mapped_subtype
                                                      amount_match = not is_nil(source_amount) and money_amount.(Map.get(record, :loan_amount) || Map.get(record, "loan_amount")) == source_amount
                                                      signal_count = Enum.count([lender_match, subtype_match, amount_match], & &1)
                                                      signal_count >= 2 or (lender_match and is_nil(mapped_subtype) and is_nil(source_amount))
                                                    end)

                                                  strong_identity? =
                                                    (not blank_value?.(lender) and (not is_nil(mapped_subtype) or not is_nil(sanction_money) or not is_nil(outstanding_money))) or
                                                      (not is_nil(mapped_subtype) and not is_nil(sanction_money))

                                                  cond do
                                                    length(candidates) > 1 ->
                                                      issue = validation_issue.(Map.merge(loan_meta, %{
                                                        "code" => "EXISTING_LOAN_RECORD_AMBIGUOUS",
                                                        "field" => "__record__",
                                                        "field_label" => "Existing Loan",
                                                        "source_value" => [lender, raw_subtype] |> Enum.reject(fn value -> blank_value?.(value) end) |> Enum.join(" / "),
                                                        "mapped_value" => nil,
                                                        "message" => "More than one Dash existing-loan record matches this CAM facility. No automatic write was made; review the correct loan record."
                                                      }))
                                                      add_section_issue.(lacc, issue, "EXISTING_LOAN_RECORD_AMBIGUOUS")

                                                    candidates == [] and not strong_identity? ->
                                                      issue = validation_issue.(Map.merge(loan_meta, %{
                                                        "code" => "EXISTING_LOAN_MATCH_UNSAFE",
                                                        "field" => "__record__",
                                                        "field_label" => "Existing Loan",
                                                        "source_value" => [lender, raw_subtype] |> Enum.reject(fn value -> blank_value?.(value) end) |> Enum.join(" / "),
                                                        "mapped_value" => nil,
                                                        "message" => "This CAM loan row does not contain a strong enough identity to create or match a Dash loan record safely. Review and add/match it manually."
                                                      }))
                                                      add_section_issue.(lacc, issue, "EXISTING_LOAN_MATCH_UNSAFE")

                                                    true ->
                                                      existing_record = List.first(candidates)
                                                      proposals = [
                                                        %{"field" => "lender_name", "label" => "Lender", "value" => lender, "source_value" => lender},
                                                        %{"field" => "loan_type", "label" => "Loan Type", "value" => mapped_loan_type, "source_value" => raw_subtype},
                                                        %{"field" => "loan_subtype", "label" => "Loan Sub-Type", "value" => mapped_subtype, "source_value" => raw_subtype},
                                                        %{"field" => "loan_amount", "label" => "Loan Amount", "value" => sanction_money, "source_value" => Map.get(loan, "sanction_amount")},
                                                        %{"field" => "outstanding_amount", "label" => "Outstanding Amount", "value" => outstanding_money, "source_value" => Map.get(loan, "outstanding_amount")},
                                                        %{"field" => "monthly_obligations", "label" => "Monthly EMI", "value" => monthly_money, "source_value" => Map.get(loan, "monthly_obligation")},
                                                        %{"field" => "loan_status", "label" => "Loan Status", "value" => mapped_status, "source_value" => raw_status}
                                                      ]

                                                      process_single_section.(
                                                        "sole_proprietorship_existing_loans", existing_record,
                                                        if(is_nil(existing_record), do: %{"sole_proprietorship_credit_info_id" => Map.get(credit_info, :id) || Map.get(credit_info, "id")}, else: %{}),
                                                        proposals, loan_meta, lacc
                                                      )
                                                  end

                                                [] ->
                                                  issue = validation_issue.(Map.merge(loan_meta, %{
                                                    "code" => "EXISTING_LOAN_CREDIT_PARENT_MISSING",
                                                    "field" => "__record__",
                                                    "field_label" => "Existing Loan",
                                                    "source_value" => [lender, raw_subtype] |> Enum.reject(fn value -> blank_value?.(value) end) |> Enum.join(" / "),
                                                    "mapped_value" => nil,
                                                    "message" => "No Dash Credit Information parent exists for this borrower, so the CAM loan could not be attached safely. Review/create the credit record first."
                                                  }))
                                                  add_section_issue.(lacc, issue, "EXISTING_LOAN_CREDIT_PARENT_MISSING")

                                                _ ->
                                                  issue = validation_issue.(Map.merge(loan_meta, %{
                                                    "code" => "EXISTING_LOAN_CREDIT_PARENT_AMBIGUOUS",
                                                    "field" => "__record__",
                                                    "field_label" => "Existing Loan",
                                                    "source_value" => [lender, raw_subtype] |> Enum.reject(fn value -> blank_value?.(value) end) |> Enum.join(" / "),
                                                    "mapped_value" => nil,
                                                    "message" => "Multiple Dash credit records exist and the CAM loan row does not identify which parent it belongs to. Review and attach the loan manually."
                                                  }))
                                                  add_section_issue.(lacc, issue, "EXISTING_LOAN_CREDIT_PARENT_AMBIGUOUS")
                                              end
                                            end
                                          end)

                                        _ ->
                                          sacc
                                      end
                                    end)
                                end

                              # ── Build 3C.1: bank accounts ─────────────────────────
                              # Bank accounts are children of sole_proprietorship_financial_info.
                              # If that parent is absent, attempt the standard ExecutorUtils create
                              # path and reload; any failure is surfaced to the checker instead of
                              # falling back to a direct Repo write.
                              bank_account_type_options = ["Savings", "Current", "CC/OD"]
                              normalize_account_number = fn value ->
                                if blank_value?.(value), do: nil, else: value |> to_string() |> String.replace(~r/[\s-]+/, "") |> String.upcase()
                              end

                              sacc_bank =
                                Enum.reduce(applicants, sacc_loans, fn applicant, sacc ->
                                  bank_sources = Map.get(applicant, "bank_accounts") || []
                                  source_name = Map.get(applicant, "source_name")
                                  normalized_source = normalize_name.(source_name)

                                  if not is_list(bank_sources) or bank_sources == [] do
                                    sacc
                                  else
                                    bank_app_result =
                                      case load_fresh_application.(application_id, [
                                             sole_proprietorships: [sole_proprietorship_financial_info: :sole_proprietorship_bank_accounts]
                                           ]) do
                                        {:ok, bank_app} -> {:ok, bank_app}
                                        {:error, _} -> {:error, :bank_reload_failed}
                                      end

                                    case bank_app_result do
                                      {:error, _} ->
                                        Map.update!(sacc, "warnings", fn ws -> Enum.uniq(ws ++ ["BANK_ACCOUNT_PARENT_RELOAD_FAILED"]) end)

                                      {:ok, bank_app} ->
                                        bank_sps = Map.get(bank_app, :sole_proprietorships) || []
                                        sp_matches = Enum.filter(bank_sps, fn sp -> normalize_name.(Map.get(sp, :name) || Map.get(sp, "name")) == normalized_source end)

                                        case sp_matches do
                                          [sp] ->
                                            sp_id = Map.get(sp, :id) || Map.get(sp, "id")
                                            sequence = Map.get(applicant, "sequence")
                                            financial_info_raw = Map.get(sp, :sole_proprietorship_financial_info)
                                            financial_info =
                                              case financial_info_raw do
                                                list when is_list(list) -> List.first(list)
                                                %{} = info -> info
                                                _ -> nil
                                              end

                                            {financial_info, sacc} =
                                              if is_nil(financial_info) do
                                                create_parent_result =
                                                  try do
                                                    Dash.Automation.ExecutorUtils.create(
                                                      ctx,
                                                      "sole_proprietorship_financial_info",
                                                      %{"sole_proprietorship_id" => sp_id},
                                                      %{},
                                                      nil
                                                    )
                                                  rescue
                                                    _ -> {:error, :runtime_create_failed}
                                                  catch
                                                    _, _ -> {:error, :runtime_create_failed}
                                                  end

                                                case create_parent_result do
                                                  {:error, _} ->
                                                    meta = %{
                                                      "scope" => "field",
                                                      "entity_type" => "sole_proprietorship",
                                                      "entity_id" => to_string(sp_id),
                                                      "entity_name" => Map.get(sp, :name) || source_name,
                                                      "source_sequence" => sequence,
                                                      "section" => "bank_accounts",
                                                      "section_label" => "Banking Information"
                                                    }
                                                    issue = validation_issue.(Map.merge(meta, %{
                                                      "code" => "BANK_ACCOUNT_PARENT_FINANCIAL_INFO_MISSING",
                                                      "field" => "__record__",
                                                      "field_label" => "Bank Account",
                                                      "source_value" => Map.get(List.first(bank_sources) || %{}, "bank_name"),
                                                      "mapped_value" => nil,
                                                      "message" => "Bank-account data was extracted, but the borrower has no Financial Info parent and it could not be created automatically. Create/review Financial Info before adding the bank account."
                                                    }))
                                                    {nil, add_section_issue.(sacc, issue, "BANK_ACCOUNT_PARENT_FINANCIAL_INFO_MISSING")}

                                                  _ ->
                                                    reloaded_financial =
                                                      case load_fresh_application.(application_id, [
                                                             sole_proprietorships: [sole_proprietorship_financial_info: :sole_proprietorship_bank_accounts]
                                                           ]) do
                                                        {:ok, app2} ->
                                                          app2_sps = Map.get(app2, :sole_proprietorships) || []
                                                          case Enum.filter(app2_sps, fn sp2 -> to_string(Map.get(sp2, :id) || Map.get(sp2, "id")) == to_string(sp_id) end) do
                                                            [sp2] ->
                                                              case Map.get(sp2, :sole_proprietorship_financial_info) do
                                                                list when is_list(list) -> List.first(list)
                                                                %{} = info -> info
                                                                _ -> nil
                                                              end
                                                            _ -> nil
                                                          end
                                                        _ -> nil
                                                      end
                                                    {reloaded_financial, sacc}
                                                end
                                              else
                                                {financial_info, sacc}
                                              end

                                            if is_nil(financial_info) do
                                              sacc
                                            else
                                              financial_info_id = Map.get(financial_info, :id) || Map.get(financial_info, "id")
                                              existing_accounts =
                                                Map.get(financial_info, :sole_proprietorship_bank_accounts) || []
                                                |> case do
                                                  list when is_list(list) -> list
                                                  %{} = record -> [record]
                                                  _ -> []
                                                end

                                              Enum.reduce(bank_sources, sacc, fn source_account, bacc ->
                                                if not is_map(source_account) do
                                                  bacc
                                                else
                                                  raw_type = Map.get(source_account, "account_type")
                                                  mapped_type = canonical_option.(raw_type, bank_account_type_options)
                                                  source_number = Map.get(source_account, "account_number")
                                                  normalized_number = normalize_account_number.(source_number)
                                                  source_bank = Map.get(source_account, "bank_name")
                                                  source_holder = Map.get(source_account, "account_holder_name")
                                                  normalized_bank = normalize_name.(source_bank)
                                                  normalized_holder = normalize_name.(source_holder)
                                                  source_age = Map.get(source_account, "account_age_months")
                                                  mapped_age =
                                                    cond do
                                                      is_integer(source_age) and source_age >= 0 -> source_age
                                                      is_float(source_age) and source_age >= 0 and source_age == trunc(source_age) -> trunc(source_age)
                                                      true -> nil
                                                    end

                                                  bank_meta = %{
                                                    "scope" => "field",
                                                    "entity_type" => "sole_proprietorship",
                                                    "entity_id" => to_string(sp_id),
                                                    "entity_name" => Map.get(sp, :name) || source_name,
                                                    "source_sequence" => sequence,
                                                    "section" => "bank_accounts",
                                                    "section_label" => "Banking Information"
                                                  }

                                                  bacc =
                                                    if not blank_value?.(raw_type) and is_nil(mapped_type) do
                                                      issue = validation_issue.(Map.merge(bank_meta, %{
                                                        "code" => "BANK_ACCOUNT_TYPE_NORMALIZATION_REVIEW_REQUIRED",
                                                        "field" => "account_type",
                                                        "field_label" => "Account Type",
                                                        "source_value" => raw_type,
                                                        "mapped_value" => nil,
                                                        "message" => "CAM bank-account type does not map safely to Savings, Current or CC/OD. Other safe bank fields may still be populated; review the account type."
                                                      }))
                                                      add_section_issue.(bacc, issue, "BANK_ACCOUNT_TYPE_NORMALIZATION_REVIEW_REQUIRED")
                                                    else
                                                      bacc
                                                    end

                                                  bacc =
                                                    if not is_nil(source_age) and is_nil(mapped_age) do
                                                      issue = validation_issue.(Map.merge(bank_meta, %{
                                                        "code" => "BANK_ACCOUNT_AGE_REVIEW_REQUIRED",
                                                        "field" => "account_age",
                                                        "field_label" => "Account Age (Months)",
                                                        "source_value" => source_age,
                                                        "mapped_value" => nil,
                                                        "message" => "CAM bank-account age is not a safe whole number of months. It was not written; review the bank record."
                                                      }))
                                                      add_section_issue.(bacc, issue, "BANK_ACCOUNT_AGE_REVIEW_REQUIRED")
                                                    else
                                                      bacc
                                                    end

                                                  candidates =
                                                    cond do
                                                      not is_nil(normalized_number) ->
                                                        Enum.filter(existing_accounts, fn record ->
                                                          normalize_account_number.(Map.get(record, :account_number) || Map.get(record, "account_number")) == normalized_number
                                                        end)

                                                      not is_nil(normalized_bank) and not is_nil(normalized_holder) ->
                                                        Enum.filter(existing_accounts, fn record ->
                                                          normalize_name.(Map.get(record, :bank_name) || Map.get(record, "bank_name")) == normalized_bank and
                                                            normalize_name.(Map.get(record, :account_holder_name) || Map.get(record, "account_holder_name")) == normalized_holder
                                                        end)

                                                      true ->
                                                        []
                                                    end

                                                  safe_identity? = not is_nil(normalized_number) or (not is_nil(normalized_bank) and not is_nil(normalized_holder))

                                                  cond do
                                                    length(candidates) > 1 ->
                                                      issue = validation_issue.(Map.merge(bank_meta, %{
                                                        "code" => "BANK_ACCOUNT_RECORD_AMBIGUOUS",
                                                        "field" => "__record__",
                                                        "field_label" => "Bank Account",
                                                        "source_value" => source_number || source_bank,
                                                        "mapped_value" => nil,
                                                        "message" => "More than one Dash bank-account record matches this CAM account. No automatic write was made; review the correct bank account."
                                                      }))
                                                      add_section_issue.(bacc, issue, "BANK_ACCOUNT_RECORD_AMBIGUOUS")

                                                    candidates == [] and not safe_identity? ->
                                                      issue = validation_issue.(Map.merge(bank_meta, %{
                                                        "code" => "BANK_ACCOUNT_MATCH_UNSAFE",
                                                        "field" => "__record__",
                                                        "field_label" => "Bank Account",
                                                        "source_value" => source_bank,
                                                        "mapped_value" => nil,
                                                        "message" => "The CAM bank row lacks an account number or a unique bank-plus-holder identity. It was not created automatically; review and add/match it manually."
                                                      }))
                                                      add_section_issue.(bacc, issue, "BANK_ACCOUNT_MATCH_UNSAFE")

                                                    true ->
                                                      existing_record = List.first(candidates)
                                                      proposals = [
                                                        %{"field" => "account_holder_name", "label" => "Account Holder", "value" => source_holder, "source_value" => source_holder},
                                                        %{"field" => "account_number", "label" => "Account Number", "value" => source_number, "source_value" => source_number},
                                                        %{"field" => "account_type", "label" => "Account Type", "value" => mapped_type, "source_value" => raw_type},
                                                        %{"field" => "bank_name", "label" => "Bank Name", "value" => source_bank, "source_value" => source_bank},
                                                        %{"field" => "account_age", "label" => "Account Age (Months)", "value" => mapped_age, "source_value" => source_age},
                                                        %{"field" => "repayment_account", "label" => "Repayment Account", "value" => Map.get(source_account, "repayment_account"), "source_value" => Map.get(source_account, "repayment_account")},
                                                        %{"field" => "comments_on_banking", "label" => "Comments on Banking", "value" => Map.get(source_account, "comments"), "source_value" => Map.get(source_account, "comments")}
                                                      ]

                                                      process_single_section.(
                                                        "sole_proprietorship_bank_accounts", existing_record,
                                                        if(is_nil(existing_record), do: %{"sole_proprietorship_financial_info_id" => financial_info_id}, else: %{}),
                                                        proposals, bank_meta, bacc
                                                      )
                                                  end
                                                end
                                              end)
                                            end

                                          _ ->
                                            sacc
                                        end
                                    end
                                  end
                                end)

                              sacc_bank
                          end

                        acc =
                          acc
                          |> Map.update!("written", &(&1 + section_acc["written"]))
                          |> Map.update!("noop", &(&1 + section_acc["noop"]))
                          |> Map.update!("updated_fields", fn fields -> MapSet.union(fields, section_acc["updated_fields"]) end)
                          |> Map.update!("warnings", fn ws -> Enum.uniq(ws ++ section_acc["warnings"]) end)
                          |> Map.update!("validation_issues", fn issues -> issues ++ section_acc["validation_issues"] end)

                        warnings = Enum.uniq(acc["warnings"] || [])

                        status =
                          if warnings == [] do
                            "completed"
                          else
                            "completed_with_warnings"
                          end

                        validation_issues = acc["validation_issues"] || []

                        validation_summary = %{
                          "version" => "1.0.0",
                          "application_id" => to_string(application_id),
                          "source_attachment_key" => core_key,
                          "generated_at" => now_iso.(),
                          "issues" => validation_issues
                        }

                        {validation_persist_status, validation_persist_failure} =
                          case persist_validation_summary.(validation_summary) do
                            {:ok, persist_status} -> {persist_status, nil}
                            {:error, code} -> {"failed", code}
                          end

                        warnings =
                          if is_nil(validation_persist_failure) do
                            warnings
                          else
                            Enum.uniq(warnings ++ [validation_persist_failure])
                          end

                        status =
                          if warnings == [] do
                            "completed"
                          else
                            "completed_with_warnings"
                          end

                        result =
                          base_result
                          |> Map.merge(%{
                            "status" => status,
                            "dash_fields_updated" => acc["created"] > 0 or acc["updated"] > 0 or section_acc["created"] > 0 or section_acc["updated"] > 0,
                            "source_applicant_count" => length(applicants),
                            "dash_sole_proprietorship_count" => length(sole_props),
                            "matched_borrower_count" => acc["matched"],
                            "created_borrower_count" => acc["created"],
                            "updated_borrower_count" => acc["updated"],
                            "create_failed_count" => acc["create_failed"],
                            "section_created_count" => section_acc["created"],
                            "section_updated_count" => section_acc["updated"],
                            "section_create_failed_count" => section_acc["create_failed"],
                            "section_update_failed_count" => section_acc["update_failed"],
                            "sections_touched" => section_acc["sections_touched"] |> MapSet.to_list() |> Enum.sort(),
                            "fields_written_count" => acc["written"],
                            "fields_overwritten_count" => acc["overwritten"],
                            "fields_noop_count" => acc["noop"],
                            "unresolved_match_count" => acc["unresolved"],
                            "ambiguous_match_count" => acc["ambiguous"],
                            "updated_fields" =>
                              acc["updated_fields"]
                              |> MapSet.to_list()
                              |> Enum.sort(),
                            "warnings" => warnings,
                            "validation_issue_count" => length(validation_issues),
                            "validation_review_required_count" =>
                              Enum.count(validation_issues, fn issue ->
                                Map.get(issue, "severity") == "review_required"
                              end),
                            "validation_summary" => validation_summary,
                            "validation_summary_persist_status" => validation_persist_status,
                            "validation_summary_persist_failure_type" => validation_persist_failure,
                            "failure_type" => nil
                          })

                        result = finish.(result)

                        workflow_log.(step_id, "completed", %{
                          "status" => status,
                          "source_applicant_count" => length(applicants),
                          "dash_sole_proprietorship_count" => length(sole_props),
                          "matched_borrower_count" => acc["matched"],
                          "created_borrower_count" => acc["created"],
                          "updated_borrower_count" => acc["updated"],
                          "section_created_count" => section_acc["created"],
                          "section_updated_count" => section_acc["updated"],
                          "sections_touched" => section_acc["sections_touched"] |> MapSet.to_list() |> Enum.sort(),
                          "fields_written_count" => acc["written"],
                          "warning_count" => length(warnings)
                        })

                        {:ok, result}
                    end
                  end
              end
          end
        end
      ]

      # ── STEP: temporary_complete_0 ─────────────────────────────────────────
      temporary_complete_0 = [
        "temporary_complete_0",
        "CAM Processing Complete",
        [
          ["populate_dash_fields_0"],
          fn _inputs, step_results, _ctx ->
            dl = Map.get(step_results, "digitize_download_0") || %{}
            core = Map.get(step_results, "extract_core_cam_105b_0") || %{}
            population = Map.get(step_results, "populate_dash_fields_0") || %{}
            zip = Map.get(dl, "output_zip_attachment_key")
            core_status = Map.get(core, "core_extraction_status")
            population_status = Map.get(population, "status")

            is_binary(zip) and String.trim(zip) != "" and
              core_status in ["completed", "completed_with_warnings", "failed"] and
              population_status in ["completed", "completed_with_warnings", "failed", "not_started"]
          end
        ],
        fn _inputs, step_results, _message, _ctx ->
          intake = Map.get(step_results, "cam_intake_0") || %{}
          submit = Map.get(step_results, "digitize_submit_0") || %{}
          poll = Map.get(step_results, "digitize_poll_0") || %{}
          download = Map.get(step_results, "digitize_download_0") || %{}
          core = Map.get(step_results, "extract_core_cam_105b_0") || %{}
          population = Map.get(step_results, "populate_dash_fields_0") || %{}

          zip_key = Map.get(download, "output_zip_attachment_key")
          zip_stored? = is_binary(zip_key) and String.trim(zip_key) != ""

          if not zip_stored? do
            reason = "Raw output ZIP was not durably stored — cannot complete Build 1"

            workflow_log.("temporary_complete_0", "failed", %{"reason" => reason})

            {:failed,
             %{
               "status" => "failed",
               "failure_type" => "ZIP_NOT_STORED",
               "reason" => reason,
               "render_component" => fail_render.("Digitization Complete Failed", reason, [])
             }}
          else
            dig_status = Map.get(download, "status") || Map.get(poll, "status") || "completed"
            usage = Map.get(download, "usage") || Map.get(poll, "usage") || %{}
            cam_atts = Map.get(intake, "cam_attachments") || []
            input_files =
              Map.get(download, "input_files") ||
                Map.get(submit, "input_files") ||
                Map.get(intake, "input_files") ||
                Enum.map(cam_atts, &Map.get(&1, "filename"))

            attachment_ids = Enum.map(cam_atts, &Map.get(&1, "attachment_id"))

            summary = %{
              "status" => "completed",
              "build" => build_version,
              "build_version" => build_version,
              "application_id" => Map.get(intake, "application_id"),
              "attachment_count" => Map.get(intake, "attachment_count") || length(cam_atts),
              "attachment_ids" => attachment_ids,
              "cam_attachments" => cam_atts,
              "input_files" => input_files,
              "digitization_job_id" =>
                Map.get(download, "digitization_job_id") || Map.get(submit, "digitization_job_id"),
              "digitization_run_id" =>
                Map.get(download, "digitization_run_id") || Map.get(submit, "digitization_run_id"),
              "digitization_status" => dig_status,
              "provider_status" =>
                Map.get(download, "provider_status") || Map.get(poll, "provider_status"),
              "poll_count" => Map.get(download, "poll_count") || Map.get(poll, "poll_count"),
              "usage" => usage,
              "output_zip_stored" => true,
              "output_zip_attachment_key" => zip_key,
              "archive_entry_count" => Map.get(download, "archive_entry_count"),
              "markdown_entry_count" => Map.get(download, "markdown_entry_count"),
              "manifest_present" => Map.get(download, "manifest_present"),
              "metadata_entry_count" => Map.get(download, "metadata_entry_count"),
              "archive_inspection_status" => Map.get(download, "archive_inspection_status"),
              "archive_inventory_attachment_key" =>
                Map.get(download, "archive_inventory_attachment_key"),
              "markdown_entry_names" => Map.get(download, "markdown_entry_names") || [],
              "manifest_entry_names" => Map.get(download, "manifest_entry_names") || [],
              "metadata_entry_names" => Map.get(download, "metadata_entry_names") || [],
              "unknown_entry_names" => Map.get(download, "unknown_entry_names") || [],
              "archive_extraction_status" =>
                Map.get(download, "archive_extraction_status"),
              "archive_extraction_warnings" =>
                Map.get(download, "archive_extraction_warnings") || [],
              "raw_markdown_parts" => Map.get(download, "raw_markdown_parts") || [],
              "raw_markdown_attachment_key" => Map.get(download, "raw_markdown_attachment_key"),
              "manifest_attachment_key" => Map.get(download, "manifest_attachment_key"),
              "manifest_attachment_keys" => Map.get(download, "manifest_attachment_keys") || [],
              "manifest_count" => Map.get(download, "manifest_count") || 0,
              "manifest_valid" => Map.get(download, "manifest_valid"),
              "page_metadata_bundle_attachment_key" =>
                Map.get(download, "page_metadata_bundle_attachment_key"),
              "metadata_parsed_count" => Map.get(download, "metadata_parsed_count"),
              "metadata_invalid_count" => Map.get(download, "metadata_invalid_count"),
              "successful_local_pages_by_part" =>
                Map.get(download, "successful_local_pages_by_part") || %{},
              "successful_original_pages" =>
                Map.get(download, "successful_original_pages") || [],
              "missing_local_pages_by_part" =>
                Map.get(download, "missing_local_pages_by_part") || %{},
              "missing_original_pages" => Map.get(download, "missing_original_pages") || [],
              "missing_original_pages_count" =>
                Map.get(core, "missing_original_pages_count") ||
                  length(Map.get(download, "missing_original_pages") || []),
              "demo_contract_mode" =>
                Map.get(core, "demo_contract_mode") || demo_mode,
              "core_extraction_schema_version" =>
                Map.get(core, "core_extraction_schema_version") || demo_schema_version,
              "core_extraction_rules_version" =>
                Map.get(core, "core_extraction_rules_version") || demo_rules_version,
              "core_extraction_definitions_version" =>
                Map.get(core, "core_extraction_definitions_version") ||
                  demo_definitions_version,
              "core_extraction_enum_contract_version" =>
                Map.get(core, "core_extraction_enum_contract_version") ||
                  demo_enum_contract_version,
              "markdown_stored" =>
                (Map.get(download, "raw_markdown_parts") || []) != [],
              "manifest_stored" =>
                (Map.get(download, "manifest_count") || 0) > 0,
              "page_metadata_stored_count" =>
                if(Map.get(download, "page_metadata_bundle_attachment_key"), do: 1, else: 0),
              "markdown_status" => Map.get(download, "archive_extraction_status"),
              "manifest_status" => Map.get(download, "archive_extraction_status"),
              "page_metadata_status" => Map.get(download, "archive_extraction_status"),
              "merge_status" => Map.get(download, "merge_status") || "not_started",
              "merge_warnings" => Map.get(download, "merge_warnings") || [],
              "merged_markdown_attachment_key" =>
                Map.get(download, "merged_markdown_attachment_key"),
              "merge_summary_attachment_key" =>
                Map.get(download, "merge_summary_attachment_key"),
              "merged_markdown_part_count" =>
                Map.get(download, "merged_markdown_part_count") || 0,
              "merged_markdown_byte_size" =>
                Map.get(download, "merged_markdown_byte_size"),
              "merged_markdown_sources" =>
                Map.get(download, "merged_markdown_sources") || [],
              "markdown_merged" => Map.get(download, "markdown_merged") == true,
              "markdown_cleaned" => Map.get(download, "markdown_cleaned") == true,
              "cleaning_status" =>
                Map.get(download, "cleaning_status") || "not_started",
              "cleaning_warnings" =>
                Map.get(download, "cleaning_warnings") || [],
              "cleaning_rules_version" =>
                Map.get(download, "cleaning_rules_version") || "1.0.0",
              "cleaned_markdown_attachment_key" =>
                Map.get(download, "cleaned_markdown_attachment_key"),
              "cleaning_summary_attachment_key" =>
                Map.get(download, "cleaning_summary_attachment_key"),
              "cleaning_input_byte_size" =>
                Map.get(download, "cleaning_input_byte_size"),
              "cleaned_markdown_byte_size" =>
                Map.get(download, "cleaned_markdown_byte_size"),
              "cleaning_changed" => Map.get(download, "cleaning_changed") == true,
              "cleaning_transform_counts" =>
                Map.get(download, "cleaning_transform_counts") || %{},
              "cleaning_part_boundaries_preserved" =>
                Map.get(download, "cleaning_part_boundaries_preserved"),
              "cleaning_boundary_counts" =>
                Map.get(download, "cleaning_boundary_counts") || %{},
              "dash_fields_updated" => Map.get(population, "dash_fields_updated") == true,
              "dash_updated" => Map.get(population, "dash_fields_updated") == true,
              "dash_population_status" => Map.get(population, "status") || "not_started",
              "dash_population_failure_type" => Map.get(population, "failure_type"),
              "dash_population_warnings" => Map.get(population, "warnings") || [],
              "dash_population_source_applicant_count" => Map.get(population, "source_applicant_count") || 0,
              "dash_population_matched_borrower_count" => Map.get(population, "matched_borrower_count") || 0,
              "dash_population_created_borrower_count" => Map.get(population, "created_borrower_count") || 0,
              "dash_population_updated_borrower_count" => Map.get(population, "updated_borrower_count") || 0,
              "dash_population_section_created_count" => Map.get(population, "section_created_count") || 0,
              "dash_population_section_updated_count" => Map.get(population, "section_updated_count") || 0,
              "dash_population_sections_touched" => Map.get(population, "sections_touched") || [],
              "dash_population_fields_written_count" => Map.get(population, "fields_written_count") || 0,
              "dash_population_fields_overwritten_count" => Map.get(population, "fields_overwritten_count") || 0,
              "dash_population_fields_noop_count" => Map.get(population, "fields_noop_count") || 0,
              "dash_population_unresolved_match_count" => Map.get(population, "unresolved_match_count") || 0,
              "dash_population_ambiguous_match_count" => Map.get(population, "ambiguous_match_count") || 0,
              "dash_population_updated_fields" => Map.get(population, "updated_fields") || [],
              "dash_validation_issue_count" => Map.get(population, "validation_issue_count") || 0,
              "dash_validation_review_required_count" => Map.get(population, "validation_review_required_count") || 0,
              "dash_validation_summary" => Map.get(population, "validation_summary") || %{},
              "dash_validation_summary_persist_status" => Map.get(population, "validation_summary_persist_status") || "not_started",
              "dash_validation_summary_persist_failure_type" => Map.get(population, "validation_summary_persist_failure_type"),
              "extraction_105b" =>
                Map.get(core, "core_extraction_status") || "not_started",
              "core_extraction_status" =>
                Map.get(core, "core_extraction_status") || "not_started",
              "core_extraction_warnings" =>
                Map.get(core, "core_extraction_warnings") || [],
              "core_extraction_failure_type" =>
                Map.get(core, "core_extraction_failure_type"),
              "pre_call_check_status" =>
                Map.get(core, "pre_call_check_status") || "not_started",
              "core_extraction_model" =>
                Map.get(core, "core_extraction_model") || core_model,
              "model_call_enabled" =>
                Map.get(core, "model_call_enabled") == true,
              "model_call_checkpointed" =>
                Map.get(core, "model_call_checkpointed") == true,
              "model_call_attempted" =>
                Map.get(core, "model_call_attempted") == true,
              "model_call_count" => Map.get(core, "model_call_count") || 0,
              "core_extraction_http_status" =>
                Map.get(core, "core_extraction_http_status"),
              "core_extraction_finish_reason" =>
                Map.get(core, "core_extraction_finish_reason"),
              "core_extraction_usage" =>
                Map.get(core, "core_extraction_usage") || %{},
              "core_extraction_json_parsed" =>
                Map.get(core, "core_extraction_json_parsed") == true,
              "core_extraction_root_shape_valid" =>
                Map.get(core, "core_extraction_root_shape_valid") == true,
              "core_extraction_attachment_key" =>
                Map.get(core, "core_extraction_attachment_key"),
              "core_extraction_audit_attachment_key" =>
                Map.get(core, "core_extraction_audit_attachment_key"),
              "core_extraction_unparsed_attachment_key" =>
                Map.get(core, "core_extraction_unparsed_attachment_key"),
              "core_extraction_request_payload_constructed" =>
                Map.get(core, "core_extraction_request_payload_constructed") == true,
              "core_extraction_request_payload_json_encodable" =>
                Map.get(core, "core_extraction_request_payload_json_encodable") == true,
              "core_extraction_completed" =>
                Map.get(core, "core_extraction_completed") == true,
              "application_artifact_publish_status" =>
                Map.get(core, "application_artifact_publish_status") || "not_started",
              "application_artifact_publish_failure_type" =>
                Map.get(core, "application_artifact_publish_failure_type"),
              "application_artifact_published_count" =>
                Map.get(core, "application_artifact_published_count") || 0,
              "application_artifacts_visible_in_overview" =>
                Map.get(core, "application_artifacts_visible_in_overview") == true,
              "render_component" =>
                render_complete.(%{
                  "status" => "completed",
                  "build" => build_version,
                  "application_id" => Map.get(intake, "application_id"),
                  "attachment_count" => Map.get(intake, "attachment_count") || length(cam_atts),
                  "cam_attachments" => cam_atts,
                  "input_files" => input_files,
                  "digitization_job_id" =>
                    Map.get(download, "digitization_job_id") ||
                      Map.get(submit, "digitization_job_id"),
                  "digitization_run_id" =>
                    Map.get(download, "digitization_run_id") ||
                      Map.get(submit, "digitization_run_id"),
                  "digitization_status" => dig_status,
                  "provider_status" =>
                    Map.get(download, "provider_status") || Map.get(poll, "provider_status"),
                  "poll_count" => Map.get(download, "poll_count") || Map.get(poll, "poll_count"),
                  "usage" => usage,
                  "output_zip_stored" => true,
                  "archive_entry_count" => Map.get(download, "archive_entry_count"),
                  "markdown_entry_count" => Map.get(download, "markdown_entry_count"),
                  "metadata_entry_count" => Map.get(download, "metadata_entry_count"),
                  "archive_inspection_status" => Map.get(download, "archive_inspection_status"),
                  "archive_inventory_attachment_key" =>
                    Map.get(download, "archive_inventory_attachment_key"),
                  "archive_extraction_status" =>
                    Map.get(download, "archive_extraction_status"),
                  "archive_extraction_warnings" =>
                    Map.get(download, "archive_extraction_warnings") || [],
                  "raw_markdown_parts" => Map.get(download, "raw_markdown_parts") || [],
                  "manifest_count" => Map.get(download, "manifest_count") || 0,
                  "manifest_valid" => Map.get(download, "manifest_valid"),
                  "metadata_parsed_count" => Map.get(download, "metadata_parsed_count"),
                  "metadata_invalid_count" => Map.get(download, "metadata_invalid_count"),
                  "page_metadata_bundle_attachment_key" =>
                    Map.get(download, "page_metadata_bundle_attachment_key"),
                  "successful_original_pages" =>
                    Map.get(download, "successful_original_pages") || [],
                  "missing_original_pages" =>
                    Map.get(download, "missing_original_pages") || [],
                  "missing_original_pages_count" =>
                    Map.get(core, "missing_original_pages_count") ||
                      length(Map.get(download, "missing_original_pages") || []),
                  "demo_contract_mode" =>
                    Map.get(core, "demo_contract_mode") || demo_mode,
                  "core_extraction_schema_version" =>
                    Map.get(core, "core_extraction_schema_version") ||
                      demo_schema_version,
                  "core_extraction_rules_version" =>
                    Map.get(core, "core_extraction_rules_version") ||
                      demo_rules_version,
                  "core_extraction_definitions_version" =>
                    Map.get(core, "core_extraction_definitions_version") ||
                      demo_definitions_version,
                  "core_extraction_enum_contract_version" =>
                    Map.get(core, "core_extraction_enum_contract_version") ||
                      demo_enum_contract_version,
                  "merge_status" => Map.get(download, "merge_status") || "not_started",
                  "merge_warnings" => Map.get(download, "merge_warnings") || [],
                  "merged_markdown_attachment_key" =>
                    Map.get(download, "merged_markdown_attachment_key"),
                  "merge_summary_attachment_key" =>
                    Map.get(download, "merge_summary_attachment_key"),
                  "merged_markdown_part_count" =>
                    Map.get(download, "merged_markdown_part_count") || 0,
                  "merged_markdown_sources" =>
                    Map.get(download, "merged_markdown_sources") || [],
                  "markdown_merged" => Map.get(download, "markdown_merged") == true,
                  "markdown_cleaned" => Map.get(download, "markdown_cleaned") == true,
                  "cleaning_status" =>
                    Map.get(download, "cleaning_status") || "not_started",
                  "cleaning_warnings" =>
                    Map.get(download, "cleaning_warnings") || [],
                  "cleaning_rules_version" =>
                    Map.get(download, "cleaning_rules_version") || "1.0.0",
                  "cleaned_markdown_attachment_key" =>
                    Map.get(download, "cleaned_markdown_attachment_key"),
                  "cleaning_summary_attachment_key" =>
                    Map.get(download, "cleaning_summary_attachment_key"),
                  "cleaning_input_byte_size" =>
                    Map.get(download, "cleaning_input_byte_size"),
                  "cleaned_markdown_byte_size" =>
                    Map.get(download, "cleaned_markdown_byte_size"),
                  "cleaning_changed" => Map.get(download, "cleaning_changed") == true,
                  "cleaning_transform_counts" =>
                    Map.get(download, "cleaning_transform_counts") || %{},
                  "cleaning_part_boundaries_preserved" =>
                    Map.get(download, "cleaning_part_boundaries_preserved"),
                  "cleaning_boundary_counts" =>
                    Map.get(download, "cleaning_boundary_counts") || %{},
                  "core_extraction_status" =>
                    Map.get(core, "core_extraction_status") || "not_started",
                  "core_extraction_warnings" =>
                    Map.get(core, "core_extraction_warnings") || [],
                  "core_extraction_failure_type" =>
                    Map.get(core, "core_extraction_failure_type"),
                  "pre_call_check_status" =>
                    Map.get(core, "pre_call_check_status") || "not_started",
                  "model_call_checkpointed" =>
                    Map.get(core, "model_call_checkpointed") == true,
                  "model_call_attempted" =>
                    Map.get(core, "model_call_attempted") == true,
                  "model_call_count" => Map.get(core, "model_call_count") || 0,
                  "core_extraction_http_status" =>
                    Map.get(core, "core_extraction_http_status"),
                  "core_extraction_finish_reason" =>
                    Map.get(core, "core_extraction_finish_reason"),
                  "core_extraction_usage" =>
                    Map.get(core, "core_extraction_usage") || %{},
                  "core_extraction_json_parsed" =>
                    Map.get(core, "core_extraction_json_parsed") == true,
                  "core_extraction_root_shape_valid" =>
                    Map.get(core, "core_extraction_root_shape_valid") == true,
                  "core_extraction_attachment_key" =>
                    Map.get(core, "core_extraction_attachment_key"),
                  "core_extraction_audit_attachment_key" =>
                    Map.get(core, "core_extraction_audit_attachment_key"),
                  "core_extraction_unparsed_attachment_key" =>
                    Map.get(core, "core_extraction_unparsed_attachment_key"),
                  "application_artifact_publish_status" =>
                    Map.get(core, "application_artifact_publish_status") || "not_started",
                  "application_artifact_published_count" =>
                    Map.get(core, "application_artifact_published_count") || 0,
                  "application_artifacts_visible_in_overview" =>
                    Map.get(core, "application_artifacts_visible_in_overview") == true,
                  "dash_population_status" => Map.get(population, "status") || "not_started",
                  "dash_population_warnings" => Map.get(population, "warnings") || [],
                  "dash_population_matched_borrower_count" => Map.get(population, "matched_borrower_count") || 0,
                  "dash_population_created_borrower_count" => Map.get(population, "created_borrower_count") || 0,
                  "dash_population_updated_borrower_count" => Map.get(population, "updated_borrower_count") || 0,
                  "dash_population_fields_written_count" => Map.get(population, "fields_written_count") || 0,
                  "dash_population_fields_overwritten_count" => Map.get(population, "fields_overwritten_count") || 0,
                  "dash_population_unresolved_match_count" => Map.get(population, "unresolved_match_count") || 0,
                  "dash_population_ambiguous_match_count" => Map.get(population, "ambiguous_match_count") || 0,
                  "dash_fields_updated" => Map.get(population, "dash_fields_updated") == true
                })
            }

            workflow_log.("temporary_complete_0", "completed", %{
              "application_id" => Map.get(intake, "application_id"),
              "attachment_count" => Map.get(summary, "attachment_count"),
              "input_files" => input_files,
              "digitization_job_id" => Map.get(summary, "digitization_job_id"),
              "digitization_status" => dig_status,
              "output_zip_stored" => true,
              "cleaning_status" => Map.get(summary, "cleaning_status"),
              "markdown_cleaned" => Map.get(summary, "markdown_cleaned") == true,
              "cleaned_markdown_attachment_key" =>
                Map.get(summary, "cleaned_markdown_attachment_key"),
              "core_extraction_status" =>
                Map.get(summary, "core_extraction_status"),
              "pre_call_check_status" =>
                Map.get(summary, "pre_call_check_status"),
              "model_call_attempted" =>
                Map.get(summary, "model_call_attempted") == true,
              "model_call_count" => Map.get(summary, "model_call_count") || 0,
              "dash_population_status" => Map.get(summary, "dash_population_status"),
              "dash_population_created_borrower_count" => Map.get(summary, "dash_population_created_borrower_count") || 0,
              "dash_population_updated_borrower_count" => Map.get(summary, "dash_population_updated_borrower_count") || 0,
              "dash_population_fields_written_count" => Map.get(summary, "dash_population_fields_written_count") || 0,
              "dash_fields_updated" => Map.get(summary, "dash_fields_updated") == true
            })

            # Build 3C.1 creates/updates supported CAM-backed borrower and section
            # records through populate_dash_fields_0, with in-context validation.
            {:completed, summary}
          end
        end
      ]

      [
        [
          cam_intake_0,
          digitize_submit_0,
          digitize_poll_0,
          digitize_download_0,
          extract_core_cam_105b_0,
          populate_dash_fields_0,
          temporary_complete_0
        ],
        %{}
      ]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  dag_executor_config_fn_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.Automation.Workflows.Orchestrator
