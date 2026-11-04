# MetaFlow files and extensions

## Contents

- [Choose the input](#choose-the-input)
- [Submit direct files](#submit-direct-files)
- [Read materialized files](#read-materialized-files)
- [Use remote storage](#use-remote-storage)
- [Use installed extensions](#use-installed-extensions)
- [Add an extension sanely](#add-an-extension-sanely)
- [Verify the complete lifecycle](#verify-the-complete-lifecycle)

## Choose the input

Use a direct file placeholder inside a `form` input when an operator or API caller supplies local files:

```elixir
input_spec = [
  [:form, "request", "Request", [["attachments", "Attachments", "files"]]]
]
```

The placeholder declares the field. It does not place bytes in the JSON payload or pass a local path to the workflow.

Use a storage input when Dash should pull remote objects. Current remote execution is implemented for S3:

```elixir
input_spec = [
  [
    :s3,
    "source_files",
    "Source files",
    [
      [
        "credential_stub",
        "Credential",
        ["integration_secret", "S3_CONFIG", ["allowed_stubs", ["operations_s3"]]]
      ],
      ["path", "Object paths", "string"]
    ]
  ]
]
```

The parser also accepts `gcs`, `azure`, and `sftp`, but the current `Dash.MetaFlows.Runner` implements S3 only. Recheck the runner before using the other kinds.

## Submit direct files

The generated API placeholder excludes file fields from `payload`. Supply files as multipart parts named by their dot path with `[]` for one or more files:

```text
payload={"request":{"reference":"CASE-001"}}
request.attachments[]=@/path/to/application.pdf
request.attachments[]=@/path/to/bank-statement.pdf
```

Nested paths include map keys and array indexes:

```text
request.business.registration_files[]
request.directors.0.kyc_documents[]
```

Use `POST /api/v1/meta-flows/:id/runs` with `x-mannjal-api-token`. Do not put base64 file data in JSON. Unknown or non-file paths are rejected.

The LiveView form uses the same `files` field and stores uploaded metadata. Forms without file fields must remain file-upload-free.

## Read materialized files

Workflow inputs are the completed `materialized_inputs`, not the original multipart upload objects.

Direct form files remain under their declared path:

```elixir
files =
  case get_in(inputs, ["request", "attachments"]) do
    files when is_list(files) -> files
    files when is_map(files) -> Map.values(files)
    _other -> []
  end
```

A materialized file normally contains encrypted Mannjal S3 metadata:

```elixir
%{
  "s3_path" => "uploads/generated-id",
  "iv" => "encrypted-file-iv",
  "client_name" => "application.pdf",
  "client_type" => "application/pdf",
  "client_size" => 12345,
  "client_last_modified" => 1_716_000_000_000
}
```

Treat this map as an opaque file reference. It is not a byte stream and usually has no local `path`. Do not log it or return `s3_path` and `iv` through a handler.

Remote storage inputs materialize as a wrapper:

```elixir
%{
  "provider" => "s3",
  "source" => %{"credential_stub" => "operations_s3", "path" => "inbox/file.zip"},
  "files" => [file_metadata]
}
```

Read remote files with `get_in(inputs, ["source_files", "files"]) || []`.

## Use remote storage

- UI runs may submit an internal `credential_id` selected from allowed integration secrets.
- API runs must submit `credential_stub`; never submit or expose `integration_secrets.id`.
- Add `allowed_stubs` for an API-safe explicit credential choice.
- Keep provider credentials encrypted in integration secrets. They must never enter submitted inputs, materialized inputs, workflow results, handlers, events, or logs.
- A remote S3 run fetches objects, uploads them into Mannjal S3, and passes only the new encrypted metadata to the workflow.

## Use installed extensions

Extensions are ordinary Dash modules, not dynamically discovered plugins. Inspect their current public functions before calling them because a configuration repository can outlive a Dash deployment.

- `Dash.MetaFlows.Extensions.ZipPackage.inspect/2`: safely download or copy one zip, validate entry paths, extract it under a temporary workspace, and return `workspace`, `extract_root`, `files`, and zip details. Set `zip_path` to the materialized input path.
- `Dash.MetaFlows.Extensions.CSVExtractor.inspect_csv/3`: stage and inspect a configured CSV input.
- `Dash.MetaFlows.Extensions.CSVExtractor.inspect_zip_csv/4`: safely unpack a zip and locate/inspect a CSV.
- `Dash.MetaFlows.Extensions.CSVExtractor.render_row/3` and `render_template/4`: turn an inspected row into configured data.
- `Dash.MetaFlows.Extensions.CSVExtractor.create_case/3`: create one application from a prepared row when that is the requested business operation.
- `Dash.MetaFlows.Extensions.CSVExtractor.summarize_cases/2`: summarize row outcomes.
- `Dash.MetaFlows.Extensions.Extractor.inspect_zip/2`, `extract_file/4`, `start_async_extract_file/6`, and `finish_async_extract_file/1`: CAM/XLSX-specific extraction helpers. Do not use them for arbitrary documents.
- `Dash.MetaFlows.Extensions.Extractor.cleanup_workspace/1`: remove a returned temporary workspace after the last consumer finishes.
- `Dash.MetaFlows.Extensions.StepSummary.terminal_result/1`: return `{:failed, summary}` when failures exist, otherwise `{:completed, summary}`.

Example safe zip inspection:

```elixir
case Dash.MetaFlows.Extensions.ZipPackage.inspect(inputs,
       zip_path: ["request", "attachments"],
       run_id: run_id,
       extract_dir: "package"
     ) do
  {:ok, result} ->
    try do
      consume_files(result["files"])
    after
      Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(result)
    end

  {:error, reason} ->
    {:error, reason}
end
```

Keep the workspace until every step that needs its local paths has finished. Do not return temporary paths to a later step after cleanup.

## Add an extension sanely

Add a Dash extension module only when at least one real MetaFlow needs a file operation that no current public helper owns.

- Put reusable byte access, path validation, archive safety, parsing, and cleanup in Dash source, not in the uploaded `.exs` file.
- Give the module a small public API that accepts materialized inputs plus explicit options and returns `{:ok, map}` or `{:error, map}`.
- Validate filenames, MIME assumptions, archive entry paths, file counts, and size limits at the extension boundary.
- Use `System.tmp_dir!()` for a bounded per-run workspace and remove it after the last consumer.
- Reuse `S3Writer` or an existing file helper inside trusted Dash code. Do not reproduce encryption or object-store access in low-code.
- Keep persistence and product operations in their existing Dash contexts. An extension coordinates them; it does not become another application context.
- Do not add a registry, behaviour, dispatcher, provider framework, or generic file DSL for one helper.

## Verify the complete lifecycle

1. Upload the MetaFlow and read back its normalized `input_spec` and attachment metadata.
2. Create one representative run using the real UI or multipart API field path.
3. Confirm `submitted_inputs` contains metadata, not bytes or credentials.
4. Confirm each input reaches `SUCCESS` in `materialization_state`.
5. Confirm `materialized_inputs` contains the expected file count and metadata shape.
6. Confirm the workflow receives the materialized map and the intended extension result.
7. Confirm temporary workspaces are removed after their last consumer.
8. Inspect the run files view and workflow state. Use MetaFlow logs only after reproducing a failure.
