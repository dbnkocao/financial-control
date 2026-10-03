class CategoryAssignment
  attr_reader :errors

  def initialize(user, transaction, category:, create_rule:, apply_to_similar:, pattern:)
    @user = user
    @transaction = transaction
    @category = category
    @create_rule = create_rule
    @apply_to_similar = apply_to_similar
    @pattern = pattern
    @errors = []
  end

  def save
    if pattern_missing?
      @errors = [ "#{CategoryRule.human_attribute_name(:pattern)} #{I18n.t('errors.messages.blank')}" ]
      false
    else
      categorize_and_create_rule
      ApplyCategoryToMatchingJob.perform_later(@user, @pattern, @category) if @apply_to_similar
      true
    end
  rescue ActiveRecord::RecordInvalid => error
    @errors = error.record.errors.full_messages
    false
  end

  private
    def pattern_missing? = (@create_rule || @apply_to_similar) && @pattern.blank?

    def categorize_and_create_rule
      ActiveRecord::Base.transaction do
        @transaction.categorize_manually(@category)
        @user.category_rules.create!(pattern: @pattern, category: @category) if @create_rule
      end
    end
end
