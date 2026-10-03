module Categories
  class ApplyToMatching
    def initialize(user, pattern:, category:)
      @user = user
      @pattern = pattern
      @category = category
    end

    def call
      @user.transactions.uncategorized
        .where("transactions.description ILIKE ?", "%#{Transaction.sanitize_sql_like(@pattern)}%")
        .update_all(category_id: @category.id, category_source: "rule", updated_at: Time.current)
    end
  end
end
