class ReportChart
  UNCATEGORIZED_LABEL = "Sem categoria".freeze

  Group = Data.define(:category, :subcategories)

  def initialize(history)
    @history = history
  end

  def composition
    {
      labels: groups.map { |group| label(group.category) },
      values: groups.map { |group| cents(group, months) },
      breakdowns: groups.map { |group| breakdown(group, months) }
    }
  end

  def evolution
    {
      labels: months.map { |month| month.strftime("%m/%Y") },
      datasets: groups.map do |group|
        {
          label: label(group.category),
          values: months.map { |month| cents(group, [ month ]) },
          breakdowns: months.map { |month| breakdown(group, [ month ]) }
        }
      end
    }
  end

  private
    def months = @history.months

    # Top-level rows (and "Sem categoria") with their subcategory rows, by decreasing period total.
    # History rows come name-ordered, so the index keeps that order on ties.
    def groups
      @groups ||= begin
        top_level, children = @history.rows.partition { |category| category.nil? || !category.subcategory? }
        children_by_parent_id = children.group_by(&:parent_id)

        top_level.map { |category| Group.new(category, children_by_parent_id[category&.id] || []) }
          .each_with_index.sort_by { |group, index| [ -cents(group, months), index ] }.map(&:first)
      end
    end

    def label(category) = category&.name || UNCATEGORIZED_LABEL

    def cents(group, months) = [ group.category, *group.subcategories ].sum { |category| category_cents(category, months) }

    def category_cents(category, months) = months.sum { |month| @history.cell_cents(category, month) || 0 }

    def breakdown(group, months)
      parts = [ group.category, *group.subcategories ].map { |category| { label: label(category), cents: category_cents(category, months) } }
      if parts.drop(1).any? { |part| part[:cents].nonzero? }
        parts.select { |part| part[:cents].nonzero? }
      else
        []
      end
    end
end
