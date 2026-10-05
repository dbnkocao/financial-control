class ReportChart
  UNCATEGORIZED_LABEL = "Sem categoria".freeze
  OTHERS_LABEL = "Demais categorias".freeze
  # The categorical palette has 8 colors and never repeats one, so the evolution chart keeps
  # 7 series and folds the rest into "Demais categorias" (dataviz skill).
  MAX_SERIES = 8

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
      datasets: series_groups.map { |group| dataset(group) } + others_datasets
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

    def series_groups = groups.size > MAX_SERIES ? groups.first(MAX_SERIES - 1) : groups

    def dataset(group)
      {
        label: label(group.category),
        values: months.map { |month| cents(group, [ month ]) },
        breakdowns: months.map { |month| breakdown(group, [ month ]) }
      }
    end

    def others_datasets
      others = groups - series_groups

      if others.any?
        [ {
          label: OTHERS_LABEL,
          values: months.map { |month| others.sum { |group| cents(group, [ month ]) } },
          breakdowns: months.map do |month|
            others.map { |group| { label: label(group.category), cents: cents(group, [ month ]) } }.select { |part| part[:cents].nonzero? }
          end
        } ]
      else
        []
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
