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

  def total_cents = rows.sum { |row| row.spent_cents || 0 }

  def uncategorized_count = transactions.uncategorized.count

  def empty? = !transactions.exists?

  private
    def transactions = @user.transactions.in_reference_month(month)

    def spent_by_category_id
      @spent_by_category_id ||= transactions.spending.group(:category_id).sum(:amount_cents)
        .transform_values(&:-@).reject { |_, cents| cents.zero? }
    end

    def category_rows
      rows = relevant_categories.map { |category| Row.new(category, spent_by_category_id[category.id]) }
      top_level, children = rows.partition { |row| !row.category.subcategory? }
      children_by_parent_id = children.group_by { |row| row.category.parent_id }

      ordered_siblings(top_level).flat_map do |parent_row|
        [ parent_row, *ordered_siblings(children_by_parent_id[parent_row.category.id] || []) ]
      end
    end

    # Direct-spending categories, plus any parent with zero direct spending whose subcategory has spending
    # (a "stub" row so the subcategory below isn't left without its parent for context).
    # Categories come name-ordered from the database (single query), so the index keeps that order on spending ties.
    def relevant_categories
      direct_ids = spent_by_category_id.keys.compact
      stub_parent_ids = @user.categories.where(id: direct_ids).where.not(parent_id: nil).distinct.pluck(:parent_id) - direct_ids

      @user.categories.where(id: direct_ids + stub_parent_ids).order(:name)
    end

    def ordered_siblings(rows)
      rows.each_with_index.sort_by { |row, index| [ -(row.spent_cents || 0), index ] }.map(&:first)
    end

    def uncategorized_rows
      if spent_by_category_id.key?(nil)
        [ Row.new(nil, spent_by_category_id[nil]) ]
      else
        []
      end
    end
end
