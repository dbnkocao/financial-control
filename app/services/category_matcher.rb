class CategoryMatcher
  def self.for(user) = new(user.category_rules.order(:id).to_a)

  def self.matches?(description, pattern) = description.downcase.include?(pattern.downcase)

  def initialize(rules)
    @rules = rules
  end

  def category_id_for(description)
    matching = @rules.select { |rule| self.class.matches?(description, rule.pattern) }

    matching.max_by { |rule| [ rule.pattern.length, -rule.id ] }&.category_id
  end
end
