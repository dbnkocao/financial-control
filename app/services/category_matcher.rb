class CategoryMatcher
  def self.for(user) = new(user.category_rules.order(:id).to_a)

  def initialize(rules)
    @rules = rules
  end

  def category_id_for(description)
    text = description.downcase
    matching = @rules.select { |rule| text.include?(rule.pattern.downcase) }

    matching.max_by { |rule| [ rule.pattern.length, -rule.id ] }&.category_id
  end
end
