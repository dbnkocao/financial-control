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
