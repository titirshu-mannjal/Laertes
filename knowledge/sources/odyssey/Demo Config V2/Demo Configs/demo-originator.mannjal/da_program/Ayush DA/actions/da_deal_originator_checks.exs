application = Map.get(info, :application) || Map.get(info, "application") || %{}
udfd = Map.get(application, :udfd) || Map.get(application, "udfd") || %{}

number = fn
  %Decimal{} = value -> Decimal.to_float(value)
  value when is_number(value) -> value
  value when is_binary(value) ->
    case Integer.parse(value) do
      {integer, ""} -> integer
      _ ->
        case Float.parse(value) do
          {float, ""} -> float
          _ -> nil
        end
    end
  _ -> nil
end

get = fn key -> Map.get(udfd, key) end

rbi_cor = get.("rbi_cor_held")
vintage = number.(get.("years_in_operation"))
net_worth = number.(get.("fy26_net_worth_cr"))
crar = number.(get.("fy26_crar_pct"))
gnpa = number.(get.("fy26_gnpa_pct"))
par30 = number.(get.("fy26_par30_pct"))
collection_efficiency = number.(get.("fy26_collection_efficiency_pct"))
debt_equity = number.(get.("fy26_debt_equity"))
pat_fy25 = number.(get.("fy25_pat_cr"))
pat_fy26 = number.(get.("fy26_pat_cr"))
external_rating = get.("external_rating")

checks = [
  {"O1 RBI registration valid", if(rbi_cor == "Y", do: :passed, else: :failed), if(rbi_cor == "Y", do: nil, else: "RBI CoR is not Y")},
  {"O2 Operating vintage", if(vintage != nil and vintage >= 3, do: :passed, else: :failed), if(vintage == nil, do: "Years in operation missing", else: "Years in operation #{vintage} < 3")},
  {"O3 Net worth", if(net_worth != nil and net_worth >= 10, do: :passed, else: :failed), if(net_worth == nil, do: "Net worth input missing", else: "Net worth ₹#{net_worth} Cr < ₹10 Cr")},
  {"O4 CRAR", if(crar != nil and crar >= 15, do: :passed, else: :failed), if(crar == nil, do: "CRAR input missing", else: "CRAR #{crar}% < 15%")},
  {"O5 Gross NPA", if(gnpa != nil and gnpa <= 5, do: :passed, else: :failed), if(gnpa == nil, do: "GNPA input missing", else: "GNPA #{gnpa}% > 5%")},
  {"O6 PAR30", if(par30 != nil and par30 <= 8, do: :passed, else: :failed), if(par30 == nil, do: "PAR30 input missing", else: "PAR30 #{par30}% > 8%")},
  {"O7 Collection efficiency", if(collection_efficiency != nil and collection_efficiency >= 95, do: :passed, else: :failed), if(collection_efficiency == nil, do: "Collection efficiency input missing", else: "Collection efficiency #{collection_efficiency}% < 95%")},
  {"O8 Debt / equity", if(debt_equity != nil and debt_equity <= 6, do: :passed, else: :failed), if(debt_equity == nil, do: "Debt / equity input missing", else: "Debt / equity #{debt_equity}x > 6x")},
  {"O9 Profitable last 2 years", if(pat_fy25 != nil and pat_fy26 != nil and pat_fy25 > 0 and pat_fy26 > 0, do: :passed, else: :failed), if(pat_fy25 == nil or pat_fy26 == nil, do: "PAT input missing for FY25 or FY26", else: "PAT must be > 0 in FY25 and FY26")},
  {"O10 External rating", if(external_rating in [nil, "", "Unrated"], do: :warning, else: :passed), if(external_rating in [nil, ""], do: "External rating missing", else: "External rating is Unrated")}
]

Enum.reduce(checks, info, fn {title, status, reason}, current_info ->
  check(current_info, title, status, required: true, failure_reason: reason)
end)
