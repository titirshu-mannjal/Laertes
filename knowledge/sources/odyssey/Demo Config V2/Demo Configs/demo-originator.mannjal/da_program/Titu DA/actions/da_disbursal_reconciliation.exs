# DA Deal action "Disbursal Reconciliation", bound to stage `Final Cut` (DA-Build-Plan.md s7.1). Status DRAFT.
# Money: helper copied from Muthoot HF/udc.exs l.10036-10046 (integer amount / 100 = rupees; float used as is).
# All comparisons in integer paise. paid_paise comes from the single disbursal_details row.
# PROVE (S3): stored Money unit; S2: action binding and check rendering.

udfd = Map.get(info.application, :udfd) || Map.get(info.application, "udfd") || %{}

to_num = fn
  n when is_integer(n) -> n
  n when is_float(n) -> n
  s when is_binary(s) ->
    case Float.parse(String.trim(s)) do
      {f, ""} -> f
      _ -> nil
    end
  _ -> nil
end

money_to_rupees = fn value ->
  case value do
    %Money{} = m ->
      case m.amount do
        amount when is_integer(amount) -> amount / 100.0
        amount when is_float(amount) -> amount * 1.0
        _ -> nil
      end
    %{amount: amount} when is_integer(amount) -> amount / 100.0
    %{"amount" => amount} when is_integer(amount) -> amount / 100.0
    %{amount: amount} when is_float(amount) -> amount * 1.0
    %{"amount" => amount} when is_float(amount) -> amount * 1.0
    n when is_integer(n) -> n / 100.0
    n when is_float(n) -> n
    _ -> nil
  end
end

# PROVE (S2): whether disbursal_details is loaded on info.application; preload when it is not.
application = Dash.Repo.preload(info.application, :disbursal_details)

rows =
  case Map.get(application, :disbursal_details) || Map.get(application, "disbursal_details") do
    nil -> []
    %Ecto.Association.NotLoaded{} -> []
    list when is_list(list) -> list
    record -> [record]
  end

consideration_paise = to_num.(Map.get(udfd, "consideration_paise"))
agreement_rs = to_num.(Map.get(udfd, "agreement_amount_rs"))

{paid_paise, utr} =
  case rows do
    [row] ->
      rupees = money_to_rupees.(Map.get(row, :disbursal_amount) || Map.get(row, "disbursal_amount"))
      row_udfd = Map.get(row, :udfd) || Map.get(row, "udfd") || %{}
      {if(is_nil(rupees), do: nil, else: round(rupees * 100)), Map.get(row_udfd, "UTR Number*")}
    _ ->
      {nil, nil}
  end

near = fn a, b -> not is_nil(a) and not is_nil(b) and abs(a - b) <= 100 end

{status, reason, next_step} =
  cond do
    rows == [] ->
      {:warning, "No payment recorded yet (task D-T9 is optional)", "Record the consideration and UTR when paid"}

    length(rows) != 1 ->
      {:failed, "Expected exactly one payment row, found #{length(rows)}", "Keep one payment row for the consideration"}

    is_nil(paid_paise) or is_nil(consideration_paise) or is_nil(agreement_rs) ->
      {:failed, "Data missing: payment amount, consideration or agreement amount", "Enter the payment; run MF3 Apply final"}

    String.trim(to_string(utr || "")) == "" ->
      {:failed, "UTR Number* is missing", "Record the UTR"}

    not near.(paid_paise, round(consideration_paise)) ->
      {:failed, "Paid amount differs from the consideration by more than 1 rupee", "Correct the payment amount"}

    not near.(round(agreement_rs * 100), round(consideration_paise)) ->
      {:failed, "Agreement amount differs from the consideration by more than 1 rupee", "Correct the agreement amount"}

    true ->
      {:passed, nil, nil}
  end

info =
  if status == :passed do
    check(info, "Disbursal Reconciliation", :passed, required: true)
  else
    check(info, "Disbursal Reconciliation", status, required: true, failure_reason: reason, next_step: next_step)
  end

info
