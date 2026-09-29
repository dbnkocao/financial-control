class CategoryRemoval
  def initialize(category)
    @category = category
  end

  def remove
    ActiveRecord::Base.transaction do
      @category.subcategories.each { |subcategory| uncategorize_and_destroy(subcategory) }
      uncategorize_and_destroy(@category)
    end
  end

  private

    def uncategorize_and_destroy(category)
      category.transactions.update_all(category_id: nil, category_source: nil)
      category.destroy!
    end
end
