class ReportChart
  UNCATEGORIZED_LABEL = "Sem categoria".freeze
  OTHERS_LABEL = "Demais categorias".freeze
  # A pie reads at a glance only up to 6 slices; the palette has 8 colors and never repeats one.
  # Past those limits the smallest groups fold into "Demais categorias" (dataviz skill).
  # Both charts rank groups the same way, so a category keeps its color in each.
  PIE_SLICES = 6
  MAX_SERIES = 8

  Group = Data.define(:category, :subcategories)

  def initialize(history)
    @history = history
  end

  def composition
    shown, others = fold(PIE_SLICES)
    slices = shown.map { |group| { label: label(group.category), cents: cents(group, months), breakdown: breakdown(group, months) } }
    if others.any?
      slices << { label: OTHERS_LABEL, cents: others.sum { |group| cents(group, months) }, breakdown: others_breakdown(others, months) }
    end

    {
      labels: slices.pluck(:label),
      values: slices.pluck(:cents),
      breakdowns: slices.pluck(:breakdown),
      others: others.any?
    }
  end

  def evolution
    shown, others = fold(MAX_SERIES)
    datasets = shown.map { |group| dataset(group) }
    datasets << others_dataset(others) if others.any?

    {
      labels: months.map { |month| month.strftime("%m/%Y") },
      datasets: datasets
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

    def fold(limit)
      if groups.size > limit
        [ groups.first(limit - 1), groups.drop(limit - 1) ]
      else
        [ groups, [] ]
      end
    end

    def dataset(group)
      {
        label: label(group.category),
        values: months.map { |month| cents(group, [ month ]) },
        breakdowns: months.map { |month| breakdown(group, [ month ]) }
      }
    end

    def others_dataset(others)
      {
        label: OTHERS_LABEL,
        values: months.map { |month| others.sum { |group| cents(group, [ month ]) } },
        breakdowns: months.map { |month| others_breakdown(others, [ month ]) },
        others: true
      }
    end

    def others_breakdown(others, months)
      others.map { |group| { label: label(group.category), cents: cents(group, months) } }.select { |part| part[:cents].nonzero? }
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
