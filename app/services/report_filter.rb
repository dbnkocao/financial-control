class ReportFilter
  DEFAULT_MONTHS = 12
  MAX_MONTHS = 24
  VIEWS = %w[ table chart ].freeze
  UNCATEGORIZED = "none".freeze

  attr_reader :from, :to, :view

  def initialize(user, from: nil, to: nil, category_ids: nil, view: nil, today: Date.current)
    @user = user
    @values = category_ids.is_a?(Array) ? category_ids.grep(String) : []
    @view = VIEWS.include?(view) ? view : VIEWS.first
    @from, @to = period(Transaction.month_from_param(from), Transaction.month_from_param(to), today)
  end

  def months = Enumerator.produce(from, &:next_month).take_while { |month| month <= to }

  def chart? = view == "chart"

  def selected_category_ids = selected_categories.map(&:id)

  def uncategorized_selected? = @values.include?(UNCATEGORIZED)

  def filtering_categories? = selected_categories.any? || uncategorized_selected?

  # nil means no category filter; [] with uncategorized_selected? means only "Sem categoria".
  def category_ids
    if filtering_categories?
      selected_categories.flat_map(&:self_and_subcategory_ids).uniq
    end
  end

  def include_uncategorized? = !filtering_categories? || uncategorized_selected?

  def to_params(view: self.view)
    values = selected_category_ids.map(&:to_s)
    values << UNCATEGORIZED if uncategorized_selected?

    { from: from.strftime("%Y-%m"), to: to.strftime("%Y-%m"), category_ids: values.presence, view: view }.compact
  end

  private
    def period(from, to, today)
      default_to = MonthlyReport.initial_month_for(@user, today: today)
      from ||= default_to.months_ago(DEFAULT_MONTHS - 1)
      to ||= default_to
      from, to = to, from if from > to

      [ [ from, to.months_ago(MAX_MONTHS - 1) ].max, to ]
    end

    def selected_categories
      @selected_categories ||= @user.categories.expense.where(id: @values.grep(/\A\d+\z/)).order(:id).to_a
    end
end
