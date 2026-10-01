# BRE Scoring Configuration File
# Based on the scoring matrix provided in the image

# Helper to get value with atom or string key (defined early for use throughout)
get_map_value = fn map, atom_key, default ->
  string_key = if is_atom(atom_key), do: Atom.to_string(atom_key), else: atom_key
  Map.get(map, atom_key, nil) || Map.get(map, string_key, nil) || default
end

borrowers = get_map_value.(info.application, :borrowers, [])
companies = get_map_value.(info.application, :companies, [])
partnership_firms = get_map_value.(info.application, :partnership_firms, [])
sole_proprietorships = get_map_value.(info.application, :sole_proprietorships, [])

# Helper to find applicant SP (with applicant_type = "Applicant")
find_applicant_sp = fn ->
  Enum.find(sole_proprietorships || [], fn sp ->
    Map.get(sp, :applicant_type, nil) == "Applicant"
  end) || List.first(sole_proprietorships || [])
end

# Helper to find co-applicant SP
find_coapplicant_sp = fn ->
  Enum.find(sole_proprietorships || [], fn sp ->
    Map.get(sp, :applicant_type, nil) == "Co-Applicant"
  end)
end

# Pre-compute applicant SP for reuse throughout the config
applicant_sp = find_applicant_sp.()
coapplicant_sp = find_coapplicant_sp.()

# Helper to get banking analysis from an SP
get_sp_banking_analysis = fn sp ->
  if sp do
    financial_info = Map.get(sp, :sole_proprietorship_financial_info, nil) || %{}
    bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, nil) || []
    bank_accounts
    |> Enum.flat_map(fn bank_account ->
      case Map.get(bank_account, :sole_proprietorship_banking_analysis, nil) do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end
    end)
  else
    []
  end
end

# Initialize files variable as an empty map
files = %{}

# Loop through all application_attachments and merge their attachment maps
files = Enum.reduce(info.application_attachments || [], files, fn application_attachment, acc ->
  # Get the attachment map from each application_attachment
  attachment_map = Map.get(application_attachment, :attachment, %{})
  # Merge the attachment map into the accumulated files map
  Map.merge(acc, attachment_map)
end)

# Util functions
# Converts money struct to amount value
return_amount = fn x ->
  %{amount: val} = x
  val/100
end

# Loan amount converted from money struct
loan_amount = Map.get(info.application.loan_requirement || %{}, :applied_loan_amount, %{amount: 0}) |> return_amount.()
loan_requirement = info.application.loan_requirement || %{}
property_info = info.application.property_info |> List.first() || %{}

# Date difference from today
date_diff_today = fn
  nil -> 0
  x -> Date.diff(Date.utc_today(), x)
end

# Date difference between 2 dates
date_diff = fn
  nil, nil -> 0
  x, y when is_nil(x) or is_nil(y) -> 0
  x, y ->
    # Handle Date structs and string dates
    from_date = case x do
      %Date{} = date -> date
      date_str when is_binary(date_str) ->
        case Date.from_iso8601(date_str) do
          {:ok, date} -> date
          _ -> nil
        end
      _ -> nil
    end

    to_date = case y do
      %Date{} = date -> date
      date_str when is_binary(date_str) ->
        case Date.from_iso8601(date_str) do
          {:ok, date} -> date
          _ -> nil
        end
      _ -> nil
    end

    if from_date != nil and to_date != nil do
      Date.diff(to_date, from_date)
    else
      0
    end
end

# Calculate Age from birthday
calculate_age = fn
  nil -> 0
  x -> ((Date.diff(Date.utc_today(), x)) / 365) |> floor
end

# Validator function to check if a param in the udf map is nil or empty
validate_udf_params = fn udf, param, val ->
  value = Map.get(udf, param, nil)
  if value not in [nil, ""] && value == val, do: true, else: false
end

# Helper function to get value and calculate score for each criterion
get_criterion_data = fn criterion_name, get_value_fn, score_fn ->
  value = get_value_fn.()
  score = score_fn.(value)
  input_display = if value == nil, do: "", else: to_string(value)
  remarks = if value == nil, do: "Value is Nil - Pls. check and capture value", else: ""

  # Color code the score based on value
  score_badge = cond do
    score == 10 -> ["badge-success", score]
    score >= 5 and score <= 9 -> ["badge-warning", score]
    score == 0 and value != nil -> ["badge-error", score]  # Show red badge for 0 score when value exists
    score == 0 and value == nil -> [""]  # No badge when value is nil
    true -> ["badge-error", score]  # Red badge for any other low scores
  end

  [criterion_name, input_display, score_badge, remarks]
end

# 1. RESIDENCE OWNERSHIP SCORING
residence_data = get_criterion_data.(
  "Residence owned by",
  fn ->
    case sole_proprietorships do
      [sp | _] -> (Map.get(sp, :sole_proprietorship_family_info) || %{}) |> Map.get(:accomodation_type, nil)
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "Applicant" -> 10
      "Co-Applicant" -> 10
      "Parents" -> 7
      "Siblings" -> 0
      "Relatives" -> 0
      _ -> 0
    end
  end
)

# 2. RESIDENCE OWNERSHIP PROOF SCORING
residence_proof_data = get_criterion_data.(
  "Residence ownership proof",
  fn -> "Available"  # Assuming available if residence is owned
  end,
  fn _value -> 10  # Always 10 for available
  end
)

# 3. FURNISHING SCORING
furnishing_data = get_criterion_data.(
  "Furnishing",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        Map.get(udf, "Furnishing**", nil)
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "Fully Furnished" -> 10
      "Semi Furnished" -> 5
      "Non Furnished" -> 2
      _ -> 0
    end
  end
)

# 4. VALUE OF RESIDENTIAL HOUSE SCORING
house_value_data = get_criterion_data.(
  "Value of residential house (land + building)",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        house_value_raw = Map.get(udf, "Value of residential house (land + building)**", nil)
        # Convert to integer if it's a string
        if house_value_raw do
          case house_value_raw do
            val when is_integer(val) -> val
            val when is_binary(val) ->
              case Integer.parse(val) do
                {int_val, _} -> int_val
                :error -> nil
              end
            _ -> nil
          end
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value > (loan_amount * 20) -> 10
      value >= (loan_amount * 10) and value <= (loan_amount * 20) -> 10
      value < (loan_amount * 10) and value > 0 -> 5
      true -> 0
    end
  end
)

# 5. BUSINESS PREMISES OWNERSHIP SCORING
business_premises_data = get_criterion_data.(
  "Business premises owned by",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details_list = Map.get(sp, :sole_proprietorship_verification_details, []) || []
        # Check all verification records for the field
        Enum.reduce_while(verification_details_list, nil, fn vd, _acc ->
          udf = Map.get(vd, :udfd, nil) || Map.get(vd, "udfd", nil) || %{}
          value = Map.get(udf, "Business premises owned by*", nil) ||
                  Map.get(udf, "Business Permises Owned by*", nil)
          if value != nil && value != "" do
            {:halt, value}
          else
            {:cont, nil}
          end
        end)
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "Applicant" -> 10
      "Co-Applicant" -> 10
      "Parents" -> 10
      "Siblings" -> 10
      "Relatives" -> 10
      "Rented" -> 7
      _ -> 0
    end
  end
)

# 6. DOCUMENTED BUSINESS VINTAGE SCORING
documented_vintage_data = get_criterion_data.(
  "Documented business vintage",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details_list = Map.get(sp, :sole_proprietorship_verification_details, []) || []
        # Check all verification records for the field
        value_str = Enum.reduce_while(verification_details_list, nil, fn vd, _acc ->
          udf = Map.get(vd, :udfd, nil) || Map.get(vd, "udfd", nil) || %{}
          value = Map.get(udf, "Business vintage as per documents (years)*", nil)
          if value != nil && value != "" do
            {:halt, value}
          else
            {:cont, nil}
          end
        end)
        # Convert to number
        case value_str do
          nil -> nil
          val when is_integer(val) -> val
          val when is_float(val) -> val
          val when is_binary(val) ->
            case Float.parse(val) do
              {num, _} -> num
              :error -> nil
            end
          _ -> nil
        end
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value > 5 -> 10
      value >= 2 and value <= 5 -> 5
      value < 2 and value > 0 -> 0
      true -> 0
    end
  end
)

# 7. VERIFIED BUSINESS VINTAGE SCORING
verified_vintage_data = get_criterion_data.(
  "Verified business vintage",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details_list = Map.get(sp, :sole_proprietorship_verification_details, []) || []
        # Check all verification records for the field
        value_str = Enum.reduce_while(verification_details_list, nil, fn vd, _acc ->
          udf = Map.get(vd, :udfd, nil) || Map.get(vd, "udfd", nil) || %{}
          value = Map.get(udf, "Business vintage as verified during PD (years)*", nil)
          if value != nil && value != "" do
            {:halt, value}
          else
            {:cont, nil}
          end
        end)
        # Convert to number
        case value_str do
          nil -> nil
          val when is_integer(val) -> val
          val when is_float(val) -> val
          val when is_binary(val) ->
            case Float.parse(val) do
              {num, _} -> num
              :error -> nil
            end
          _ -> nil
        end
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value > 5 -> 10
      value >= 2 and value <= 5 -> 5
      value < 2 and value > 0 -> 0
      true -> 0
    end
  end
)

# 8. NUMBER OF EARNING MEMBERS SCORING
earning_members_data = get_criterion_data.(
  "No of earning members in the family",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        (sp |> Map.get(:sole_proprietorship_family_info) || %{}) |> Map.get(:no_earning_members, nil)
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value > 2 -> 10
      value == 2 -> 5
      value == 1 -> 0
      true -> 0
    end
  end
)

# 9. NUMBER OF DEPENDENT MEMBERS SCORING
dependent_members_data = get_criterion_data.(
  "No of dependent members in the family",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        (sp |> Map.get(:sole_proprietorship_family_info) || %{}) |> Map.get(:no_of_dependents, nil)
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value <= 1 -> 10
      value >= 2 and value <= 3 -> 5
      value > 3 -> 0
      true -> 0
    end
  end
)

# 10. CO-APPLICANT BUSINESS INVOLVEMENT SCORING
coapplicant_business_data = get_criterion_data.(
  "Co-applicant involved in the business",
  fn ->
    case sole_proprietorships do
      sp_list when length(sp_list) > 1 ->
        coapplicant = Enum.find(sp_list, fn sp -> sp.applicant_type == "Co-Applicant" end)
        if coapplicant do
          relationship = Map.get(coapplicant, :relationship_with_applicant, "")
          case relationship do
            "Spouse" -> "Involved in the same business as applicant"
            "Father" -> "Have separate earning source"
            "Mother" -> "Have separate earning source"
            _ -> "Not working"
          end
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "Have separate earning source" -> 10
      "Involved in the same business as applicant" -> 10
      "Not working" -> 7
      _ -> 0
    end
  end
)

# 11. DISTANCE FROM BRANCH SCORING
distance_data = get_criterion_data.(
  "Distance from the branch",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        distance_value = Map.get(udf, "Distance from Branch**", nil)
        # Convert to integer if it's a string
        if distance_value do
          case distance_value do
            val when is_integer(val) -> val
            val when is_binary(val) ->
              case Integer.parse(val) do
                {int_val, _} -> int_val
                :error -> nil
              end
            _ -> nil
          end
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value <= 20 -> 10
      value > 20 and value <= 30 -> 5
      value > 30 -> 0
      true -> 0
    end
  end
)

# 12. POPULATION DENSITY / RESIDENTIAL LOCATION SCORING
population_density_data = get_criterion_data.(
  "Population density / Resi location",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        Map.get(udf, "Population density / Residential location**", nil)
      _ -> nil
    end
  end,
  fn value ->
    # Normalize: lowercase, trim, and collapse multiple spaces
    normalized = case value do
      nil -> ""
      val when is_binary(val) -> val |> String.trim() |> String.downcase() |> String.replace(~r/\s+/, " ")
      _ -> ""
    end
    cond do
      String.contains?(normalized, "high density") -> 10
      String.contains?(normalized, "within town") -> 10
      String.contains?(normalized, "less than 10 houses") -> 10
      String.contains?(normalized, "outskirts") -> 10
      String.contains?(normalized, "no other residence") -> 5
      String.contains?(normalized, "remote location") -> 5
      true -> 0
    end
  end
)

# 13. APPROACH ROAD SCORING
approach_road_data = get_criterion_data.(
  "Approach road",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        Map.get(udf, "Approach Road Type**", nil) || Map.get(udf, "Approach Road Type*", nil)
      _ -> nil
    end
  end,
  fn value ->
    # Normalize: lowercase, trim, and collapse multiple spaces
    normalized = case value do
      nil -> ""
      val when is_binary(val) -> val |> String.trim() |> String.downcase() |> String.replace(~r/\s+/, " ")
      _ -> ""
    end
    cond do
      String.contains?(normalized, "pukka") -> 10
      String.contains?(normalized, "pakka") -> 10
      String.contains?(normalized, "kachha") -> 10
      String.contains?(normalized, "kacha") -> 10
      String.contains?(normalized, "over 10 meter") -> 3
      String.contains?(normalized, "10 meter distance") -> 3
      true -> 0
    end
  end
)

# 14. AGRICULTURE LAND HOLDING SCORING (In Acres - Numeric input)
agriculture_land_data = get_criterion_data.(
  "Agriculture land holding in applicant / co-app name",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        value_raw = Map.get(udf, "Agriculture land holding**", nil)
        # Convert to number
        case value_raw do
          nil -> nil
          val when is_integer(val) -> val * 1.0
          val when is_float(val) -> val
          val when is_binary(val) ->
            cleaned = val |> String.replace(",", "") |> String.trim()
            case Float.parse(cleaned) do
              {num, _} -> num
              :error -> nil
            end
          _ -> nil
        end
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 7
      value >= 1 -> 10
      value > 0 and value < 1 -> 10
      value == 0 -> 7
      true -> 0
    end
  end
)

# 15. AREA OF LAND ON WHICH HOUSE IS BUILT SCORING (Sq Ft - Numeric input)
land_area_data = get_criterion_data.(
  "Area of land on which the house is built",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        value_raw = Map.get(udf, "Area of land on which the house is built**", nil)
        # Convert to number and return as integer for proper display
        case value_raw do
          nil -> nil
          val when is_integer(val) -> val
          val when is_float(val) -> trunc(val)
          val when is_binary(val) ->
            cleaned = val |> String.replace(",", "") |> String.trim()
            case Float.parse(cleaned) do
              {num, _} -> trunc(num)
              :error -> nil
            end
          _ -> nil
        end
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value > 5000 -> 10
      value >= 1500 and value <= 5000 -> 5
      value < 1500 -> 0
      true -> 0
    end
  end
)

# 16. CONSTRUCTED AREA OF THE HOUSE SCORING (Sq Ft - Numeric input)
constructed_area_data = get_criterion_data.(
  "Constructed Area of the house",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        value_raw = Map.get(udf, "Constructed Area of House**", nil)
        # Convert to number and return as integer for proper display
        case value_raw do
          nil -> nil
          val when is_integer(val) -> val
          val when is_float(val) -> trunc(val)
          val when is_binary(val) ->
            cleaned = val |> String.replace(",", "") |> String.trim()
            case Float.parse(cleaned) do
              {num, _} -> trunc(num)
              :error -> nil
            end
          _ -> nil
        end
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value > 1500 -> 10
      value >= 500 and value <= 1500 -> 5
      value < 500 -> 0
      true -> 0
    end
  end
)

# 17. RESIDENTIAL BUILDING TYPE SCORING
residential_built_data = get_criterion_data.(
  "Resi built",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        Map.get(udf, "Resi Built**", nil)
      _ -> nil
    end
  end,
  fn value ->
    # Normalize value: lowercase, trim, and normalize spaces
    normalized = case value do
      nil -> ""
      val when is_binary(val) ->
        val
        |> String.trim()
        |> String.downcase()
        |> String.replace(~r/\s+/, " ")
      _ -> to_string(value) |> String.trim() |> String.downcase() |> String.replace(~r/\s+/, " ")
    end

    cond do
      String.contains?(normalized, "pucca walls and ceiling") -> 10
      String.contains?(normalized, "pucca walls with tin shed") or String.contains?(normalized, "tiles ceiling") -> 10
      String.contains?(normalized, "kachha") -> 5
      true -> 0
    end
  end
)

# 18. AGE OF MAIN EARNING MEMBER SCORING
age_data = get_criterion_data.(
  "Age of main earning member / applicant",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        dob = Map.get(sp, :dob, nil)
        if dob, do: calculate_age.(dob), else: nil
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value >= 30 and value <= 45 -> 10
      (value >= 25 and value < 30) or (value > 45 and value <= 55) -> 10
      value > 0 -> 5
      true -> 0
    end
  end
)

# 19. EDUCATION OF MAIN EARNING MEMBER SCORING
education_data = get_criterion_data.(
  "Education of main earning member / applicant",
  fn ->
    case sole_proprietorships do
      [sp | _] -> Map.get(sp, :educational_qualification, nil)
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "Graduate" -> 10
      "High school" -> 10
      "Primary School" -> 5
      _ -> 0
    end
  end
)

# 20. VALUE OF LAND/PROPERTY PURCHASED IN LAST 5 YEARS SCORING
property_purchased_data = get_criterion_data.(
  "Value of land / property purchased in last 5 years",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        property_value_raw = Map.get(udf, "Value of Land/Property purchased in last 5 years**", nil)
        # Convert to integer if it's a string
        if property_value_raw do
          case property_value_raw do
            val when is_integer(val) -> val
            val when is_binary(val) ->
              case Integer.parse(val) do
                {int_val, _} -> int_val
                :error -> nil
              end
            _ -> nil
          end
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value > 30_00_000 -> 10  # 30 lakhs
      value >= 5_00_000 and value <= 30_00_000 -> 10  # 5-30 lakhs
      value > 0 and value < 5_00_000 -> 5  # 0-5 lakhs
      true -> 0
    end
  end
)

# 21. VALUE OF GOLD PURCHASED IN LAST 5 YEARS SCORING
gold_purchased_data = get_criterion_data.(
  "Value of gold purchased in last 5 years",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        gold_value_raw = Map.get(udf, "Value of Gold Purchased in last 5 years**", nil)
        # Convert to integer if it's a string
        if gold_value_raw do
          case gold_value_raw do
            val when is_integer(val) -> val
            val when is_binary(val) ->
              case Integer.parse(val) do
                {int_val, _} -> int_val
                :error -> nil
              end
            _ -> nil
          end
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    cond do
      value == nil -> 0
      value > 10_00_000 -> 10  # 10 lakhs
      value >= 2_00_000 and value <= 10_00_000 -> 5  # 2-10 lakhs
      value > 0 and value < 2_00_000 -> 0  # 0-2 lakhs
      true -> 0
    end
  end
)

# 22. VEHICLE OWNERSHIP SCORING
vehicle_data = get_criterion_data.(
  "Vehicle ownership",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        verification_details = sp |> Map.get(:sole_proprietorship_verification_details, []) |> List.first() || %{}
        udf = Map.get(verification_details, :udfd, %{})
        Map.get(udf, "Vehicle ownership**", nil)
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "Car" -> 10
      "Tractor" -> 10
      "Commercial Vehicle" -> 10
      "Two Wheeler" -> 5
      "No Vehicle" -> 0
      _ -> 0
    end
  end
)

# Calculate total score and max possible score
all_data = [
  residence_data,
  residence_proof_data,
  furnishing_data,
  house_value_data,
  business_premises_data,
  documented_vintage_data,
  verified_vintage_data,
  earning_members_data,
  dependent_members_data,
  coapplicant_business_data,
  distance_data,
  population_density_data,
  approach_road_data,
  agriculture_land_data,
  land_area_data,
  constructed_area_data,
  residential_built_data,
  age_data,
  education_data,
  property_purchased_data,
  gold_purchased_data,
  vehicle_data
]

total_score = all_data |> Enum.map(fn [_, _, score_badge, _] ->
  case score_badge do
    [score] when is_integer(score) -> score
    [_, score] when is_integer(score) -> score
    [""] -> 0  # Empty badge means 0 score
    _ -> 0
  end
end) |> Enum.sum()
max_possible_score = length(all_data) * 10
score_percentage = if max_possible_score > 0, do: (total_score / max_possible_score) * 100, else: 0

# Determine eligibility and color coding based on score
{eligibility_status, score_badge} = cond do
  score_percentage >= 75 -> {["badge-success", "Pass"], ["badge-success", "#{Float.round(score_percentage, 2)}%"]}
  score_percentage >= 50 -> {["badge-warning", "Deviation"], ["badge-warning", "#{Float.round(score_percentage, 2)}%"]}
  true -> {["badge-error", "Failed"], ["badge-error", "#{Float.round(score_percentage, 2)}%"]}
end

# Create the demographics summary table exactly like the image
demographics_summary = all_data

# Add summary rows with color coding
summary_rows = [
  #["TOTAL", "", total_score, ""],
  ["SCORE PERCENTAGE", "", score_badge, ""],
  ["ELIGIBILITY STATUS", eligibility_status, "", ""]
]

# Combine all rows
demographics_headers = ["Criteria", "Input Value", "Score", "Remarks/Next step of action"]
final_demographics_table = [demographics_headers | demographics_summary ++ summary_rows]

# Note: Eligible Loan Amount calculation happens after all dependencies are calculated (after line 3720)
# The summaries are added in the Summary section at the end of the file

# Add overall eligibility check with color coding
info = case score_percentage do
  score when score >= 75 -> check(info, "BRE SCORING", :passed)
  score when score >= 50 -> check(info, "BRE SCORING", :warning)
  _ -> check(info, "BRE SCORING", :failed)
end

######################################################################
#                        BUREAU FAIL IF SECTION                     #
######################################################################

# Helper function for bureau fail conditions
get_bureau_fail_data = fn criterion_name, get_value_fn, fail_condition_fn ->
  value = get_value_fn.()
  is_fail = fail_condition_fn.(value)

  # Handle input display with better nil handling
  input_display = case value do
    nil -> "Field value is empty"
    "" -> "Field value is empty"
    val when is_binary(val) ->
      if String.trim(val) == "" do
        "Field value is empty"
      else
        to_string(val)
      end
    val -> to_string(val)
  end

  # Handle remarks based on value status
  remarks = case value do
    nil -> "Field value is empty - Please check and capture value"
    "" -> "Field value is empty - Please check and capture value"
    val when is_binary(val) ->
      if String.trim(val) == "" do
        "Field value is empty - Please check and capture value"
      else
        ""
      end
    _ -> ""
  end

  # Color code based on fail condition
  fail_badge = if is_fail do
    ["badge-error", "FAIL"]
  else
    ["badge-success", "PASS"]
  end

  [criterion_name, input_display, fail_badge, remarks]
end

# 1. APPLICANT SCORE CHECK (< 680 and > 299)
applicant_score_fail_data = get_bureau_fail_data.(
  "Applicant Score",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        if credit_info_list && length(credit_info_list) > 0 do
          credit_info = List.first(credit_info_list)
          Map.get(credit_info, :credit_score, nil)
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      score when is_integer(score) -> score < 680 and score > 299
      _ -> false
    end
  end
)

# 2. CO-APPLICANT SCORE CHECK (< 660 and > 299)
coapplicant_score_fail_data = get_bureau_fail_data.(
  "Co-Applicant Score",
  fn ->
    case sole_proprietorships do
      sp_list when length(sp_list) > 1 ->
        coapplicant = Enum.find(sp_list, fn sp -> sp.applicant_type == "Co-Applicant" end)
        if coapplicant do
          credit_info_list = Map.get(coapplicant, :sole_proprietorship_credit_info, nil)
          if credit_info_list && length(credit_info_list) > 0 do
            credit_info = List.first(credit_info_list)
            Map.get(credit_info, :credit_score, nil)
          else
            nil
          end
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    # Check if co-applicant exists
    has_coapplicant = case sole_proprietorships do
      sp_list when length(sp_list) > 1 ->
        coapplicant = Enum.find(sp_list, fn sp -> sp.applicant_type == "Co-Applicant" end)
        coapplicant != nil
      _ -> false
    end

    case value do
      nil when has_coapplicant -> true  # Co-applicant exists but bureau info missing = FAIL
      nil -> true  # No co-applicant = FAIL
      score when is_integer(score) -> score < 660 and score > 299
      _ -> false
    end
  end
)

# 3. WRITE OFF / SETTLED STATUS CHECK (in L36M)
writeoff_settled_fail_data = get_bureau_fail_data.(
  "Write Off / Settled Status",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        # Check if credit info exists - if not, return nil to indicate missing bureau info
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        if credit_info_list == nil or (is_list(credit_info_list) and length(credit_info_list) == 0) do
          nil
        else
          # Check both direct existing loans and credit info existing loans
          direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
          credit_info = List.first(credit_info_list)
          credit_loans = Map.get(credit_info, :sole_proprietorship_existing_loans, [])
          all_loans = direct_loans ++ credit_loans

          if length(all_loans) > 0 do
            # Check if any loan has write off or settled status in last 36 months
            has_writeoff_settled = all_loans |> Enum.any?(fn loan ->
              loan_status = Map.get(loan, :loan_status, "")
              loan_closed_date = Map.get(loan, :loan_closed_date, nil)

              if loan_status in ["Written Off", "Settled"] && loan_closed_date do
                # Check if closed within last 36 months
                closed_date = case loan_closed_date do
                  %Date{} = date -> date
                  date_str when is_binary(date_str) ->
                    case Date.from_iso8601(date_str) do
                      {:ok, date} -> date
                      _ -> nil
                    end
                  _ -> nil
                end
                if closed_date do
                  today = Date.utc_today()
                  Date.diff(today, closed_date) <= 1095  # 36 months = 1095 days
                else
                  false
                end
              else
                false
              end
            end)

            if has_writeoff_settled do
              "Write Off / Settled found in L36M"
            else
              "No Write Off / Settled in L36M"
            end
          else
            "No existing loans"
          end
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      "Write Off / Settled found in L36M" -> true
      _ -> false
    end
  end
)

# 4. SUIT FILED STATUS CHECK (in live loan)
suit_filed_fail_data = get_bureau_fail_data.(
  "Suit Filed Status",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        # Check if credit info exists - if not, return nil to indicate missing bureau info
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        if credit_info_list == nil or (is_list(credit_info_list) and length(credit_info_list) == 0) do
          nil
        else
          # Check both direct existing loans and credit info existing loans
          direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
          credit_info = List.first(credit_info_list)
          credit_loans = Map.get(credit_info, :sole_proprietorship_existing_loans, [])
          all_loans = direct_loans ++ credit_loans

          if length(all_loans) > 0 do
            # Check if any live loan has suit filed status
            has_suit_filed = all_loans |> Enum.any?(fn loan ->
              loan_status = Map.get(loan, :loan_status, "")
              loan_status == "Suit Filed"
            end)

            if has_suit_filed do
              "Suit Filed found in live loan"
            else
              "No Suit Filed in live loans"
            end
          else
            "No existing loans"
          end
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      "Suit Filed found in live loan" -> true
      _ -> false
    end
  end
)

# 5. DPD 30+ CHECK (in L6M except gold loan)
dpd_30plus_fail_data = get_bureau_fail_data.(
  "DPD 30+ in L6M",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        # Check if credit info exists - if not, return nil to indicate missing bureau info
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        if credit_info_list == nil or (is_list(credit_info_list) and length(credit_info_list) == 0) do
          nil
        else
          # Check both direct existing loans and credit info existing loans
          direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
          credit_info = List.first(credit_info_list)
          credit_loans = Map.get(credit_info, :sole_proprietorship_existing_loans, [])
          all_loans = direct_loans ++ credit_loans

          if length(all_loans) > 0 do
            # Check if any non-gold loan has DPD >= 30 in last 6 months
            has_high_dpd = all_loans |> Enum.any?(fn loan ->
              loan_type = Map.get(loan, :loan_type, "")
              udf = Map.get(loan, :udfd, %{})

              # Skip gold loans
              if loan_type != "Gold Loan" do
                dpd_days = case Map.get(udf, "DPD days*", nil) do
                  nil -> 0
                  "" -> 0
                  val when is_binary(val) ->
                    case Integer.parse(val) do
                      {int_val, _} -> int_val
                      :error -> 0
                    end
                  val when is_integer(val) -> val
                  _ -> 0
                end
                dpd_days >= 30
              else
                false
              end
            end)

            if has_high_dpd do
              "DPD 30+ found in L6M (non-gold loans)"
            else
              "No DPD 30+ in L6M (non-gold loans)"
            end
          else
            "No existing loans"
          end
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      "DPD 30+ found in L6M (non-gold loans)" -> true
      _ -> false
    end
  end
)

# 6. OVERDUE >= 5000 CHECK (at present except gold loan)
overdue_5000_fail_data = get_bureau_fail_data.(
  "Overdue >= 5000 Rs",
  fn ->
    # Helper function to extract overdue amount from a loan (same as in overdue amount calculation)
    extract_overdue_amount = fn loan ->
      # First try to get overdue from core field (Money type - stored in paise)
      overdue = Map.get(loan, :overdue, nil)

      overdue_value = case overdue do
        nil -> nil
        val when is_integer(val) ->
          # Money type stores in paise, convert to rupees
          trunc(val / 100)
        val when is_float(val) ->
          # Money type stores in paise, convert to rupees
          trunc(val / 100)
        %Decimal{} = dec ->
          # Money type stores in paise (Decimal), convert to rupees
          Decimal.div(dec, Decimal.new("100"))
          |> Decimal.to_float()
          |> trunc()
        struct when is_map(struct) ->
          # Try to extract amount from map/Money struct
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil) ||
                      Map.get(struct, :value, nil) ||
                      Map.get(struct, "value", nil)

          case amount_val do
            nil -> nil
            amt when is_integer(amt) ->
              trunc(amt / 100)
            amt when is_float(amt) ->
              trunc(amt / 100)
            amt when is_binary(amt) ->
              case Integer.parse(amt) do
                {int_val, _} -> trunc(int_val / 100)
                :error -> nil
              end
            %Decimal{} = dec_amt ->
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> nil
          end
      end

      # If not found in core field, check UDF field "Overdue" (not "Overdue amount*")
      if overdue_value == nil do
        udf = Map.get(loan, :udfd, %{})
        if udf do
          udf_overdue = Map.get(udf, "Overdue", nil) ||
                       Map.get(udf, "Overdue*", nil) ||
                       Map.get(udf, "overdue", nil) ||
                       Map.get(udf, "Overdue amount*", nil)
          case udf_overdue do
            nil -> 0
            "" -> 0
            val when is_binary(val) ->
              case Integer.parse(val) do
                {int_val, _} -> int_val
                :error -> 0
              end
            val when is_integer(val) -> val
            val when is_float(val) -> round(val)
            struct when is_map(struct) ->
              amount_val = Map.get(struct, :amount, nil) ||
                          Map.get(struct, "amount", nil)
              case amount_val do
                nil -> 0
                amt when is_integer(amt) -> trunc(amt / 100)
                amt when is_float(amt) -> trunc(amt / 100)
                _ -> 0
              end
            _ -> 0
          end
        else
          0
        end
      else
        overdue_value
      end
    end

    # Helper function to get all loans from a sole_proprietorship
    get_all_loans = fn sp ->
      direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
      credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)

      credit_loans = if credit_info_list && length(credit_info_list) > 0 do
        credit_info = List.first(credit_info_list)
        Map.get(credit_info, :sole_proprietorship_existing_loans, [])
      else
        []
      end

      direct_loans ++ credit_loans
    end

    # Get all loans from all sole_proprietorships (applicant and all co-applicants)
    all_loans = case sole_proprietorships do
      sp_list when is_list(sp_list) and length(sp_list) > 0 ->
        sp_list
        |> Enum.flat_map(fn sp ->
          get_all_loans.(sp)
        end)
      _ -> []
    end

    if length(all_loans) > 0 do
      # Check if any non-gold loan has overdue >= 5000
      has_high_overdue = all_loans |> Enum.any?(fn loan ->
        loan_type = Map.get(loan, :loan_type, "")

        # Skip gold loans
        if loan_type != "Gold Loan" do
          overdue_amount = extract_overdue_amount.(loan)
          overdue_amount >= 5000
        else
          false
        end
      end)

      if has_high_overdue do
        "Overdue >= 5000 found (non-gold loans)"
      else
        "No overdue >= 5000 (non-gold loans)"
      end
    else
      "No existing loans"
    end
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      "Overdue >= 5000 found (non-gold loans)" -> true
      _ -> false
    end
  end
)

# Create bureau fail summary table
bureau_fail_all_data = [
  applicant_score_fail_data,
  coapplicant_score_fail_data,
  writeoff_settled_fail_data,
  suit_filed_fail_data,
  dpd_30plus_fail_data,
  overdue_5000_fail_data
]

bureau_fail_headers = ["Criteria", "Input Value", "Status", "Remarks/Next step of action"]
final_bureau_fail_table = [bureau_fail_headers | bureau_fail_all_data]

# Bureau fail summary will be added in the Summary section at the end

######################################################################
#                        BUREAU SUMMARY SECTION                     #
######################################################################

# Initialize bureau scoring variables
bureau_total_score = 0
bureau_max_score = 0
bureau_summary = []

# Helper function for bureau scoring
get_bureau_criterion_data = fn criterion_name, get_value_fn, score_fn ->
  value = get_value_fn.()
  score = score_fn.(value)
  input_display = if value == nil, do: "", else: to_string(value)
  remarks = if value == nil, do: "Value is Nil - Pls. check and capture value", else: ""

  # Color code the score based on Bureau logic: 0+ = Green, Negative = Red
  score_badge = cond do
    score >= 0 and value != nil -> ["badge-success", score]  # 0 and above = Green
    score >= 0 and value == nil -> [""]  # No badge when value is nil
    score < 0 -> ["badge-error", score]  # Negative scores = Red
    true -> ["badge-error", score]
  end

  [criterion_name, input_display, score_badge, remarks]
end

# 1. NTC STATUS SCORING (Rules 1-4)
# Applicant NTC Status - Check credit score to determine NTC status
applicant_ntc_data = get_bureau_criterion_data.(
  "Applicant NTC Status",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        if credit_info_list && length(credit_info_list) > 0 do
          credit_info = List.first(credit_info_list)
          credit_score = Map.get(credit_info, :credit_score, nil)
          case credit_score do
            -1 -> "NTC"  # Credit score -1 means NTC
            _ when is_integer(credit_score) and credit_score > 0 -> "Non-NTC"  # Valid credit score means Non-NTC
            _ -> nil  # No credit score available
          end
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "NTC" -> 0  # No past records
      "Non-NTC" -> 5  # Has live loans
      _ -> 0
    end
  end
)

# Co-applicant NTC Status
coapplicant_ntc_data = get_bureau_criterion_data.(
  "Co-applicant NTC Status",
  fn ->
    case sole_proprietorships do
      sp_list when length(sp_list) > 1 ->
        coapplicant = Enum.find(sp_list, fn sp -> sp.applicant_type == "Co-Applicant" end)
        if coapplicant do
          credit_info_list = Map.get(coapplicant, :sole_proprietorship_credit_info, nil)
          if credit_info_list && length(credit_info_list) > 0 do
            credit_info = List.first(credit_info_list)
            credit_score = Map.get(credit_info, :credit_score, nil)
            case credit_score do
              -1 -> "NTC"  # Credit score -1 means NTC
              _ when is_integer(credit_score) and credit_score > 0 -> "Non-NTC"  # Valid credit score means Non-NTC
              _ -> nil  # No credit score available
            end
          else
            nil
          end
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "NTC" -> 0  # No past records
      "Non-NTC" -> 5  # Has live loans
      _ -> 0
    end
  end
)

# 2. GOLD LOAN SCORING
gold_loan_data = get_bureau_criterion_data.(
  "Gold Loan History",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        existing_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
        gold_loans = Enum.filter(existing_loans, fn loan ->
          Map.get(loan, :loan_type, "") == "Gold Loan"
        end)

        if length(gold_loans) > 0 do
          dpd_values = gold_loans
          |> Enum.map(fn loan ->
            udf = Map.get(loan, :udfd, %{})
            if udf do
              case Map.get(udf, "DPD days*", nil) do
                nil -> 0
                dpd -> dpd
              end
            else
              0
            end
          end)
          |> Enum.filter(&is_number/1)

          if length(dpd_values) > 0 do
            Enum.max(dpd_values)
          else
            0
          end
        else
          0  # No gold loans means 0 DPD (good)
        end
      _ -> 0  # No sole proprietorships means 0 DPD
    end
  end,
  fn value ->
    case value do
      val when val >= 0 and val <= 90 -> -5
      val when val > 90 -> -10
      _ -> 0
    end
  end
)

# 3. MAX DPD SCORING (Last 6 Months)
max_dpd_data = get_bureau_criterion_data.(
  "Max DPD (Last 6M)",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        if credit_info_list && length(credit_info_list) > 0 do
          credit_info = List.first(credit_info_list)
          udf = Map.get(credit_info, :udfd, %{})
          if udf do
            case Map.get(udf, "Max DPD in last 6 months*", nil) do
              nil -> 0
              "" -> 0
              val when is_binary(val) ->
                case Integer.parse(val) do
                  {int_val, _} -> int_val
                  :error -> 0
                end
              val when is_integer(val) -> val
              val when is_float(val) -> round(val)
              _ -> 0
            end
          else
            0
          end
        else
          0
        end
      _ -> 0
    end
  end,
  fn value ->
    case value do
      nil -> 0
      val when is_integer(val) and val > 0 and val <= 2000 -> -5
      val when is_integer(val) and val > 2000 -> -10
      _ -> 0
    end
  end
)

# 4. OVERDUE AMOUNT SCORING
overdue_data = get_bureau_criterion_data.(
  "Overdue Amount",
  fn ->
    # Helper function to extract overdue amount from a loan
    extract_overdue_amount = fn loan ->
      # First try to get overdue from core field (Money type - stored in paise)
      overdue = Map.get(loan, :overdue, nil)

      overdue_value = case overdue do
        nil -> nil
        val when is_integer(val) ->
          # Money type stores in paise, convert to rupees
          trunc(val / 100)
        val when is_float(val) ->
          # Money type stores in paise, convert to rupees
          trunc(val / 100)
        %Decimal{} = dec ->
          # Money type stores in paise (Decimal), convert to rupees
          Decimal.div(dec, Decimal.new("100"))
          |> Decimal.to_float()
          |> trunc()
        struct when is_map(struct) ->
          # Try to extract amount from map/Money struct
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil) ||
                      Map.get(struct, :value, nil) ||
                      Map.get(struct, "value", nil)

          case amount_val do
            nil -> nil
            amt when is_integer(amt) ->
              # Money type stores in paise, convert to rupees
              trunc(amt / 100)
            amt when is_float(amt) ->
              # Money type stores in paise, convert to rupees
              trunc(amt / 100)
            amt when is_binary(amt) ->
              case Integer.parse(amt) do
                {int_val, _} -> trunc(int_val / 100)
                :error -> nil
              end
            %Decimal{} = dec_amt ->
              # Money type stores in paise (Decimal), convert to rupees
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> nil
          end
      end

      # If not found in core field, check UDF field "Overdue" (not "Overdue amount*")
      if overdue_value == nil do
        udf = Map.get(loan, :udfd, %{})
        if udf do
          # Check for "Overdue" field in UDF
          udf_overdue = Map.get(udf, "Overdue", nil) ||
                       Map.get(udf, "Overdue*", nil) ||
                       Map.get(udf, "overdue", nil)
          case udf_overdue do
            nil -> 0
            "" -> 0
            val when is_binary(val) ->
              case Integer.parse(val) do
                {int_val, _} -> int_val
                :error -> 0
              end
            val when is_integer(val) -> val
            val when is_float(val) -> round(val)
            # Handle Money struct in UDF (stored in paise, convert to rupees)
            struct when is_map(struct) ->
              amount_val = Map.get(struct, :amount, nil) ||
                          Map.get(struct, "amount", nil)
              case amount_val do
                nil -> 0
                amt when is_integer(amt) -> trunc(amt / 100)
                amt when is_float(amt) -> trunc(amt / 100)
                _ -> 0
              end
            _ -> 0
          end
        else
          0
        end
      else
        overdue_value
      end
    end

    # Helper function to get all loans from a sole_proprietorship
    get_all_loans = fn sp ->
      direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
      credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)

      credit_loans = if credit_info_list && length(credit_info_list) > 0 do
        credit_info = List.first(credit_info_list)
        Map.get(credit_info, :sole_proprietorship_existing_loans, [])
      else
        []
      end

      direct_loans ++ credit_loans
    end

    # Get all loans from all sole_proprietorships (applicant and all co-applicants)
    all_loans = case sole_proprietorships do
      sp_list when is_list(sp_list) and length(sp_list) > 0 ->
        # Get loans from all sole_proprietorships (both applicant and co-applicants)
        sp_list
        |> Enum.flat_map(fn sp ->
          get_all_loans.(sp)
        end)
      _ -> []
    end

    # Filter for active loans only and extract overdue amounts
    active_overdue_amounts = all_loans
    |> Enum.filter(fn loan ->
      loan_status = Map.get(loan, :loan_status, "")
      loan_status == "Active"
    end)
    |> Enum.map(extract_overdue_amount)
    |> Enum.filter(fn val -> is_number(val) and val >= 0 end)

    # Sum all overdue amounts from active loans
    total_overdue = if length(active_overdue_amounts) > 0 do
      Enum.sum(active_overdue_amounts)
    else
      0
    end

    total_overdue
  end,
  fn value ->
    case value do
      val when is_integer(val) and val >= 1 and val <= 2000 -> -5
      val when is_integer(val) and val > 2000 -> -10
      _ -> 0
    end
  end
)

# 5. HOME LOAN >= 5 LAKHS SCORING
home_loan_5l_data = get_bureau_criterion_data.(
  "Home Loan >= 5 Lakhs",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        # Check both direct existing loans and credit info existing loans
        direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)

        credit_loans = if credit_info_list && length(credit_info_list) > 0 do
          credit_info = List.first(credit_info_list)
          Map.get(credit_info, :sole_proprietorship_existing_loans, [])
        else
          []
        end

        all_loans = direct_loans ++ credit_loans

        # Helper function to extract loan amount from Money type (in paise)
        extract_loan_amount = fn loan ->
          loan_amount = Map.get(loan, :loan_amount, nil)

          case loan_amount do
            nil -> 0
            val when is_integer(val) ->
              # Money type stores in paise, convert to rupees
              trunc(val / 100)
            val when is_float(val) ->
              # Money type stores in paise, convert to rupees
              trunc(val / 100)
            %Decimal{} = dec ->
              # Money type stores in paise (Decimal), convert to rupees
              Decimal.div(dec, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            struct when is_map(struct) ->
              # Try to extract amount from Money struct
              amount_val = Map.get(struct, :amount, nil) ||
                          Map.get(struct, "amount", nil)

              case amount_val do
                nil -> 0
                amt when is_integer(amt) ->
                  # Money type stores in paise, convert to rupees
                  trunc(amt / 100)
                amt when is_float(amt) ->
                  # Money type stores in paise, convert to rupees
                  trunc(amt / 100)
                %Decimal{} = dec_amt ->
                  # Money type stores in paise (Decimal), convert to rupees
                  Decimal.div(dec_amt, Decimal.new("100"))
                  |> Decimal.to_float()
                  |> trunc()
                _ -> 0
              end
            _ -> 0
          end
        end

        home_loans_5l = Enum.filter(all_loans, fn loan ->
          loan_type = Map.get(loan, :loan_type, "")
          loan_amount_rupees = extract_loan_amount.(loan)
          # Check if loan type matches and amount is >= 5 lakhs (500,000 rupees)
          loan_type in ["Home Loan", "Loan Against Property"] && loan_amount_rupees >= 500000
        end)

        if length(home_loans_5l) > 0 do
          active_loans = Enum.filter(home_loans_5l, fn loan ->
            Map.get(loan, :loan_status, "") == "Active"
          end)

          if length(active_loans) > 0 do
            "live"
          else
            current_date = Date.utc_today()
            five_years_ago = Date.add(current_date, -5 * 365)

            recent_closed = Enum.any?(home_loans_5l, fn loan ->
              udf = Map.get(loan, :udfd, %{})
              if udf do
                case Map.get(udf, "Loan closed date*", nil) do
                  nil -> false
                  %Date{} = closed_date -> Date.compare(closed_date, five_years_ago) == :gt
                  closed_date_str when is_binary(closed_date_str) ->
                    case Date.from_iso8601(closed_date_str) do
                      {:ok, closed_date} -> Date.compare(closed_date, five_years_ago) == :gt
                      _ -> false
                    end
                  _ -> false
                end
              else
                false
              end
            end)

            if recent_closed do
              "closed_last_5_years"
            else
              "no_loan_or_closed_before_5_years"
            end
          end
        else
          "no_loan_or_closed_before_5_years"
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "live" -> 10
      "closed_last_5_years" -> 5
      "no_loan_or_closed_before_5_years" -> 0
      _ -> 0
    end
  end
)

# 6. HOME LOAN < 5 LAKHS SCORING
home_loan_less_5l_data = get_bureau_criterion_data.(
  "Home Loan < 5 Lakhs",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        # Check both direct existing loans and credit info existing loans
        direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)

        credit_loans = if credit_info_list && length(credit_info_list) > 0 do
          credit_info = List.first(credit_info_list)
          Map.get(credit_info, :sole_proprietorship_existing_loans, [])
        else
          []
        end

        all_loans = direct_loans ++ credit_loans

        # Helper function to extract loan amount from Money type (in paise)
        extract_loan_amount = fn loan ->
          loan_amount = Map.get(loan, :loan_amount, nil)

          case loan_amount do
            nil -> 0
            val when is_integer(val) ->
              # Money type stores in paise, convert to rupees
              trunc(val / 100)
            val when is_float(val) ->
              # Money type stores in paise, convert to rupees
              trunc(val / 100)
            %Decimal{} = dec ->
              # Money type stores in paise (Decimal), convert to rupees
              Decimal.div(dec, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            struct when is_map(struct) ->
              # Try to extract amount from Money struct
              amount_val = Map.get(struct, :amount, nil) ||
                          Map.get(struct, "amount", nil)

              case amount_val do
                nil -> 0
                amt when is_integer(amt) ->
                  # Money type stores in paise, convert to rupees
                  trunc(amt / 100)
                amt when is_float(amt) ->
                  # Money type stores in paise, convert to rupees
                  trunc(amt / 100)
                %Decimal{} = dec_amt ->
                  # Money type stores in paise (Decimal), convert to rupees
                  Decimal.div(dec_amt, Decimal.new("100"))
                  |> Decimal.to_float()
                  |> trunc()
                _ -> 0
              end
            _ -> 0
          end
        end

        home_loans_less_5l = Enum.filter(all_loans, fn loan ->
          loan_type = Map.get(loan, :loan_type, "")
          loan_amount_rupees = extract_loan_amount.(loan)
          # Check if loan type matches and amount is < 5 lakhs (500,000 rupees)
          loan_type in ["Home Loan", "Loan Against Property"] && loan_amount_rupees > 0 && loan_amount_rupees < 500000
        end)

        if length(home_loans_less_5l) > 0 do
          active_loans = Enum.filter(home_loans_less_5l, fn loan ->
            Map.get(loan, :loan_status, "") == "Active"
          end)

          if length(active_loans) > 0 do
            "live"
          else
            current_date = Date.utc_today()
            five_years_ago = Date.add(current_date, -5 * 365)

            recent_closed = Enum.any?(home_loans_less_5l, fn loan ->
              udf = Map.get(loan, :udfd, %{})
              if udf do
                case Map.get(udf, "Loan closed date*", nil) do
                  nil -> false
                  %Date{} = closed_date -> Date.compare(closed_date, five_years_ago) == :gt
                  closed_date_str when is_binary(closed_date_str) ->
                    case Date.from_iso8601(closed_date_str) do
                      {:ok, closed_date} -> Date.compare(closed_date, five_years_ago) == :gt
                      _ -> false
                    end
                  _ -> false
                end
              else
                false
              end
            end)

            if recent_closed do
              "closed_last_5_years"
            else
              "no_loan_or_closed_before_5_years"
            end
          end
        else
          "no_loan_or_closed_before_5_years"
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "live" -> 10
      "closed_last_5_years" -> 5
      "no_loan_or_closed_before_5_years" -> 0
      _ -> 0
    end
  end
)

# 7. UNSECURED LOAN >= 1 LAKHS SCORING
unsecured_loan_1l_data = get_bureau_criterion_data.(
  "Unsecured Loan >= 1 Lakh",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        existing_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
        unsecured_loans_1l = Enum.filter(existing_loans, fn loan ->
          loan_type = Map.get(loan, :loan_type, "")
          loan_amount = Map.get(loan, :loan_amount, 0)
          loan_type in ["Personal Loan", "Business Loan"] && loan_amount >= 100000
        end)

        if length(unsecured_loans_1l) > 0 do
          active_loans = Enum.filter(unsecured_loans_1l, fn loan ->
            Map.get(loan, :loan_status, "") == "Active"
          end)

          if length(active_loans) > 0 do
            "live"
          else
            current_date = Date.utc_today()
            five_years_ago = Date.add(current_date, -5 * 365)

            recent_closed = Enum.any?(unsecured_loans_1l, fn loan ->
              udf = Map.get(loan, :udfd, %{})
              if udf do
                case Map.get(udf, "Loan closed date*", nil) do
                  nil -> false
                  %Date{} = closed_date -> Date.compare(closed_date, five_years_ago) == :gt
                  closed_date_str when is_binary(closed_date_str) ->
                    case Date.from_iso8601(closed_date_str) do
                      {:ok, closed_date} -> Date.compare(closed_date, five_years_ago) == :gt
                      _ -> false
                    end
                  _ -> false
                end
              else
                false
              end
            end)

            if recent_closed do
              "closed_last_5_years"
            else
              "no_loan_or_closed_before_5_years"
            end
          end
        else
          "no_loan_or_closed_before_5_years"
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "live" -> 10
      "closed_last_5_years" -> 5
      "no_loan_or_closed_before_5_years" -> 0
      _ -> 0
    end
  end
)

# 8. UNSECURED LOAN < 1 LAKHS SCORING
unsecured_loan_less_1l_data = get_bureau_criterion_data.(
  "Unsecured Loan < 1 Lakh",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        existing_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
        unsecured_loans_less_1l = Enum.filter(existing_loans, fn loan ->
          loan_type = Map.get(loan, :loan_type, "")
          loan_amount = Map.get(loan, :loan_amount, 0)
          loan_type in ["Personal Loan", "Business Loan"] && loan_amount < 100000
        end)

        if length(unsecured_loans_less_1l) > 0 do
          active_loans = Enum.filter(unsecured_loans_less_1l, fn loan ->
            Map.get(loan, :loan_status, "") == "Active"
          end)

          if length(active_loans) > 0 do
            "live"
          else
            current_date = Date.utc_today()
            five_years_ago = Date.add(current_date, -5 * 365)

            recent_closed = Enum.any?(unsecured_loans_less_1l, fn loan ->
              udf = Map.get(loan, :udfd, %{})
              if udf do
                case Map.get(udf, "Loan closed date*", nil) do
                  nil -> false
                  %Date{} = closed_date -> Date.compare(closed_date, five_years_ago) == :gt
                  closed_date_str when is_binary(closed_date_str) ->
                    case Date.from_iso8601(closed_date_str) do
                      {:ok, closed_date} -> Date.compare(closed_date, five_years_ago) == :gt
                      _ -> false
                    end
                  _ -> false
                end
              else
                false
              end
            end)

            if recent_closed do
              "closed_last_5_years"
            else
              "no_loan_or_closed_before_5_years"
            end
          end
        else
          "no_loan_or_closed_before_5_years"
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "live" -> 10
      "closed_last_5_years" -> 5
      "no_loan_or_closed_before_5_years" -> 0
      _ -> 0
    end
  end
)

# 6. CREDIT CARD ACCOUNTS SCORING
credit_card_data = get_bureau_criterion_data.(
  "Credit Card Accounts",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        existing_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
        credit_cards = Enum.filter(existing_loans, fn loan ->
          Map.get(loan, :loan_type, "") == "Credit Card"
        end)
        length(credit_cards)
      _ -> nil
    end
  end,
  fn value ->
    case value do
      val when val >= 1 and val <= 3 -> 10
      val when val >= 4 and val <= 6 -> 5
      val when val == 0 or val > 6 -> 0
      _ -> 0
    end
  end
)

# 7. UNSECURED BUSINESS/PERSONAL LOAN ACCOUNTS SCORING
unsecured_accounts_data = get_bureau_criterion_data.(
  "Unsecured Business/Personal Loan Accounts",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        existing_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
        unsecured_loans = Enum.filter(existing_loans, fn loan ->
          loan_type = Map.get(loan, :loan_type, "")
          loan_type in ["Personal Loan", "Business Loan"]
        end)
        length(unsecured_loans)
      _ -> nil
    end
  end,
  fn value ->
    case value do
      val when val >= 1 and val <= 2 -> 10
      val when val >= 3 and val <= 4 -> 5
      val when val == 0 or val > 4 -> 0
      _ -> 0
    end
  end
)

# 8. JLG LOANS SCORING
jlg_loans_data = get_bureau_criterion_data.(
  "JLG Loans",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        existing_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
        jlg_loans = Enum.filter(existing_loans, fn loan ->
          loan_type = Map.get(loan, :loan_type, "")
          loan_type == "Other Loan"  # Assuming JLG loans are categorized as "Other Loan"
        end)
        length(jlg_loans)
      _ -> nil
    end
  end,
  fn value ->
    case value do
      val when val >= 0 and val <= 2 -> 5
      val when val >= 3 and val <= 4 -> 0
      val when val > 4 -> -5
      _ -> 0
    end
  end
)

# 9. ENQUIRIES LAST 6 MONTHS SCORING
enquiries_6m_data = get_bureau_criterion_data.(
  "Enquiries (Last 6M)",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        if credit_info_list && length(credit_info_list) > 0 do
          credit_info = List.first(credit_info_list)
          udf = Map.get(credit_info, :udfd, %{})
          if udf do
            case Map.get(udf, "No of enquiries in last 6 months*", nil) do
              nil -> 0
              "" -> 0
              val when is_binary(val) ->
                case Integer.parse(val) do
                  {int_val, _} -> int_val
                  :error -> 0
                end
              val when is_integer(val) -> val
              val when is_float(val) -> round(val)
              _ -> 0
            end
          else
            0
          end
        else
          0
        end
      _ -> 0
    end
  end,
  fn value ->
    case value do
      val when is_integer(val) and val >= 0 and val <= 4 -> 5
      val when is_integer(val) and val >= 5 and val <= 8 -> 0
      val when is_integer(val) and val > 8 -> -5
      _ -> 0
    end
  end
)

# 10. ENQUIRIES LAST 30 DAYS SCORING
enquiries_30d_data = get_bureau_criterion_data.(
  "Enquiries (Last 30D)",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        if credit_info_list && length(credit_info_list) > 0 do
          credit_info = List.first(credit_info_list)
          udf = Map.get(credit_info, :udfd, %{})
          if udf do
            case Map.get(udf, "No of enquiries in last 30 days*", nil) do
              nil -> 0
              "" -> 0
              val when is_binary(val) ->
                case Integer.parse(val) do
                  {int_val, _} -> int_val
                  :error -> 0
                end
              val when is_integer(val) -> val
              val when is_float(val) -> round(val)
              _ -> 0
            end
          else
            0
          end
        else
          0
        end
      _ -> 0
    end
  end,
  fn value ->
    case value do
      val when is_integer(val) and val >= 0 and val <= 2 -> 5
      val when is_integer(val) and val >= 3 and val <= 5 -> 0
      val when is_integer(val) and val > 5 -> -5
      _ -> 0
    end
  end
)

# 11. APPLICANT CREDIT SCORE SCORING
applicant_score_data = get_bureau_criterion_data.(
  "Applicant Credit Score",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        if credit_info_list && length(credit_info_list) > 0 do
          credit_info = List.first(credit_info_list)
          Map.get(credit_info, :credit_score, nil)
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      val when val >= 750 -> 10
      val when val >= 700 and val < 750 -> 5
      val when val < 700 -> 0
      _ -> 0
    end
  end
)

# 12. CO-APPLICANT CREDIT SCORE SCORING
coapplicant_score_data = get_bureau_criterion_data.(
  "Co-applicant Credit Score",
  fn ->
    case sole_proprietorships do
      sp_list when length(sp_list) > 1 ->
        coapplicant = Enum.find(sp_list, fn sp -> sp.applicant_type == "Co-Applicant" end)
        if coapplicant do
          credit_info_list = Map.get(coapplicant, :sole_proprietorship_credit_info, nil)
          if credit_info_list && length(credit_info_list) > 0 do
            credit_info = List.first(credit_info_list)
            Map.get(credit_info, :credit_score, nil)
          else
            nil
          end
        else
          nil
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      val when val >= 750 -> 10
      val when val >= 700 and val < 750 -> 5
      val when val < 700 -> 0
      _ -> 0
    end
  end
)

# Calculate bureau total score - Only the 16 parameters from the list
bureau_all_data = [
  applicant_ntc_data,
  coapplicant_ntc_data,
  max_dpd_data,
  overdue_data,
  home_loan_5l_data,
  home_loan_less_5l_data,
  unsecured_loan_1l_data,
  unsecured_loan_less_1l_data,
  credit_card_data,
  unsecured_accounts_data,
  jlg_loans_data,
  enquiries_6m_data,
  enquiries_30d_data,
  applicant_score_data,
  coapplicant_score_data
]

bureau_total_score = bureau_all_data |> Enum.map(fn [_, _, score_badge, _] ->
  case score_badge do
    [score] when is_integer(score) -> score
    [_, score] when is_integer(score) -> score
    [""] -> 0
    _ -> 0
  end
end) |> Enum.sum()

# Calculate bureau score percentage
bureau_max_possible_score = 16 * 5  # 16 criteria, max 5 points each
bureau_score_percentage = if bureau_max_possible_score > 0 do
  round((bureau_total_score / bureau_max_possible_score) * 100)
else
  0
end

# Color code the bureau score percentage
bureau_score_badge = cond do
  bureau_score_percentage >= 75 -> ["badge-success", "#{bureau_score_percentage}%"]
  bureau_score_percentage >= 50 -> ["badge-warning", "#{bureau_score_percentage}%"]
  true -> ["badge-error", "#{bureau_score_percentage}%"]
end

# Determine maximum loan amount based on NTC scores (Rules 1-4)
ntc_scores = [applicant_ntc_data, coapplicant_ntc_data] |> Enum.map(fn [_, _, score_badge, _] ->
  case score_badge do
    [score] when is_integer(score) -> score
    [_, score] when is_integer(score) -> score
    [""] -> 0
    _ -> 0
  end
end) |> Enum.sum()

max_loan_amount = cond do
  ntc_scores == 0 -> 1_00_000  # 1 lakh
  ntc_scores == 5 -> 2_00_000  # 2 lakhs
  ntc_scores >= 10 -> 5_00_000  # 5 lakhs
  true -> 1_00_000
end

# Create bureau summary table
bureau_summary_rows = [
  ["BUREAU SCORE PERCENTAGE", "", bureau_score_badge, ""],
  ["MAX LOAN AMOUNT", "₹#{max_loan_amount}", "", ""],
  ["NTC SCORE SUM", "#{ntc_scores}", "", ""]
]

bureau_headers = ["Criteria", "Input Value", "Score", "Remarks/Next step of action"]
final_bureau_table = [bureau_headers | bureau_all_data ++ bureau_summary_rows]

# Bureau score card will be added in the Summary section at the end

######################################################################
#                        BANKING ANALYSIS SECTION                   #
######################################################################

# Helper function for banking analysis scoring
get_banking_criterion_data = fn criterion_name, get_value_fn, score_fn ->
  value = get_value_fn.()
  score = score_fn.(value)
  input_display = if value == nil, do: "", else: to_string(value)
  remarks = if value == nil, do: "Value is Nil - Pls. check and capture value", else: ""

  # Color code the score based on Banking logic: 0+ = Green, Negative = Red
  score_badge = cond do
    score >= 0 and value != nil -> ["badge-success", score]  # 0 and above = Green
    score >= 0 and value == nil -> [""]  # No badge when value is nil
    score < 0 -> ["badge-error", score]  # Negative scores = Red
    true -> ["badge-error", score]
  end

  [criterion_name, input_display, score_badge, remarks]
end

# 1. NO OF BANK ACCOUNTS
bank_accounts_data = get_banking_criterion_data.(
  "No of bank a/c",
  fn ->
    case sole_proprietorships do
      [sp | _] ->
        # Check if both applicant and co-applicant have bank accounts
        # Access bank accounts through financial_info -> bank_accounts
        applicant_financial_info = Map.get(sp, :sole_proprietorship_financial_info, %{})
        applicant_bank_accounts = Map.get(applicant_financial_info, :sole_proprietorship_bank_accounts, [])
        has_applicant_account = length(applicant_bank_accounts) > 0

        has_coapplicant_account = case sole_proprietorships do
          sp_list when length(sp_list) > 1 ->
            coapplicant = Enum.find(sp_list, fn sp -> Map.get(sp, :applicant_type, "") == "Co-Applicant" end)
            if coapplicant do
              coapplicant_financial_info = Map.get(coapplicant, :sole_proprietorship_financial_info, %{})
              coapplicant_bank_accounts = Map.get(coapplicant_financial_info, :sole_proprietorship_bank_accounts, [])
              length(coapplicant_bank_accounts) > 0
            else
              false
            end
          _ -> false
        end

        if has_applicant_account and has_coapplicant_account do
          "both"
        else
          "applicant_only"
        end
      _ -> nil
    end
  end,
  fn value ->
    case value do
      "both" -> 5
      "applicant_only" -> -5
      _ -> 0
    end
  end
)

# 2. NO OF AVERAGE CREDIT TRANSACTIONS
avg_credit_txn_data = get_banking_criterion_data.(
  "No of average credit txn",
  fn ->
    # Use applicant_sp helper instead of first SP
    all_banking_analysis = get_sp_banking_analysis.(applicant_sp)

    if length(all_banking_analysis) > 0 do
      # Get credit transactions from all banking analysis records
      credit_transactions = all_banking_analysis
      |> Enum.map(fn banking_analysis ->
        # Get the banking_credit association (has_one - single record, not a list)
        banking_credit = Map.get(banking_analysis, :sole_proprietorship_banking_credit, nil)

        case banking_credit do
          nil -> 0
          banking_credit when is_map(banking_credit) ->
            case Map.get(banking_credit, :no_of_credit_transactions, nil) do
              nil -> 0
              "" -> 0
              val when is_binary(val) ->
                case Integer.parse(val) do
                  {int_val, _} -> int_val
                  :error -> 0
                end
              val when is_integer(val) -> val
              val when is_float(val) -> round(val)
              _ -> 0
            end
          _ -> 0
        end
      end)
      |> Enum.filter(fn val -> val > 0 end)

      # Calculate average
      if length(credit_transactions) > 0 do
        sum = Enum.sum(credit_transactions)
        round(sum / length(credit_transactions))
      else
        0
      end
    else
      0
    end
  end,
  fn value ->
    case value do
      val when val > 10 -> 5
      val when val <= 10 -> -5
      _ -> 0
    end
  end
)

# 3. NO OF AVERAGE DEBIT TRANSACTIONS
avg_debit_txn_data = get_banking_criterion_data.(
  "No of average debit txn",
  fn ->
    # Use applicant_sp helper instead of first SP
    all_banking_analysis = get_sp_banking_analysis.(applicant_sp)

    if length(all_banking_analysis) > 0 do
      # Get debit transactions from all banking analysis records
      debit_transactions = all_banking_analysis
      |> Enum.map(fn banking_analysis ->
        # Get the banking_debit association (has_one - single record, not a list)
        banking_debit = Map.get(banking_analysis, :sole_proprietorship_banking_debit, nil)

        case banking_debit do
          nil -> 0
          banking_debit when is_map(banking_debit) ->
            case Map.get(banking_debit, :no_of_debit_transactions, nil) do
              nil -> 0
              "" -> 0
              val when is_binary(val) ->
                case Integer.parse(val) do
                  {int_val, _} -> int_val
                  :error -> 0
                end
              val when is_integer(val) -> val
              val when is_float(val) -> round(val)
              _ -> 0
            end
          _ -> 0
        end
      end)
      |> Enum.filter(fn val -> val > 0 end)

      # Calculate average
      if length(debit_transactions) > 0 do
        sum = Enum.sum(debit_transactions)
        round(sum / length(debit_transactions))
      else
        0
      end
    else
      0
    end
  end,
  fn value ->
    case value do
      val when val > 10 -> 5
      val when val <= 10 -> -5
      _ -> 0
    end
  end
)

# 4. AVERAGE BUSINESS CREDITS
avg_business_credits_data = get_banking_criterion_data.(
  "Avg Business Credits",
  fn ->
    # Get banking analysis from both applicant and co-applicant using helpers
    applicant_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    coapplicant_banking_analysis = get_sp_banking_analysis.(coapplicant_sp)

    # Combine all banking analysis records
    all_banking_analysis = applicant_banking_analysis ++ coapplicant_banking_analysis

    # Helper function to convert extracted value to number (handles Money structs)
    convert_to_number = fn value ->
      case value do
        nil -> 0
        "" -> 0
        0 -> 0
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        val when is_binary(val) ->
          trimmed = String.trim(val)
          if trimmed == "" do
            0
          else
            case Integer.parse(trimmed) do
              {int_val, _} -> int_val
              :error -> 0
            end
          end
        %Decimal{} = dec -> Decimal.to_float(dec) |> trunc()
        struct when is_map(struct) ->
          # Money struct - extract amount and convert from paise to rupees
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil) ||
                      Map.get(struct, :value, nil) ||
                      Map.get(struct, "value", nil)
          case amount_val do
            nil -> 0
            amt when is_integer(amt) -> trunc(amt / 100)
            amt when is_float(amt) -> trunc(amt / 100)
            %Decimal{} = dec_amt ->
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> 0
          end
        _ -> 0
      end
    end

    # Get all breakdown records from all banking analysis records
    all_breakdown_records = all_banking_analysis
    |> Enum.flat_map(fn ba ->
      breakdowns = Map.get(ba, :sole_proprietorship_banking_analysis_breakdowns, nil) ||
                   Map.get(ba, "sole_proprietorship_banking_analysis_breakdowns", nil) ||
                   []
      case breakdowns do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end
    end)

    # Helper to extract business_credits from breakdown record
    extract_breakdown_business_credits = fn breakdown_record ->
      credit = Map.get(breakdown_record, :sole_proprietorship_banking_analysis_breakdown_credit, nil) ||
               Map.get(breakdown_record, "sole_proprietorship_banking_analysis_breakdown_credit", nil) ||
               %{}

      business_credits = Map.get(credit, :business_credits, nil) ||
                         Map.get(credit, "business_credits", nil)

      convert_to_number.(business_credits)
    end

    # Calculate average Business Credits from all breakdown records
    avg_business_credits = if length(all_breakdown_records) > 0 do
      all_credits = all_breakdown_records |> Enum.map(extract_breakdown_business_credits)
      sum = Enum.sum(all_credits)
      round(sum / length(all_breakdown_records))
    else
      0
    end

    avg_business_credits
  end,
  fn value ->
    # This would need EMI obligations calculation - placeholder for now
    case value do
      val when val > 0 -> 10  # >4x existing EMI obligations
      _ -> -10  # <4x existing EMI obligations
    end
  end
)

# 5. ABC OF L3M (Average Business Credits - Last 3 Months)
abc_l3m_data = get_banking_criterion_data.(
  "ABC of L3M",
  fn ->
    # Get banking analysis from both applicant and co-applicant using helpers
    applicant_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    coapplicant_banking_analysis = get_sp_banking_analysis.(coapplicant_sp)

    # Combine all banking analysis records
    all_banking_analysis = applicant_banking_analysis ++ coapplicant_banking_analysis

    # Helper function to convert extracted value to number (handles Money structs)
    convert_to_number = fn value ->
      case value do
        nil -> 0
        "" -> 0
        0 -> 0
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        val when is_binary(val) ->
          trimmed = String.trim(val)
          if trimmed == "" do
            0
          else
            case Integer.parse(trimmed) do
              {int_val, _} -> int_val
              :error -> 0
            end
          end
        %Decimal{} = dec -> Decimal.to_float(dec) |> trunc()
        struct when is_map(struct) ->
          # Money struct - extract amount and convert from paise to rupees
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil) ||
                      Map.get(struct, :value, nil) ||
                      Map.get(struct, "value", nil)
          case amount_val do
            nil -> 0
            amt when is_integer(amt) -> trunc(amt / 100)
            amt when is_float(amt) -> trunc(amt / 100)
            %Decimal{} = dec_amt ->
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> 0
          end
        _ -> 0
      end
    end

    # Get all breakdown records from all banking analysis records
    all_breakdown_records = all_banking_analysis
    |> Enum.flat_map(fn ba ->
      breakdowns = Map.get(ba, :sole_proprietorship_banking_analysis_breakdowns, nil) ||
                   Map.get(ba, "sole_proprietorship_banking_analysis_breakdowns", nil) ||
                   []
      case breakdowns do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end
    end)

    # Helper to extract business_credits from breakdown record
    extract_breakdown_business_credits = fn breakdown_record ->
      credit = Map.get(breakdown_record, :sole_proprietorship_banking_analysis_breakdown_credit, nil) ||
               Map.get(breakdown_record, "sole_proprietorship_banking_analysis_breakdown_credit", nil) ||
               %{}

      business_credits = Map.get(credit, :business_credits, nil) ||
                         Map.get(credit, "business_credits", nil)

      convert_to_number.(business_credits)
    end

    # Helper to get date from breakdown record
    get_breakdown_date = fn breakdown_record ->
      date_val = Map.get(breakdown_record, :month, nil) ||
                 Map.get(breakdown_record, "month", nil) ||
                 Map.get(breakdown_record, :statement_month, nil) ||
                 Map.get(breakdown_record, "statement_month", nil) ||
                 Map.get(breakdown_record, :date, nil) ||
                 Map.get(breakdown_record, "date", nil)

      case date_val do
        %Date{} = d -> d
        date_str when is_binary(date_str) ->
          case Date.from_iso8601(date_str) do
            {:ok, d} -> d
            _ -> ~D[1900-01-01]
          end
        _ -> ~D[1900-01-01]
      end
    end

    # Sort breakdown records by date (most recent first)
    sorted_breakdowns = all_breakdown_records
    |> Enum.sort_by(get_breakdown_date, {:desc, Date})

    # Get the latest 3 months records
    l3m_records = sorted_breakdowns |> Enum.take(3)

    # Calculate ABC L3M (Last 3 Months)
    abc_l3m = if length(l3m_records) > 0 do
      l3m_business_credits = l3m_records |> Enum.map(extract_breakdown_business_credits)
      sum = Enum.sum(l3m_business_credits)
      round(sum / length(l3m_records))
    else
      0
    end

    abc_l3m
  end,
  fn value ->
    # Scoring based on ABC L3M value
    cond do
      value == nil or value == 0 -> -5
      value > 0 -> 5
      true -> 0
    end
  end
)

# 5b. ABC OF L6M (Average Business Credits - Last 6 Months)
abc_l6m_data = get_banking_criterion_data.(
  "ABC of L6M",
  fn ->
    # Get banking analysis from both applicant and co-applicant using helpers
    applicant_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    coapplicant_banking_analysis = get_sp_banking_analysis.(coapplicant_sp)

    # Combine all banking analysis records
    all_banking_analysis = applicant_banking_analysis ++ coapplicant_banking_analysis

    # Helper function to convert extracted value to number (handles Money structs)
    convert_to_number = fn value ->
      case value do
        nil -> 0
        "" -> 0
        0 -> 0
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        val when is_binary(val) ->
          trimmed = String.trim(val)
          if trimmed == "" do
            0
          else
            case Integer.parse(trimmed) do
              {int_val, _} -> int_val
              :error -> 0
            end
          end
        %Decimal{} = dec -> Decimal.to_float(dec) |> trunc()
        struct when is_map(struct) ->
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil) ||
                      Map.get(struct, :value, nil) ||
                      Map.get(struct, "value", nil)
          case amount_val do
            nil -> 0
            amt when is_integer(amt) -> trunc(amt / 100)
            amt when is_float(amt) -> trunc(amt / 100)
            %Decimal{} = dec_amt ->
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> 0
          end
        _ -> 0
      end
    end

    # Get all breakdown records from all banking analysis records
    all_breakdown_records = all_banking_analysis
    |> Enum.flat_map(fn ba ->
      breakdowns = Map.get(ba, :sole_proprietorship_banking_analysis_breakdowns, nil) ||
                   Map.get(ba, "sole_proprietorship_banking_analysis_breakdowns", nil) ||
                   []
      case breakdowns do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end
    end)

    # Helper to extract business_credits from breakdown record
    extract_breakdown_business_credits = fn breakdown_record ->
      credit = Map.get(breakdown_record, :sole_proprietorship_banking_analysis_breakdown_credit, nil) ||
               Map.get(breakdown_record, "sole_proprietorship_banking_analysis_breakdown_credit", nil) ||
               %{}

      business_credits = Map.get(credit, :business_credits, nil) ||
                         Map.get(credit, "business_credits", nil)

      convert_to_number.(business_credits)
    end

    # Helper to get date from breakdown record
    get_breakdown_date = fn breakdown_record ->
      date_val = Map.get(breakdown_record, :month, nil) ||
                 Map.get(breakdown_record, "month", nil) ||
                 Map.get(breakdown_record, :statement_month, nil) ||
                 Map.get(breakdown_record, "statement_month", nil) ||
                 Map.get(breakdown_record, :date, nil) ||
                 Map.get(breakdown_record, "date", nil)

      case date_val do
        %Date{} = d -> d
        date_str when is_binary(date_str) ->
          case Date.from_iso8601(date_str) do
            {:ok, d} -> d
            _ -> ~D[1900-01-01]
          end
        _ -> ~D[1900-01-01]
      end
    end

    # Sort breakdown records by date (most recent first)
    sorted_breakdowns = all_breakdown_records
    |> Enum.sort_by(get_breakdown_date, {:desc, Date})

    # Get the latest 6 months records
    l6m_records = sorted_breakdowns |> Enum.take(6)

    # Calculate ABC L6M (Last 6 Months)
    abc_l6m = if length(l6m_records) > 0 do
      l6m_business_credits = l6m_records |> Enum.map(extract_breakdown_business_credits)
      sum = Enum.sum(l6m_business_credits)
      round(sum / length(l6m_records))
    else
      0
    end

    abc_l6m
  end,
  fn value ->
    # Scoring based on ABC L6M value
    cond do
      value == nil or value == 0 -> -5
      value > 0 -> 5
      true -> 0
    end
  end
)

# 5c. ABC L3M / ABC L6M RATIO
abc_ratio_data = get_banking_criterion_data.(
  "ABC L3M / ABC L6M",
  fn ->
    # Get banking analysis from both applicant and co-applicant using helpers
    applicant_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    coapplicant_banking_analysis = get_sp_banking_analysis.(coapplicant_sp)

    # Combine all banking analysis records
    all_banking_analysis = applicant_banking_analysis ++ coapplicant_banking_analysis

    # Helper function to convert extracted value to number (handles Money structs)
    convert_to_number = fn value ->
      case value do
        nil -> 0
        "" -> 0
        0 -> 0
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        val when is_binary(val) ->
          trimmed = String.trim(val)
          if trimmed == "" do
            0
          else
            case Integer.parse(trimmed) do
              {int_val, _} -> int_val
              :error -> 0
            end
          end
        %Decimal{} = dec -> Decimal.to_float(dec) |> trunc()
        struct when is_map(struct) ->
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil) ||
                      Map.get(struct, :value, nil) ||
                      Map.get(struct, "value", nil)
          case amount_val do
            nil -> 0
            amt when is_integer(amt) -> trunc(amt / 100)
            amt when is_float(amt) -> trunc(amt / 100)
            %Decimal{} = dec_amt ->
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> 0
          end
        _ -> 0
      end
    end

    # Get all breakdown records from all banking analysis records
    all_breakdown_records = all_banking_analysis
    |> Enum.flat_map(fn ba ->
      breakdowns = Map.get(ba, :sole_proprietorship_banking_analysis_breakdowns, nil) ||
                   Map.get(ba, "sole_proprietorship_banking_analysis_breakdowns", nil) ||
                   []
      case breakdowns do
        list when is_list(list) -> list
        %{} = record -> [record]
        _ -> []
      end
    end)

    # Helper to extract business_credits from breakdown record
    extract_breakdown_business_credits = fn breakdown_record ->
      credit = Map.get(breakdown_record, :sole_proprietorship_banking_analysis_breakdown_credit, nil) ||
               Map.get(breakdown_record, "sole_proprietorship_banking_analysis_breakdown_credit", nil) ||
               %{}

      business_credits = Map.get(credit, :business_credits, nil) ||
                         Map.get(credit, "business_credits", nil)

      convert_to_number.(business_credits)
    end

    # Helper to get date from breakdown record
    get_breakdown_date = fn breakdown_record ->
      date_val = Map.get(breakdown_record, :month, nil) ||
                 Map.get(breakdown_record, "month", nil) ||
                 Map.get(breakdown_record, :statement_month, nil) ||
                 Map.get(breakdown_record, "statement_month", nil) ||
                 Map.get(breakdown_record, :date, nil) ||
                 Map.get(breakdown_record, "date", nil)

      case date_val do
        %Date{} = d -> d
        date_str when is_binary(date_str) ->
          case Date.from_iso8601(date_str) do
            {:ok, d} -> d
            _ -> ~D[1900-01-01]
          end
        _ -> ~D[1900-01-01]
      end
    end

    # Sort breakdown records by date (most recent first)
    sorted_breakdowns = all_breakdown_records
    |> Enum.sort_by(get_breakdown_date, {:desc, Date})

    # Get the latest 6 and 3 months records
    l6m_records = sorted_breakdowns |> Enum.take(6)
    l3m_records = sorted_breakdowns |> Enum.take(3)

    # Calculate ABC L6M
    abc_l6m = if length(l6m_records) > 0 do
      l6m_business_credits = l6m_records |> Enum.map(extract_breakdown_business_credits)
      sum = Enum.sum(l6m_business_credits)
      sum / length(l6m_records)
    else
      0
    end

    # Calculate ABC L3M
    abc_l3m = if length(l3m_records) > 0 do
      l3m_business_credits = l3m_records |> Enum.map(extract_breakdown_business_credits)
      sum = Enum.sum(l3m_business_credits)
      sum / length(l3m_records)
    else
      0
    end

    # Calculate ratio
    if abc_l6m > 0 do
      ratio = abc_l3m / abc_l6m
      Float.round(ratio, 2)
    else
      0.0
    end
  end,
  fn value ->
    cond do
      value > 1.2 -> 5
      value <= 1.2 and value > 0 -> -5
      true -> 0
    end
  end
)

# 6. ABB (Average Bank Balance)
abb_data = get_banking_criterion_data.(
  "ABB",
  fn ->
    # Get banking analysis from both applicant and co-applicant using helpers
    applicant_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    coapplicant_banking_analysis = get_sp_banking_analysis.(coapplicant_sp)

    # Helper function to extract and convert ABB value from banking analysis
    extract_abb_value = fn banking_analysis ->
      average_balance = Map.get(banking_analysis, :average_bank_balance, nil)

      # Handle Money struct (stored in paise, convert to rupees)
      case average_balance do
        nil -> 0
        val when is_integer(val) ->
          # Money type stores in paise, convert to rupees
          trunc(val / 100)
        val when is_float(val) ->
          # Money type stores in paise, convert to rupees
          trunc(val / 100)
        %Decimal{} = dec ->
          # Money type stores in paise (Decimal), convert to rupees
          Decimal.div(dec, Decimal.new("100"))
          |> Decimal.to_float()
          |> trunc()
        struct when is_map(struct) ->
          # Try to extract amount from Money struct
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil)
          case amount_val do
            nil -> 0
            amt when is_integer(amt) ->
              trunc(amt / 100)
            amt when is_float(amt) ->
              trunc(amt / 100)
            %Decimal{} = dec_amt ->
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> 0
          end
        _ -> 0
      end
    end

    # Calculate average ABB for applicant
    applicant_abb = if length(applicant_banking_analysis) > 0 do
      applicant_balances = applicant_banking_analysis
      |> Enum.map(extract_abb_value)

      sum = Enum.sum(applicant_balances)
      round(sum / length(applicant_balances))
    else
      0
    end

    # Calculate average ABB for co-applicant
    coapplicant_abb = if length(coapplicant_banking_analysis) > 0 do
      coapplicant_balances = coapplicant_banking_analysis
      |> Enum.map(extract_abb_value)

      sum = Enum.sum(coapplicant_balances)
      round(sum / length(coapplicant_balances))
    else
      0
    end

    # Sum of applicant average ABB and co-applicant average ABB
    applicant_abb + coapplicant_abb
  end,
  fn value ->
    # This would need applied EMI calculation - placeholder for now
    case value do
      val when val > 0 -> 5  # >2x applied EMI
      _ -> -5  # <2x applied EMI
    end
  end
)

# 7. LOANS DISBURSEMENT IN L6M
loans_disbursement_6m_data = get_banking_criterion_data.(
  "loans disbursement in L6M",
  fn ->
    # Use applicant_sp helper
    all_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    banking_analysis = List.first(all_banking_analysis)
    if banking_analysis do
      udf = Map.get(banking_analysis, :udfd, %{})
      if udf do
        case Map.get(udf, "No of loans disbursement in L6M*", nil) do
          nil -> 0
          val -> val
        end
      else
        0
      end
    else
      0
    end
  end,
  fn value ->
    case value do
      val when val < 2 -> 5
      val when val >= 2 -> -5
      _ -> 0
    end
  end
)

# 9. LOANS DISBURSEMENT IN L3M
loans_disbursement_3m_data = get_banking_criterion_data.(
  "Loans disbursement in L3M",
  fn ->
    # Use applicant_sp helper
    all_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    banking_analysis = List.first(all_banking_analysis)
    if banking_analysis do
      udf = Map.get(banking_analysis, :udfd, %{})
      if udf do
        case Map.get(udf, "No of Loans disbursement in L3M*", nil) do
          nil -> 0
          val -> val
        end
      else
        0
      end
    else
      0
    end
  end,
  fn value ->
    case value do
      val when val == 0 -> 5
      val when val > 0 -> -5
      _ -> 0
    end
  end
)

# 10. Percentage of High Value Transactions in Total BC
high_value_txn_pct_data = get_banking_criterion_data.(
  "Percentage of High Value Transactions in Total BC",
  fn ->
    # Get banking analysis from both applicant and co-applicant using helpers
    applicant_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    coapplicant_banking_analysis = get_sp_banking_analysis.(coapplicant_sp)

    # Helper function to convert extracted value to number
    convert_to_number = fn value ->
      case value do
        nil -> 0
        "" -> 0
        0 -> 0
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        val when is_binary(val) ->
          trimmed = String.trim(val)
          if trimmed == "" do
            0
          else
            case Integer.parse(trimmed) do
              {int_val, _} -> int_val
              :error -> 0
            end
          end
        %Decimal{} = dec -> Decimal.to_float(dec) |> trunc()
        struct when is_map(struct) ->
          # Money struct - extract amount and convert from paise to rupees
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil) ||
                      Map.get(struct, :value, nil) ||
                      Map.get(struct, "value", nil)
          case amount_val do
            nil -> 0
            amt when is_integer(amt) -> trunc(amt / 100)
            amt when is_float(amt) -> trunc(amt / 100)
            %Decimal{} = dec_amt ->
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> 0
          end
        _ -> 0
      end
    end

    # Helper function to calculate Business Credits using the formula:
    # Business Credits = Total Credits - contra credits - credit from investments - loan disbursals - debit reversals - interest earned
    extract_business_credits_value = fn banking_analysis ->
      # Get the banking_credit association (has_one - single record, not a list)
      banking_credit = Map.get(banking_analysis, :sole_proprietorship_banking_credit, nil)

      if banking_credit do
        # Extract all required values from master schema fields
        total_credits_val = Map.get(banking_credit, :total_credits, nil) || Map.get(banking_analysis, :total_credits, nil)
        contra_credits_val = Map.get(banking_credit, :contra_credits, nil) || Map.get(banking_analysis, :contra_credits, nil)
        credit_from_investments_val = Map.get(banking_credit, :credit_from_investments, nil) || Map.get(banking_analysis, :credit_from_investments, nil)
        interest_earned_val = Map.get(banking_credit, :interest_earned, nil) || Map.get(banking_analysis, :interest_earned, nil)
        loan_disbursals_val = Map.get(banking_credit, :loan_disbursals, nil) || Map.get(banking_analysis, :loan_disbursals, nil)
        debit_reversals_val = Map.get(banking_credit, :debit_reversals, nil) || Map.get(banking_analysis, :debit_reversals, nil)

        # Convert all values to numbers (handles Money structs and other types)
        total_credits = convert_to_number.(total_credits_val)
        contra_credits = convert_to_number.(contra_credits_val)
        credit_from_investments = convert_to_number.(credit_from_investments_val)
        interest_earned = convert_to_number.(interest_earned_val)
        loan_disbursals = convert_to_number.(loan_disbursals_val)
        debit_reversals = convert_to_number.(debit_reversals_val)

        # Calculate Business Credits using the formula
        business_credits = total_credits - contra_credits - credit_from_investments - loan_disbursals - debit_reversals - interest_earned

        # Ensure non-negative value
        if business_credits < 0, do: 0, else: business_credits
      else
        0
      end
    end

    # Combine all banking analysis records
    all_banking_analysis = applicant_banking_analysis ++ coapplicant_banking_analysis

    # Calculate TOTAL Business Credits from all banking analysis records
    total_business_credits = all_banking_analysis
    |> Enum.map(extract_business_credits_value)
    |> Enum.sum()

    # Extract and sum high value transactions from all banking analysis records
    total_high_value_transactions = all_banking_analysis
    |> Enum.map(fn banking_analysis ->
      # Try to get from banking_credit association first, then banking_analysis, then UDF
      banking_credit = Map.get(banking_analysis, :sole_proprietorship_banking_credit, nil)

      high_value_val = if banking_credit do
        Map.get(banking_credit, :total_high_value_transaction_credit, nil) ||
        Map.get(banking_credit, :high_value_transaction_credit, nil) ||
        Map.get(banking_analysis, :total_high_value_transaction_credit, nil) ||
        Map.get(banking_analysis, :high_value_transaction_credit, nil)
      else
        Map.get(banking_analysis, :total_high_value_transaction_credit, nil) ||
        Map.get(banking_analysis, :high_value_transaction_credit, nil)
      end

      # If not found in master schema, try UDF as fallback
      high_value_val = if high_value_val == nil do
        udf = Map.get(banking_analysis, :udfd, %{})
        Map.get(udf, "Total high value transaction credit*", nil) ||
        Map.get(udf, "Total high value transaction credit", nil) ||
        Map.get(udf, "High value transaction credit*", nil)
      else
        high_value_val
      end

      convert_to_number.(high_value_val)
    end)
    |> Enum.sum()

    # Calculate percentage: (total_high_value_transactions / total_business_credits) * 100
    if total_business_credits > 0 do
      percentage = (total_high_value_transactions / total_business_credits) * 100
      rounded_percentage = Float.round(percentage, 2)
      "#{rounded_percentage}%"
    else
      "0%"
    end
  end,
  fn value ->
    # Handle string values with "%" sign
    numeric_value = case value do
      val when is_binary(val) ->
        # Remove "%" and parse as float
        cleaned = String.replace(val, "%", "")
        case Float.parse(cleaned) do
          {float_val, _} -> float_val
          :error -> 0
        end
      val when is_number(val) -> val
      _ -> 0
    end

    case numeric_value do
      val when val < 25 -> 10
      val when val >= 25 -> -10
      _ -> 0
    end
  end
)

# 11. Percentage of Cash Deposit in ABC
cash_deposit_pct_data = get_banking_criterion_data.(
  "Percentage of Cash Deposit in ABC",
  fn ->
    # Get banking analysis from both applicant and co-applicant using helpers
    applicant_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    coapplicant_banking_analysis = get_sp_banking_analysis.(coapplicant_sp)

    # Helper function to convert extracted value to number
    convert_to_number = fn value ->
      case value do
        nil -> 0
        "" -> 0
        0 -> 0
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        val when is_binary(val) ->
          trimmed = String.trim(val)
          if trimmed == "" do
            0
          else
            case Integer.parse(trimmed) do
              {int_val, _} -> int_val
              :error -> 0
            end
          end
        %Decimal{} = dec -> Decimal.to_float(dec) |> trunc()
        struct when is_map(struct) ->
          # Money struct - extract amount and convert from paise to rupees
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil) ||
                      Map.get(struct, :value, nil) ||
                      Map.get(struct, "value", nil)
          case amount_val do
            nil -> 0
            amt when is_integer(amt) -> trunc(amt / 100)
            amt when is_float(amt) -> trunc(amt / 100)
            %Decimal{} = dec_amt ->
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> 0
          end
        _ -> 0
      end
    end

    # Helper function to calculate Business Credits using the formula:
    # Business Credits = Total Credits - contra credits - credit from investments - loan disbursals - debit reversals - interest earned
    extract_business_credits_value = fn banking_analysis ->
      # Get the banking_credit association (has_one - single record, not a list)
      banking_credit = Map.get(banking_analysis, :sole_proprietorship_banking_credit, nil)

      if banking_credit do
        # Extract all required values from master schema fields
        total_credits_val = Map.get(banking_credit, :total_credits, nil) || Map.get(banking_analysis, :total_credits, nil)
        contra_credits_val = Map.get(banking_credit, :contra_credits, nil) || Map.get(banking_analysis, :contra_credits, nil)
        credit_from_investments_val = Map.get(banking_credit, :credit_from_investments, nil) || Map.get(banking_analysis, :credit_from_investments, nil)
        interest_earned_val = Map.get(banking_credit, :interest_earned, nil) || Map.get(banking_analysis, :interest_earned, nil)
        loan_disbursals_val = Map.get(banking_credit, :loan_disbursals, nil) || Map.get(banking_analysis, :loan_disbursals, nil)
        debit_reversals_val = Map.get(banking_credit, :debit_reversals, nil) || Map.get(banking_analysis, :debit_reversals, nil)

        # Convert all values to numbers (handles Money structs and other types)
        total_credits = convert_to_number.(total_credits_val)
        contra_credits = convert_to_number.(contra_credits_val)
        credit_from_investments = convert_to_number.(credit_from_investments_val)
        interest_earned = convert_to_number.(interest_earned_val)
        loan_disbursals = convert_to_number.(loan_disbursals_val)
        debit_reversals = convert_to_number.(debit_reversals_val)

        # Calculate Business Credits using the formula
        business_credits = total_credits - contra_credits - credit_from_investments - loan_disbursals - debit_reversals - interest_earned

        # Ensure non-negative value
        if business_credits < 0, do: 0, else: business_credits
      else
        0
      end
    end

    # Combine all banking analysis records
    all_banking_analysis = applicant_banking_analysis ++ coapplicant_banking_analysis

    # Calculate TOTAL Business Credits from all banking analysis records
    total_business_credits = all_banking_analysis
    |> Enum.map(extract_business_credits_value)
    |> Enum.sum()

    # Extract and sum cash deposits from all banking analysis records
    total_cash_deposits = all_banking_analysis
    |> Enum.map(fn banking_analysis ->
      # Try to get from banking_credit association first, then banking_analysis, then UDF
      banking_credit = Map.get(banking_analysis, :sole_proprietorship_banking_credit, nil)

      cash_deposits_val = if banking_credit do
        Map.get(banking_credit, :cash_deposits, nil) ||
        Map.get(banking_analysis, :cash_deposits, nil)
      else
        Map.get(banking_analysis, :cash_deposits, nil)
      end

      # If not found in master schema, try UDF as fallback
      cash_deposits_val = if cash_deposits_val == nil do
        udf = Map.get(banking_analysis, :udfd, %{})
        Map.get(udf, "Cash Deposits*", nil) ||
        Map.get(udf, "Cash Deposits", nil) ||
        Map.get(udf, "cash_deposits", nil)
      else
        cash_deposits_val
      end

      convert_to_number.(cash_deposits_val)
    end)
    |> Enum.sum()

    # Calculate percentage: (total_cash_deposits / total_business_credits) * 100
    if total_business_credits > 0 do
      percentage = (total_cash_deposits / total_business_credits) * 100
      rounded_percentage = Float.round(percentage, 2)
      "#{rounded_percentage}%"
    else
      "0%"
    end
  end,
  fn value ->
    # Handle string values with "%" sign
    numeric_value = case value do
      val when is_binary(val) ->
        # Remove "%" and parse as float
        cleaned = String.replace(val, "%", "")
        case Float.parse(cleaned) do
          {float_val, _} -> float_val
          :error -> 0
        end
      val when is_number(val) -> val
      _ -> 0
    end

    case numeric_value do
      val when val < 25 -> 5
      val when val >= 25 -> -5
      _ -> 0
    end
  end
)

# 12. Percentage of Cash Withdrawal in ABC
cash_withdrawal_pct_data = get_banking_criterion_data.(
  "Percentage of Cash Withdrawal in ABC",
  fn ->
    # Get banking analysis from both applicant and co-applicant using helpers
    applicant_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    coapplicant_banking_analysis = get_sp_banking_analysis.(coapplicant_sp)

    # Helper function to convert extracted value to number
    convert_to_number = fn value ->
      case value do
        nil -> 0
        "" -> 0
        0 -> 0
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        val when is_binary(val) ->
          trimmed = String.trim(val)
          if trimmed == "" do
            0
          else
            case Integer.parse(trimmed) do
              {int_val, _} -> int_val
              :error -> 0
            end
          end
        %Decimal{} = dec -> Decimal.to_float(dec) |> trunc()
        struct when is_map(struct) ->
          # Money struct - extract amount and convert from paise to rupees
          amount_val = Map.get(struct, :amount, nil) ||
                      Map.get(struct, "amount", nil) ||
                      Map.get(struct, :value, nil) ||
                      Map.get(struct, "value", nil)
          case amount_val do
            nil -> 0
            amt when is_integer(amt) -> trunc(amt / 100)
            amt when is_float(amt) -> trunc(amt / 100)
            %Decimal{} = dec_amt ->
              Decimal.div(dec_amt, Decimal.new("100"))
              |> Decimal.to_float()
              |> trunc()
            _ -> 0
          end
        _ -> 0
      end
    end

    # Helper function to calculate Business Credits using the formula:
    # Business Credits = Total Credits - contra credits - credit from investments - loan disbursals - debit reversals - interest earned
    extract_business_credits_value = fn banking_analysis ->
      # Get the banking_credit association (has_one - single record, not a list)
      banking_credit = Map.get(banking_analysis, :sole_proprietorship_banking_credit, nil)

      if banking_credit do
        # Extract all required values from master schema fields
        total_credits_val = Map.get(banking_credit, :total_credits, nil) || Map.get(banking_analysis, :total_credits, nil)
        contra_credits_val = Map.get(banking_credit, :contra_credits, nil) || Map.get(banking_analysis, :contra_credits, nil)
        credit_from_investments_val = Map.get(banking_credit, :credit_from_investments, nil) || Map.get(banking_analysis, :credit_from_investments, nil)
        interest_earned_val = Map.get(banking_credit, :interest_earned, nil) || Map.get(banking_analysis, :interest_earned, nil)
        loan_disbursals_val = Map.get(banking_credit, :loan_disbursals, nil) || Map.get(banking_analysis, :loan_disbursals, nil)
        debit_reversals_val = Map.get(banking_credit, :debit_reversals, nil) || Map.get(banking_analysis, :debit_reversals, nil)

        # Convert all values to numbers (handles Money structs and other types)
        total_credits = convert_to_number.(total_credits_val)
        contra_credits = convert_to_number.(contra_credits_val)
        credit_from_investments = convert_to_number.(credit_from_investments_val)
        interest_earned = convert_to_number.(interest_earned_val)
        loan_disbursals = convert_to_number.(loan_disbursals_val)
        debit_reversals = convert_to_number.(debit_reversals_val)

        # Calculate Business Credits using the formula
        business_credits = total_credits - contra_credits - credit_from_investments - loan_disbursals - debit_reversals - interest_earned

        # Ensure non-negative value
        if business_credits < 0, do: 0, else: business_credits
      else
        0
      end
    end

    # Combine all banking analysis records
    all_banking_analysis = applicant_banking_analysis ++ coapplicant_banking_analysis

    # Calculate TOTAL Business Credits from all banking analysis records
    total_business_credits = all_banking_analysis
    |> Enum.map(extract_business_credits_value)
    |> Enum.sum()

    # Extract and sum cash withdrawals from all banking analysis records
    total_cash_withdrawals = all_banking_analysis
    |> Enum.map(fn banking_analysis ->
      # Try to get from banking_debit association first, then banking_analysis, then UDF
      banking_debit = Map.get(banking_analysis, :sole_proprietorship_banking_debit, nil)

      cash_withdrawals_val = if banking_debit do
        Map.get(banking_debit, :cash_withdrawals, nil) ||
        Map.get(banking_analysis, :cash_withdrawals, nil)
      else
        Map.get(banking_analysis, :cash_withdrawals, nil)
      end

      # If not found in master schema, try UDF as fallback
      cash_withdrawals_val = if cash_withdrawals_val == nil do
        udf = Map.get(banking_analysis, :udfd, %{})
        Map.get(udf, "Cash Withdrawals*", nil) ||
        Map.get(udf, "Cash Withdrawals", nil) ||
        Map.get(udf, "cash_withdrawals", nil)
      else
        cash_withdrawals_val
      end

      convert_to_number.(cash_withdrawals_val)
    end)
    |> Enum.sum()

    # Calculate percentage: (total_cash_withdrawals / total_business_credits) * 100
    if total_business_credits > 0 do
      percentage = (total_cash_withdrawals / total_business_credits) * 100
      rounded_percentage = Float.round(percentage, 2)
      "#{rounded_percentage}%"
    else
      "0%"
    end
  end,
  fn value ->
    # Handle string values with "%" sign
    numeric_value = case value do
      val when is_binary(val) ->
        # Remove "%" and parse as float
        cleaned = String.replace(val, "%", "")
        case Float.parse(cleaned) do
          {float_val, _} -> float_val
          :error -> 0
        end
      val when is_number(val) -> val
      _ -> 0
    end

    case numeric_value do
      val when val < 25 -> 5
      val when val >= 25 -> -5
      _ -> 0
    end
  end
)

# 13. NO OF EMIS SERVED IN L3M
emi_served_3m_data = get_banking_criterion_data.(
  "No of EMIs served in L3M",
  fn ->
    # Use applicant_sp helper
    all_banking_analysis = get_sp_banking_analysis.(applicant_sp)
    banking_analysis = List.first(all_banking_analysis)
    if banking_analysis do
      udf = Map.get(banking_analysis, :udfd, %{})
      if udf do
        case Map.get(udf, "Total EMI Debits*", nil) do
          nil -> 0
          val -> val
        end
      else
        0
      end
    else
      0
    end
  end,
  fn value ->
    # This would need live loans count calculation - placeholder for now
    case value do
      val when val > 0 -> 10  # >(no of live loans except credit card and overdrafts - 1)*3
      _ -> -10  # <(no of live loans except credit card and overdrafts - 1)*3
    end
  end
)

# Calculate banking total score
banking_all_data = [
  bank_accounts_data,
  avg_credit_txn_data,
  avg_debit_txn_data,
  avg_business_credits_data,
  abc_l3m_data,
  abc_l6m_data,
  abc_ratio_data,
  abb_data,
  loans_disbursement_6m_data,
  loans_disbursement_3m_data,
  high_value_txn_pct_data,
  cash_deposit_pct_data,
  cash_withdrawal_pct_data,
  emi_served_3m_data
]

banking_total_score = banking_all_data |> Enum.map(fn [_, _, score_badge, _] ->
  case score_badge do
    [score] when is_integer(score) -> score
    [_, score] when is_integer(score) -> score
    [""] -> 0
    _ -> 0
  end
end) |> Enum.sum()

# Calculate banking score percentage
banking_max_possible_score = 15 * 10  # 15 criteria, max 10 points each
banking_score_percentage = if banking_max_possible_score > 0 do
  round((banking_total_score / banking_max_possible_score) * 100)
else
  0
end

# Color code the banking score percentage
banking_score_badge = cond do
  banking_score_percentage >= 75 -> ["badge-success", "#{banking_score_percentage}%"]
  banking_score_percentage >= 50 -> ["badge-warning", "#{banking_score_percentage}%"]
  true -> ["badge-error", "#{banking_score_percentage}%"]
end

# Create banking summary table
banking_summary_rows = [
  ["BANKING SCORE PERCENTAGE", "", banking_score_badge, ""]
]

banking_headers = ["Criteria", "Input Value", "Score", "Remarks/Next step of action"]
final_banking_table = [banking_headers | banking_all_data ++ banking_summary_rows]

# Banking analysis will be added in the Summary section at the end

######################################################################
#                        ABB SUMMARY SECTION                        #
######################################################################

# Helper function to extract ABB value from breakdown record
extract_breakdown_abb_value = fn breakdown ->
  # Try both atom and string keys for average_bank_balance
  abb_value = Map.get(breakdown, :average_bank_balance, nil) || Map.get(breakdown, "average_bank_balance", nil)

  case abb_value do
    # Money struct with atom key
    %{amount: amount} when is_number(amount) -> amount / 100
    # Money struct with string key
    %{"amount" => amount} when is_number(amount) -> amount / 100
    # Plain number (already in rupees)
    amount when is_number(amount) -> amount
    # Decimal type
    %Decimal{} = dec -> Decimal.to_float(dec)
    _ -> 0
  end
end

# Helper function to parse date from various formats
parse_date = fn date_value ->
  case date_value do
    %Date{} = date -> date
    date_str when is_binary(date_str) ->
      case Date.from_iso8601(date_str) do
        {:ok, date} -> date
        _ -> nil
      end
    _ -> nil
  end
end

# Helper function to get monthly breakdowns from banking analysis for applicant
# Uses sole_proprietorship_banking_analysis_breakdowns for monthly ABB data
# Finds sole_proprietorship with applicant_type = "Applicant"
get_applicant_banking_breakdowns = fn ->
  try do
    # Find the SP with applicant_type = "Applicant" (not just first SP!)
    sp = Enum.find(sole_proprietorships || [], fn s ->
      Map.get(s, :applicant_type, nil) == "Applicant"
    end) || List.first(sole_proprietorships || [])

    if sp != nil do
      # financial_info is a single map (has_one), not a list
      financial_info = Map.get(sp, :sole_proprietorship_financial_info, nil) || %{}
      bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, nil) || []

      # Get all banking analysis records from all bank accounts
      all_banking_analysis = bank_accounts
      |> Enum.flat_map(fn bank_account ->
        case Map.get(bank_account, :sole_proprietorship_banking_analysis, nil) do
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end
      end)

      # Get all breakdowns from all banking analysis records
      all_breakdowns = all_banking_analysis
      |> Enum.flat_map(fn banking_analysis ->
        # Try both atom and string keys for breakdowns
        breakdowns = Map.get(banking_analysis, :sole_proprietorship_banking_analysis_breakdowns, nil) ||
                     Map.get(banking_analysis, "sole_proprietorship_banking_analysis_breakdowns", nil) ||
                     []
        case breakdowns do
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end
      end)

      # Sort by statement_to date (most recent first)
      Enum.sort_by(all_breakdowns, fn breakdown ->
        stmt_to = Map.get(breakdown, :statement_to, nil) || Map.get(breakdown, "statement_to", nil)
        case parse_date.(stmt_to) do
          %Date{} = date -> date
          _ -> ~D[1900-01-01]
        end
      end, {:desc, Date})
    else
      []
    end
  rescue
    _ -> []
  end
end

# Helper function to get monthly breakdowns from banking analysis for co-applicant
get_coapplicant_banking_breakdowns = fn ->
  try do
    sp_list = sole_proprietorships || []

    if length(sp_list) > 1 do
      # Get the second sole_proprietorship (co-applicant) or find one with Co-Applicant type
      coapplicant = Enum.find(sp_list, Enum.at(sp_list, 1), fn sp ->
        applicant_type = Map.get(sp, :applicant_type, nil)
        applicant_type == "Co-Applicant"
      end)

      if coapplicant do
        # Match the WORKING pattern - financial_info is a single map (has_one)
        financial_info = Map.get(coapplicant, :sole_proprietorship_financial_info, nil) || %{}
        bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, nil) || []

        # Get all banking analysis records from all bank accounts
        all_banking_analysis = bank_accounts
        |> Enum.flat_map(fn bank_account ->
          Map.get(bank_account, :sole_proprietorship_banking_analysis, nil) || []
        end)

        # Get all breakdowns from all banking analysis records
        all_breakdowns = all_banking_analysis
        |> Enum.flat_map(fn banking_analysis ->
          # Try both atom and string keys for breakdowns
          breakdowns = Map.get(banking_analysis, :sole_proprietorship_banking_analysis_breakdowns, nil) ||
                       Map.get(banking_analysis, "sole_proprietorship_banking_analysis_breakdowns", nil) ||
                       []
          case breakdowns do
            list when is_list(list) -> list
            %{} = record -> [record]
            _ -> []
          end
        end)

        # Sort by statement_to date (most recent first)
        Enum.sort_by(all_breakdowns, fn breakdown ->
          stmt_to = Map.get(breakdown, :statement_to, nil) || Map.get(breakdown, "statement_to", nil)
          case parse_date.(stmt_to) do
            %Date{} = date -> date
            _ -> ~D[1900-01-01]
          end
        end, {:desc, Date})
      else
        []
      end
    else
      []
    end
  rescue
    _ -> []
  end
end

# Helper function to get banking analysis records (for statement period display)
get_applicant_banking_analysis = fn ->
  try do
    # Find the SP with applicant_type = "Applicant" (not just first SP!)
    sp = Enum.find(sole_proprietorships || [], fn s ->
      Map.get(s, :applicant_type, nil) == "Applicant"
    end) || List.first(sole_proprietorships || [])

    if sp != nil do
      # financial_info is a single map (has_one)
      financial_info = Map.get(sp, :sole_proprietorship_financial_info, nil) || %{}
      bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, nil) || []

      all_banking_analysis = bank_accounts
      |> Enum.flat_map(fn bank_account ->
        case Map.get(bank_account, :sole_proprietorship_banking_analysis, nil) do
          list when is_list(list) -> list
          %{} = record -> [record]
          _ -> []
        end
      end)

      # Sort by statement_to date (most recent first)
      Enum.sort_by(all_banking_analysis, fn banking_analysis ->
        stmt_to = Map.get(banking_analysis, :statement_to, nil)
        case parse_date.(stmt_to) do
          %Date{} = date -> date
          _ -> ~D[1900-01-01]
        end
      end, {:desc, Date})
    else
      []
    end
  rescue
    _ -> []
  end
end

# Helper function to get banking analysis records for co-applicant (for statement period display)
get_coapplicant_banking_analysis = fn ->
  try do
    sp_list = sole_proprietorships || []

    if length(sp_list) > 1 do
      # Get the second sole_proprietorship (co-applicant) or find one with Co-Applicant type
      coapplicant = Enum.find(sp_list, Enum.at(sp_list, 1), fn sp ->
        Map.get(sp, :applicant_type, nil) == "Co-Applicant"
      end)

      if coapplicant do
        # Match the WORKING pattern - financial_info is a single map (has_one)
        financial_info = Map.get(coapplicant, :sole_proprietorship_financial_info, nil) || %{}
        bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, nil) || []

        all_banking_analysis = bank_accounts
        |> Enum.flat_map(fn bank_account ->
          Map.get(bank_account, :sole_proprietorship_banking_analysis, nil) || []
        end)

        # Sort by statement_to date (most recent first)
        Enum.sort_by(all_banking_analysis, fn banking_analysis ->
          stmt_to = Map.get(banking_analysis, :statement_to, nil)
          case parse_date.(stmt_to) do
            %Date{} = date -> date
            _ -> ~D[1900-01-01]
          end
        end, {:desc, Date})
      else
        []
      end
    else
      []
    end
  rescue
    _ -> []
  end
end

# Helper function to calculate statement period in months
calculate_statement_period_months = fn banking_analysis ->
  statement_from = Map.get(banking_analysis, :statement_from, nil)
  statement_to = Map.get(banking_analysis, :statement_to, nil)

  if statement_from != nil and statement_to != nil do
    days_diff = date_diff.(statement_from, statement_to)
    # Convert days to months (approximate: 30.44 days per month on average)
    if days_diff > 0 do
      days_diff / 30.44
    else
      0
    end
  else
    0
  end
end

# Helper function to calculate ABB for a specific number of months using breakdowns
# Each breakdown record represents one month's data
calculate_abb_from_breakdowns = fn breakdowns_list, months ->
  if length(breakdowns_list) == 0 do
    0
  else
    if length(breakdowns_list) >= months do
      # Take the last N months (most recent first, already sorted)
      recent_months = Enum.take(breakdowns_list, months)

      total_balance = recent_months
      |> Enum.map(extract_breakdown_abb_value)
      |> Enum.sum()

      if length(recent_months) > 0 do
        total_balance / length(recent_months)
      else
        0
      end
    else
      # Not enough months, calculate average of available months
      total_balance = breakdowns_list
      |> Enum.map(extract_breakdown_abb_value)
      |> Enum.sum()

      if length(breakdowns_list) > 0 do
        total_balance / length(breakdowns_list)
      else
        0
      end
    end
  end
end

# Get monthly breakdown records
applicant_banking_breakdowns = get_applicant_banking_breakdowns.()
coapplicant_banking_breakdowns = get_coapplicant_banking_breakdowns.()

# Get banking analysis records (for statement period display)
applicant_banking_analysis = get_applicant_banking_analysis.()
coapplicant_banking_analysis = get_coapplicant_banking_analysis.()

# Calculate ABB L6M (Last 6 Months) using breakdowns
applicant_abb_l6m = calculate_abb_from_breakdowns.(applicant_banking_breakdowns, 6)
coapplicant_abb_l6m = calculate_abb_from_breakdowns.(coapplicant_banking_breakdowns, 6)

# Calculate ABB L3M (Last 3 Months) using breakdowns
applicant_abb_l3m = calculate_abb_from_breakdowns.(applicant_banking_breakdowns, 3)
coapplicant_abb_l3m = calculate_abb_from_breakdowns.(coapplicant_banking_breakdowns, 3)

# Get months count - use breakdowns count (each breakdown = 1 month)
applicant_months = length(applicant_banking_breakdowns)
coapplicant_months = length(coapplicant_banking_breakdowns)

# Calculate derived values: Applicant ABB + 0.5 × Co-applicant ABB
derived_abb_l6m = applicant_abb_l6m + (0.5 * coapplicant_abb_l6m)
derived_abb_l3m = applicant_abb_l3m + (0.5 * coapplicant_abb_l3m)

# Calculate percentage change: (L3M - L6M) / L3M * 100
percent_change = if derived_abb_l3m != 0 do
  ((derived_abb_l3m - derived_abb_l6m) / derived_abb_l3m) * 100
else
  0
end

# Calculate percentage change for applicant
applicant_percent_change = if applicant_abb_l3m != 0 do
  ((applicant_abb_l3m - applicant_abb_l6m) / applicant_abb_l3m) * 100
else
  0
end

# Calculate percentage change for co-applicant
coapplicant_percent_change = if coapplicant_abb_l3m != 0 do
  ((coapplicant_abb_l3m - coapplicant_abb_l6m) / coapplicant_abb_l3m) * 100
else
  0
end

# Calculate status for ABB L6M (Pass if both have >= 6 months period)
# For single statements, check if period >= 6 months; for multiple, check count >= 6
status_l6m = cond do
  applicant_months >= 6 and coapplicant_months >= 6 ->
    ["badge-success", "Pass"]
  applicant_months >= 6 and length(coapplicant_banking_analysis) == 0 ->
    ["badge-success", "Pass"]  # Only applicant, and has sufficient period
  length(applicant_banking_analysis) == 0 and coapplicant_months >= 6 ->
    ["badge-success", "Pass"]  # Only co-applicant, and has sufficient period
  true ->
    ["badge-error", "Fail"]
end

# Calculate status for ABB L3M (Pass if both have >= 3 months period)
status_l3m = cond do
  applicant_months >= 3 and coapplicant_months >= 3 ->
    ["badge-success", "Pass"]
  applicant_months >= 3 and length(coapplicant_banking_analysis) == 0 ->
    ["badge-success", "Pass"]  # Only applicant, and has sufficient period
  length(applicant_banking_analysis) == 0 and coapplicant_months >= 3 ->
    ["badge-success", "Pass"]  # Only co-applicant, and has sufficient period
  true ->
    ["badge-error", "Fail"]
end

# Create simplified remarks for ABB L6M
remarks_l6m = cond do
  applicant_months >= 6 and (coapplicant_months >= 6 or length(coapplicant_banking_analysis) == 0) ->
    "All required statements available"
  applicant_months < 6 and coapplicant_months < 6 and length(applicant_banking_analysis) > 0 and length(coapplicant_banking_analysis) > 0 ->
    pending_applicant = max(0, 6 - applicant_months)
    pending_coapplicant = max(0, 6 - coapplicant_months)
    if pending_applicant > 0 and pending_coapplicant > 0 do
      "#{pending_applicant} month(s) pending for applicant, #{pending_coapplicant} month(s) pending for co-applicant"
    else
      "All required statements available"
    end
  applicant_months < 6 and length(applicant_banking_analysis) > 0 ->
    pending_applicant = max(0, 6 - applicant_months)
    if pending_applicant > 0 do
      "#{pending_applicant} month(s) pending for applicant"
    else
      "All required statements available"
    end
  coapplicant_months < 6 and length(coapplicant_banking_analysis) > 0 ->
    pending_coapplicant = max(0, 6 - coapplicant_months)
    if pending_coapplicant > 0 do
      "#{pending_coapplicant} month(s) pending for co-applicant"
    else
      "All required statements available"
    end
  true ->
    "All required statements available"
end

# Create simplified remarks for ABB L3M
remarks_l3m = cond do
  applicant_months >= 3 and (coapplicant_months >= 3 or length(coapplicant_banking_analysis) == 0) ->
    "All required statements available"
  applicant_months < 3 and coapplicant_months < 3 and length(applicant_banking_analysis) > 0 and length(coapplicant_banking_analysis) > 0 ->
    pending_applicant = max(0, 3 - applicant_months)
    pending_coapplicant = max(0, 3 - coapplicant_months)
    if pending_applicant > 0 and pending_coapplicant > 0 do
      "#{pending_applicant} month(s) pending for applicant, #{pending_coapplicant} month(s) pending for co-applicant"
    else
      "All required statements available"
    end
  applicant_months < 3 and length(applicant_banking_analysis) > 0 ->
    pending_applicant = max(0, 3 - applicant_months)
    if pending_applicant > 0 do
      "#{pending_applicant} month(s) pending for applicant"
    else
      "All required statements available"
    end
  coapplicant_months < 3 and length(coapplicant_banking_analysis) > 0 ->
    pending_coapplicant = max(0, 3 - coapplicant_months)
    if pending_coapplicant > 0 do
      "#{pending_coapplicant} month(s) pending for co-applicant"
    else
      "All required statements available"
    end
  true ->
    "All required statements available"
end

# Helper function to get total EMIs served from banking analysis
# Get no_of_unique_emis from sole_proprietorship_banking_debit association (has_one association)
get_emis_served = fn banking_analysis_list ->
  try do
    banking_analysis_list
    |> Enum.map(fn banking_analysis ->
      # Get the banking_debit association (has_one - single record, not a list)
      banking_debit = Map.get(banking_analysis, :sole_proprietorship_banking_debit, nil)

      case banking_debit do
        nil -> 0
        debit_record when is_map(debit_record) ->
          case Map.get(debit_record, :no_of_unique_emis, nil) do
            nil -> 0
            "" -> 0
            val when is_binary(val) ->
              case Integer.parse(val) do
                {int_val, _} -> int_val
                :error -> 0
              end
            val when is_integer(val) -> val
            val when is_float(val) -> round(val)
            _ -> 0
          end
        _ -> 0
      end
    end)
    |> Enum.sum()
  rescue
    _ -> 0
  end
end

# Calculate total EMIs served for applicant and co-applicant
applicant_emis_served = get_emis_served.(applicant_banking_analysis)
coapplicant_emis_served = get_emis_served.(coapplicant_banking_analysis)

# Calculate derived value: applicant + co-applicant
derived_emis_served = applicant_emis_served + coapplicant_emis_served

######################################################################
#                        ABB PROGRAM - LOAN AMOUNT COMPUTATION      #
######################################################################

# Helper functions
convert_to_number_loan = fn value ->
  case value do
    nil -> 0
    "" -> 0
    0 -> 0
    val when is_integer(val) -> val
    val when is_float(val) -> round(val)
    val when is_binary(val) ->
      trimmed = String.trim(val)
      if trimmed == "" do
        0
      else
        case Integer.parse(trimmed) do
          {int_val, _} -> int_val
          :error -> 0
        end
      end
    %Decimal{} = dec -> Decimal.to_float(dec) |> trunc()
    struct when is_map(struct) ->
      amount_val = Map.get(struct, :amount, nil) || Map.get(struct, "amount", nil) || Map.get(struct, :value, nil) || Map.get(struct, "value", nil)
      case amount_val do
        nil -> 0
        amt when is_number(amt) -> amt / 100
        _ -> 0
      end
    _ -> 0
  end
end

# Helper to extract business_credits from breakdown record (same as working banking score calculations)
extract_breakdown_business_credits_loan = fn breakdown_record ->
  credit = Map.get(breakdown_record, :sole_proprietorship_banking_analysis_breakdown_credit, nil) ||
           Map.get(breakdown_record, "sole_proprietorship_banking_analysis_breakdown_credit", nil) ||
           %{}

  business_credits = Map.get(credit, :business_credits, nil) ||
                     Map.get(credit, "business_credits", nil)

  convert_to_number_loan.(business_credits)
end

# Helper to extract total_credits from breakdown record
extract_breakdown_total_credits_loan = fn breakdown_record ->
  credit = Map.get(breakdown_record, :sole_proprietorship_banking_analysis_breakdown_credit, nil) ||
           Map.get(breakdown_record, "sole_proprietorship_banking_analysis_breakdown_credit", nil) ||
           %{}

  total_credits = Map.get(credit, :total_credits, nil) ||
                  Map.get(credit, "total_credits", nil)

  convert_to_number_loan.(total_credits)
end

# Calculate ABC L6M (g and h) using breakdowns (same approach as working ABB calculations)
applicant_abc_l6m = if length(applicant_banking_breakdowns) > 0 do
  months_to_use = min(length(applicant_banking_breakdowns), 6)
  l6m = Enum.take(applicant_banking_breakdowns, months_to_use)
  credits = Enum.map(l6m, extract_breakdown_business_credits_loan)
  if length(credits) > 0, do: Enum.sum(credits) / length(credits), else: 0
else
  0
end

coapplicant_abc_l6m = if length(coapplicant_banking_breakdowns) > 0 do
  months_to_use = min(length(coapplicant_banking_breakdowns), 6)
  l6m = Enum.take(coapplicant_banking_breakdowns, months_to_use)
  credits = Enum.map(l6m, extract_breakdown_business_credits_loan)
  if length(credits) > 0, do: Enum.sum(credits) / length(credits), else: 0
else
  0
end

# I = g + 0.5h
derived_abc_l6m = applicant_abc_l6m + (0.5 * coapplicant_abc_l6m)

# Calculate Average Credits L6M (G and H) using breakdowns
applicant_avg_credits_l6m = if length(applicant_banking_breakdowns) > 0 do
  months_to_use = min(length(applicant_banking_breakdowns), 6)
  l6m = Enum.take(applicant_banking_breakdowns, months_to_use)
  credits = Enum.map(l6m, extract_breakdown_total_credits_loan)
  if length(credits) > 0, do: Enum.sum(credits) / length(credits), else: 0
else
  0
end

coapplicant_avg_credits_l6m = if length(coapplicant_banking_breakdowns) > 0 do
  months_to_use = min(length(coapplicant_banking_breakdowns), 6)
  l6m = Enum.take(coapplicant_banking_breakdowns, months_to_use)
  credits = Enum.map(l6m, extract_breakdown_total_credits_loan)
  if length(credits) > 0, do: Enum.sum(credits) / length(credits), else: 0
else
  0
end

# Calculate total EMI obligations
all_loans = case sole_proprietorships do
    sp_list when is_list(sp_list) and length(sp_list) > 0 ->
      Enum.flat_map(sp_list, fn sp ->
        direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])
        credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
        credit_loans = if credit_info_list && length(credit_info_list) > 0 do
          credit_info = List.first(credit_info_list)
          Map.get(credit_info, :sole_proprietorship_existing_loans, [])
        else
          []
        end
        direct_loans ++ credit_loans
      end)
    _ -> []
  end

total_emi_obligations = all_loans
  |> Enum.filter(fn loan ->
    # Check for active status (schema uses lowercase "active")
    # Also include loans with no status set (as long as they have monthly_obligations)
    loan_status = Map.get(loan, :loan_status, nil) ||
                  Map.get(loan, "loan_status", nil) ||
                  ""
    status_lower = String.downcase(loan_status)
    # Include if active, or if status is empty/nil (assume active if not specified)
    status_lower == "active" || status_lower == ""
  end)
  |> Enum.map(fn loan ->
    # monthly_obligations is stored as a string field in the schema
    monthly_obligations = Map.get(loan, :monthly_obligations, nil) ||
                          Map.get(loan, "monthly_obligations", nil) ||
                          Map.get(loan, "Monthly obligations", nil)
    case monthly_obligations do
      nil -> 0
      val when is_binary(val) ->
        # Remove commas and parse string value (handles "8,111.00" format)
        cleaned_val = String.trim(val) |> String.replace(",", "")
        case Float.parse(cleaned_val) do
          {float_val, _} -> float_val
          :error -> 0
        end
      val when is_number(val) -> val
      %{amount: amount} when is_number(amount) -> amount / 100
      _ -> 0
    end
  end)
  |> Enum.sum()

applied_emi = case Map.get(loan_requirement || %{}, :affordable_emi, nil) do
  nil -> 0
  emi_struct when is_map(emi_struct) -> return_amount.(emi_struct)
  _ -> 0
end

total_emi_obligation = total_emi_obligations + applied_emi

# PD Score (placeholder - needs to be replaced with actual logic)
pd_score_output = ""

# Multiplier calculations
base_multiplier = 0.5

pd_multiplier = case pd_score_output do
  "green" -> 0.1
  "amber" -> 0.0
  "red" -> -0.1
  _ -> 0.0
end

abc_multiplier = cond do
  derived_abc_l6m > (4 * total_emi_obligation) -> 0.2
  derived_abc_l6m > (1 * total_emi_obligation) -> 0.0
  true -> -0.2
end

d_multiplier = cond do
  percent_change >= 20 -> 0.05
  percent_change >= 0 and percent_change < 20 -> 0.0
  true -> -0.1
end

emis_served_multiplier = cond do
  derived_emis_served >= 12 -> 0.05
  derived_emis_served >= 6 and derived_emis_served < 12 -> 0.0
  true -> -0.1
end

banking_multiplier = cond do
  banking_score_percentage >= 50 -> 0.05
  banking_score_percentage > 35 and banking_score_percentage < 50 -> 0.0
  true -> -0.1
end

credits_ratio = if (applicant_avg_credits_l6m + coapplicant_avg_credits_l6m) > 0 do
  (applicant_abc_l6m + coapplicant_abc_l6m) / (applicant_avg_credits_l6m + coapplicant_avg_credits_l6m)
else
  0
end

credits_ratio_multiplier = cond do
  credits_ratio >= 0.85 -> 0.05
  credits_ratio > 0.6 and credits_ratio < 0.85 -> 0.0
  true -> -0.1
end

total_multiplier = base_multiplier + pd_multiplier + abc_multiplier + d_multiplier + emis_served_multiplier + banking_multiplier + credits_ratio_multiplier

# Proposed EMI
proposed_emi = total_multiplier * derived_abb_l6m

# Loan tenure and IRR
loan_tenure = case Map.get(loan_requirement || %{}, :tenure, nil) do
  nil -> 24
  tenure when is_integer(tenure) -> tenure
  tenure when is_binary(tenure) ->
    case Integer.parse(tenure) do
      {int_val, _} -> int_val
      :error -> 24
    end
  _ -> 24
end

loan_irr = case Map.get(loan_requirement || %{}, :interest_rate, nil) do
  nil -> 28.0
  irr when is_number(irr) -> irr
  irr when is_binary(irr) ->
    case Float.parse(irr) do
      {float_val, _} -> float_val
      :error -> 28.0
    end
  _ -> 28.0
end

# Calculate loan amount using EMI formula
calculated_amount = if proposed_emi > 0 and loan_irr > 0 and loan_tenure > 0 do
  monthly_rate = loan_irr / 100 / 12
  one_plus_r_power_n = :math.pow(1 + monthly_rate, loan_tenure)
  numerator = one_plus_r_power_n - 1
  denominator = monthly_rate * one_plus_r_power_n
  if denominator > 0 do
    proposed_emi * (numerator / denominator)
  else
    0
  end
else
  0
end

# Round down to nearest 10000 and cap at 500000
rounded_amount = if calculated_amount > 0 do
  (Float.floor(calculated_amount / 10000)) * 10000
else
  0
end

final_loan_amount = if rounded_amount > 500000 do
  500000
else
  rounded_amount
end

# Create Multiplier Computation table
multiplier_computation_table = [
  ["Parameter", "Description", "Value"],
  ["PD score", String.capitalize(pd_score_output), "#{:erlang.float_to_binary(pd_multiplier * 1.0, decimals: 2)}"],
  ["Ratio of Derived ABC to Total EMI obligations", if total_emi_obligation > 0 do "#{:erlang.float_to_binary((derived_abc_l6m / total_emi_obligation) * 1.0, decimals: 4)}x" else "N/A" end, "#{:erlang.float_to_binary(abc_multiplier * 1.0, decimals: 2)}"],
  ["%age change of ABB in L3M compared to L6M", "#{:erlang.float_to_binary(percent_change * 1.0, decimals: 2)}%", "#{:erlang.float_to_binary(d_multiplier * 1.0, decimals: 2)}"],
  ["Total no of EMIs served from bank a/c", "#{round(derived_emis_served)}", "#{:erlang.float_to_binary(emis_served_multiplier * 1.0, decimals: 2)}"],
  ["Banking Score", "#{banking_score_percentage}%", "#{:erlang.float_to_binary(banking_multiplier * 1.0, decimals: 2)}"],
  ["Ratio of Business credits to total credits", "#{:erlang.float_to_binary(credits_ratio * 1.0, decimals: 4)}", "#{:erlang.float_to_binary(credits_ratio_multiplier * 1.0, decimals: 2)}"],
  ["Base Multiplier", "", "#{:erlang.float_to_binary(base_multiplier * 1.0, decimals: 2)}"],
  ["Total multiplier", "", "#{:erlang.float_to_binary(total_multiplier * 1.0, decimals: 2)}"]
]

# Create Loan Calculation table
loan_calculation_table = [
  ["Parameter", "Description", "Value"],
  ["Proposed EMI", "Proposed EMI = Total Multiplier × Derived ABB L6M", "₹#{:erlang.float_to_binary(proposed_emi * 1.0, decimals: 2)}"],
  ["Loan Tenure", "Loan tenure in months", "#{loan_tenure} months"],
  ["Loan IRR", "Interest Rate (Annual)", "#{:erlang.float_to_binary(loan_irr * 1.0, decimals: 2)}%"],
  ["Monthly Rate", "Monthly Interest Rate (IRR / 100 / 12)", "#{:erlang.float_to_binary((loan_irr / 100 / 12) * 1.0, decimals: 6)}"],
  ["Calculated Amount", "Loan amount calculated using EMI formula", "₹#{:erlang.float_to_binary(calculated_amount * 1.0, decimals: 2)}"],
  ["Rounded Amount", "Amount rounded down to nearest ₹10,000", "₹#{:erlang.float_to_binary(rounded_amount * 1.0, decimals: 2)}"],
  ["Final Loan Amount", "Final eligible loan amount (capped at ₹5,00,000)", ["badge-success", "₹#{:erlang.float_to_binary(final_loan_amount * 1.0, decimals: 2)}"]]
]

# Multiplier Computation and Loan Calculation tables will be added in the Summary section at the end

# Get statement period information for display
# Shows the overall statement period and the number of monthly breakdowns available
get_statement_period_display = fn banking_analysis_list, breakdowns_list ->
  if length(banking_analysis_list) == 0 do
    "No statement"
  else
    # Get earliest and latest dates from all statements
    all_from_dates = banking_analysis_list
    |> Enum.map(fn ba -> parse_date.(Map.get(ba, :statement_from, nil)) end)
    |> Enum.filter(fn d -> d != nil end)

    all_to_dates = banking_analysis_list
    |> Enum.map(fn ba -> parse_date.(Map.get(ba, :statement_to, nil)) end)
    |> Enum.filter(fn d -> d != nil end)

    earliest_from = if length(all_from_dates) > 0, do: Enum.min(all_from_dates, Date), else: nil
    latest_to = if length(all_to_dates) > 0, do: Enum.max(all_to_dates, Date), else: nil

    # Calculate total period
    total_period_months = if earliest_from != nil and latest_to != nil do
      days_diff = Date.diff(latest_to, earliest_from)
      if days_diff > 0, do: round(days_diff / 30.44), else: 0
    else
      0
    end

    # Number of monthly breakdowns available
    breakdown_count = length(breakdowns_list)

    if earliest_from != nil and latest_to != nil do
      from_str = Date.to_string(earliest_from)
      to_str = Date.to_string(latest_to)
      "#{breakdown_count} months (#{from_str} to #{to_str})"
    else
      if breakdown_count > 0 do
        "#{breakdown_count} months"
      else
        "Period not available"
      end
    end
  end
end

applicant_statement_period = get_statement_period_display.(applicant_banking_analysis, applicant_banking_breakdowns)
coapplicant_statement_period = get_statement_period_display.(coapplicant_banking_analysis, coapplicant_banking_breakdowns)

# Create ABB Summary table
abb_summary_data = [
  ["Statement Period", applicant_statement_period, coapplicant_statement_period, "", "", ""],
  ["ABB L6M", "₹#{:erlang.float_to_binary(applicant_abb_l6m * 1.0, decimals: 2)}", "₹#{:erlang.float_to_binary(coapplicant_abb_l6m * 1.0, decimals: 2)}", "₹#{:erlang.float_to_binary(derived_abb_l6m * 1.0, decimals: 2)}", status_l6m, remarks_l6m],
  ["ABB L3M", "₹#{:erlang.float_to_binary(applicant_abb_l3m * 1.0, decimals: 2)}", "₹#{:erlang.float_to_binary(coapplicant_abb_l3m * 1.0, decimals: 2)}", "₹#{:erlang.float_to_binary(derived_abb_l3m * 1.0, decimals: 2)}", status_l3m, remarks_l3m],
  ["% Change of ABB in L3M compared to L6M", "#{:erlang.float_to_binary(applicant_percent_change * 1.0, decimals: 2)}%", "#{:erlang.float_to_binary(coapplicant_percent_change * 1.0, decimals: 2)}%", "#{:erlang.float_to_binary(percent_change * 1.0, decimals: 2)}%", "", ""],
  ["Total no of EMIs served from bank a/c", "#{round(applicant_emis_served)}", "#{round(coapplicant_emis_served)}", "#{round(derived_emis_served)}", "", ""]
]

abb_summary_headers = ["Description", "Applicant", "Co-Applicant", "Derived", "Status", "Remarks/Next step"]
final_abb_summary_table = [abb_summary_headers | abb_summary_data]

# ABB summary will be added in the Summary section at the end

######################################################################
#                        ABB FAIL IF SECTION                       #
######################################################################

# Helper function for ABB fail conditions
get_abb_fail_data = fn criterion_name, get_value_fn, fail_condition_fn ->
  value = get_value_fn.()
  is_fail = fail_condition_fn.(value)

  # Handle input display with better nil handling
  input_display = case value do
    nil -> "Field value is empty"
    "" -> "Field value is empty"
    val when is_binary(val) ->
      if String.trim(val) == "" do
        "Field value is empty"
      else
        to_string(val)
      end
    val -> to_string(val)
  end

  # Handle remarks based on value status
  remarks = case value do
    nil -> "Field value is empty - Please check and capture value"
    "" -> "Field value is empty - Please check and capture value"
    val when is_binary(val) ->
      if String.trim(val) == "" do
        "Field value is empty - Please check and capture value"
      else
        ""
      end
    _ -> ""
  end

  # Color code based on fail condition
  fail_badge = if is_fail do
    ["badge-error", "FAIL"]
  else
    ["badge-success", "PASS"]
  end

  [criterion_name, input_display, fail_badge, remarks]
end

# 1. NO OF EMI BOUNCE IN L6M CHECK (> 2)
emi_bounce_l6m_fail_data = get_abb_fail_data.(
  "No of EMI bounce in L6M",
  fn ->
    # Get all banking analysis records from both applicant and co-applicant
    all_banking_analysis = case sole_proprietorships do
      sp_list when is_list(sp_list) and length(sp_list) > 0 ->
        sp_list
        |> Enum.flat_map(fn sp ->
          financial_info = Map.get(sp, :sole_proprietorship_financial_info, %{})
          bank_accounts = Map.get(financial_info, :sole_proprietorship_bank_accounts, [])

          bank_accounts
          |> Enum.flat_map(fn bank_account ->
            Map.get(bank_account, :sole_proprietorship_banking_analysis, [])
          end)
        end)
      _ -> []
    end

    # Helper function to extract EMI bounce count from a banking analysis record
    extract_emi_bounces = fn banking_analysis ->
      # First try to get from hygiene_check -> l6m_emi_bounces (for L6M data)
      hygiene_check = Map.get(banking_analysis, :sole_proprietorship_hygiene_check, %{})
      l6m_emi_bounces = Map.get(hygiene_check, :l6m_emi_bounces, nil)

      # If l6m_emi_bounces is not available, try no_of_emi_bounces from hygiene_check
      emi_bounces = if l6m_emi_bounces == nil do
        Map.get(hygiene_check, :no_of_emi_bounces, nil) ||
        Map.get(hygiene_check, "No of EMI Bounces*", nil) ||
        Map.get(hygiene_check, "no_of_emi_bounces", nil)
      else
        l6m_emi_bounces
      end

      # Also check UDF fields in banking_analysis
      emi_bounces = if emi_bounces == nil do
        udf = Map.get(banking_analysis, :udfd, %{})
        if udf do
          Map.get(udf, "No of EMI Bounces*", nil) ||
          Map.get(udf, "no_of_emi_bounces", nil) ||
          Map.get(udf, "L6M EMI Bounces*", nil)
        else
          nil
        end
      else
        emi_bounces
      end

      # Convert to integer
      case emi_bounces do
        nil -> 0
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        val when is_binary(val) ->
          case Integer.parse(val) do
            {int_val, _} -> int_val
            :error -> 0
          end
        _ -> 0
      end
    end

    # Sum up EMI bounces from ALL banking analysis records
    total_emi_bounces = all_banking_analysis
    |> Enum.map(extract_emi_bounces)
    |> Enum.sum()

    # Return the total (0 if no records found)
    if length(all_banking_analysis) > 0 do
      total_emi_bounces
    else
      0  # If no banking analysis records, default to 0
    end
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      bounce_count when is_integer(bounce_count) -> bounce_count > 2  # Fail if > 2, Pass if <= 2
      _ -> false
    end
  end
)

# 2. ABB L6M < 6000 CHECK (Applicant only)
abb_l6m_value = applicant_abb_l6m
abb_l6m_fail_data = get_abb_fail_data.(
  "ABB L6M < 6000 (Applicant)",
  fn ->
    # Use only applicant_abb_l6m (not including co-applicant)
    abb_l6m_value
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      abb_value when is_number(abb_value) -> abb_value < 6000  # Fail if < 6000
      _ -> false
    end
  end
)
# Format the display value for ABB L6M
abb_l6m_fail_data = if length(abb_l6m_fail_data) >= 2 do
  [criterion_name_l6m, _input_display_l6m, fail_badge_l6m, remarks_l6m] = abb_l6m_fail_data
  formatted_value_l6m = case abb_l6m_value do
    nil -> "Field value is empty"
    val when is_number(val) -> "₹#{:erlang.float_to_binary(val * 1.0, decimals: 2)}"
    _ -> to_string(abb_l6m_value)
  end
  [criterion_name_l6m, formatted_value_l6m, fail_badge_l6m, remarks_l6m]
else
  abb_l6m_fail_data
end

# 3. ABB L3M < 6000 CHECK (Applicant only)
abb_l3m_value = applicant_abb_l3m
abb_l3m_fail_data = get_abb_fail_data.(
  "ABB L3M < 6000 (Applicant)",
  fn ->
    # Use only applicant_abb_l3m (not including co-applicant)
    abb_l3m_value
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      abb_value when is_number(abb_value) -> abb_value < 6000  # Fail if < 6000
      _ -> false
    end
  end
)
# Format the display value for ABB L3M
abb_l3m_fail_data = if length(abb_l3m_fail_data) >= 2 do
  [criterion_name_l3m, _input_display_l3m, fail_badge_l3m, remarks_l3m] = abb_l3m_fail_data
  formatted_value_l3m = case abb_l3m_value do
    nil -> "Field value is empty"
    val when is_number(val) -> "₹#{:erlang.float_to_binary(val * 1.0, decimals: 2)}"
    _ -> to_string(abb_l3m_value)
  end
  [criterion_name_l3m, formatted_value_l3m, fail_badge_l3m, remarks_l3m]
else
  abb_l3m_fail_data
end

# 4. ABC < 3x APPLIED EMI CHECK
# Calculate average of all Business Credits from breakdown records
# Get banking analysis from both applicant and co-applicant
applicant_banking_analysis_for_abc = case sole_proprietorships do
  [sp | _] ->
    applicant_type = get_map_value.(sp, :applicant_type, "")
    if applicant_type == "Applicant" do
      financial_info = get_map_value.(sp, :sole_proprietorship_financial_info, %{})
      bank_accounts = get_map_value.(financial_info, :sole_proprietorship_bank_accounts, [])
      bank_accounts
      |> Enum.flat_map(fn bank_account ->
        get_map_value.(bank_account, :sole_proprietorship_banking_analysis, [])
      end)
    else
      []
    end
  _ -> []
end

coapplicant_banking_analysis_for_abc = case sole_proprietorships do
  sp_list when length(sp_list) > 1 ->
    coapplicant = Enum.find(sp_list, fn sp ->
      applicant_type = get_map_value.(sp, :applicant_type, "")
      String.downcase(to_string(applicant_type)) |> String.contains?("co")
    end)
    if coapplicant do
      financial_info = get_map_value.(coapplicant, :sole_proprietorship_financial_info, %{})
      bank_accounts = get_map_value.(financial_info, :sole_proprietorship_bank_accounts, [])
      bank_accounts
      |> Enum.flat_map(fn bank_account ->
        get_map_value.(bank_account, :sole_proprietorship_banking_analysis, [])
      end)
    else
      []
    end
  _ -> []
end

# Combine all banking analysis records
all_banking_analysis_for_abc = applicant_banking_analysis_for_abc ++ coapplicant_banking_analysis_for_abc

# Helper function to convert extracted value to number (handles Money structs)
convert_to_number_for_abc = fn value ->
  case value do
    nil -> 0
    "" -> 0
    0 -> 0
    val when is_integer(val) -> val
    val when is_float(val) -> round(val)
    val when is_binary(val) ->
      trimmed = String.trim(val)
      if trimmed == "" do
        0
      else
        case Integer.parse(trimmed) do
          {int_val, _} -> int_val
          :error -> 0
        end
      end
    %Decimal{} = dec -> Decimal.to_float(dec) |> trunc()
    struct when is_map(struct) ->
      # Money struct - extract amount and convert from paise to rupees
      amount_val = Map.get(struct, :amount, nil) ||
                  Map.get(struct, "amount", nil) ||
                  Map.get(struct, :value, nil) ||
                  Map.get(struct, "value", nil)
      case amount_val do
        nil -> 0
        amt when is_integer(amt) -> trunc(amt / 100)
        amt when is_float(amt) -> trunc(amt / 100)
        %Decimal{} = dec_amt ->
          Decimal.div(dec_amt, Decimal.new("100"))
          |> Decimal.to_float()
          |> trunc()
        _ -> 0
      end
    _ -> 0
  end
end

# Get all breakdown records from all banking analysis records
all_breakdown_records_for_abc = all_banking_analysis_for_abc
|> Enum.flat_map(fn ba ->
  breakdowns = Map.get(ba, :sole_proprietorship_banking_analysis_breakdowns, nil) ||
               Map.get(ba, "sole_proprietorship_banking_analysis_breakdowns", nil) ||
               []
  case breakdowns do
    list when is_list(list) -> list
    %{} = record -> [record]
    _ -> []
  end
end)

# Helper to extract business_credits from breakdown record
extract_breakdown_business_credits_for_abc = fn breakdown_record ->
  credit = Map.get(breakdown_record, :sole_proprietorship_banking_analysis_breakdown_credit, nil) ||
           Map.get(breakdown_record, "sole_proprietorship_banking_analysis_breakdown_credit", nil) ||
           %{}

  business_credits = Map.get(credit, :business_credits, nil) ||
                     Map.get(credit, "business_credits", nil)

  convert_to_number_for_abc.(business_credits)
end

# Calculate average Business Credits from all breakdown records
abc_value = if length(all_breakdown_records_for_abc) > 0 do
  all_credits = all_breakdown_records_for_abc |> Enum.map(extract_breakdown_business_credits_for_abc)
  sum = Enum.sum(all_credits)
  round(sum / length(all_breakdown_records_for_abc))
else
  0
end

# Get applied EMI from loan_requirement - try multiple fields
applied_emi_for_abc = case Map.get(loan_requirement || %{}, :affordable_emi, nil) do
  nil ->
    # Try :emi field
    case Map.get(loan_requirement || %{}, :emi, nil) do
      nil ->
        # Calculate EMI from loan amount, interest rate, and tenure
        # EMI = P * r * (1+r)^n / ((1+r)^n - 1)
        loan_amt = loan_amount || 0
        rate_annual = loan_irr || 28.0
        tenure_months = loan_tenure || 24

        if loan_amt > 0 and rate_annual > 0 and tenure_months > 0 do
          monthly_rate = rate_annual / 12.0 / 100.0
          one_plus_r_pow_n = :math.pow(1 + monthly_rate, tenure_months)
          emi_calculated = (loan_amt * monthly_rate * one_plus_r_pow_n) / (one_plus_r_pow_n - 1)
          round(emi_calculated)
        else
          nil
        end
      emi_struct when is_map(emi_struct) -> return_amount.(emi_struct)
      emi when is_number(emi) -> emi
      _ -> nil
    end
  emi_struct when is_map(emi_struct) -> return_amount.(emi_struct)
  emi when is_number(emi) -> emi
  _ -> nil
end

abc_emi_fail_data = get_abb_fail_data.(
  "ABC less than 3x Applied EMI",
  fn ->
    # Return both average ABC and 3 months of applied EMI for display
    if abc_value != nil and applied_emi_for_abc != nil do
      "#{abc_value} < #{applied_emi_for_abc * 3}"
    else
      nil
    end
  end,
  fn value ->
    # Check if average ABC < 3 months of applied EMI (3 * monthly_emi)
    case {abc_value, applied_emi_for_abc} do
      {abc, emi} when is_number(abc) and is_number(emi) and emi > 0 ->
        abc < (3 * emi)  # Compare average ABC to 3 months of applied EMI
      _ -> true  # Fail if either value is missing
    end
  end
)
# Format the display value for ABC < 3x Applied EMI
abc_emi_fail_data = if length(abc_emi_fail_data) >= 2 do
  [criterion_name_abc, _input_display_abc, fail_badge_abc, remarks_abc] = abc_emi_fail_data
  formatted_value_abc = case {abc_value, applied_emi_for_abc} do
    {abc, emi} when is_number(abc) and is_number(emi) and emi > 0 ->
      three_months_emi = emi * 3
      "Avg ABC: ₹#{:erlang.float_to_binary(abc * 1.0, decimals: 2)} vs 3x Applied EMI: ₹#{:erlang.float_to_binary(three_months_emi * 1.0, decimals: 2)} (₹#{:erlang.float_to_binary(emi * 1.0, decimals: 2)}/month)"
    _ -> "Field value is empty"
  end
  [criterion_name_abc, formatted_value_abc, fail_badge_abc, remarks_abc]
else
  abc_emi_fail_data
end

# 5. NO OF EARNING MEMBERS <= 1 CHECK
earning_members_fail_data = get_abb_fail_data.(
  "No of earning members <= 1",
  fn ->
    # Get earning members from applicant's sole_proprietorship
    case sole_proprietorships do
      sp_list when is_list(sp_list) and length(sp_list) > 0 ->
        applicant = Enum.find(sp_list, fn sp ->
          Map.get(sp, :applicant_type, "") == "Applicant"
        end)
        if applicant do
          (applicant |> Map.get(:sole_proprietorship_family_info) || %{}) |> Map.get(:no_earning_members, nil)
        else
          # Fallback to first if no applicant found
          [sp | _] = sp_list
          (sp |> Map.get(:sole_proprietorship_family_info) || %{}) |> Map.get(:no_earning_members, nil)
        end
      _ -> nil
    end
  end,
  fn value ->
    # Convert value to integer if it's a string
    earning_count = case value do
      nil -> nil
      val when is_integer(val) -> val
      val when is_binary(val) ->
        case Integer.parse(String.trim(val)) do
          {int_val, _} -> int_val
          :error -> nil
        end
      _ -> nil
    end

    case earning_count do
      nil -> true  # Field value is empty = FAIL
      count when is_integer(count) -> count <= 1  # Fail if <= 1, Pass if > 1
      _ -> true  # Unknown format = FAIL
    end
  end
)

# 6. NO OF PERSONAL LOAN/BUSINESS LOAN/GOLD LOAN IN L6M > 1 CHECK
# Get all loans from both applicant and co-applicant
all_loans_l6m = case sole_proprietorships do
  sp_list when is_list(sp_list) and length(sp_list) > 0 ->
    sp_list
    |> Enum.flat_map(fn sp ->
      # Get direct existing loans
      direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])

      # Get loans from credit info
      credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
      credit_loans = if credit_info_list && length(credit_info_list) > 0 do
        credit_info = List.first(credit_info_list)
        Map.get(credit_info, :sole_proprietorship_existing_loans, [])
      else
        []
      end

      direct_loans ++ credit_loans
    end)
  _ -> []
end

# Calculate 6 months ago date
six_months_ago = Date.add(Date.utc_today(), -180)

# Filter loans for Personal Loan, Business Loan, or Gold Loan in L6M
loans_l6m_count = all_loans_l6m
|> Enum.filter(fn loan ->
  loan_type = Map.get(loan, :loan_type, "")

  # Check if loan type matches
  is_target_loan = loan_type in ["Personal Loan", "Business Loan", "Gold Loan"]

  if is_target_loan do
    # Check if loan is in L6M:
    # 1. If loan is Active, consider it as in L6M
    loan_status = Map.get(loan, :loan_status, "")
    is_active = loan_status == "Active"

    # 2. Check disbursement date if available
    has_recent_disbursement = case Map.get(loan, :loan_disbursement_date, nil) do
      nil ->
        # Try UDF field
        udf = Map.get(loan, :udfd, %{})
        case Map.get(udf, "Loan disbursement date*", nil) ||
             Map.get(udf, "Loan Disbursement Date*", nil) ||
             Map.get(udf, "Disbursement Date*", nil) do
          nil -> false
          %Date{} = disbursement_date -> Date.compare(disbursement_date, six_months_ago) == :gt
          date_str when is_binary(date_str) ->
            case Date.from_iso8601(date_str) do
              {:ok, disbursement_date} -> Date.compare(disbursement_date, six_months_ago) == :gt
              _ -> false
            end
          _ -> false
        end
      disbursement_date when is_binary(disbursement_date) ->
        case Date.from_iso8601(disbursement_date) do
          {:ok, date} -> Date.compare(date, six_months_ago) == :gt
          _ -> false
        end
      disbursement_date when is_struct(disbursement_date, Date) ->
        Date.compare(disbursement_date, six_months_ago) == :gt
      _ -> false
    end

    # 3. Check if loan was taken recently (if no specific date, check if it's active)
    is_active || has_recent_disbursement
  else
    false
  end
end)
|> length()

personal_business_gold_loans_l6m_fail_data = get_abb_fail_data.(
  "No of Personal Loan/Business Loan/Gold Loan in L6M > 1",
  fn ->
    loans_l6m_count
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      count when is_integer(count) -> count > 1  # Fail if > 1, Pass if <= 1
      _ -> false
    end
  end
)

# 7. NO OF LIVE PERSONAL LOAN/BUSINESS LOAN/GOLD LOAN > 4 CHECK
# Get all loans from both applicant and co-applicant
all_loans_live = case sole_proprietorships do
  sp_list when is_list(sp_list) and length(sp_list) > 0 ->
    sp_list
    |> Enum.flat_map(fn sp ->
      # Get direct existing loans
      direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, [])

      # Get loans from credit info
      credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)
      credit_loans = if credit_info_list && length(credit_info_list) > 0 do
        credit_info = List.first(credit_info_list)
        Map.get(credit_info, :sole_proprietorship_existing_loans, [])
      else
        []
      end

      direct_loans ++ credit_loans
    end)
  _ -> []
end

# Filter for live (Active) Personal Loan, Business Loan, or Gold Loan
live_loans_count = all_loans_live
|> Enum.filter(fn loan ->
  loan_type = Map.get(loan, :loan_type, "")
  loan_status = Map.get(loan, :loan_status, "")

  # Check if loan type matches and status is Active (live)
  loan_type in ["Personal Loan", "Business Loan", "Gold Loan"] &&
  loan_status == "Active"
end)
|> length()

live_loans_fail_data = get_abb_fail_data.(
  "No of live Personal Loan/Business loan/Gold loan > 4",
  fn ->
    live_loans_count
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      count when is_integer(count) -> count > 4  # Fail if > 4, Pass if <= 4
      _ -> false
    end
  end
)

# Create ABB fail summary table
abb_fail_all_data = [
  emi_bounce_l6m_fail_data,
  abb_l6m_fail_data,
  abb_l3m_fail_data,
  abc_emi_fail_data,
  earning_members_fail_data,
  personal_business_gold_loans_l6m_fail_data,
  live_loans_fail_data
]

abb_fail_headers = ["Criteria", "Input Value", "Status", "Remarks/Next step of action"]
final_abb_fail_table = [abb_fail_headers | abb_fail_all_data]

# ABB fail summary will be added in the Summary section at the end

######################################################################
#                        BANKING FAIL IF SECTION                    #
######################################################################

# Helper function for Banking fail conditions (same as ABB fail conditions)
get_banking_fail_data = fn criterion_name, get_value_fn, fail_condition_fn ->
  value = get_value_fn.()
  is_fail = fail_condition_fn.(value)

  # Handle input display with better nil handling
  input_display = case value do
    nil -> "Field value is empty"
    "" -> "Field value is empty"
    val when is_binary(val) ->
      if String.trim(val) == "" do
        "Field value is empty"
      else
        to_string(val)
      end
    val -> to_string(val)
  end

  # Handle remarks based on value status
  remarks = case value do
    nil -> "Field value is empty - Please check and capture value"
    "" -> "Field value is empty - Please check and capture value"
    val when is_binary(val) ->
      if String.trim(val) == "" do
        "Field value is empty - Please check and capture value"
      else
        ""
      end
    _ -> ""
  end

  # Color code based on fail condition
  fail_badge = if is_fail do
    ["badge-error", "FAIL"]
  else
    ["badge-success", "PASS"]
  end

  [criterion_name, input_display, fail_badge, remarks]
end

# 1. ABB < 6000 CHECK (Applicant)
banking_abb_value = applicant_abb_l6m
banking_abb_fail_data = get_banking_fail_data.(
  "ABB < 6000",
  fn ->
    # Use applicant_abb_l6m value already calculated above
    banking_abb_value
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      abb_value when is_number(abb_value) -> abb_value < 6000  # Fail if < 6000, Pass if >= 6000
      _ -> false
    end
  end
)
# Format the display value for ABB < 6000
banking_abb_fail_data = if length(banking_abb_fail_data) >= 2 do
  [criterion_name_banking_abb, _input_display_banking_abb, fail_badge_banking_abb, remarks_banking_abb] = banking_abb_fail_data
  formatted_value_banking_abb = case banking_abb_value do
    nil -> "Field value is empty"
    val when is_number(val) -> "₹#{:erlang.float_to_binary(val * 1.0, decimals: 2)}"
    _ -> to_string(banking_abb_value)
  end
  [criterion_name_banking_abb, formatted_value_banking_abb, fail_badge_banking_abb, remarks_banking_abb]
else
  banking_abb_fail_data
end

# 2. NO OF DEBIT TRANSACTIONS IN LAST 1 MONTH < 1 CHECK
# Get banking analysis records separately for applicant and co-applicant
applicant_banking_analysis_l1m = case sole_proprietorships do
  sp_list when is_list(sp_list) and length(sp_list) > 0 ->
    applicant = Enum.find(sp_list, fn sp ->
      get_map_value.(sp, :applicant_type, "") == "Applicant"
    end)
    if applicant do
      financial_info = get_map_value.(applicant, :sole_proprietorship_financial_info, %{})
      bank_accounts = get_map_value.(financial_info, :sole_proprietorship_bank_accounts, [])
      bank_accounts
      |> Enum.flat_map(fn bank_account ->
        get_map_value.(bank_account, :sole_proprietorship_banking_analysis, [])
      end)
    else
      # Fallback to first SP if no applicant type found
      [sp | _] = sp_list
      financial_info = get_map_value.(sp, :sole_proprietorship_financial_info, %{})
      bank_accounts = get_map_value.(financial_info, :sole_proprietorship_bank_accounts, [])
      bank_accounts
      |> Enum.flat_map(fn bank_account ->
        get_map_value.(bank_account, :sole_proprietorship_banking_analysis, [])
      end)
    end
  _ -> []
end

coapplicant_banking_analysis_l1m = case sole_proprietorships do
  sp_list when is_list(sp_list) ->
    coapplicant = Enum.find(sp_list, fn sp ->
      get_map_value.(sp, :applicant_type, "") == "Co-Applicant"
    end)
    if coapplicant do
      financial_info = get_map_value.(coapplicant, :sole_proprietorship_financial_info, %{})
      bank_accounts = get_map_value.(financial_info, :sole_proprietorship_bank_accounts, [])
      bank_accounts
      |> Enum.flat_map(fn bank_account ->
        get_map_value.(bank_account, :sole_proprietorship_banking_analysis, [])
      end)
    else
      []
    end
  _ -> []
end

# Helper function to get the latest last_transaction_date from banking analysis records
# This determines which person has the most recent transaction activity
get_latest_transaction_date = fn banking_analysis_list ->
  banking_analysis_list
  |> Enum.map(fn banking_analysis ->
    # First try last_transaction_date (most accurate for latest activity)
    case Map.get(banking_analysis, :last_transaction_date, nil) do
      %Date{} = date -> date
      date_str when is_binary(date_str) ->
        case Date.from_iso8601(date_str) do
          {:ok, date} -> date
          _ -> nil
        end
      _ ->
        # Fallback to statement_to if last_transaction_date is not available
        case Map.get(banking_analysis, :statement_to, nil) do
          %Date{} = date -> date
          date_str when is_binary(date_str) ->
            case Date.from_iso8601(date_str) do
              {:ok, date} -> date
              _ -> nil
            end
          _ -> nil
        end
    end
  end)
  |> Enum.filter(fn date -> date != nil end)
  |> Enum.sort({:desc, Date})
  |> List.first()
end

# Get latest transaction dates for applicant and co-applicant
applicant_latest_date = get_latest_transaction_date.(applicant_banking_analysis_l1m)
coapplicant_latest_date = get_latest_transaction_date.(coapplicant_banking_analysis_l1m)

# Determine which one has the latest statement and use that person's banking analysis
# Compare dates and select the person with the most recent statement
banking_analysis_to_use = cond do
  # Both have dates - compare them
  applicant_latest_date != nil and coapplicant_latest_date != nil ->
    case Date.compare(applicant_latest_date, coapplicant_latest_date) do
      :gt -> applicant_banking_analysis_l1m  # Applicant has later date
      :eq -> applicant_banking_analysis_l1m  # Same date, use applicant
      :lt -> coapplicant_banking_analysis_l1m  # Co-applicant has later date
    end
  # Only co-applicant has a date
  applicant_latest_date == nil and coapplicant_latest_date != nil ->
    coapplicant_banking_analysis_l1m
  # Only applicant has a date
  applicant_latest_date != nil and coapplicant_latest_date == nil ->
    applicant_banking_analysis_l1m
  # Neither has a date
  true -> []
end

# Helper function to get the latest statement from banking analysis records
get_latest_statement = fn banking_analysis_list ->
  banking_analysis_list
  |> Enum.sort_by(fn banking_analysis ->
    case Map.get(banking_analysis, :statement_to, nil) do
      %Date{} = date -> date
      date_str when is_binary(date_str) ->
        case Date.from_iso8601(date_str) do
          {:ok, date} -> date
          _ -> ~D[1900-01-01]
        end
      _ -> ~D[1900-01-01]
    end
  end, {:desc, Date})
  |> List.first()
end

# Get latest statements from both applicant and co-applicant
applicant_latest_statement = get_latest_statement.(applicant_banking_analysis_l1m)
coapplicant_latest_statement = get_latest_statement.(coapplicant_banking_analysis_l1m)

# Helper function to extract debit transactions from a banking analysis record
extract_debit_transactions = fn banking_analysis ->
  case banking_analysis do
    nil -> 0
    ba ->
      # Get the banking_debit association (has_one - single record, not a list)
      banking_debit = Map.get(ba, :sole_proprietorship_banking_debit, nil)

      case banking_debit do
        nil -> 0
        banking_debit when is_map(banking_debit) ->
          case Map.get(banking_debit, :no_of_debit_transactions, nil) do
            nil -> 0
            "" -> 0
            val when is_binary(val) ->
              case Integer.parse(String.trim(val)) do
                {int_val, _} -> int_val
                :error -> 0
              end
            val when is_integer(val) -> val
            val when is_float(val) -> round(val)
            _ -> 0
          end
        _ -> 0
      end
  end
end

# Get debit transactions from both applicant and co-applicant latest statements and sum them
applicant_debit_l1m = extract_debit_transactions.(applicant_latest_statement)
coapplicant_debit_l1m = extract_debit_transactions.(coapplicant_latest_statement)
debit_transactions_l1m = applicant_debit_l1m + coapplicant_debit_l1m

debit_transactions_l1m_fail_data = get_banking_fail_data.(
  "No of debit transactions in Last 1 Month < 1",
  fn ->
    debit_transactions_l1m
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      count when is_integer(count) -> count < 1  # Fail if < 1, Pass if >= 1
      _ -> false
    end
  end
)

# 3. NO OF CREDIT TRANSACTIONS IN LAST 1 MONTH < 1 CHECK
# Sum credit transactions from both applicant and co-applicant latest statements
# Helper function to extract credit transactions from a banking analysis record
extract_credit_transactions = fn banking_analysis ->
  case banking_analysis do
    nil -> 0
    ba ->
      # Get the banking_credit association (has_one - single record, not a list)
      banking_credit = Map.get(ba, :sole_proprietorship_banking_credit, nil)

      case banking_credit do
        nil -> 0
        banking_credit when is_map(banking_credit) ->
          case Map.get(banking_credit, :no_of_credit_transactions, nil) do
            nil -> 0
            "" -> 0
            val when is_binary(val) ->
              case Integer.parse(String.trim(val)) do
                {int_val, _} -> int_val
                :error -> 0
              end
            val when is_integer(val) -> val
            val when is_float(val) -> round(val)
            _ -> 0
          end
        _ -> 0
      end
  end
end

# Get credit transactions from both applicant and co-applicant latest statements and sum them
applicant_credit_l1m = extract_credit_transactions.(applicant_latest_statement)
coapplicant_credit_l1m = extract_credit_transactions.(coapplicant_latest_statement)
credit_transactions_l1m = applicant_credit_l1m + coapplicant_credit_l1m

credit_transactions_l1m_fail_data = get_banking_fail_data.(
  "No of credit transactions in Last 1 Month < 1",
  fn ->
    credit_transactions_l1m
  end,
  fn value ->
    case value do
      nil -> true  # Field value is empty = FAIL
      count when is_integer(count) -> count < 1  # Fail if < 1, Pass if >= 1
      _ -> false
    end
  end
)

# 4. NO OF EMI BOUNCED IN LAST 3 MONTH >= 3 CHECK (conditional on EMIs served)
# Consider both applicant and co-applicant - sum L3M data from both
# Get the latest statement date from all banking analysis records to determine L3M period
all_banking_analysis_for_l3m = applicant_banking_analysis_l1m ++ coapplicant_banking_analysis_l1m

# Find the latest statement_to date from all records
latest_statement_date = all_banking_analysis_for_l3m
|> Enum.map(fn banking_analysis ->
  case Map.get(banking_analysis, :statement_to, nil) do
    %Date{} = date -> date
    date_str when is_binary(date_str) ->
      case Date.from_iso8601(date_str) do
        {:ok, date} -> date
        _ -> nil
      end
    _ -> nil
  end
end)
|> Enum.filter(fn date -> date != nil end)
|> Enum.sort({:desc, Date})
|> List.first()

# Calculate 3 months before the latest statement date (not from today)
three_months_before_latest = case latest_statement_date do
  nil -> Date.add(Date.utc_today(), -90)  # Fallback to today - 90 days
  latest_date -> Date.add(latest_date, -90)
end

# Helper function to filter banking analysis records for L3M
# Based on the latest statement date, not today's date
filter_l3m_records = fn banking_analysis_list ->
  banking_analysis_list
  |> Enum.filter(fn banking_analysis ->
    # Check if statement_to date is within 3 months of the latest statement date
    case Map.get(banking_analysis, :statement_to, nil) do
      %Date{} = statement_to_date ->
        Date.compare(statement_to_date, three_months_before_latest) == :gt ||
        Date.compare(statement_to_date, three_months_before_latest) == :eq
      statement_to when is_binary(statement_to) ->
        case Date.from_iso8601(statement_to) do
          {:ok, date} ->
            Date.compare(date, three_months_before_latest) == :gt ||
            Date.compare(date, three_months_before_latest) == :eq
          _ -> false
        end
      _ -> false
    end
  end)
end

# Get L3M banking analysis records from both applicant and co-applicant
applicant_banking_analysis_l3m = filter_l3m_records.(applicant_banking_analysis_l1m)
coapplicant_banking_analysis_l3m = filter_l3m_records.(coapplicant_banking_analysis_l1m)

# Combine both lists (sum data from both applicant and co-applicant)
banking_analysis_l3m = applicant_banking_analysis_l3m ++ coapplicant_banking_analysis_l3m

# Extract EMI bounces from L3M records
extract_emi_bounces_l3m = fn banking_analysis ->
  hygiene_check = Map.get(banking_analysis, :sole_proprietorship_hygiene_check, %{})

  # First try l3m_emi_bounces (if available)
  l3m_emi_bounces = Map.get(hygiene_check, :l3m_emi_bounces, nil)

  # If l3m_emi_bounces is not available, try no_of_emi_bounces from hygiene_check
  emi_bounces = if l3m_emi_bounces == nil do
    Map.get(hygiene_check, :no_of_emi_bounces, nil) ||
    Map.get(hygiene_check, "No of EMI Bounces*", nil) ||
    Map.get(hygiene_check, "no_of_emi_bounces", nil)
  else
    l3m_emi_bounces
  end

  # Also check UDF fields
  emi_bounces = if emi_bounces == nil do
    udf = Map.get(banking_analysis, :udfd, %{})
    if udf do
      Map.get(udf, "No of EMI Bounces*", nil) ||
      Map.get(udf, "no_of_emi_bounces", nil) ||
      Map.get(udf, "L3M EMI Bounces*", nil)
    else
      nil
    end
  else
    emi_bounces
  end

  # Convert to integer
  case emi_bounces do
    nil -> 0
    val when is_integer(val) -> val
    val when is_float(val) -> round(val)
    val when is_binary(val) ->
      case Integer.parse(String.trim(val)) do
        {int_val, _} -> int_val
        :error -> 0
      end
    _ -> 0
  end
end

# Extract EMIs served from L3M records
extract_emis_served_l3m = fn banking_analysis ->
  banking_debit = Map.get(banking_analysis, :sole_proprietorship_banking_debit, nil)

  case banking_debit do
    nil -> 0
    debit_record when is_map(debit_record) ->
      case Map.get(debit_record, :no_of_unique_emis, nil) do
        nil -> 0
        "" -> 0
        val when is_binary(val) ->
          case Integer.parse(String.trim(val)) do
            {int_val, _} -> int_val
            :error -> 0
          end
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        _ -> 0
      end
    _ -> 0
  end
end

# Sum EMI bounces and EMIs served from L3M records
total_emi_bounces_l3m = banking_analysis_l3m
|> Enum.map(extract_emi_bounces_l3m)
|> Enum.sum()

total_emis_served_l3m = banking_analysis_l3m
|> Enum.map(extract_emis_served_l3m)
|> Enum.sum()

# Conditional logic: Fail if EMI bounced >= 3, only if EMIs served (No of Unique EMIs) > 10
# Otherwise pass
# Note: EMIs served = No of Unique EMIs* from banking_debit
emi_bounce_l3m_fail_data = get_banking_fail_data.(
  "No of EMI bounced in Last 3 Month >= 3 (if EMIs served > 10)",
  fn ->
    if total_emis_served_l3m > 10 do
      "EMI Bounces: #{total_emi_bounces_l3m}, EMIs served (Unique EMIs): #{total_emis_served_l3m}"
    else
      "EMI Bounces: #{total_emi_bounces_l3m}, EMIs served (Unique EMIs): #{total_emis_served_l3m}"
    end
  end,
  fn _value ->
    # If EMIs served (No of Unique EMIs) <= 10, always pass
    if total_emis_served_l3m <= 10 do
      false  # Pass
    else
      # If EMIs served (No of Unique EMIs) > 10, fail if EMI bounced >= 3
      case total_emi_bounces_l3m do
        nil -> true  # Field value is empty = FAIL
        bounces when is_integer(bounces) -> bounces >= 3  # Fail if >= 3, Pass if < 3
        _ -> false
      end
    end
  end
)

# 5. NO OF IW CHEQUE RETURNS IN LAST 3 MONTH >= 3 CHECK (conditional on Cheque issued)
# Consider both applicant and co-applicant - sum L3M data from both
# Use the same banking_analysis_l3m that was already filtered above

# Extract IW cheque returns from L3M records
extract_iw_cheque_returns_l3m = fn banking_analysis ->
  hygiene_check = Map.get(banking_analysis, :sole_proprietorship_hygiene_check, %{})

  # First try l3m_iw_cheque_returns (if available)
  l3m_iw_cheque_returns = Map.get(hygiene_check, :l3m_iw_cheque_returns, nil)

  # If l3m_iw_cheque_returns is not available, try no_of_iw_cheque_returns from hygiene_check
  iw_cheque_returns = if l3m_iw_cheque_returns == nil do
    Map.get(hygiene_check, :no_of_iw_cheque_returns, nil) ||
    Map.get(hygiene_check, "No of IW Cheque Returns*", nil) ||
    Map.get(hygiene_check, "no_of_iw_cheque_returns", nil)
  else
    l3m_iw_cheque_returns
  end

  # Also check UDF fields
  iw_cheque_returns = if iw_cheque_returns == nil do
    udf = Map.get(banking_analysis, :udfd, %{})
    if udf do
      Map.get(udf, "No of IW Cheque Returns*", nil) ||
      Map.get(udf, "no_of_iw_cheque_returns", nil) ||
      Map.get(udf, "L3M IW Cheque Returns*", nil)
    else
      nil
    end
  else
    iw_cheque_returns
  end

  # Convert to integer
  case iw_cheque_returns do
    nil -> 0
    val when is_integer(val) -> val
    val when is_float(val) -> round(val)
    val when is_binary(val) ->
      case Integer.parse(String.trim(val)) do
        {int_val, _} -> int_val
        :error -> 0
      end
    _ -> 0
  end
end

# Extract cheque issued from L3M records
# Cheque issued might be stored in banking_debit or hygiene_check
extract_cheque_issued_l3m = fn banking_analysis ->
  hygiene_check = Map.get(banking_analysis, :sole_proprietorship_hygiene_check, %{})

  # First try l3m_cheque_issued (if available)
  l3m_cheque_issued = Map.get(hygiene_check, :l3m_cheque_issued, nil)

  # If l3m_cheque_issued is not available, try no_of_cheque_issued or similar fields
  cheque_issued = if l3m_cheque_issued == nil do
    Map.get(hygiene_check, :no_of_cheque_issued, nil) ||
    Map.get(hygiene_check, "No of Cheque Issued*", nil) ||
    Map.get(hygiene_check, "no_of_cheque_issued", nil) ||
    Map.get(hygiene_check, :cheque_issued, nil)
  else
    l3m_cheque_issued
  end

  # Also check UDF fields
  cheque_issued = if cheque_issued == nil do
    udf = Map.get(banking_analysis, :udfd, %{})
    if udf do
      Map.get(udf, "No of Cheque Issued*", nil) ||
      Map.get(udf, "no_of_cheque_issued", nil) ||
      Map.get(udf, "L3M Cheque Issued*", nil) ||
      Map.get(udf, "Cheque Issued*", nil)
    else
      nil
    end
  else
    cheque_issued
  end

  # Convert to integer
  case cheque_issued do
    nil -> 0
    val when is_integer(val) -> val
    val when is_float(val) -> round(val)
    val when is_binary(val) ->
      case Integer.parse(String.trim(val)) do
        {int_val, _} -> int_val
        :error -> 0
      end
    _ -> 0
  end
end

# Sum IW cheque returns and cheque issued from L3M records
total_iw_cheque_returns_l3m = banking_analysis_l3m
|> Enum.map(extract_iw_cheque_returns_l3m)
|> Enum.sum()

total_cheque_issued_l3m = banking_analysis_l3m
|> Enum.map(extract_cheque_issued_l3m)
|> Enum.sum()

# Conditional logic: Fail if IW cheque returns >= 3, only if Cheque issued > 10
# Otherwise pass
iw_cheque_returns_l3m_fail_data = get_banking_fail_data.(
  "No of IW Cheque Returns* in Last 3 Month >= 3 (if Cheque issued > 10)",
  fn ->
    if total_cheque_issued_l3m > 10 do
      "IW Cheque Returns: #{total_iw_cheque_returns_l3m}, Cheque issued: #{total_cheque_issued_l3m}"
    else
      "IW Cheque Returns: #{total_iw_cheque_returns_l3m}, Cheque issued: #{total_cheque_issued_l3m}"
    end
  end,
  fn _value ->
    # If Cheque issued <= 10, always pass
    if total_cheque_issued_l3m <= 10 do
      false  # Pass
    else
      # If Cheque issued > 10, fail if IW cheque returns >= 3
      case total_iw_cheque_returns_l3m do
        nil -> true  # Field value is empty = FAIL
        returns when is_integer(returns) -> returns >= 3  # Fail if >= 3, Pass if < 3
        _ -> false
      end
    end
  end
)

# 6. NO OF EMI BOUNCED IN LAST 1 MONTH > 0 CHECK (conditional on Unique EMIs in L1M)
# Consider both applicant and co-applicant - use their latest statements
# Get the latest statement date from all banking analysis records to determine L1M period
all_banking_analysis_for_l1m = applicant_banking_analysis_l1m ++ coapplicant_banking_analysis_l1m

# Find the latest statement_to date from all records
latest_statement_date_l1m = all_banking_analysis_for_l1m
|> Enum.map(fn banking_analysis ->
  case Map.get(banking_analysis, :statement_to, nil) do
    %Date{} = date -> date
    date_str when is_binary(date_str) ->
      case Date.from_iso8601(date_str) do
        {:ok, date} -> date
        _ -> nil
      end
    _ -> nil
  end
end)
|> Enum.filter(fn date -> date != nil end)
|> Enum.sort({:desc, Date})
|> List.first()

# Calculate 1 month before the latest statement date (not from today)
one_month_before_latest = case latest_statement_date_l1m do
  nil -> Date.add(Date.utc_today(), -30)  # Fallback to today - 30 days
  latest_date -> Date.add(latest_date, -30)
end

# Filter banking analysis records for L1M from both applicant and co-applicant
# Based on the latest statement date, not today's date
filter_l1m_records = fn banking_analysis_list ->
  banking_analysis_list
  |> Enum.filter(fn banking_analysis ->
    # Check if statement_to date is within 1 month of the latest statement date
    case Map.get(banking_analysis, :statement_to, nil) do
      %Date{} = statement_to_date ->
        Date.compare(statement_to_date, one_month_before_latest) == :gt ||
        Date.compare(statement_to_date, one_month_before_latest) == :eq
      statement_to when is_binary(statement_to) ->
        case Date.from_iso8601(statement_to) do
          {:ok, date} ->
            Date.compare(date, one_month_before_latest) == :gt ||
            Date.compare(date, one_month_before_latest) == :eq
          _ -> false
        end
      _ -> false
    end
  end)
end

# Get L1M banking analysis records from both applicant and co-applicant
applicant_banking_analysis_l1m_filtered = filter_l1m_records.(applicant_banking_analysis_l1m)
coapplicant_banking_analysis_l1m_filtered = filter_l1m_records.(coapplicant_banking_analysis_l1m)

# Combine both lists (sum data from both applicant and co-applicant)
banking_analysis_l1m_emi = applicant_banking_analysis_l1m_filtered ++ coapplicant_banking_analysis_l1m_filtered

# Extract EMI bounces from L1M records
extract_emi_bounces_l1m = fn banking_analysis ->
  hygiene_check = Map.get(banking_analysis, :sole_proprietorship_hygiene_check, %{})

  # First try l1m_emi_bounces (if available)
  l1m_emi_bounces = Map.get(hygiene_check, :l1m_emi_bounces, nil)

  # If l1m_emi_bounces is not available, try no_of_emi_bounces from hygiene_check
  emi_bounces = if l1m_emi_bounces == nil do
    Map.get(hygiene_check, :no_of_emi_bounces, nil) ||
    Map.get(hygiene_check, "No of EMI Bounces*", nil) ||
    Map.get(hygiene_check, "no_of_emi_bounces", nil)
  else
    l1m_emi_bounces
  end

  # Also check UDF fields
  emi_bounces = if emi_bounces == nil do
    udf = Map.get(banking_analysis, :udfd, %{})
    if udf do
      Map.get(udf, "No of EMI Bounces*", nil) ||
      Map.get(udf, "no_of_emi_bounces", nil) ||
      Map.get(udf, "L1M EMI Bounces*", nil)
    else
      nil
    end
  else
    emi_bounces
  end

  # Convert to integer
  case emi_bounces do
    nil -> 0
    val when is_integer(val) -> val
    val when is_float(val) -> round(val)
    val when is_binary(val) ->
      case Integer.parse(String.trim(val)) do
        {int_val, _} -> int_val
        :error -> 0
      end
    _ -> 0
  end
end

# Extract Unique EMIs (EMIs served) from L1M records
extract_unique_emis_l1m = fn banking_analysis ->
  banking_debit = Map.get(banking_analysis, :sole_proprietorship_banking_debit, nil)

  case banking_debit do
    nil -> 0
    debit_record when is_map(debit_record) ->
      case Map.get(debit_record, :no_of_unique_emis, nil) do
        nil -> 0
        "" -> 0
        val when is_binary(val) ->
          case Integer.parse(String.trim(val)) do
            {int_val, _} -> int_val
            :error -> 0
          end
        val when is_integer(val) -> val
        val when is_float(val) -> round(val)
        _ -> 0
      end
    _ -> 0
  end
end

# Sum EMI bounces and Unique EMIs from L1M records
total_emi_bounces_l1m = banking_analysis_l1m_emi
|> Enum.map(extract_emi_bounces_l1m)
|> Enum.sum()

total_unique_emis_l1m = banking_analysis_l1m_emi
|> Enum.map(extract_unique_emis_l1m)
|> Enum.sum()

# Conditional logic: Fail if EMI bounced > 0, only if Unique EMIs > 10
# Otherwise pass
emi_bounce_l1m_fail_data = get_banking_fail_data.(
  "No of EMI bounced in Last 1 Month > 0 (if Unique EMIs in L1M > 10)",
  fn ->
    if total_unique_emis_l1m > 10 do
      "EMI Bounces: #{total_emi_bounces_l1m}, Unique EMIs: #{total_unique_emis_l1m}"
    else
      "EMI Bounces: #{total_emi_bounces_l1m}, Unique EMIs: #{total_unique_emis_l1m}"
    end
  end,
  fn _value ->
    # If Unique EMIs <= 10, always pass
    if total_unique_emis_l1m <= 10 do
      false  # Pass
    else
      # If Unique EMIs > 10, fail if EMI bounced > 0
      case total_emi_bounces_l1m do
        nil -> true  # Field value is empty = FAIL
        bounces when is_integer(bounces) -> bounces > 0  # Fail if > 0, Pass if = 0
        _ -> false
      end
    end
  end
)

# Create Banking fail summary table
banking_fail_all_data = [
  banking_abb_fail_data,
  debit_transactions_l1m_fail_data,
  credit_transactions_l1m_fail_data,
  emi_bounce_l3m_fail_data,
  iw_cheque_returns_l3m_fail_data,
  emi_bounce_l1m_fail_data
]

banking_fail_headers = ["Criteria", "Input Value", "Status", "Remarks/Next step of action"]
final_banking_fail_table = [banking_fail_headers | banking_fail_all_data]

# Banking fail summary will be added in the Summary section at the end

######################################################################
# AIP INCOME SUMMARY - Total Monthly Income from Business (Applicant)
# ============================================================================

# Get financial info from applicant SP
applicant_financial_info = case applicant_sp do
  nil -> %{}
  sp -> Map.get(sp, :sole_proprietorship_financial_info, nil) || %{}
end

# Get other_income_and_expenses records - check both SP directly AND financial_info
applicant_other_income_records = case applicant_sp do
  nil -> []
  sp ->
    # Try getting from SP directly first
    records = Map.get(sp, :sole_proprietorship_other_income_and_expenses, nil) ||
              Map.get(sp, "sole_proprietorship_other_income_and_expenses", nil) ||
              # Then try from financial_info
              Map.get(applicant_financial_info, :sole_proprietorship_other_income_and_expenses, nil) ||
              Map.get(applicant_financial_info, "sole_proprietorship_other_income_and_expenses", nil) ||
              []
    case records do
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end
end

# Get first other_income_and_expenses record
applicant_income_record = List.first(applicant_other_income_records) || %{}

# Get UDF fields from the income record (this is where Average Daily Sales*, etc. are stored)
applicant_income_udf = Map.get(applicant_income_record, :udfd, nil) ||
                       Map.get(applicant_income_record, "udfd", nil) ||
                       %{}

# Get business_expenses from the income record (nested structure for expense amounts)
applicant_business_expenses_list = Map.get(applicant_income_record, :sole_proprietorship_business_expenses, nil) ||
                                   Map.get(applicant_income_record, "sole_proprietorship_business_expenses", nil) ||
                                   []

applicant_business_expenses = case applicant_business_expenses_list do
      list when is_list(list) -> List.first(list) || %{}
  %{} = record -> record
      _ -> %{}
end

# Get UDF from business_expenses record
applicant_business_expenses_udf = Map.get(applicant_business_expenses, :udfd, nil) ||
                                  Map.get(applicant_business_expenses, "udfd", nil) ||
                                  %{}

# Helper to parse numeric values from UDF fields (always returns float)
# Handles: nil, empty string, integers, floats, Money structs, and string values with currency symbols
parse_numeric_value = fn value ->
  case value do
    nil -> 0.0
    "" -> 0.0
    val when is_integer(val) -> val * 1.0
    val when is_float(val) -> val
    # Handle Money struct (amount is in paise, divide by 100 for rupees)
    %Money{amount: amount} when is_integer(amount) -> amount / 100.0
    %{amount: amount} when is_integer(amount) -> amount / 100.0
    %{amount: amount} when is_float(amount) -> amount / 100.0
    val when is_binary(val) ->
      # Remove commas and currency symbols
      cleaned = val
      |> String.replace(",", "")
      |> String.replace("₹", "")
      |> String.replace("Rs", "")
      |> String.replace("Rs.", "")
      |> String.trim()
      case Float.parse(cleaned) do
        {float_val, _} -> float_val
        :error ->
          case Integer.parse(cleaned) do
            {int_val, _} -> int_val * 1.0
            :error -> 0.0
          end
      end
    _ -> 0.0
  end
end

# Extract values for Applicant
# ==========================================================================
# Based on UDC file analysis:
# - "Average Daily Sales*", "No of days working in a month*", "Average Monthly Purchases*" are UDF fields (in udfd)
# - monthly_expense_amount_2/3/4 are CORE fields (directly on record or business_expenses)
# - fixed_business_expense_per_month is CORE field in business_expenses (displayed as "Other Business Expenses")
# - shop_rent_per_month is CORE field in business_expenses (displayed as "Rental cost per month")
# ==========================================================================

# UDF Fields - Average Daily Sales (in udfd map)
applicant_avg_daily_sales = parse_numeric_value.(
  Map.get(applicant_income_udf, "Average Daily Sales*", nil) ||
  Map.get(applicant_income_udf, "Average Daily Sales", nil)
)

# UDF Fields - No of days working in a month (in udfd map)
applicant_working_days = parse_numeric_value.(
  Map.get(applicant_income_udf, "No of days working in a month*", nil) ||
  Map.get(applicant_income_udf, "No of days working in a month", nil)
)

# UDF Fields - Average Monthly Purchases (in udfd map)
applicant_avg_monthly_purchases = parse_numeric_value.(
  Map.get(applicant_income_udf, "Average Monthly Purchases*", nil) ||
  Map.get(applicant_income_udf, "Average Monthly Purchases", nil)
)

# Monthly expense amounts - check core fields and UDF with label names
applicant_monthly_expense_2 = parse_numeric_value.(
  Map.get(applicant_income_record, :monthly_expense_amount_2, nil) ||
  Map.get(applicant_income_record, "monthly_expense_amount_2", nil) ||
  Map.get(applicant_income_udf, "Monthly expense amount 2", nil) ||
  Map.get(applicant_business_expenses, :monthly_expense_amount_2, nil) ||
  Map.get(applicant_business_expenses, "monthly_expense_amount_2", nil)
)

applicant_monthly_expense_3 = parse_numeric_value.(
  Map.get(applicant_income_record, :monthly_expense_amount_3, nil) ||
  Map.get(applicant_income_record, "monthly_expense_amount_3", nil) ||
  Map.get(applicant_income_udf, "Monthly expense amount 3", nil) ||
  Map.get(applicant_business_expenses, :monthly_expense_amount_3, nil) ||
  Map.get(applicant_business_expenses, "monthly_expense_amount_3", nil)
)

applicant_monthly_expense_4 = parse_numeric_value.(
  Map.get(applicant_income_record, :monthly_expense_amount_4, nil) ||
  Map.get(applicant_income_record, "monthly_expense_amount_4", nil) ||
  Map.get(applicant_income_udf, "Monthly expense amount 4", nil) ||
  Map.get(applicant_business_expenses, :monthly_expense_amount_4, nil) ||
  Map.get(applicant_business_expenses, "monthly_expense_amount_4", nil)
)

# Other Business Expenses
applicant_other_business_expenses = parse_numeric_value.(
  Map.get(applicant_business_expenses, :fixed_business_expense_per_month, nil) ||
  Map.get(applicant_business_expenses, "fixed_business_expense_per_month", nil) ||
  Map.get(applicant_income_udf, "Other Business Expenses", nil) ||
  Map.get(applicant_income_record, :other_business_expenses, nil) ||
  Map.get(applicant_income_record, "other_business_expenses", nil)
)

# Rental cost per month (from Other Income And Expenses -> Business Expenses)
applicant_rental_cost = parse_numeric_value.(
  # Check business_expenses UDF first
  Map.get(applicant_business_expenses_udf, "Rental cost per month", nil) ||
  Map.get(applicant_business_expenses_udf, "Rental cost per month*", nil) ||
  # Check business_expenses core fields
  Map.get(applicant_business_expenses, :rental_cost_per_month, nil) ||
  Map.get(applicant_business_expenses, "rental_cost_per_month", nil) ||
  Map.get(applicant_business_expenses, :shop_rent_per_month, nil) ||
  Map.get(applicant_business_expenses, "shop_rent_per_month", nil) ||
  # Fallback to income record
  Map.get(applicant_income_udf, "Rental cost per month", nil) ||
  Map.get(applicant_income_record, :rental_cost_per_month, nil)
)

# Calculate Total Monthly Income from Business - Applicant
# Formula: (Average Daily Sales * No of days working in a month) - Average Monthly Purchases
#          - Monthly expense amount 2 - Monthly expense amount 3 - Monthly expense amount 4
#          - Other Business Expenses - Rental cost per month

applicant_gross_monthly_revenue = applicant_avg_daily_sales * applicant_working_days

applicant_total_deductions = applicant_avg_monthly_purchases +
                             applicant_monthly_expense_2 +
                             applicant_monthly_expense_3 +
                             applicant_monthly_expense_4 +
                             applicant_other_business_expenses +
                             applicant_rental_cost

applicant_total_monthly_income_business = applicant_gross_monthly_revenue - applicant_total_deductions

# ============================================================================
# CO-APPLICANT - Total Monthly Income from Business
# ============================================================================

# Get financial info from co-applicant SP
coapplicant_financial_info = case coapplicant_sp do
  nil -> %{}
  sp -> Map.get(sp, :sole_proprietorship_financial_info, nil) || %{}
end

# Get other_income_and_expenses records - check both SP directly AND financial_info
coapplicant_other_income_records = case coapplicant_sp do
  nil -> []
  sp ->
    records = Map.get(sp, :sole_proprietorship_other_income_and_expenses, nil) ||
              Map.get(sp, "sole_proprietorship_other_income_and_expenses", nil) ||
              Map.get(coapplicant_financial_info, :sole_proprietorship_other_income_and_expenses, nil) ||
              Map.get(coapplicant_financial_info, "sole_proprietorship_other_income_and_expenses", nil) ||
              []
    case records do
      list when is_list(list) -> list
      %{} = record -> [record]
      _ -> []
    end
end

# Get first other_income_and_expenses record for co-applicant
coapplicant_income_record = List.first(coapplicant_other_income_records) || %{}

# Get UDF fields from the income record
coapplicant_income_udf = Map.get(coapplicant_income_record, :udfd, nil) ||
                         Map.get(coapplicant_income_record, "udfd", nil) ||
                         %{}

# Get business_expenses from the income record
coapplicant_business_expenses_list = Map.get(coapplicant_income_record, :sole_proprietorship_business_expenses, nil) ||
                                     Map.get(coapplicant_income_record, "sole_proprietorship_business_expenses", nil) ||
                                     []

coapplicant_business_expenses = case coapplicant_business_expenses_list do
  list when is_list(list) -> List.first(list) || %{}
  %{} = record -> record
  _ -> %{}
end

# Get UDF from business_expenses record for Co-Applicant
coapplicant_business_expenses_udf = Map.get(coapplicant_business_expenses, :udfd, nil) ||
                                    Map.get(coapplicant_business_expenses, "udfd", nil) ||
                                    %{}

# Extract values for Co-Applicant
# UDF Fields
coapplicant_avg_daily_sales = parse_numeric_value.(
  Map.get(coapplicant_income_udf, "Average Daily Sales*", nil) ||
  Map.get(coapplicant_income_udf, "Average Daily Sales", nil)
)

coapplicant_working_days = parse_numeric_value.(
  Map.get(coapplicant_income_udf, "No of days working in a month*", nil) ||
  Map.get(coapplicant_income_udf, "No of days working in a month", nil)
)

coapplicant_avg_monthly_purchases = parse_numeric_value.(
  Map.get(coapplicant_income_udf, "Average Monthly Purchases*", nil) ||
  Map.get(coapplicant_income_udf, "Average Monthly Purchases", nil)
)

# Monthly expense amounts
coapplicant_monthly_expense_2 = parse_numeric_value.(
  Map.get(coapplicant_income_record, :monthly_expense_amount_2, nil) ||
  Map.get(coapplicant_income_record, "monthly_expense_amount_2", nil) ||
  Map.get(coapplicant_income_udf, "Monthly expense amount 2", nil) ||
  Map.get(coapplicant_business_expenses, :monthly_expense_amount_2, nil) ||
  Map.get(coapplicant_business_expenses, "monthly_expense_amount_2", nil)
)

coapplicant_monthly_expense_3 = parse_numeric_value.(
  Map.get(coapplicant_income_record, :monthly_expense_amount_3, nil) ||
  Map.get(coapplicant_income_record, "monthly_expense_amount_3", nil) ||
  Map.get(coapplicant_income_udf, "Monthly expense amount 3", nil) ||
  Map.get(coapplicant_business_expenses, :monthly_expense_amount_3, nil) ||
  Map.get(coapplicant_business_expenses, "monthly_expense_amount_3", nil)
)

coapplicant_monthly_expense_4 = parse_numeric_value.(
  Map.get(coapplicant_income_record, :monthly_expense_amount_4, nil) ||
  Map.get(coapplicant_income_record, "monthly_expense_amount_4", nil) ||
  Map.get(coapplicant_income_udf, "Monthly expense amount 4", nil) ||
  Map.get(coapplicant_business_expenses, :monthly_expense_amount_4, nil) ||
  Map.get(coapplicant_business_expenses, "monthly_expense_amount_4", nil)
)

# Other Business Expenses
coapplicant_other_business_expenses = parse_numeric_value.(
  Map.get(coapplicant_business_expenses, :fixed_business_expense_per_month, nil) ||
  Map.get(coapplicant_business_expenses, "fixed_business_expense_per_month", nil) ||
  Map.get(coapplicant_income_udf, "Other Business Expenses", nil) ||
  Map.get(coapplicant_income_record, :other_business_expenses, nil) ||
  Map.get(coapplicant_income_record, "other_business_expenses", nil)
)

# Rental cost per month (from Other Income And Expenses -> Business Expenses)
coapplicant_rental_cost = parse_numeric_value.(
  # Check business_expenses UDF first
  Map.get(coapplicant_business_expenses_udf, "Rental cost per month", nil) ||
  Map.get(coapplicant_business_expenses_udf, "Rental cost per month*", nil) ||
  # Check business_expenses core fields
  Map.get(coapplicant_business_expenses, :rental_cost_per_month, nil) ||
  Map.get(coapplicant_business_expenses, "rental_cost_per_month", nil) ||
  Map.get(coapplicant_business_expenses, :shop_rent_per_month, nil) ||
  Map.get(coapplicant_business_expenses, "shop_rent_per_month", nil) ||
  # Fallback to income record
  Map.get(coapplicant_income_udf, "Rental cost per month", nil) ||
  Map.get(coapplicant_income_record, :rental_cost_per_month, nil)
)

# Calculate Total Monthly Income from Business - Co-Applicant
coapplicant_gross_monthly_revenue = coapplicant_avg_daily_sales * coapplicant_working_days

coapplicant_total_deductions = coapplicant_avg_monthly_purchases +
                               coapplicant_monthly_expense_2 +
                               coapplicant_monthly_expense_3 +
                               coapplicant_monthly_expense_4 +
                               coapplicant_other_business_expenses +
                               coapplicant_rental_cost

coapplicant_total_monthly_income_business = coapplicant_gross_monthly_revenue - coapplicant_total_deductions

# ============================================================================
# OTHER INCOME - Sum of Applicant and Co-Applicant
# ============================================================================

# Get Other Income from Applicant (UDF field "Other Income")
applicant_other_income = parse_numeric_value.(
  Map.get(applicant_income_udf, "Other Income", nil) ||
  Map.get(applicant_income_udf, "Other Income*", nil) ||
  Map.get(applicant_income_record, :other_income, nil) ||
  Map.get(applicant_income_record, "other_income", nil)
)

# Get Other Income from Co-Applicant (UDF field "Other Income")
coapplicant_other_income = parse_numeric_value.(
  Map.get(coapplicant_income_udf, "Other Income", nil) ||
  Map.get(coapplicant_income_udf, "Other Income*", nil) ||
  Map.get(coapplicant_income_record, :other_income, nil) ||
  Map.get(coapplicant_income_record, "other_income", nil)
)

# Total Other Income (Applicant + Co-Applicant)
total_other_income = applicant_other_income + coapplicant_other_income

# ============================================================================
# TOTAL MONTHLY INCOME CONSIDERED FOR FOIR
# ============================================================================

# Get "Recived in bank" field for Applicant
applicant_received_in_bank = Map.get(applicant_income_udf, "Recived in bank", nil) ||
                             Map.get(applicant_income_udf, "Recived in bank*", nil) ||
                             Map.get(applicant_income_record, :received_in_bank, nil) ||
                             Map.get(applicant_income_record, "received_in_bank", nil) ||
                             "No"

# Get "Recived in bank" field for Co-Applicant
coapplicant_received_in_bank = Map.get(coapplicant_income_udf, "Recived in bank", nil) ||
                               Map.get(coapplicant_income_udf, "Recived in bank*", nil) ||
                               Map.get(coapplicant_income_record, :received_in_bank, nil) ||
                               Map.get(coapplicant_income_record, "received_in_bank", nil) ||
                               "No"

# Calculate Applicant Other Income for FOIR (100% if "Yes", 75% if "No")
applicant_other_income_for_foir = case applicant_received_in_bank do
  "Yes" -> applicant_other_income * 1.0
  _ -> applicant_other_income * 0.75
end

# Calculate Co-Applicant Other Income for FOIR (100% if "Yes", 75% if "No")
coapplicant_other_income_for_foir = case coapplicant_received_in_bank do
  "Yes" -> coapplicant_other_income * 1.0
  _ -> coapplicant_other_income * 0.75
end

# Total Monthly Income Considered for FOIR
# = 100% of Applicant Business Income
# + 75% of Co-Applicant Business Income
# + Applicant Other Income (100% if received in bank, else 75%)
# + Co-Applicant Other Income (100% if received in bank, else 75%)
total_monthly_income_for_foir = applicant_total_monthly_income_business +
                                (coapplicant_total_monthly_income_business * 0.75) +
                                applicant_other_income_for_foir +
                                coapplicant_other_income_for_foir

# ============================================================================
# TOTAL MONTHLY OBLIGATION CONSIDERED
# Sum of EMI/Monthly Obligations from Active loans (not closing in next 3 months)
# from Credit Info -> Existing Loans for both Applicant and Co-Applicant
# ============================================================================

# Helper function to get existing loans from Credit Info
get_existing_loans_from_credit_info = fn sp ->
  case sp do
    nil -> []
    _ ->
      credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil) ||
                         Map.get(sp, "sole_proprietorship_credit_info", nil)

      if credit_info_list && is_list(credit_info_list) && length(credit_info_list) > 0 do
        credit_info = List.first(credit_info_list)
        loans = Map.get(credit_info, :sole_proprietorship_existing_loans, nil) ||
                Map.get(credit_info, "sole_proprietorship_existing_loans", nil) ||
                []
        case loans do
          list when is_list(list) -> list
          %{} = loan -> [loan]
          _ -> []
        end
      else
        []
      end
  end
end

# Helper function to check if loan is closing within next 3 months
loan_closing_in_3_months = fn loan ->
  # Get loan closed date (check various field names)
  closed_date = Map.get(loan, :loan_closed_date, nil) ||
                Map.get(loan, "loan_closed_date", nil) ||
                Map.get(loan, :closed_date, nil) ||
                Map.get(loan, "closed_date", nil) ||
                Map.get(loan, :loan_end_date, nil) ||
                Map.get(loan, "loan_end_date", nil)

  case closed_date do
    nil -> false  # No date, don't exclude
    "" -> false
    date when is_binary(date) ->
      case Date.from_iso8601(date) do
        {:ok, parsed_date} ->
          today = Date.utc_today()
          three_months_later = Date.add(today, 90)
          Date.compare(parsed_date, three_months_later) != :gt
        _ -> false
      end
    %Date{} = date ->
      today = Date.utc_today()
      three_months_later = Date.add(today, 90)
      Date.compare(date, three_months_later) != :gt
    _ -> false
  end
end

# Helper function to extract monthly obligations from a loan
extract_emi = fn loan ->
  value = Map.get(loan, :monthly_obligations, nil) ||
          Map.get(loan, "monthly_obligations", nil) ||
          Map.get(loan, :emi_monthly_obligations, nil) ||
          Map.get(loan, "emi_monthly_obligations", nil)

  case value do
    nil -> 0.0
    "" -> 0.0
    val when is_integer(val) -> val * 1.0
    val when is_float(val) -> val
    %Money{amount: amount} when is_integer(amount) -> amount / 100.0
    %{amount: amount} when is_integer(amount) -> amount / 100.0
    %{amount: amount} when is_float(amount) -> amount / 100.0
    val when is_binary(val) ->
      cleaned = val |> String.replace(",", "") |> String.replace("₹", "") |> String.trim()
      case Float.parse(cleaned) do
        {float_val, _} -> float_val
        :error -> 0.0
      end
    _ -> 0.0
  end
end

# Get existing loans for Applicant from Credit Info
applicant_existing_loans = get_existing_loans_from_credit_info.(applicant_sp)

# Filter Active loans that are NOT closing in next 3 months and sum EMI for Applicant
applicant_total_emi = applicant_existing_loans
|> Enum.filter(fn loan ->
  loan_status = Map.get(loan, :loan_status, nil) || Map.get(loan, "loan_status", nil)
  is_active = loan_status == "Active"
  not_closing_soon = !loan_closing_in_3_months.(loan)
  is_active && not_closing_soon
end)
|> Enum.map(extract_emi)
|> Enum.sum()
|> Kernel.*(1.0)  # Ensure float

# Get existing loans for Co-Applicant from Credit Info
coapplicant_existing_loans = get_existing_loans_from_credit_info.(coapplicant_sp)

# Filter Active loans that are NOT closing in next 3 months and sum EMI for Co-Applicant
coapplicant_total_emi = coapplicant_existing_loans
|> Enum.filter(fn loan ->
  loan_status = Map.get(loan, :loan_status, nil) || Map.get(loan, "loan_status", nil)
  is_active = loan_status == "Active"
  not_closing_soon = !loan_closing_in_3_months.(loan)
  is_active && not_closing_soon
end)
|> Enum.map(extract_emi)
|> Enum.sum()
|> Kernel.*(1.0)  # Ensure float

# Total Monthly Obligation Considered (Applicant + Co-Applicant)
total_monthly_obligation = (applicant_total_emi + coapplicant_total_emi) * 1.0

# ============================================================================
# EXISTING FOIR
# = (Total Monthly Obligation Considered / Total Monthly Income Considered for FOIR) * 100
# ============================================================================
existing_foir = if total_monthly_income_for_foir > 0 do
  (total_monthly_obligation / total_monthly_income_for_foir) * 100.0
else
  0.0
end

# Create AIP Income Summary table
aip_income_summary_table = [
  ["Parameter", "Value"],
  ["Total Monthly Income from Business - Applicant", ["badge-success", "₹#{:erlang.float_to_binary(applicant_total_monthly_income_business, decimals: 2)}"]],
  ["Total Monthly Income from Business - Co-Applicant", ["badge-success", "₹#{:erlang.float_to_binary(coapplicant_total_monthly_income_business, decimals: 2)}"]],
  ["Other Income", ["badge-success", "₹#{:erlang.float_to_binary(total_other_income, decimals: 2)}"]],
  ["Total Monthly Income Considered for FOIR", ["badge-success", "₹#{:erlang.float_to_binary(total_monthly_income_for_foir, decimals: 2)}"]],
  ["Total Monthly Obligation Considered", ["badge-success", "₹#{:erlang.float_to_binary(total_monthly_obligation, decimals: 2)}"]],
  ["Existing FOIR", ["badge-success", "#{:erlang.float_to_binary(existing_foir, decimals: 2)}%"]]
]

# AIP Income Summary will be added in the Summary section at the end

######################################################################
# AIP ELIGIBILITY SUMMARY
######################################################################

# Get Nature of Business from Applicant's business_info
applicant_business_info_record = case applicant_sp do
  nil -> %{}
  sp ->
    business_info_list = Map.get(sp, :sole_proprietorship_business_info, []) || []
    case business_info_list do
      list when is_list(list) -> List.first(list) || %{}
      %{} = record -> record
      _ -> %{}
    end
end

nature_of_business = Map.get(applicant_business_info_record, :nature_of_business, nil) ||
                     Map.get(applicant_business_info_record, "nature_of_business", nil) ||
                     ""

# Determine Base FOIR Max based on Nature of Business
# If Nature of Business is "Service" -> 35%, otherwise -> 45%
base_foir_max = if nature_of_business == "Service" do
  35.0
else
  45.0
end

# ============================================================================
# Check 3 conditions for FOIR Max increase by 5%
# ============================================================================

# Condition 1: Total Income > 40000
condition_1_met = total_monthly_income_for_foir > 40000

# Condition 2: (Value of stock/inventories + Value of receivables - value of payables) > loan_amount
# Get these values from applicant's income UDF
value_of_stock = parse_numeric_value.(
  Map.get(applicant_income_udf, "Value of stock / inventories", nil) ||
  Map.get(applicant_income_udf, "Value of stock/inventories", nil) ||
  Map.get(applicant_income_record, :value_of_stock_inventories, nil) ||
  Map.get(applicant_income_record, "value_of_stock_inventories", nil)
)

value_of_receivables = parse_numeric_value.(
  Map.get(applicant_income_udf, "Value of receivables", nil) ||
  Map.get(applicant_income_record, :value_of_receivables, nil) ||
  Map.get(applicant_income_record, "value_of_receivables", nil)
)

value_of_payables = parse_numeric_value.(
  Map.get(applicant_income_udf, "value of payables", nil) ||
  Map.get(applicant_income_udf, "Value of payables", nil) ||
  Map.get(applicant_income_record, :value_of_payables, nil) ||
  Map.get(applicant_income_record, "value_of_payables", nil)
)

net_working_capital = value_of_stock + value_of_receivables - value_of_payables
condition_2_met = net_working_capital > (loan_amount * 1.0)

# Condition 3: Average Business Credits >= 75% of Monthly Sales (Average Daily Sales * No of days working in a month)
# Get Average Business Credits from banking analysis
get_avg_business_credits = fn sp ->
  case sp do
    nil -> 0.0
    _ ->
      banking_analysis_list = get_sp_banking_analysis.(sp)

      if length(banking_analysis_list) > 0 do
        total_credits = banking_analysis_list
        |> Enum.map(fn ba ->
          # Get banking_credit nested structure
          banking_credit = Map.get(ba, :sole_proprietorship_banking_credit, nil) ||
                          Map.get(ba, "sole_proprietorship_banking_credit", nil)

          # Handle if banking_credit is a list
          banking_credit_record = case banking_credit do
            list when is_list(list) -> List.first(list) || %{}
            %{} = record -> record
            _ -> %{}
          end

          # Get total_credits from banking_credit_record or directly from ba
          total_cr = Map.get(banking_credit_record, :total_credits, nil) ||
                     Map.get(banking_credit_record, "total_credits", nil) ||
                     Map.get(ba, :total_credits, nil) ||
                     Map.get(ba, "total_credits", nil)

          # Parse total_credits value
          case total_cr do
            %Money{amount: a} -> a / 100.0
            %{amount: a} when is_number(a) -> a / 100.0
            v when is_integer(v) -> v * 1.0
            v when is_float(v) -> v
            v when is_binary(v) ->
              cleaned = v |> String.replace(",", "") |> String.replace("₹", "") |> String.trim()
              case Float.parse(cleaned) do
                {f, _} -> f
                :error -> 0.0
              end
            _ -> 0.0
          end
        end)
        |> Enum.sum()

        (total_credits / length(banking_analysis_list)) * 1.0
      else
        0.0
      end
  end
end

avg_business_credits_applicant = get_avg_business_credits.(applicant_sp)
avg_business_credits_coapplicant = get_avg_business_credits.(coapplicant_sp)
total_avg_business_credits = (avg_business_credits_applicant + avg_business_credits_coapplicant) * 1.0

# Monthly Sales = Average Daily Sales * No of days working in a month (for Applicant)
applicant_monthly_sales = applicant_avg_daily_sales * applicant_working_days
threshold_75_percent_sales = applicant_monthly_sales * 0.75

condition_3_met = total_avg_business_credits >= threshold_75_percent_sales

# Calculate Final FOIR Max
# Add 5% if ALL 3 conditions are met
all_conditions_met = condition_1_met && condition_2_met && condition_3_met
foir_max = if all_conditions_met do
  base_foir_max + 5.0
else
  base_foir_max
end

# Determine eligibility status
eligibility_status = if existing_foir <= foir_max do
  ["badge-success", "Eligible"]
else
  ["badge-danger", "Not Eligible"]
end

# ============================================================================
# MAX LOAN AMOUNT AS PER FOIR
# ============================================================================

# Step 1: Calculate available FOIR (X) = MAX FOIR - Existing FOIR (as percentage points)
available_foir_percentage = foir_max - existing_foir

# Step 2: Calculate available EMI capacity = (Available FOIR % / 100) * Total Monthly Income for FOIR
available_emi = (available_foir_percentage / 100.0) * total_monthly_income_for_foir

# Step 3: Calculate Present Value using PV formula
# PV = PMT * [(1 - (1 + r)^-n) / r]
# Where: r = loan_irr / 12 / 100 (monthly rate), n = loan_tenure (months), PMT = available_emi
monthly_rate_for_pv = loan_irr / 12.0 / 100.0

present_value = if monthly_rate_for_pv > 0 and loan_tenure > 0 and available_emi > 0 do
  # PV = PMT * [(1 - (1 + r)^-n) / r]
  one_plus_r = 1 + monthly_rate_for_pv
  one_plus_r_power_neg_n = :math.pow(one_plus_r, -loan_tenure)
  pv_factor = (1 - one_plus_r_power_neg_n) / monthly_rate_for_pv
  available_emi * pv_factor
else
  0.0
end

# Step 4: Round down to nearest 10000
# Eligible Loan Amount = floor(present_value / 10000) * 10000
eligible_loan_amount_foir = trunc(present_value / 10000.0) * 10000.0

# ============================================================================
# MAX UNSECURED LEVERAGE CALCULATION
# ============================================================================

# Helper function to get all loans from a sole_proprietorship (for leverage calc)
get_all_loans_for_leverage = fn sp ->
  case sp do
    nil -> []
    _ ->
      direct_loans = Map.get(sp, :sole_proprietorship_existing_loans, []) || []
      credit_info_list = Map.get(sp, :sole_proprietorship_credit_info, nil)

      credit_loans = if credit_info_list && is_list(credit_info_list) && length(credit_info_list) > 0 do
        credit_info = List.first(credit_info_list)
        loans = Map.get(credit_info, :sole_proprietorship_existing_loans, nil) ||
                Map.get(credit_info, "sole_proprietorship_existing_loans", nil) ||
                []
        case loans do
          list when is_list(list) -> list
          %{} = loan -> [loan]
          _ -> []
        end
      else
        []
      end

      direct_loans ++ credit_loans
  end
end

# Get ALL co-applicants (not just one) for unsecured leverage calculation
all_coapplicants = Enum.filter(sole_proprietorships || [], fn sp ->
  applicant_type = Map.get(sp, :applicant_type, nil) ||
                   Map.get(sp, "applicant_type", nil) ||
                   ""
  applicant_type_str = case applicant_type do
    nil -> ""
    val when is_binary(val) -> String.downcase(val)
    _ -> to_string(applicant_type) |> String.downcase()
  end
  # Match "co-applicant", "coapplicant", "co applicant" etc.
  String.contains?(applicant_type_str, "co")
end)

# Get all loans from Applicant
all_applicant_loans = get_all_loans_for_leverage.(applicant_sp)

# Get all loans from ALL Co-applicants
all_coapplicant_loans = Enum.flat_map(all_coapplicants, fn coapplicant ->
  get_all_loans_for_leverage.(coapplicant)
end)

all_loans_combined = all_applicant_loans ++ all_coapplicant_loans

# Filter for Unsecured loans only (loan_type contains "Unsecured" or "POS")
unsecured_loan_types = ["Unsecured", "Personal Loan", "Business Loan", "Consumer Loan", "Credit Card"]

unsecured_loans = Enum.filter(all_loans_combined, fn loan ->
  loan_type = Map.get(loan, :loan_type, nil) ||
              Map.get(loan, "loan_type", nil) ||
              ""

  loan_type_str = case loan_type do
    nil -> ""
    val when is_binary(val) -> val
    _ -> to_string(loan_type)
  end

  # Check if loan_type matches any unsecured type (case insensitive)
  Enum.any?(unsecured_loan_types, fn unsec_type ->
    String.contains?(String.downcase(loan_type_str), String.downcase(unsec_type))
  end)
end)

# Filter loans where "Loan entity name*" = "Unique" (mandatory field value)
unique_unsecured_loans = Enum.filter(unsecured_loans, fn loan ->
  udf = Map.get(loan, :udfd, nil) || Map.get(loan, "udfd", nil) || %{}
  entity_name = Map.get(udf, "Loan entity name*", nil) ||
                Map.get(udf, "Loan entity name", nil) ||
                ""

  entity_name_str = case entity_name do
    nil -> ""
    val when is_binary(val) -> String.trim(val) |> String.downcase()
    _ -> to_string(entity_name) |> String.trim() |> String.downcase()
  end

  # Only include loans where Loan entity name* = "Unique"
  entity_name_str == "unique"
end)

# Calculate total outstanding from loans where Loan entity name* = "Unique" (using outstanding_amount)
total_outstanding_unsecured = unique_unsecured_loans
|> Enum.map(fn loan ->
  # Use outstanding_amount for calculation
  outstanding = Map.get(loan, :outstanding_amount, nil) ||
                Map.get(loan, "outstanding_amount", nil)

  parse_numeric_value.(outstanding)
end)
|> Enum.sum()
|> Kernel.*(1.0)

# Calculate Annual Sales = Average Daily Sales * No of days working in a month * 12
annual_sales = applicant_avg_daily_sales * applicant_working_days * 12.0

# Calculate Unsecured Leverage = (total_outstanding / (net_income * 12)) * 100
# net_income here is total_monthly_income_for_foir
annual_income = total_monthly_income_for_foir * 12.0

unsecured_leverage = if annual_income > 0 do
  (total_outstanding_unsecured / annual_income) * 100.0
else
  0.0
end

# Determine Max Unsecured Leverage Limit based on rule:
# If Average Business Credits >= 75% of Monthly Sales then 30%, else 25%
# Monthly Sales = Average Daily Sales * No of days working in a month
monthly_sales_for_leverage = applicant_avg_daily_sales * applicant_working_days
threshold_75_percent_for_leverage = monthly_sales_for_leverage * 0.75

max_unsecured_leverage_limit = if total_avg_business_credits >= threshold_75_percent_for_leverage do
  30.0
else
  25.0
end

# Determine badge color for Current Unsecured Leverage
leverage_badge_color = if unsecured_leverage <= max_unsecured_leverage_limit do
  "badge-success"
else
  "badge-danger"
end

# ============================================================================
# MAX LOAN AMOUNT AS PER UNSECURED LEVERAGE
# ============================================================================
# Step 1: Calculate available leverage (Y) = Max Unsecured Leverage Limit - Current Unsecured Leverage
available_leverage_percent = max_unsecured_leverage_limit - unsecured_leverage

# Step 2: Calculate Max Loan Amount = Y% * (Average Daily Sales * No of days working in a month * 12)
# Y is a percentage, so we need to divide by 100
max_loan_unsecured_leverage_raw = (available_leverage_percent / 100.0) * applicant_avg_daily_sales * applicant_working_days * 12

# Step 3: Cap at 300000 (should not be greater than 300000)
max_loan_unsecured_leverage = if max_loan_unsecured_leverage_raw > 300000.0 do
  300000.0
else
  if max_loan_unsecured_leverage_raw < 0 do
    0.0
  else
    max_loan_unsecured_leverage_raw
  end
end

# ============================================================================
# MAX LOAN AMOUNT AS PER FREE CASH FLOW
# ============================================================================

# Get Personal Expenses from Applicant (from sole_proprietorship_personal_expenses)
applicant_personal_expenses_record = Map.get(applicant_income_record, :sole_proprietorship_personal_expenses, nil) ||
                                     Map.get(applicant_income_record, "sole_proprietorship_personal_expenses", nil) ||
                                     %{}

applicant_personal_expenses_record = case applicant_personal_expenses_record do
  list when is_list(list) -> List.first(list) || %{}
  %{} = record -> record
  _ -> %{}
end

# Sum all personal expense fields for Applicant
applicant_house_rent = parse_numeric_value.(
  Map.get(applicant_personal_expenses_record, :house_rent_per_month, nil) ||
  Map.get(applicant_personal_expenses_record, "house_rent_per_month", nil)
)
applicant_children_education = parse_numeric_value.(
  Map.get(applicant_personal_expenses_record, :children_education_per_month, nil) ||
  Map.get(applicant_personal_expenses_record, "children_education_per_month", nil)
)
applicant_medical_cost = parse_numeric_value.(
  Map.get(applicant_personal_expenses_record, :medical_cost_per_month, nil) ||
  Map.get(applicant_personal_expenses_record, "medical_cost_per_month", nil)
)
applicant_other_personal_expense = parse_numeric_value.(
  Map.get(applicant_personal_expenses_record, :other_personal_expense_per_month, nil) ||
  Map.get(applicant_personal_expenses_record, "other_personal_expense_per_month", nil)
)
applicant_total_personal_expense_field = parse_numeric_value.(
  Map.get(applicant_personal_expenses_record, :total_personal_expense, nil) ||
  Map.get(applicant_personal_expenses_record, "total_personal_expense", nil)
)

# Sum ALL personal expense fields (including total_personal_expense which is Electricity for House)
applicant_total_personal_expenses = applicant_house_rent + applicant_children_education + applicant_medical_cost + applicant_other_personal_expense + applicant_total_personal_expense_field

# Get Personal Expenses from Co-Applicant
coapplicant_personal_expenses_record = Map.get(coapplicant_income_record, :sole_proprietorship_personal_expenses, nil) ||
                                       Map.get(coapplicant_income_record, "sole_proprietorship_personal_expenses", nil) ||
                                       %{}

coapplicant_personal_expenses_record = case coapplicant_personal_expenses_record do
  list when is_list(list) -> List.first(list) || %{}
  %{} = record -> record
  _ -> %{}
end

# Sum all personal expense fields for Co-Applicant
coapplicant_house_rent = parse_numeric_value.(
  Map.get(coapplicant_personal_expenses_record, :house_rent_per_month, nil) ||
  Map.get(coapplicant_personal_expenses_record, "house_rent_per_month", nil)
)
coapplicant_children_education = parse_numeric_value.(
  Map.get(coapplicant_personal_expenses_record, :children_education_per_month, nil) ||
  Map.get(coapplicant_personal_expenses_record, "children_education_per_month", nil)
)
coapplicant_medical_cost = parse_numeric_value.(
  Map.get(coapplicant_personal_expenses_record, :medical_cost_per_month, nil) ||
  Map.get(coapplicant_personal_expenses_record, "medical_cost_per_month", nil)
)
coapplicant_other_personal_expense = parse_numeric_value.(
  Map.get(coapplicant_personal_expenses_record, :other_personal_expense_per_month, nil) ||
  Map.get(coapplicant_personal_expenses_record, "other_personal_expense_per_month", nil)
)
coapplicant_total_personal_expense_field = parse_numeric_value.(
  Map.get(coapplicant_personal_expenses_record, :total_personal_expense, nil) ||
  Map.get(coapplicant_personal_expenses_record, "total_personal_expense", nil)
)

# Sum ALL personal expense fields (including total_personal_expense which is Electricity for House)
coapplicant_total_personal_expenses = coapplicant_house_rent + coapplicant_children_education + coapplicant_medical_cost + coapplicant_other_personal_expense + coapplicant_total_personal_expense_field

# Total Personal Expenses (Applicant + Co-Applicant)
total_personal_expenses = applicant_total_personal_expenses + coapplicant_total_personal_expenses

# Calculate Free Cash Flow
# = Total Monthly Income from Business - Applicant
# + Total Monthly Income from Business - Co-Applicant
# + Other Income (raw value, not adjusted)
# - Personal Expenses
free_cash_flow = applicant_total_monthly_income_business +
                 coapplicant_total_monthly_income_business +
                 total_other_income -
                 total_personal_expenses

# Ensure free_cash_flow is not negative
free_cash_flow = if free_cash_flow < 0, do: 0.0, else: free_cash_flow * 1.0

# ============================================================================
# MAX LOAN AMOUNT AS PER FREE CASH FLOW
# ============================================================================
# Calculate using PV formula: PV = PMT * [(1 - (1 + r)^-n) / r]
# Where: r = Applied Loan Interest / 12 / 100 (monthly rate), n = Applied Loan Tenure (months), PMT = Free Cash Flow

max_loan_fcf_raw = if monthly_rate_for_pv > 0 and loan_tenure > 0 and free_cash_flow > 0 do
  one_plus_r = 1 + monthly_rate_for_pv
  one_plus_r_power_neg_n = :math.pow(one_plus_r, -loan_tenure)
  pv_factor = (1 - one_plus_r_power_neg_n) / monthly_rate_for_pv
  free_cash_flow * pv_factor
else
  0.0
end

# Cap at 3 lakh (300000) - should not be greater than 3 lakh
max_loan_free_cash_flow = if max_loan_fcf_raw > 300000.0 do
  300000.0
else
  if max_loan_fcf_raw < 0 do
    0.0
  else
    max_loan_fcf_raw
  end
end

# Calculate Eligible Loan Amount and AIP = minimum of the three amounts
eligible_loan_amount_aip = Enum.min([
  max_loan_fcf_raw * 1.0,
  eligible_loan_amount_foir * 1.0,
  max_loan_unsecured_leverage * 1.0
])

# Ensure it's not negative
eligible_loan_amount_aip = if eligible_loan_amount_aip < 0, do: 0.0, else: eligible_loan_amount_aip

# Create AIP Eligibility Summary table
aip_eligibility_summary_table = [
  ["Parameter", "Value"],
  ["MAX FOIR", ["badge-success", "#{:erlang.float_to_binary(foir_max, decimals: 2)}%"]],
  ["Max Loan Amount as per FOIR", ["badge-success", "₹#{:erlang.float_to_binary(eligible_loan_amount_foir, decimals: 2)}"]],
  ["Max Unsecured Leverage Limit", ["badge-info", "#{:erlang.float_to_binary(max_unsecured_leverage_limit, decimals: 2)}%"]],
  ["Current Unsecured Leverage", [leverage_badge_color, "#{:erlang.float_to_binary(unsecured_leverage, decimals: 2)}%"]],
  ["Max Loan Amount as per Unsecured Leverage", ["badge-success", "₹#{:erlang.float_to_binary(max_loan_unsecured_leverage, decimals: 2)}"]],
  ["Free Cash Flow", ["badge-success", "₹#{:erlang.float_to_binary(free_cash_flow, decimals: 2)}"]],
  ["Max Loan Amount as per Free Cash Flow (Calculated)", ["badge-info", "₹#{:erlang.float_to_binary(max_loan_fcf_raw * 1.0, decimals: 2)}"]],
  ["Max Loan Amount as per Free Cash Flow (Capped at ₹3L)", ["badge-success", "₹#{:erlang.float_to_binary(max_loan_free_cash_flow, decimals: 2)}"]],
  ["Eligible Loan Amount and AIP", ["badge-warning", "₹#{:erlang.float_to_binary(eligible_loan_amount_aip, decimals: 2)}"]]
]

# AIP Eligibility Summary will be added in the Summary section at the end

######################################################################
#                    GROUPED SUMMARY SECTIONS                        #
######################################################################
# Create each subsection using section() with table data directly

# Create sections - passing table data directly for proper navigation
info = section(info, "Demographics Summary", :section, [table("", :table, final_demographics_table)])
info = section(info, "Bureau Fail If", :section, [table("", :table, final_bureau_fail_table)])
info = section(info, "Bureau score card", :section, [table("", :table, final_bureau_table)])
info = section(info, "Banking Analysis", :section, [table("", :table, final_banking_table)])
info = section(info, "Multiplier Computation", :section, [table("", :table, multiplier_computation_table)])
info = section(info, "Eligible Loan Amount", :section, [table("", :table, loan_calculation_table)])
info = section(info, "ABB Summary", :section, [table("", :table, final_abb_summary_table)])
info = section(info, "ABB Fail If", :section, [table("", :table, final_abb_fail_table)])
info = section(info, "Banking Fail If", :section, [table("", :table, final_banking_fail_table)])
info = section(info, "AIP Income", :section, [table("", :table, aip_income_summary_table)])
info = section(info, "AIP Eligibility", :section, [table("", :table, aip_eligibility_summary_table)])
