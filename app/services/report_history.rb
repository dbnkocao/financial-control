class ReportHistory
  def initialize(user, filter)
    @user = user
    @filter = filter
  end

  def months = @months ||= @filter.months

  # Each row is an expense category, or nil for "Sem categoria".
  def rows
    @rows ||= category_rows + uncategorized_rows
  end

  def cell_cents(category, month) = spent[[ category&.id, month ]]

  def total_cents(month) = spent.sum { |(_, spent_month), cents| spent_month == month ? cents : 0 }

  # nil for a stub parent row, which has no spending of its own in the period.
  def row_total_cents(category)
    cells = spent.filter_map { |(category_id, _), cents| cents if category_id == category&.id }
    cells.sum if cells.any?
  end

  def period_total_cents = spent.values.sum

  def empty? = rows.empty?

  private
    def spent
      @spent ||= filtered(@user.transactions.spending.where(reference_month: @filter.from..@filter.to))
        .group(:category_id, :reference_month).sum(:amount_cents).transform_values(&:-@)
    end

    def filtered(transactions)
      if (category_ids = @filter.category_ids)
        transactions.where(category_id: @filter.include_uncategorized? ? [ *category_ids, nil ] : category_ids)
      else
        transactions
      end
    end

    def category_ids = spent.reject { |_, cents| cents.zero? }.keys.map(&:first).uniq

    # Direct-spending categories, plus any parent with zero direct spending in the window whose subcategory
    # has spending (a "stub" row so the subcategory below isn't left without its parent for context).
    # A single name-ordered query keeps each sibling group (top-level, and each parent's subcategories)
    # in name order after partitioning, so no extra sort is needed.
    def category_rows
      direct_ids = category_ids.compact
      stub_parent_ids = @user.categories.where(id: direct_ids).where.not(parent_id: nil).distinct.pluck(:parent_id) - direct_ids
      categories = @user.categories.where(id: direct_ids + stub_parent_ids).order(:name).to_a

      top_level, children = categories.partition { |category| !category.subcategory? }
      children_by_parent_id = children.group_by(&:parent_id)

      top_level.flat_map { |parent| [ parent, *(children_by_parent_id[parent.id] || []) ] }
    end

    def uncategorized_rows
      if category_ids.include?(nil)
        [ nil ]
      else
        []
      end
    end
end
