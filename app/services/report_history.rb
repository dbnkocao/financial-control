class ReportHistory
  MONTHS = 12

  def initialize(user)
    @user = user
  end

  def months
    @months ||= @user.transactions.distinct.order(reference_month: :desc).limit(MONTHS).pluck(:reference_month).reverse
  end

  # Each row is an expense category, or nil for "Sem categoria".
  def rows
    @rows ||= category_rows + uncategorized_rows
  end

  def cell_cents(category, month) = spent[[ category&.id, month ]]

  def total_cents(month) = spent.sum { |(_, spent_month), cents| spent_month == month ? cents : 0 }

  private
    def spent
      @spent ||= @user.transactions.spending.where(reference_month: months)
        .group(:category_id, :reference_month).sum(:amount_cents).transform_values(&:-@)
    end

    def category_ids = spent.reject { |_, cents| cents.zero? }.keys.map(&:first).uniq

    def category_rows = @user.categories.where(id: category_ids.compact).order(:name).to_a

    def uncategorized_rows
      if category_ids.include?(nil)
        [ nil ]
      else
        []
      end
    end
end
