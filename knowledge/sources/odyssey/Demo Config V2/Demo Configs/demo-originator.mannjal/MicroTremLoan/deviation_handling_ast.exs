# Deviation handling is event-sourced (not a static encoded AST in udc).
# See micro_term_deviation_handling_event.exs — automation on DISBURSAL_DETAILS_CREATED / DISBURSAL_DETAILS_UPDATED
# builds the handling form AST per disbursal_details row and calls AssignmentManager.create_task_from_config/4.
