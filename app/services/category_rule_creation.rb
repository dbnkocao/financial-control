class CategoryRuleCreation
  attr_reader :rule, :categorized_count

  def initialize(user, pattern:, category:)
    @user = user
    @rule = user.category_rules.new(pattern: pattern, category: category)
    @categorized_count = 0
  end

  def save
    ActiveRecord::Base.transaction do
      if rule.save
        apply_to_uncategorized
        true
      else
        false
      end
    end
  end

  private
    def apply_to_uncategorized
      matcher = CategoryMatcher.for(@user)
      pattern = rule.pattern.downcase

      @user.transactions.uncategorized.find_each do |transaction|
        if transaction.description.downcase.include?(pattern)
          transaction.update!(category_id: matcher.category_id_for(transaction.description), category_source: :rule)
          @categorized_count += 1
        end
      end
    end
end
