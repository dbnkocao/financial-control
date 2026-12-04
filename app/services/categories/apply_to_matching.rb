module Categories
  class ApplyToMatching
    def initialize(user, pattern:, category:)
      @user = user
      @pattern = pattern
      @category = category
    end

    # Matches in Ruby with CategoryMatcher, so applying a rule now and on future imports agree
    # (SQLite's LIKE only ignores case for ASCII letters).
    def call
      uncategorized = @user.transactions.uncategorized
      ids = uncategorized.pluck(:id, :description).filter_map do |id, description|
        id if CategoryMatcher.matches?(description, @pattern)
      end

      uncategorized.where(id: ids).update_all(category_id: @category.id, category_source: "rule", updated_at: Time.current)
    end
  end
end
