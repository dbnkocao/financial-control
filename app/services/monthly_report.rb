class MonthlyReport
  Row = Data.define(:category, :spent_cents)

  attr_reader :month

  def self.initial_month_for(user, today: Date.current)
    current = today.beginning_of_month

    if user.transactions.in_reference_month(current).exists?
      current
    else
      user.transactions.maximum(:reference_month) || current
    end
  end

  def initialize(user, month)
    @user = user
    @month = month
  end

  def rows
    @rows ||= category_rows + uncategorized_rows
  end

  def total_cents = rows.sum(&:spent_cents)

  def uncategorized_count = transactions.uncategorized.count

  def empty? = !transactions.exists?

  private
    def transactions = @user.transactions.in_reference_month(month)

    def spent_by_category_id
      @spent_by_category_id ||= transactions.spending.group(:category_id).sum(:amount_cents)
        .transform_values(&:-@).reject { |_, cents| cents.zero? }
    end

    # Categories come name-ordered from the database, so the index keeps that order on spending ties.
    def category_rows
      @user.categories.where(id: spent_by_category_id.keys.compact).order(:name)
        .map { |category| Row.new(category, spent_by_category_id[category.id]) }
        .sort_by.with_index { |row, index| [ -row.spent_cents, index ] }
    end

    def uncategorized_rows
      if spent_by_category_id.key?(nil)
        [ Row.new(nil, spent_by_category_id[nil]) ]
      else
        []
      end
    end
end
