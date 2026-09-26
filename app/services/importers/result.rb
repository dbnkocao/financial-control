Importers::Result = Data.define(:rows, :statement_due_on, :printed_total_cents, :parsed_total_cents) do
  def mismatch_cents
    if printed_total_cents.nil? || parsed_total_cents.nil? || printed_total_cents == parsed_total_cents
      nil
    else
      printed_total_cents - parsed_total_cents
    end
  end
end
