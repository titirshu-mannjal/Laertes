# DA Pool Loan, stage "Application Creation" (empty system stage, as in B SBL).
# Loans are created in bulk by the DA Tape and Documents Intake MetaFlow; move each one straight to Loan Review,
# where the due-diligence task and the screening Insights are, so nobody moves loans by hand.
info = move_application_to_stage(info, "Loan Review")

info
