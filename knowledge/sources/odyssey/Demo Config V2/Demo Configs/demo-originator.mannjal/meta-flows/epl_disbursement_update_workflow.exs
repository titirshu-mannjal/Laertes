# Update EPL Test disbursal details from one ZIP containing one Excel workbook.
# Required worksheet columns: Disb_Date, TotalDisbursedAmount, Customername,
# Total limit, Originator ID. One worksheet row creates one disbursal record.

product_id = "07ec2ecf-5e58-4191-be83-867f43ac9838"

inputs = [
  [:form, "disbursement_batch", "EPL disbursement update", [["files", "Disbursement ZIP", "files"]]]
]

workflow_ast =
  quote do
    fn inputs, _workflow_state, _application ->
      import Ecto.Query, only: [from: 2]

      product_id = unquote(product_id)
      required = ["Disb_Date", "TotalDisbursedAmount", "Customername", "Total limit", "Originator ID"]

      normalize_name = fn value ->
        value
        |> to_string()
        |> String.upcase()
        |> String.split(~r/\s+/, trim: true)
        |> Enum.join(" ")
      end

      cents = fn
        value when is_integer(value) -> value * 100
        value when is_float(value) -> round(value * 100)
        value ->
          value = value |> to_string() |> String.trim()

          unless Regex.match?(~r/^(?:\d+|\d{1,3}(?:,\d{2})*,\d{3}|\d{1,3}(?:,\d{3})+)(?:\.\d{1,2})?$/, value) do
            raise "amount must be a non-negative number with at most two decimals"
          end

          value = String.replace(value, ",", "")

          [rupees, fraction] =
            case String.split(value, ".", parts: 2) do
              [rupees] -> [rupees, ""]
              pair -> pair
            end

          String.to_integer(rupees) * 100 +
            String.to_integer(String.pad_trailing(fraction, 2, "0"))
      end

      rupees = fn value ->
        if rem(value, 100) == 0, do: div(value, 100), else: value / 100
      end

      local_name = fn name -> name |> to_string() |> String.split(":") |> List.last() end

      children = fn node, name ->
        node
        |> elem(8)
        |> Enum.filter(fn child ->
          is_tuple(child) and elem(child, 0) == :xmlElement and
            local_name.(elem(child, 1)) == name
        end)
      end

      attribute = fn node, name ->
        node
        |> elem(7)
        |> Enum.find_value(fn attr ->
          if local_name.(elem(attr, 1)) == name, do: to_string(elem(attr, 8))
        end)
      end

      xml_text = fn walk, node ->
        cond do
          is_tuple(node) and elem(node, 0) == :xmlText -> to_string(elem(node, 4))
          is_tuple(node) and elem(node, 0) == :xmlElement ->
            node |> elem(8) |> Enum.map_join("", &walk.(walk, &1))
          true -> ""
        end
      end

      parse_xml = fn xml ->
        if String.contains?(xml, ["<!DOCTYPE", "<!ENTITY"]) do
          raise "workbook XML must not contain DTDs or entities"
        end

        {root, _rest} = :xmerl_scan.string(String.to_charlist(xml), [{:quiet, true}])
        root
      end

      read_workbook = fn path ->
        {:ok, entries} = :zip.list_dir(String.to_charlist(path))
        names = ["xl/workbook.xml", "xl/sharedStrings.xml", "xl/worksheets/sheet1.xml"]

        selected =
          Enum.filter(entries, fn
            {:zip_file, name, _info, _comment, _offset, _compressed} -> to_string(name) in names
            _ -> false
          end)

        sizes =
          Enum.map(selected, fn {:zip_file, _name, info, _comment, _offset, _compressed} ->
            elem(info, 1)
          end)

        if not Enum.any?(selected, fn {:zip_file, name, _, _, _, _} ->
             to_string(name) == "xl/worksheets/sheet1.xml"
           end) or Enum.sum(sizes) > 8_000_000 do
          raise "workbook must have a small first worksheet"
        end

        file_list = Enum.map(selected, fn {:zip_file, name, _, _, _, _} -> name end)
        {:ok, parts} = :zip.unzip(String.to_charlist(path), [:memory, {:file_list, file_list}])
        xml = Map.new(parts, fn {name, content} -> {to_string(name), content} end)

        shared =
          case xml["xl/sharedStrings.xml"] do
            nil -> []
            content ->
              content
              |> parse_xml.()
              |> children.("si")
              |> Enum.map(&xml_text.(xml_text, &1))
          end

        date_base =
          if Regex.match?(~r/date1904=["'](?:1|true)["']/, xml["xl/workbook.xml"] || "") do
            ~D[1904-01-01]
          else
            ~D[1899-12-30]
          end

        parse_date = fn value ->
          value = String.trim(value)

          cond do
            Regex.match?(~r/^\d+(?:\.0+)?$/, value) ->
              value |> String.split(".") |> hd() |> String.to_integer() |> then(&Date.add(date_base, &1))

            Regex.match?(~r/^\d{4}-\d{2}-\d{2}$/, value) ->
              Date.from_iso8601!(value)

            Regex.match?(~r/^\d{1,2}\/\d{1,2}\/\d{2,4}$/, value) ->
              [day, month, year] = value |> String.split("/") |> Enum.map(&String.to_integer/1)
              Date.new!(if(year < 100, do: year + 2000, else: year), month, day)

            true ->
              raise "date must be an Excel date or DD/MM/YYYY"
          end
          |> Date.to_iso8601()
        end

        sheet = xml["xl/worksheets/sheet1.xml"] |> parse_xml.()
        [sheet_data] = children.(sheet, "sheetData")

        cell_values = fn row ->
          row
          |> children.("c")
          |> Map.new(fn cell ->
            reference = attribute.(cell, "r") || ""
            [column] = Regex.run(~r/^[A-Z]+/, reference)
            type = attribute.(cell, "t")

            if children.(cell, "f") != [] do
              raise "formulas are not accepted in the disbursement table"
            end

            value =
              case type do
                "inlineStr" ->
                  cell |> children.("is") |> Enum.map_join("", &xml_text.(xml_text, &1))

                _ ->
                  cell |> children.("v") |> Enum.map_join("", &xml_text.(xml_text, &1))
              end

            value = if type == "s", do: Enum.at(shared, String.to_integer(value)), else: value
            {column, String.trim(to_string(value || ""))}
          end)
        end

        [header_row | data_rows] = children.(sheet_data, "row")
        headers = header_row |> cell_values.() |> Map.new(fn {column, name} -> {name, column} end)
        missing = required -- Map.keys(headers)
        if missing != [], do: raise("missing Excel columns: #{Enum.join(missing, ", ")}")

        rows =
          data_rows
          |> Enum.map(fn row -> {attribute.(row, "r"), cell_values.(row)} end)
          |> Enum.reject(fn {_row_number, cells} -> Enum.all?(Map.values(cells), &(&1 == "")) end)
          |> Enum.map(fn {row_number, cells} ->
            get = fn name -> Map.get(cells, Map.fetch!(headers, name), "") end

            if Enum.any?(required, &(get.(&1) == "")) do
              raise "Excel row #{row_number} has a blank required field"
            end

            request_cents = cents.(get.("TotalDisbursedAmount"))
            limit_cents = cents.(get.("Total limit"))
            if request_cents <= 0 or limit_cents <= 0, do: raise("Excel row #{row_number} has a non-positive amount")

            %{
              "row_number" => String.to_integer(row_number),
              "originator_id" => get.("Originator ID"),
              "customer_name" => get.("Customername"),
              "request_cents" => request_cents,
              "limit_cents" => limit_cents,
              "request_date" => parse_date.(get.("Disb_Date"))
            }
          end)

        if rows == [], do: raise("workbook has no disbursement rows")
        if length(rows) > 10_000, do: raise("workbook has too many rows")
        rows
      end

      same_record = fn record, row ->
        try do
          udfd = record.udfd || %{}

          cents.(Map.get(udfd, "Approved Limit")) == row["limit_cents"] and
            cents.(Map.get(udfd, "New Disbursal Request For")) == row["request_cents"] and
            to_string(Map.get(udfd, "New Disbursal Request On")) == row["request_date"]
        rescue
          _ -> false
        end
      end

      has_standard_disbursal_values = fn record ->
        not is_nil(Map.get(record, :disbursal_amount)) or
          not is_nil(Map.get(record, :disbursal_date)) or
          not is_nil(Map.get(record, :disbursal_tranche_number))
      end

      inspect_step = [
        "inspect_disbursement_zip",
        "Inspect EPL disbursement ZIP",
        [[]],
        fn workflow_inputs, _results, _message, ctx ->
          case Dash.MetaFlows.Extensions.ZipPackage.inspect(workflow_inputs,
                 run_id: ctx.run_id,
                 zip_path: ["disbursement_batch", "files"],
                 extract_dir: "epl-disbursement-update"
               ) do
            {:ok, package} ->
              try do
                workbooks =
                  package["files"]
                  |> Enum.filter(fn file ->
                    name = file["filename"] || ""
                    String.downcase(Path.extname(name)) == ".xlsx" and
                      not String.starts_with?(Path.basename(name), "~$") and
                      "__MACOSX" not in Path.split(name)
                  end)

                [workbook] = workbooks
                source_rows = read_workbook.(workbook["path"])

                {rows, _counts} =
                  Enum.map_reduce(source_rows, %{}, fn row, counts ->
                    originator_id = row["originator_id"]

                    matches =
                      Dash.Repo.all(
                        from application in Dash.Applications.Application,
                          where:
                            application.product_id == ^product_id and
                              application.lender_unique_id == ^originator_id
                      )
                      |> Enum.filter(fn application ->
                        application.archived != true and
                          normalize_name.(application.primary_borrower) ==
                            normalize_name.(row["customer_name"])
                      end)

                    application =
                      case matches do
                        [application] -> application
                        [] -> raise "Excel row #{row["row_number"]}: no live application matches both Customername and Originator ID"
                        _ -> raise "Excel row #{row["row_number"]}: multiple live applications match both Customername and Originator ID"
                      end

                    {:ok, details} = Dash.Automation.ExecutorUtils.get_application_details(application.id)
                    tranche = Map.get(counts, application.id, 0) + 1
                    row = Map.merge(row, %{"application_id" => application.id, "tranche" => to_string(tranche)})

                    records = details.disbursal_details || []

                    existing =
                      Enum.find(records, fn record ->
                        to_string(record.disbursal_tranche_number) == row["tranche"]
                      end) || Enum.find(records, &same_record.(&1, row))

                    action =
                      cond do
                        is_nil(existing) -> "create"
                        same_record.(existing, row) and has_standard_disbursal_values.(existing) -> "update"
                        same_record.(existing, row) -> "skip"
                        true -> raise "Excel row #{row["row_number"]}: tranche already has different data"
                      end

                    {Map.put(row, "action", action), Map.put(counts, application.id, tranche)}
                  end)

                inconsistent_limits =
                  rows
                  |> Enum.group_by(& &1["application_id"], & &1["limit_cents"])
                  |> Enum.any?(fn {_id, limits} -> length(Enum.uniq(limits)) > 1 end)

                if inconsistent_limits, do: raise("one application has different Total limit values")

                {:ok,
                 %{
                   "status" => "ready",
                   "rows" => rows,
                   "total" => length(rows),
                   "applications" => rows |> Enum.map(& &1["application_id"]) |> Enum.uniq() |> length(),
                   "to_create" => Enum.count(rows, &(&1["action"] == "create")),
                   "already_present" => Enum.count(rows, &(&1["action"] == "skip")),
                   "workspace" => package["workspace"],
                   "render_component" => ["list", ["EPL disbursement ZIP", [
                     ["Rows", length(rows)],
                     ["Applications", rows |> Enum.map(& &1["application_id"]) |> Enum.uniq() |> length()],
                     ["New records", Enum.count(rows, &(&1["action"] == "create"))]
                   ]]]
                 }}
              rescue
                error ->
                  Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(package)
                  {:failed, %{"status" => "failed", "error" => Exception.message(error)}}
              end

            {:error, reason} ->
              {:failed, %{"status" => "failed", "error" => inspect(reason)}}
          end
        end
      ]

      apply_step = [
        "apply_disbursements",
        "Update EPL disbursal details",
        [["inspect_disbursement_zip"]],
        fn _workflow_inputs, step_results, _message, ctx ->
          inspected = Map.fetch!(step_results, "inspect_disbursement_zip")

          try do
            results =
              Enum.map(inspected["rows"], fn row ->
                try do
                  {:ok, application} =
                    Dash.Automation.ExecutorUtils.get_application_details(row["application_id"])

                  if application.product_id != product_id or application.archived == true or
                       application.lender_unique_id != row["originator_id"] or
                       normalize_name.(application.primary_borrower) != normalize_name.(row["customer_name"]) do
                    raise "application match changed before update"
                  end

                  records = application.disbursal_details || []

                  existing =
                    Enum.find(records, fn record ->
                      to_string(record.disbursal_tranche_number) == row["tranche"]
                    end) || Enum.find(records, &same_record.(&1, row))

                  cond do
                    existing && same_record.(existing, row) && !has_standard_disbursal_values.(existing) ->
                      %{"row_number" => row["row_number"], "status" => "skipped"}

                    existing && same_record.(existing, row) ->
                      attrs = %{
                        "disbursal_amount" => nil,
                        "disbursal_date" => nil,
                        "disbursal_tranche_number" => nil,
                        "udfd" =>
                          Map.merge(existing.udfd || %{}, %{
                            "Approved Limit" => rupees.(row["limit_cents"]),
                            "New Disbursal Request For" => rupees.(row["request_cents"]),
                            "New Disbursal Request On" => row["request_date"]
                          })
                      }

                      ctx =
                        (ctx || %{})
                        |> Map.put(:application, application)
                        |> Map.put(:step_id, "apply_disbursements")
                        |> Map.put(:step_name, "Update EPL disbursal details")

                      case Dash.Automation.ExecutorUtils.update(
                             ctx,
                             "disbursal_details",
                             existing,
                             attrs,
                             %{},
                             nil
                           ) do
                        {:ok, _record} -> %{"row_number" => row["row_number"], "status" => "updated"}
                        record when is_struct(record) -> %{"row_number" => row["row_number"], "status" => "updated"}
                        other -> raise "disbursal cleanup failed: #{inspect(other)}"
                      end

                    existing ->
                      raise "tranche was changed before update"

                    true ->
                      attrs = %{
                        "application_id" => application.id,
                        "udfd" => %{
                          "Approved Limit" => rupees.(row["limit_cents"]),
                          "New Disbursal Request For" => rupees.(row["request_cents"]),
                          "New Disbursal Request On" => row["request_date"]
                        }
                      }

                      executor_ctx =
                        (ctx || %{})
                        |> Map.put(:application, application)
                        |> Map.put(:step_id, "apply_disbursements")
                        |> Map.put(:step_name, "Update EPL disbursal details")

                      case Dash.Automation.ExecutorUtils.create(
                             executor_ctx,
                             "disbursal_details",
                             attrs,
                             %{source_row: row["row_number"]},
                             %{"new_files" => %{}}
                           ) do
                        {:ok, {:ok, _record}} -> %{"row_number" => row["row_number"], "status" => "created"}
                        {:ok, _record} -> %{"row_number" => row["row_number"], "status" => "created"}
                        record when is_struct(record) -> %{"row_number" => row["row_number"], "status" => "created"}
                        other -> raise "disbursal insert failed: #{inspect(other)}"
                      end
                  end
                rescue
                  error ->
                    %{"row_number" => row["row_number"], "status" => "failed", "error" => Exception.message(error)}
                end
              end)

            summary = %{
              "total" => length(results),
              "created" => Enum.count(results, &(&1["status"] == "created")),
              "updated" => Enum.count(results, &(&1["status"] == "updated")),
              "skipped" => Enum.count(results, &(&1["status"] == "skipped")),
              "failed" => Enum.count(results, &(&1["status"] == "failed")),
              "results" => results
            }

            summary = Map.put(summary, "render_component", ["list", ["EPL disbursement update", [
              ["Rows", summary["total"]],
              ["Created", summary["created"]],
              ["Updated", summary["updated"]],
              ["Already present", summary["skipped"]],
              ["Failed", summary["failed"]]
            ]]])

            Dash.MetaFlows.Extensions.StepSummary.terminal_result(summary)
          after
            Dash.MetaFlows.Extensions.Extractor.cleanup_workspace(inspected)
          end
        end
      ]

      [[inspect_step, apply_step], %{}]
    end
  end

workflow_config = [
  Dash.Automation.Workflows.DAGExecutor,
  workflow_ast |> :erlang.term_to_binary() |> Base.encode64()
]

orchestrator = Dash.MetaFlows.Orchestrator
