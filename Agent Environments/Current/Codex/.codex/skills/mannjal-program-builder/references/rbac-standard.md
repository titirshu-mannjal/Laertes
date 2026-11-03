# RBAC Standard

This file defines RBAC-specific evidence and checks. Apply
[source-trust-policy.md](source-trust-policy.md) for general source authority.

## Verified structure

Dash MCP reports that a role source evaluates to a complete permissions map.
Permissions are keyed by exact stage names, and authorization is exercised
after evaluation. Production roles commonly express action permissions plus
nested application/entity/child paths with read or write.

The effective structure is therefore:

    role source
      -> complete evaluated permission map
        -> exact stage key
          -> action and application/entity scopes

The exact permission names and nesting are owned by the relevant UI/context;
there is no safe global permission enum inferred from role names.

## Reusable patterns

1. Complete evaluated role map — PROVISIONAL (ER-019). Keep each role source
   self-contained and validate its evaluated output. Do not rely on implicit
   inheritance unless the runtime proves it.
2. Nested application/entity permission tree — PROVISIONAL (ER-011, ER-019).
   Reuse the tree shape only after verifying each target path and whether
   omission means deny, no-op, or inherited access.
3. Exact stage-key reuse — APPROVED SHARED PATTERN (ER-018). Generate the stage
   key set once from the verified program specification and compare it
   byte-for-byte across UDC, actions, RBAC, and events.

The requested deliverable may require exactly three role files. That is a
builder output constraint, not evidence of a universal Dash three-role model.

4. Program-owner default layout — PROGRAM-OWNER PREFERENCE (2026-10-08). Write
   role files in the B SBL `rbac/admin_role.exs` layout: one named role map
   (`actions` with the exact stage names plus `Create Application`,
   `audit_logs_download` and, for the full-access role, `TASK_MANAGER`;
   `"summary" => ["read"]`; an `application` write list ending in
   `["tasks", "write", [groups]]`), then a `permissions` map pointing every
   stage, including the empty first stage, at that role. Verify each entry on
   the target as usual. Evidence: DA program roles accepted by Dash and
   `validate_rbac.py` PASS; see lessons-from-da-program.md.

## Safe example

This is an intentionally non-executable shape. Every placeholder must be
replaced by a cited target value:

    %{
      "verified_stage" => %{
        actions: ["verified_action"],
        applications: [
          %{
            entity: "verified_entity",
            permissions: ["read"]
          }
        ]
      }
    }

Use the real nesting from a verified role reference or Dash runtime result.
Do not infer that write includes read, that child permissions inherit from
parents, or that omitted paths are denied.

## Program/client-specific components

Keep these isolated:

- role names, owners, responsibilities, and the number of role files;
- stage keys and stage coverage;
- action, summary, export, assignment, and task-management permissions;
- application/entity/child paths and read/write scope;
- client-specific workflow separation and approval boundaries.

Copying an admin role into another role is not a reusable standard. A role may
look structurally similar while exposing materially different data or actions.

## Common mistakes

- Changing stage spelling, case, whitespace, or punctuation between files.
- Inventing permission strings from English descriptions.
- Treating a role name as evidence of its allowed actions.
- Copying admin access to every role.
- Assuming nested permissions inherit or that omission has a known meaning.
- Testing only source evaluation and not an actual authorization decision.
- Treating application-level paths as record-level rules.

## Required validation

For every output role required by the program specification:

- evaluate each role source and record the complete permission map;
- compare the exact stage key set with the UDC and action configuration;
- resolve every action and entity path against current Dash/runtime evidence;
- test representative allow and deny cases for read, write, action, summary,
  export, and task assignment behavior;
- confirm separation of responsibilities and least-privilege intent from the
  program specification;
- record any omitted-path or inheritance behavior as UNCERTAIN unless tested.

Run validate_rbac.py and cross_file_validate.py; static success does not
replace the Dash authorization test.

## Forbidden assumptions

Do not invent role permissions, entities, child paths, action names, stage
names, inheritance, omission semantics, or permission enums. Do not promote a
client-specific role model to a shared RBAC standard because multiple roles
have similar names.

## Evidence sources

- Evidence register analysis/evidence_register.md: ER-011, ER-018, ER-019.
- Production sources: config/default_program_templates_v2/default_secured/rbac/admin_rbac.exs,
  config/samfin/mudra_samfin_bc_program/rbac/ubl_mudrajn_app_creator_rbac.exs,
  config/pratam/pratam_choice_bc_program/rbac/pratam_credit_rbac.exs, and
  config/samruthi/samruthi_unsecured/rbac/ubl_mnjl_cam_validator_rbac.exs.
- Devel corroboration: Demo Configs/Devel.mannjal/BRE Ownbook/rbacs/admin_role.exs
  and Demo Configs/Devel.mannjal/BRE Ownbook/rbacs/task_manager_role.exs.
- Runtime corroboration: Dash MCP explain_low_code_spec family role.
